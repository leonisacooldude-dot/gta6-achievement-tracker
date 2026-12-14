// GTA VI achievements: a popup, a guide panel and a window. Started by ../gta-achievements.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    property bool guideOpen: false
    property bool windowOpen: false

    Toast {
        id: toast
        onStarted: if (Prefs.sound) { chime.running = false; chime.running = true; }
        onOpened: if (Prefs.screenshots && now.slug) Camera.shoot(now.slug, now.name)
    }
    Process { id: chime; command: ["pw-play", "--volume", Prefs.volume.toFixed(2), Quickshell.shellPath("unlock.wav")] }
    Connections {
        target: Tracker
        function onUnlocked(e) { toast.add({ title: "Achievement unlocked", slug: e.slug, name: e.name, score: e.score, rare: e.score >= 40 }); }
        function onImported(n) { toast.add({ title: n + " achievements added", name: "Everything you had already earned", score: -1, rare: false }); }
    }

    LazyLoader { id: guide; active: root.guideOpen; Guide { onGone: root.guideOpen = false; onOpenWindow: root.windowOpen = true } }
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
        function guide(): void { if (root.guideOpen) guide.item?.close(); else root.guideOpen = true; }
        function window(): void { root.windowOpen = true; }
        function game(on: bool): void { Tracker.gameRunning = on; if (on) hint.start(); }
        function test(): void { toast.add({ title: "Achievement unlocked", name: "This is a test", score: 20, rare: false }); }
    }
}
