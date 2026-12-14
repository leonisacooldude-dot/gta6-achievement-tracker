// Every colour and size. `colors` can be filled with replacements (same names) at run time.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    property var colors: ({})
    function pick(name, fallback) { return colors[name] ?? fallback; }

    readonly property color base: pick("base", "#101010")          // window
    readonly property color panel: pick("panel", "#1c1c1c")        // guide, popup
    readonly property color raised: pick("raised", "#2a2a2a")      // tiles, rows
    readonly property color hover: pick("hover", "#383838")
    readonly property color text: pick("text", "#ffffff")
    readonly property color dim: pick("dim", "#b0b0b0")
    readonly property color accent: pick("accent", "#107c10")
    readonly property color accentText: pick("accentText", "#ffffff")
    readonly property color bright: pick("bright", "#6cc24a")      // the accent as text or a thin line

    readonly property int radius: 8
    readonly property int small: 12
    readonly property int normal: 14
    readonly property int large: 18
    readonly property int huge: 28
}
