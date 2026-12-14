// Takes a picture when something unlocks (Prefs.screenshots), once the popup is open, so it's in it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var tools: []           // found on this computer, the best one first
    property string said: ""         // how the last one went, for the settings
    readonly property string folder: Prefs.folder
    readonly property string script: Quickshell.shellPath("screenshot.sh")
    readonly property string tool: tools.includes(Prefs.screenshotTool) ? Prefs.screenshotTool : "auto"
    property var jobs: []

    // `slug` empty = a try from the settings.
    function shoot(slug, name) {
        const now = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH-mm-ss");
        const file = folder + "/" + (name.replace(/[^\p{L}\p{N} .,!&'-]/gu, "").replace(/^[. ]+/, "").trim() || "Achievement") + " " + now + ".png";
        jobs = jobs.concat([{ slug: slug, file: file, profile: Tracker.profile?.id ?? "" }]);
        if (!proc.running) next();
    }
    function next() {
        if (!jobs.length) return;
        proc.command = [script, tool, jobs[0].file, Prefs.screen?.name ?? ""];
        proc.running = true;
    }
    Process {
        id: proc
        property string error: ""
        onStarted: error = ""
        stderr: SplitParser { onRead: line => proc.error = line }
        onExited: code => {
            const job = root.jobs[0];
            root.jobs = root.jobs.slice(1);
            root.said = code === 0 ? "Saved to " + job.file : "That didn't work: " + (proc.error || "no reason given");
            if (code === 0 && job.slug) Tracker.send({ cmd: "shot", slug: job.slug, profile: job.profile, file: job.file });
            if (code !== 0) console.warn("screenshot:", proc.error);
            Qt.callLater(root.next);
        }
    }
    Process {
        running: true
        command: [root.script, "list"]
        stdout: StdioCollector { onStreamFinished: root.tools = text.split("\n").filter(t => t !== "") }
    }
}
