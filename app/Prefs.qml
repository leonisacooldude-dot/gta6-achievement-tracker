// The settings. The pragma has to come before any brace, even one in a comment, or Quickshell misses it.
pragma Singleton
// ~/.config/gta-achievements/config.json (optional, read again when it changes):
//   { "sources": ["~/path/to/unlocks.jsonl"], "screen": "DP-1", "sound": true, "volume": 0.6,
//     "screenshots": true, "screenshotTool": "grim", "screenshotFolder": "~/Pictures/GTA VI",
//     "padButton": true }
// "sources" is read by tracker.py when the app starts.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var values: ({})
    readonly property bool sound: values.sound ?? true
    readonly property bool padButton: values.padButton ?? true
    readonly property bool screenshots: values.screenshots ?? false
    readonly property string screenshotTool: values.screenshotTool ?? "auto"
    readonly property string folder: String(values.screenshotFolder ?? pictures + "/GTA VI achievements").replace(/^~(?=\/)/, Quickshell.env("HOME"))
    property string pictures: Quickshell.env("HOME") + "/Pictures"
    function set(key, value) { Tracker.send({ cmd: "setting", key: key, value: value }); }   // tracker.py writes the file
    Process {
        running: true
        command: ["xdg-user-dir", "PICTURES"]
        stdout: StdioCollector { onStreamFinished: if (text.startsWith("/") && text.trim() !== Quickshell.env("HOME")) root.pictures = text.trim() }
    }
    readonly property real volume: Math.max(0, Math.min(1, values.volume ?? 0.6))
    // Where the popup and the guide open; null = the compositor's choice.
    readonly property var screen: Quickshell.screens.find(s => s.name === values.screen) ?? null

    Timer { id: again; interval: 2000; onTriggered: file.reload() }      // there may be a file later
    FileView {
        id: file
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/gta-achievements/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: again.start()
        onLoaded: {
            try { root.values = JSON.parse(text()) ?? {}; }
            catch (e) { console.warn("config.json:", e.message); }
        }
    }
}
