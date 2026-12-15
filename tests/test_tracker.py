import json, os, pathlib, sys, tempfile, unittest
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "app"))
import tracker as t

LIST = json.loads((pathlib.Path(t.__file__).parent / "achievements.json").read_text())
A, B, C = LIST[13]["slug"], LIST[14]["slug"], LIST[15]["slug"]
NOW = 1.79e9


def game(*ids, percent="100", ms=int(NOW * 1000) - 5000):
    body = json.dumps({"action": "progressUpdate", "titleId": "1", "userId": "2",
                       "achievements": [{"id": str(i), "percentComplete": percent} for i in ids]})
    return json.dumps({"time_ms": ms, "body": body}) + "\n"


class Tests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(); self.addCleanup(tmp.cleanup)
        self.dir = pathlib.Path(tmp.name); self.file = self.dir / "a.jsonl"; self.now = NOW
        self.list = [dict(a, id=n + 1) for n, a in enumerate(LIST)]     # numbers for the tests only

    def new(self, synced=True, numbered=True):
        tr = t.Tracker(self.list if numbered else [dict(a, id=None) for a in LIST], [self.file], self.dir / "data", lambda: self.now)
        if not tr.profiles: self.make(tr)
        if synced: tr.state["synced"] = True
        return tr

    def make(self, tr, name="Tommy"):
        self.assertTrue(tr.command({"cmd": "profile-new", "name": name, "icon": "gem", "colour": "theme"}))
        return tr.now["active"]

    def add(self, text):
        with open(self.file, "a") as f: f.write(text)

    def test_playtime(self):
        tr = self.new(); first = tr.now["active"]
        self.assertEqual((tr.view()["played"], tr.view()["session"]), (0, -1))
        self.now += 100; tr.poll(); self.assertEqual(tr.view()["played"], 0)         # no game yet
        tr.command({"cmd": "playing", "on": True})
        for _ in range(130): self.now += 0.5; tr.poll()
        self.assertEqual((tr.view()["played"], tr.view()["session"]), (65, 65))
        saved = t.load(self.dir / "data/profiles" / (first + ".json"), {"sessions": []})["sessions"]
        self.assertEqual(sum(e - b for b, e in saved), 60)                          # saved each minute
        self.now += 3600; self.assertTrue(tr.poll()[0])                             # asleep: not counted, a new stretch
        self.assertEqual((tr.view()["played"], tr.view()["session"]), (65, 0))
        self.now += 2; tr.poll()
        second = self.make(tr); self.now += 2; tr.poll()                            # the new one's time starts at 0
        self.assertEqual((tr.view()["played"], tr.view()["session"]), (2, 2))
        tr.command({"cmd": "playing", "on": False}); self.now += 50; tr.poll()
        self.assertEqual((tr.view()["played"], tr.view()["session"]), (2, -1))
        tr = self.new(); self.assertEqual(sum(e - b for b, e in tr.profiles[first]["sessions"]), 67)   # kept over a restart
        tr.command({"cmd": "playing", "on": True}); self.now += 3; tr.poll()
        self.assertEqual(tr.view()["session"], 3)                                   # a new session from 0

    def test_playtime_from_history(self):
        import datetime
        iso = lambda x: datetime.datetime.fromtimestamp(x, datetime.timezone.utc).isoformat()
        tsv = self.dir / "s.tsv"
        tsv.write_text(f"{iso(NOW - 9000)}\t{iso(NOW - 8000)}\t1000\t600\tlive\n"       # 600 s played of 1000 open
                       f"{iso(NOW - 7000)}\t{iso(NOW - 6000)}\n"                         # 1000
                       "rubbish\n\tx\n" f"{iso(NOW - 5000)}\t{iso(NOW - 6000)}\t9\t9\n"        # passed over
                       f"{iso(NOW - 5000)}\t{iso(NOW + 9e6)}\n")                          # in the future: passed over
        logs = self.dir / "logs"; logs.mkdir()
        stamp = lambda x: datetime.datetime.fromtimestamp(x).strftime("%Y%m%d-%H%M%S")
        for b, e in [(NOW - 6500, NOW - 5500), (NOW - 3000, NOW - 2000), (NOW - 200, NOW)]:       # one over the tsv's, one still written
            f = logs / f"play-{stamp(b)}.log"; f.write_text("x"); os.utime(f, (e, e))
        (logs / "play-nodate.log").write_text("x")
        hist = [{"tsv": str(tsv)}, {"logs": str(logs / "play-*.log")}, {"logs": str(self.dir / "none/*")}, "bad"]
        tr = t.Tracker(self.list, [self.file], self.dir / "data", lambda: self.now, history=hist); self.make(tr)
        self.assertTrue(tr.poll()[0])
        self.assertEqual(tr.view()["played"], 600 + 1500 + 1000 + 200)
        self.assertFalse(tr.poll()[0])                                              # once only
        tr.command({"cmd": "playing", "on": True}); self.now += 4; tr.poll()        # the game's log began 200 s ago
        self.assertEqual((tr.view()["played"], tr.view()["session"]), (3300 + 4, 204))
        other = self.make(tr, "Other"); tr.poll()                                   # not given to a later profile
        self.assertEqual(tr.view()["played"], 0)
        tr = t.Tracker(self.list, [self.file], self.dir / "data", lambda: self.now, history=hist); tr.poll()
        self.assertEqual(tr.view()["played"], 0)

    def test_unlock_once_over_retries_and_restarts(self):
        tr = self.new(); self.assertEqual(tr.poll(), (False, [], 0))
        self.add(game(14)); _, news, _ = tr.poll()
        self.assertEqual(news, [{"slug": A, "id": "14"}])
        self.assertEqual(tr.view()["score"], 100)
        self.add(game(14)); self.assertEqual(tr.poll()[1], [])
        tr = self.new(); self.assertEqual(tr.poll()[1], [])
        self.file.unlink(); self.add(game(14, 15))                       # file made anew by the game
        self.assertEqual([n["slug"] for n in tr.poll()[1]], [B])

    def test_half_a_line_waits(self):
        tr = self.new(); line = game(14)
        self.add(line[:40]); self.assertEqual(tr.poll()[1], [])
        self.add(line[40:]); self.assertEqual(len(tr.poll()[1]), 1)

    def test_rubbish_is_passed_over(self):
        tr = self.new()
        deep = "[" * 100000
        for bad in ["", "{", "[]", "null", "7", '{"body":5}', '{"body":"x"}', '{"body":"[]"}', '{"body":null}', deep,
                    '{"id":1e999}', '{"id":-1}', '{"id":1000}', '{"id":"1 "}', '{"id":"١"}', '{"id":3,"percent":101}',
                    '{"id":3,"percent":-5}', '{"slug":"../../x"}', '{"slug":"no-such"}', '{"achievements":{"id":1}}',
                    '{"time_ms":"x","achievements":[4,null]}', "\x00\xff", json.dumps({"body": deep})]:
            self.add(bad + "\n")
        self.assertEqual(tr.poll()[1], [])
        self.assertEqual((tr.state["unlocked"], tr.state["unknown"]), ({}, {}))
        self.add(game(14)); self.assertEqual(len(tr.poll()[1]), 1)

    def test_a_huge_line_is_passed_over(self):
        tr = self.new(); self.add("x" * (3 << 20) + "\n" + game(14))
        news = [n for _ in range(6) for n in tr.poll()[1]]
        self.assertEqual(len(news), 1)

    def test_only_plain_files_are_read(self):
        real = self.dir / "real"; real.write_text(game(14)); self.file.symlink_to(real)
        tr = self.new(); self.assertEqual(tr.poll()[1], [])
        self.file.unlink(); os.mkfifo(self.file); self.assertEqual(tr.poll()[1], [])

    def test_progress(self):
        tr = self.new(); self.add(game(14, percent="40")); self.assertEqual(tr.poll()[1], [])
        self.assertEqual(tr.view()["list"][13]["progress"], 40)
        self.add(game(14, percent="20")); tr.poll(); self.assertEqual(tr.view()["list"][13]["progress"], 40)
        self.add(game(14)); tr.poll(); self.assertTrue(tr.view()["list"][13]["unlocked"])

    def test_times_that_make_no_sense_become_now(self):
        tr = self.new(); self.add(game(14, ms=10**15) + game(15, ms=3) + game(16)); tr.poll()
        self.assertEqual([tr.state["unlocked"][s]["time"] for s in (A, B, C)], [int(NOW), int(NOW), int(NOW) - 5])

    def test_first_sync_is_announced_as_one(self):
        tr = self.new(synced=False)
        for i in (14, 15, 16):
            self.add(game(i)); self.assertEqual(tr.poll()[1:], ([], 0)); self.now += 3
        self.assertEqual(tr.view()["count"], 3)
        self.now += 30; self.assertEqual(tr.poll()[1:], ([], 3))
        self.add(game(17)); self.assertEqual(len(tr.poll()[1]), 1)

    def test_first_ever_unlock_alone_is_announced(self):
        tr = self.new(synced=False); self.add(game(14)); tr.poll(); self.now += 30
        self.assertEqual(tr.poll()[1], [{"slug": A, "id": "14"}])

    def test_the_numbers_of_the_game(self):
        ids = {a["name"]: a["id"] for a in LIST}
        self.assertEqual([ids[n] for n in ("Vice Got a Price!", "A Long Road", "Cunning Stunts", "Whip It Good", "On the Spot")], [None, 13, 14, 34, 54])

    def test_the_last_one_is_given(self):
        rest = LIST[0]["slug"]; self.assertEqual([a["slug"] for a in LIST if a.get("rest")], [rest])
        tr = t.Tracker(LIST, [self.file], self.dir / "data", lambda: self.now)
        tr.command({"cmd": "profile-new", "name": "A", "icon": "gem", "colour": "theme"})
        self.add(game(*range(1, 54))); tr.poll(); tr.poll(); self.now += 60
        self.assertEqual(tr.poll()[2], 53); self.assertEqual(tr.poll()[1], [])                  # one is missing
        self.add(game(54)); self.assertEqual([n["slug"] for n in tr.poll()[1]], ["on-the-spot"])  # its own popup first
        changed, news, _ = tr.poll(); self.assertTrue(changed); self.assertEqual([n["slug"] for n in news], [rest])
        self.assertEqual(tr.poll(), (False, [], 0)); self.assertEqual(tr.view()["score"], 1000); self.assertEqual(tr.view()["count"], 55)
        tr.command({"cmd": "mark", "slug": "on-the-spot", "on": False}); tr.poll(); self.assertNotIn(rest, tr.state["unlocked"])
        tr.command({"cmd": "mark", "slug": "on-the-spot", "on": True}); self.assertEqual([n["slug"] for n in tr.poll()[1]], [rest])

    def test_number_without_a_name(self):
        tr = self.new(numbered=False); self.add(game(51)); self.assertEqual(tr.poll()[1], [{"slug": "", "id": "51"}])
        self.add(game(51)); self.assertEqual(tr.poll()[1], [])
        self.assertFalse(tr.command({"cmd": "assign", "id": "9", "slug": A}))
        self.assertTrue(tr.command({"cmd": "assign", "id": "51", "slug": A}))
        tr = self.new(numbered=False); view = tr.view()
        self.assertEqual((view["count"], view["unknown"]), (1, []))
        self.assertTrue(tr.command({"cmd": "unassign", "slug": A}))
        self.assertEqual((tr.view()["count"], len(tr.view()["unknown"])), (0, 1))

    def test_by_hand_and_by_slug(self):
        tr = self.new(); self.assertTrue(tr.command({"cmd": "mark", "slug": A, "on": True}))
        self.add(json.dumps({"slug": A}) + "\n" + json.dumps({"slug": B}) + "\n")
        self.assertEqual([n["slug"] for n in tr.poll()[1]], [B])
        tr.command({"cmd": "mark", "slug": A, "on": False}); self.assertEqual(tr.view()["count"], 1)
        for bad in ({}, {"cmd": "mark"}, {"cmd": "mark", "slug": "x"}, {"cmd": "rm", "slug": A}):
            self.assertFalse(tr.command(bad))

    def test_secrets_stay_hidden(self):
        tr = self.new(); hidden = [r for r in tr.view()["list"] if r["hidden"]]; self.assertEqual(len(hidden), 28)
        tr.command({"cmd": "reveal", "slug": hidden[0]["slug"]}); tr.command({"cmd": "mark", "slug": hidden[1]["slug"], "on": True})
        self.assertEqual(sum(r["hidden"] for r in self.new().view()["list"]), 26)

    def test_damaged_files_are_kept_aside(self):
        tr = self.new(); self.add(game(14)); tr.poll(); id = tr.now["active"]
        (self.dir / "data/now.json").write_text("[1")       # the profile is found again, and nothing is news twice
        tr = self.new(); self.assertEqual((tr.now["active"], tr.poll()[1], tr.view()["count"]), (id, [], 1))
        (self.dir / f"data/profiles/{id}.json").write_text("{oops")
        self.assertEqual(self.new().view()["count"], 0); self.assertTrue((self.dir / f"data/profiles/{id}.damaged").exists())

    def test_unlocks_wait_for_the_first_profile(self):
        tr = t.Tracker(self.list, [self.file], self.dir / "data", lambda: self.now)
        self.add(game(14)); self.assertEqual(tr.poll(), (False, [], 0))
        self.assertIsNone(tr.view()["profile"]); self.assertFalse(tr.command({"cmd": "mark", "slug": A, "on": True}))
        self.make(tr); tr.poll(); self.assertEqual(tr.view()["count"], 1)

    def test_profiles_are_apart(self):
        tr = self.new(); one = tr.now["active"]; self.add(game(14)); tr.poll()
        two = self.make(tr, "Lance"); tr.state["synced"] = True
        self.assertEqual((tr.poll()[1], tr.view()["count"]), ([], 0))         # not what one unlocked before
        self.add(game(15)); self.assertEqual([n["slug"] for n in tr.poll()[1]], [B])
        tr = self.new(); self.assertEqual(tr.now["active"], two)              # remembered
        tr.command({"cmd": "profile-use", "id": one}); self.assertEqual(list(tr.state["unlocked"]), [A])
        self.assertEqual([(p["name"], p["count"]) for p in tr.view()["profiles"]], [("Tommy", 1), ("Lance", 1)])
        self.assertTrue(tr.command({"cmd": "profile-delete", "id": one})); self.assertEqual(tr.now["active"], two)
        self.assertTrue(tr.command({"cmd": "profile-delete", "id": two})); self.assertIsNone(tr.view()["profile"])
        self.assertEqual(list((self.dir / "data/profiles").glob("*")), [])

    def test_profile_names(self):
        for name, kept in [("  Tommy \n V ", "Tommy V"), ("Zo\u0065\u0308", "Zo\u00eb"), ("\u202eevil\x00", "evil"), ("x" * 24, "x" * 24),
                           ("x" * 25, ""), ("", ""), (" ", ""), (None, ""), (5, "")]:
            self.assertEqual(t.clean_name(name), kept)
        tr = self.new(); id = tr.now["active"]; good = {"name": "A", "icon": "gem", "colour": "theme"}
        for bad in ({"icon": "x"}, {"colour": "red"}, {"name": ""}, {"icon": []}, {"colour": {}}):
            self.assertFalse(tr.command({"cmd": "profile-new", **good, **bad}))
            self.assertFalse(tr.command({"cmd": "profile-edit", "id": id, **good, **bad}))
        for bad in ("../../x", "", None, [], "deadbeef"):
            for what in ("use", "delete", "edit"): self.assertFalse(tr.command({"cmd": "profile-" + what, "id": bad, **good}))
        self.assertFalse(tr.command({"cmd": "profile-x", "id": id})); self.assertEqual(len(tr.profiles), 1)
        self.assertTrue(tr.command({"cmd": "profile-edit", "id": id, **good})); self.assertEqual(self.new().state["name"], "A")


    def test_photos(self):
        tr = self.new(); id = tr.now["active"]; box = self.dir / "data/profiles"; draft = box / "draft.png"
        edit = {"cmd": "profile-edit", "id": id, "name": "A", "icon": "gem", "colour": "theme"}
        pngs = lambda: sorted(p.name for p in box.glob("*.png"))
        tr.command({**edit, "picture": "new"}); self.assertEqual(tr.view()["profile"]["picture"], "")     # no draft
        draft.write_bytes(b"GIF89a"); tr.command({**edit, "picture": "new"}); self.assertEqual(tr.view()["profile"]["picture"], "")
        png = b"\x89PNG\r\n\x1a\n"
        draft.write_bytes(png); tr.command({**edit, "picture": "new"}); one = tr.view()["profile"]["picture"]
        self.assertTrue(pathlib.Path(one).is_file()); self.assertEqual(len(pngs()), 1)
        draft.write_bytes(png + b"2"); tr.command({**edit, "picture": "new"}); two = self.new().view()["profile"]["picture"]
        self.assertNotEqual(one, two); self.assertEqual(len(pngs()), 1)                                  # the old one is gone
        tr.command({**edit, "picture": "keep"}); self.assertEqual(tr.view()["profile"]["picture"], two)
        tr.state["picture"] = "../../secret.png"; self.assertEqual(tr.view()["profile"]["picture"], "")
        tr.state["picture"] = pathlib.Path(two).name; tr.command({**edit, "picture": "none"}); self.assertEqual(pngs(), [])
        draft.write_bytes(png); tr.command({**edit, "cmd": "profile-new", "picture": "new"}); self.assertEqual(len(pngs()), 1)
        tr.command({"cmd": "profile-delete", "id": tr.now["active"]}); self.assertEqual(pngs(), [])

    def test_settings_and_shots(self):
        old, t.CONFIG = t.CONFIG, self.dir / "c/config.json"; self.addCleanup(setattr, t, "CONFIG", old)
        tr = self.new(); tr.command({"cmd": "setting", "key": "sound", "value": False})
        t.CONFIG.write_text('{"sources": ["x"], "sound": false}')
        for key, value in [("screenshots", True), ("screenshotTool", "grim"), ("screenshotTool", "a b"), ("sources", []), ("sound", 1), (None, True)]:
            tr.command({"cmd": "setting", "key": key, "value": value})
        self.assertEqual(t.config(), {"sources": ["x"], "sound": False, "screenshots": True, "screenshotTool": "grim"})
        t.CONFIG.write_text("{half"); self.assertFalse(t.set_config("sound", True)); self.assertEqual(t.CONFIG.read_text(), "{half")
        id = tr.now["active"]; shot = {"cmd": "shot", "slug": A, "profile": id, "file": "/x/a.png"}
        self.assertFalse(tr.command(shot)); tr.command({"cmd": "mark", "slug": A, "on": True})
        for bad in ({"file": "x"}, {"file": 5}, {"profile": None}, {"slug": "x"}, {"slug": B}): self.assertFalse(tr.command({**shot, **bad}))
        self.assertTrue(tr.command(shot)); self.assertEqual(self.new().view()["list"][13]["shot"], "/x/a.png")


if __name__ == "__main__":
    unittest.main()
