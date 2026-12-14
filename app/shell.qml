// GTA VI achievements: a popup, a guide panel and a window. Started by ../gta-achievements.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    property bool guideOpen: false
    property bool windowOpen: false
    Component.onCompleted: Quickshell.watchFiles = false     // an update waits for the next start: a reload would forget the game

    Toast {
        id: toast
        onStarted: if (Prefs.sound) { chime.running = false; chime.file = now.all ? "finale.wav" : "unlock.wav"; chime.running = true; }
        onOpened: if (Prefs.screenshots && now.slug) Camera.shoot(now.slug, now.name)
    }
    // The controller: its home button opens and closes the panel, which then has it to itself.
    property bool padUsed: false
    function toggleGuide() { if (guideOpen) guide.item?.close(); else guideOpen = true; }
    onGuideOpenChanged: if (pad.running) pad.write(guideOpen ? "hold\n" : "free\n")
    Process {
        id: pad
        running: Prefs.padButton
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("pad.py")]
        onStarted: if (root.guideOpen) write("hold\n")
        stdout: SplitParser { onRead: word => { root.padUsed = true; if (word === "guide") root.toggleGuide(); else guide.item?.pad(word); } }
        stderr: SplitParser { onRead: line => console.warn("pad:", line) }
    }
    Process { id: chime; property string file: "unlock.wav"; command: ["pw-play", "--volume", Prefs.volume.toFixed(2), Quickshell.shellPath(file)] }
    function finale(slug, name) { toast.add({ title: "Rare achievement unlocked", slug: slug, name: name, score: Tracker.total, all: true }); }
    Connections {
        target: Tracker
        function onUnlocked(e) { if (e.all) root.finale(e.slug, e.name); else toast.add({ title: "Achievement unlocked", slug: e.slug, name: e.name, score: e.score, rare: e.score >= 40 }); }
        function onImported(n) { toast.add({ title: n + " achievements added", name: "Everything you had already earned", score: -1, rare: false }); }
    }

    LazyLoader { id: guide; active: root.guideOpen; Guide { padUsed: root.padUsed; onGone: root.guideOpen = false; onOpenWindow: root.windowOpen = true } }
    LazyLoader { active: root.windowOpen; AppWindow { onVisibleChanged: if (!visible) root.windowOpen = false } }

    Timer {      // a game has started, but there's nobody to keep the unlocks for
        id: hint
        interval: 4000
        onTriggered: if (Tracker.ready && Tracker.profile === null)
            toast.add({ title: "Make a profile to start", name: "Open GTA VI Achievements. Nothing gets lost.", score: -1, rare: false })
    }

    // Nothing open and no game: no reason to stay.
    Timer {
        running: !root.guideOpen && !root.windowOpen && !toast.busy && !Camera.jobs.length && !Tracker.gameRunning
        interval: 4000
        onTriggered: Qt.quit()
    }

    IpcHandler {
        target: "achievements"
        function guide(): void { root.toggleGuide(); }
        function window(): void { root.windowOpen = true; }
        function game(on: bool): void { Tracker.gameRunning = on; if (on) hint.start(); }
        function test(): void { toast.add({ title: "Achievement unlocked", name: "This is a test", score: 20, rare: false }); }
        function finale(): void { const a = Tracker.list.find(a => a.rest); root.finale("", a?.name ?? "Everything"); }
    }
}
