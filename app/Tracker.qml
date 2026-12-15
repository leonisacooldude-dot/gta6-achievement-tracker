// Runs tracker.py and holds what it says.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var list: []            // every achievement, see tracker.py view()
    property var unknown: []         // [{id, time}]: unlocked numbers without a name
    property int score: 0
    property int total: 1000
    property int count: 0
    property bool ready: false
    property var profile: null       // the one in use: {id, name, icon, colour, picture, count, score}
    property var profiles: []
    property var icons: []           // what a profile can look like
    property var colours: []
    property string folder: ""       // where they are kept
    property bool gameRunning: false // the app stays open while this is set (ipc: game on/off)
    onGameRunningChanged: send({ cmd: "playing", on: gameRunning })
    property int played: 0           // seconds, the profile in use
    property int session: -1         // seconds of the game running now, -1 = none
    property real at: 0              // when those came (they go on counting from there)
    signal unlocked(var entry)       // {slug, name, score, all} for the popup
    signal imported(int count)

    readonly property var got: list.filter(a => a.unlocked).sort((a, b) => b.time - a.time)
    readonly property var locked: list.filter(a => !a.unlocked).sort((a, b) => a.hidden - b.hidden || b.progress - a.progress)

    readonly property var kinds: [   // the categories: name in achievements.json (also its icon), title
        { kind: "story", title: "Story" }, { kind: "people", title: "Strangers" }, { kind: "crime", title: "Crime" },
        { kind: "play", title: "Activities" }, { kind: "explore", title: "Exploring" }, { kind: "money", title: "Money" },
        { kind: "gold", title: "Completion" }]
    function ofKind(kind) { return got.concat(locked).filter(a => a.kind === kind); }   // unlocked ones first
    function find(slug) { return list.find(a => a.slug === slug) ?? null; }

    function send(cmd) { if (proc.running) proc.write(JSON.stringify(cmd) + "\n"); }
    function mark(slug, on) { send({ cmd: "mark", slug: slug, on: on }); }
    function reveal(slug) { send({ cmd: "reveal", slug: slug }); }
    function assign(id, slug) { send({ cmd: "assign", id: id, slug: slug }); }
    function unassign(slug) { send({ cmd: "unassign", slug: slug }); }
    // Seconds -> "1h 24m". `now` from Date.now(), for the time since the last count.
    function playedAt(now) { return played + (session >= 0 ? Math.max(0, (now - at) / 1000) : 0); }
    function sessionAt(now) { return session < 0 ? -1 : session + Math.max(0, (now - at) / 1000); }
    function span(s) {
        const m = Math.floor(s / 60), h = Math.floor(m / 60);
        return h ? h + "h " + (m % 60) + "m" : m + "m";
    }
    function when(t) { return t ? new Date(t * 1000).toLocaleDateString(Qt.locale(), "d MMM yyyy") : ""; }

    function take(line) {
        let s;
        try { s = JSON.parse(line); } catch (e) { console.warn("tracker:", e.message); return; }
        list = s.list; unknown = s.unknown; score = s.score; total = s.total; count = s.count;
        played = s.played; session = s.session; at = Date.now();
        profile = s.profile; profiles = s.profiles; icons = s.icons; colours = s.colours; folder = s.folder;
        ready = true;
        // A pile at once (played for a while without the app open) is one popup, not twenty.
        if (s.imported > 0) imported(s.imported);
        else if (s.news.length > 3) imported(s.news.length);
        else for (const n of s.news) {
            const a = list.find(x => x.slug === n.slug);
            unlocked(a ? { slug: a.slug, name: a.name, score: a.score, all: a.rest === true } : { slug: "", name: "Number " + n.id + " (name it in the app)", score: -1 });
        }
    }

    Process {
        id: proc
        running: true
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("tracker.py"), "serve"]
        onStarted: if (root.gameRunning) root.send({ cmd: "playing", on: true })
        stdout: SplitParser { onRead: line => root.take(line) }
        stderr: SplitParser { onRead: line => console.warn("tracker:", line) }
        onExited: code => { root.ready = false; again.start(); }
    }
    Timer { id: again; interval: 3000; onTriggered: proc.running = true }
}
