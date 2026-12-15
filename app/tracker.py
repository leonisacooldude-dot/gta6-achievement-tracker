#!/usr/bin/env python3
"""Keeps track of unlocked achievements. The app (shell.qml) runs `tracker.py serve` and talks to it
in lines of JSON: commands come in on stdin, the whole state goes out on stdout after every change.

Unlocks come from files the game (or anything else) adds lines to; see README.md for the format.
Those files may be written by a program you don't trust, so every line is checked and the files are
only ever read.

Everything belongs to a profile: a name and a picture on this computer, nothing more. Unlocks go to the
profile in use; while there is none they wait in their file. In ~/.local/share/gta-achievements:
    profiles/ID.json     one profile and what it has unlocked
    profiles/ID-*.png    its photo, if it has one
    now.json             which profile is in use, and how far the files have been read

    tracker.py serve     for the app
    tracker.py list      print the list and what you have
"""
import datetime, glob, json, os, pathlib, re, secrets, select, stat, sys, time, unicodedata

HERE = pathlib.Path(__file__).resolve().parent
HOME = pathlib.Path.home()
DATA = pathlib.Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "gta-achievements"
CONFIG = pathlib.Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "gta-achievements/config.json"

POLL = 0.5                  # seconds between looks at the files
READ_MAX = 1 << 20          # bytes taken from a file at once
LINE_MAX = 256 << 10
MAX_ID = 999                # no game has more
NAME_MAX = 24
PICTURE_MAX = 4 << 20
ICONS = ["gold", "gem", "crime", "explore", "play", "money", "story", "people"]
COLOURS = ["theme", "#c2415d", "#c8692b", "#a88a1e", "#2f8f5b", "#2a7fb8", "#7a5cc7"]
FIRST_SYNC_QUIET = 20       # the first time, the game reports everything earned so far over some
                            # seconds: wait for this much silence and announce it as one
PLAY_STEP_MAX = 5           # longer between two looks (the computer slept): not counted as playing
PLAY_SAVE = 60              # seconds of playtime that a crash may lose
SPAN_MAX = 2 * 86400        # one session from history longer than this is a mistake
HISTORY_LINES = 100000


def parse(line):
    """One line of a source file -> [(id or slug, percent, time in seconds or None)]. Never raises."""
    try:
        entry = json.loads(line)
        if not isinstance(entry, dict):
            return []
        when = entry.get("time_ms")
        when = when / 1000 if isinstance(when, (int, float)) and not isinstance(when, bool) else None
        items = entry.get("achievements")
        if "body" in entry:     # a request to the Xbox service, as the game wrote it
            body = json.loads(entry["body"])
            items = body.get("achievements") if isinstance(body, dict) else None
        elif items is None:
            items = [entry]     # one achievement, written by hand or by a script
        out = []
        for item in items if isinstance(items, list) else []:
            if not isinstance(item, dict):
                continue
            key, percent = str(item.get("id", "")), str(item.get("percentComplete", item.get("percent", 100)))
            if not (re.fullmatch(r"[0-9]{1,3}", key) and int(key) <= MAX_ID):
                key = str(item.get("slug", ""))
                if not re.fullmatch(r"[a-z0-9-]{1,64}", key):
                    continue
            else:
                key = str(int(key))
            if re.fullmatch(r"[0-9]{1,3}", percent) and int(percent) <= 100:
                out.append((key, int(percent), when))
        return out
    except (ValueError, TypeError, AttributeError, RecursionError, OverflowError):
        return []


class Source:
    """A file that grows. Gives the complete lines added since the last look."""

    def __init__(self, path, state):
        self.path, self.state = str(path), state      # state: {"inode": n, "at": n}, saved by the tracker

    def lines(self):
        try:
            # Not through a link, and not waiting on a pipe: only a plain file will do.
            fd = os.open(self.path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
        except OSError:
            return []
        try:
            info = os.fstat(fd)
            if not stat.S_ISREG(info.st_mode):
                return []
            at = self.state.get("at", 0)
            if self.state.get("inode") != info.st_ino or info.st_size < at:
                at = 0                                  # a new file: from its start
            data = os.pread(fd, READ_MAX, at) if info.st_size > at else b""
        except OSError:
            return []
        finally:
            os.close(fd)
        end = data.rfind(b"\n") + 1
        if not end and len(data) >= LINE_MAX:
            end = len(data)                             # no line is this long: pass over it
        self.state.update(inode=info.st_ino, at=at + end)
        return [l.decode("utf-8", "replace") for l in data[:end].split(b"\n") if 0 < len(l) <= LINE_MAX]


def load(path, empty):
    """A saved file, with `empty` for what's missing or of the wrong kind. A damaged one is kept aside."""
    out = json.loads(json.dumps(empty))
    try:
        saved = json.loads(path.read_text())
        out.update({k: v for k, v in saved.items() if type(v) is type(empty.get(k))})
    except FileNotFoundError:
        pass
    except (OSError, ValueError, AttributeError):
        path.replace(path.with_suffix(".damaged"))
    return out


def save(path, what):
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    new = path.with_suffix(".new")
    with open(new, "w") as f:
        json.dump(what, f, indent=1, ensure_ascii=False)
        f.flush()
        os.fsync(f.fileno())
    new.replace(path)


def clean_name(name):
    """A profile's name as it will be kept, or "" if it won't do."""
    if not isinstance(name, str):
        return ""
    name = "".join(" " if c.isspace() else c for c in unicodedata.normalize("NFC", name))
    name = " ".join("".join(c for c in name if c.isprintable()).split())
    return name if 0 < len(name) <= NAME_MAX else ""


class Tracker:
    EMPTY = {"name": "", "icon": ICONS[0], "colour": COLOURS[0], "picture": "", "made": 0, "unlocked": {}, "progress": {},
             "ids": {}, "unknown": {}, "revealed": [], "synced": False, "sessions": []}

    def __init__(self, achievements, sources, data=DATA, clock=time.time, history=()):
        self.list = achievements
        self.by_slug = {a["slug"]: a for a in achievements}
        self.dir, self.clock = pathlib.Path(data), clock
        self.now = load(self.dir / "now.json", {"active": "", "files": {}, "history": []})
        self.history = [h for h in history if isinstance(h, dict)]
        self.sources = [Source(p, self.now["files"].setdefault(str(p), {})) for p in sources]
        self.profiles = {}                              # id -> its file's contents
        for file in sorted((self.dir / "profiles").glob("*.json")):
            profile = load(file, self.EMPTY)
            if re.fullmatch(r"[0-9a-f]{8}", file.stem) and clean_name(profile["name"]):
                profile["sessions"] = merge(x for x in profile["sessions"]
                                            if isinstance(x, list) and len(x) == 2 and all(type(t) is int for t in x))
                self.profiles[file.stem] = profile
        if self.now["active"] not in self.profiles:
            self.now["active"] = next(iter(self.profiles), "")
        self.first, self.last_first = [], 0.0           # unlocks of the first sync, time of the latest
        self.playing = False                            # a game is running (the app says)
        self.stretch = self.tick = 0                    # since when it has been counted, the last look
        self.unsaved = 0

    @property
    def state(self):
        """The profile in use, or None."""
        return self.profiles.get(self.now["active"])

    def save(self):
        # The unlocks before the place in the file: after a crash in between, lines are only read again.
        self.unsaved = 0
        if self.state:
            save(self.dir / "profiles" / (self.now["active"] + ".json"), self.state)
        save(self.dir / "now.json", self.now)

    def slug_of(self, key):
        """An Xbox ID or a slug -> slug, or None for a number nobody has named yet."""
        if not key.isdigit():
            return key if key in self.by_slug else None
        if key in self.state["ids"]:
            return self.state["ids"][key]
        return next((a["slug"] for a in self.list if a.get("id") is not None and str(a["id"]) == key), None)

    def take(self, key, percent, when):
        """Records one report. True if it is news, as (slug or None, key) to announce, else None."""
        now = self.clock()
        when = int(when) if when and 1e9 < when <= now + 60 else int(now)
        slug = self.slug_of(key)
        if slug is None:
            if not key.isdigit() or percent < 100 or key in self.state["unknown"]:
                return None
            self.state["unknown"][key] = when
            return {"slug": "", "id": key}
        if slug in self.state["unlocked"]:
            return None
        if percent < 100:
            if percent > self.state["progress"].get(slug, 0):
                self.state["progress"][slug] = percent
            return None
        self.state["progress"].pop(slug, None)
        self.state["unlocked"][slug] = {"time": when, "by": "game"}
        return {"slug": slug, "id": key}

    def count_play(self):
        """Counts the time since the last look as played. After a sleep a new stretch starts: True then."""
        if not self.playing:
            return False
        now = int(self.clock())
        gap, slept = now - self.tick, not 0 <= now - self.tick <= PLAY_STEP_MAX
        if slept:
            self.keep_play()
            self.stretch, gap = now, 0
        self.unsaved += gap
        self.tick = now
        if self.unsaved >= PLAY_SAVE and self.state:
            self.keep_play()
            self.save()
        return slept

    def keep_play(self):
        """Puts the stretch counted so far into the profile's sessions."""
        if self.state and self.tick > self.stretch:
            self.state["sessions"] = merge(self.state["sessions"] + [[self.stretch, self.tick]])

    def set_playing(self, on):
        if on and not self.playing:
            self.stretch = self.tick = int(self.clock())
            self.playing = True
        elif not on and self.playing:
            self.count_play()
            self.keep_play()
            self.playing = False
            self.save()

    def import_history(self):
        """Once each, the sessions other programs have kept (see README), into the profile in use. True if any."""
        if not self.state:
            return False
        done = False
        for h in self.history:
            key = json.dumps(h, sort_keys=True)
            if key not in self.now["history"]:
                self.state["sessions"] = merge(self.state["sessions"] + read_history(h, self.clock()))
                self.now["history"].append(key)
                self.save()
                done = True
        return done

    def playtime(self):
        """(seconds played in all, seconds of the game running now or -1) for the profile in use."""
        spans = merge(((self.state or self.EMPTY)["sessions"]) + ([[self.stretch, self.tick]] if self.playing else []))
        total = sum(e - b for b, e in spans)
        if not self.playing:
            return total, -1
        now = next((e - b for b, e in reversed(spans) if b <= self.stretch <= e), self.tick - self.stretch)
        return total, now

    def poll(self):
        """Reads what's new. Returns (changed, [unlocks to announce], how many were imported)."""
        moved = self.count_play() | self.import_history()     # playtime alone isn't a change to show: the app counts on
        if not self.state:
            return False, [], 0
        before = json.dumps([self.state, self.now], sort_keys=True)
        news = []
        for source in self.sources:
            for line in source.lines():
                news += filter(None, (self.take(*report) for report in parse(line)))
        imported, quiet = 0, not news and not self.first
        if not self.state["synced"]:
            if news:
                self.first, self.last_first, news = self.first + news, self.clock(), []
            elif self.first and self.clock() - self.last_first >= FIRST_SYNC_QUIET:
                self.state["synced"] = True
                if len(self.first) == 1:
                    news = self.first
                else:
                    imported = len(self.first)
                self.first = []
        if quiet:                                       # on its own, after the popup of the last one
            news = self.all_the_rest()
        changed = json.dumps([self.state, self.now], sort_keys=True) != before
        if changed:
            self.save()
        return changed or moved, news, imported

    def all_the_rest(self):
        """The achievement for having every other: the game doesn't report it, so it is given here."""
        got, news = self.state["unlocked"], []
        for a in (a for a in self.list if a.get("rest")):
            done = all(b["slug"] in got for b in self.list if b is not a)
            if done and a["slug"] not in got:
                got[a["slug"]] = {"time": int(self.clock()), "by": "rest"}
                news.append({"slug": a["slug"], "id": ""})
            elif not done and got.get(a["slug"], {}).get("by") == "rest":     # a tick was taken off again
                del got[a["slug"]]
        return news

    def command(self, cmd):
        """A click in the app. True if something changed."""
        s, what, slug = self.state, cmd.get("cmd"), cmd.get("slug")
        if str(what).startswith("profile-"):
            return self.profile_command(what, cmd)
        if what == "playing":                           # the game has started or closed
            self.set_playing(cmd.get("on") is True)
            return True
        if what == "setting":
            set_config(cmd.get("key"), cmd.get("value"))
            return False                                # the app sees the file change
        if what == "shot":                              # a picture was taken as this one unlocked
            p, file = self.profiles.get(str(cmd.get("profile"))), cmd.get("file")
            if not p or slug not in p["unlocked"] or not isinstance(file, str) or not file.startswith("/"):
                return False
            p["unlocked"][slug]["shot"] = file
            save(self.dir / "profiles" / (cmd["profile"] + ".json"), p)
            return True
        if not s or not isinstance(slug, str) or slug not in self.by_slug:
            return False
        if what == "mark":                              # ticked by hand, or the tick taken off
            if cmd.get("on"):
                s["unlocked"].setdefault(slug, {"time": int(self.clock()), "by": "hand"})
                s["progress"].pop(slug, None)
            else:
                s["unlocked"].pop(slug, None)
        elif what == "reveal":
            if slug not in s["revealed"]:
                s["revealed"].append(slug)
        elif what == "assign" and cmd.get("id") in s["unknown"]:    # "number 12 is this one"
            key = cmd["id"]
            s["ids"][key] = slug
            s["unlocked"][slug] = {"time": s["unknown"].pop(key), "by": "game"}
            s["progress"].pop(slug, None)
        elif what == "unassign":
            for key in [k for k, v in s["ids"].items() if v == slug]:
                s["unknown"][key] = s["unlocked"].pop(slug, {}).get("time", int(self.clock()))
                del s["ids"][key]
        else:
            return False
        self.save()
        return True

    def picture(self, id):
        """The path of a profile's photo, or ""."""
        name = self.profiles[id]["picture"]
        file = self.dir / "profiles" / name
        return str(file) if re.fullmatch(id + r"-[0-9a-f]{6}\.png", name) and file.is_file() else ""

    def set_picture(self, id, what):
        """what: "new" = the draft.png the app has just made, "none" = take it off, else leave it."""
        if what not in ("new", "none"):
            return
        old, name = self.picture(id), ""
        if what == "new":
            draft = self.dir / "profiles" / "draft.png"
            try:
                with open(draft, "rb") as f:
                    if f.read(8) != b"\x89PNG\r\n\x1a\n" or os.fstat(f.fileno()).st_size > PICTURE_MAX:
                        return
                name = f"{id}-{secrets.token_hex(3)}.png"       # a new name each time: the app keeps pictures by name
                draft.replace(draft.with_name(name))
            except OSError:
                return
        self.profiles[id]["picture"] = name
        if old:
            pathlib.Path(old).unlink(missing_ok=True)

    def profile_command(self, what, cmd):
        id, name = cmd.get("id"), clean_name(cmd.get("name"))
        look = {"icon": cmd.get("icon"), "colour": cmd.get("colour")}
        fine = name and look["icon"] in ICONS and look["colour"] in COLOURS
        if what == "profile-new" and fine:
            id = secrets.token_hex(4)
            self.profiles[id] = {**json.loads(json.dumps(self.EMPTY)), "name": name, **look,
                                 "made": max([int(self.clock())] + [p["made"] + 1 for p in self.profiles.values()])}
            self.set_picture(id, cmd.get("picture"))
        elif not isinstance(id, str) or id not in self.profiles:
            return False
        elif what == "profile-edit" and fine:
            self.profiles[id].update(name=name, **look)
            self.set_picture(id, cmd.get("picture"))
            save(self.dir / "profiles" / (id + ".json"), self.profiles[id])
            return True
        elif what == "profile-delete":
            self.set_picture(id, "none")
            del self.profiles[id]
            (self.dir / "profiles" / (id + ".json")).unlink(missing_ok=True)
            id = self.now["active"] if self.now["active"] in self.profiles else next(iter(self.profiles), "")
        elif what != "profile-use":
            return False
        if id != self.now["active"]:
            self.count_play()                           # the time so far was the last one's
            self.keep_play()
            self.save()
            self.now["active"], self.first, self.stretch = id, [], self.tick
        self.save()
        return True

    def summary(self, id):
        p = self.profiles[id]
        got = [self.by_slug[x]["score"] for x in p["unlocked"] if x in self.by_slug]
        return {"id": id, "name": p["name"], "icon": p["icon"], "colour": p["colour"], "picture": self.picture(id),
                "count": len(got), "score": sum(got)}

    def view(self, news=(), imported=0):
        """What the app shows."""
        s, rows = self.state or self.EMPTY, []
        for a in self.list:
            got = s["unlocked"].get(a["slug"])
            rows.append({**a, "unlocked": bool(got), "time": got["time"] if got else 0, "by": got["by"] if got else "",
                         "shot": got.get("shot", "") if got else "",
                         "progress": s["progress"].get(a["slug"], 0), "assigned": a["slug"] in s["ids"].values(),
                         "hidden": a["secret"] and not got and a["slug"] not in s["revealed"]})
        return {"list": rows, "unknown": [{"id": k, "time": t} for k, t in sorted(s["unknown"].items(), key=lambda x: x[1])],
                "score": sum(r["score"] for r in rows if r["unlocked"]), "total": sum(r["score"] for r in rows),
                "count": sum(r["unlocked"] for r in rows), "sources": [src.path for src in self.sources],
                "profile": self.summary(self.now["active"]) if self.state else None,
                "profiles": [self.summary(id) for id in sorted(self.profiles, key=lambda i: self.profiles[i]["made"])],
                "played": self.playtime()[0], "session": self.playtime()[1],
                "folder": str(self.dir / "profiles"), "icons": ICONS, "colours": COLOURS, "news": list(news), "imported": imported}


def merge(spans):
    """[[start, end], ...] -> the same time, sorted, without overlaps."""
    out = []
    for b, e in sorted(spans):
        if e <= b:
            continue
        if out and b <= out[-1][1]:
            out[-1][1] = max(out[-1][1], e)
        else:
            out.append([b, e])
    return out


def read_history(h, now):
    """Sessions another program kept, as [[start, end], ...]. Never raises. Kinds (in config.json "history"):
    {"tsv": FILE}   lines of: start<TAB>end[<TAB>seconds open<TAB>seconds played], times in ISO 8601
    {"logs": GLOB}  one file a session, named with its start (...YYYYMMDD-HHMMSS...); its last change is the end"""
    out = []
    def add(b, e):
        if 946684800 <= b < e <= now + 60 and e - b <= SPAN_MAX:
            out.append([int(b), int(e)])
    try:
        if isinstance(h.get("tsv"), str):
            with open(os.path.expanduser(h["tsv"]), errors="replace") as f:
                for _, line in zip(range(HISTORY_LINES), f):
                    cols = line.rstrip("\n").split("\t")
                    try:
                        b, e = (datetime.datetime.fromisoformat(c).timestamp() for c in cols[:2])
                        played = int(cols[3]) if len(cols) > 3 else e - b
                    except ValueError:
                        continue
                    add(b, b + min(played, e - b))
        elif isinstance(h.get("logs"), str):
            for name in sorted(glob.glob(os.path.expanduser(h["logs"])))[:HISTORY_LINES]:
                m = re.search(r"(\d{8})-(\d{6})", os.path.basename(name))
                if m and os.path.isfile(name):
                    add(datetime.datetime.strptime("".join(m.groups()), "%Y%m%d%H%M%S").timestamp(), os.path.getmtime(name))
    except (OSError, ValueError, TypeError):
        pass
    return merge(out)


def config():
    try:
        c = json.loads(CONFIG.read_text())
        return c if isinstance(c, dict) else {}
    except (OSError, ValueError):
        return {}


def set_config(key, value):
    """Changes one setting and leaves the rest of the file as it is."""
    if not (key in ("sound", "screenshots", "padButton") and isinstance(value, bool)
            or key == "screenshotTool" and isinstance(value, str) and re.fullmatch(r"[a-z-]{1,40}", value)):
        return False
    try:
        now = json.loads(CONFIG.read_text())
        if not isinstance(now, dict):
            return False
    except FileNotFoundError:
        now = {}
    except (OSError, ValueError):
        return False                                    # somebody is editing it, or it's damaged: hands off
    CONFIG.parent.mkdir(parents=True, exist_ok=True)
    with open(CONFIG, "w") as f:                        # in place: the app watches this very file
        f.write(json.dumps({**now, key: value}, indent=2, ensure_ascii=False) + "\n")
    return True


def serve(tracker):
    def show(*a):
        print(json.dumps(tracker.view(*a), ensure_ascii=False), flush=True)

    (tracker.dir / "profiles").mkdir(parents=True, exist_ok=True, mode=0o700)       # the app puts draft.png there
    show()
    buffer = b""
    while True:
        ready, _, _ = select.select([0], [], [], POLL)
        if ready:
            data = os.read(0, 65536)
            if not data:
                tracker.set_playing(False)              # the app has closed: keep what was played
                return
            buffer += data
            *lines, buffer = buffer.split(b"\n")
            for line in lines:
                try:
                    cmd = json.loads(line)
                except ValueError:
                    continue
                if isinstance(cmd, dict) and tracker.command(cmd):
                    show()
        changed, news, imported = tracker.poll()
        if changed or news or imported:
            show(news, imported)


def main():
    achievements = json.loads((HERE / "achievements.json").read_text())
    files = config().get("sources") or [DATA / "unlocks.jsonl"]
    history = config().get("history")
    tracker = Tracker(achievements, [pathlib.Path(str(f)).expanduser() for f in files],
                      history=history if isinstance(history, list) else ())
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    if what == "serve":
        serve(tracker)
    elif what == "list":
        view = tracker.view()
        print((view["profile"] or {"name": "No profile yet"})["name"] + "\n")
        for r in view["list"]:
            name = "Secret achievement" if r["hidden"] else r["name"]
            print(f"{'x' if r['unlocked'] else ' '} {r['score']:>3}  {name}")
        print(f"\n{view['count']} of {len(view['list'])}, {view['score']} of {view['total']} points"
              + (f", {len(view['unknown'])} without a name" if view["unknown"] else ""))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
