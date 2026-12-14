// A line icon by name, drawn in `color`. 24 x 24 paths.
import QtQuick

Image {
    id: root
    property string name
    property color color: "white"
    property real size: 24
    property real line: 1.8
    readonly property var paths: ({
        gold: "M7 4h10v5a5 5 0 0 1-10 0zM7 5H4v1.500A3.500 3.500 0 0 0 7.500 10M17 5h3v1.500A3.500 3.500 0 0 1 16.500 10M12 14v3.500M8.500 20h7M9.500 20c0-1.600 1-2.500 2.500-2.500s2.500.9 2.500 2.500",
        trophy: "M7 4h10v5a5 5 0 0 1-10 0zM7 5H4v1.5A3.5 3.5 0 0 0 7.5 10M17 5h3v1.5A3.5 3.5 0 0 1 16.5 10M12 14v3.5M8.5 20h7M9.5 20c0-1.6 1-2.5 2.5-2.5s2.5.9 2.5 2.5",
        gem: "M7 5h10l4 5-9 10L3 10zM3 10h18M9 10l3 10 3-10M7 5l2 5 3-5 3 5 2-5",
        lock: "M6 11h12v9H6zM8.5 11V8a3.5 3.5 0 0 1 7 0v3M12 14.5v2",
        hidden: "M4 4l16 16M9.5 6.2A10 10 0 0 1 12 6c5 0 8.2 4 9 6a13 13 0 0 1-2.6 3.5M6.5 7.8A13 13 0 0 0 3 12c.8 2 4 6 9 6a9.500 9.500 0 0 0 4-.9M10 10.200a2.600 2.600 0 0 0 3.700 3.700",
        story: "M4 8h16v12H4zM4 8l1-4 15 1-1 3M9 4.300l-1.500 3.700M14.500 4.700L13 8",
        people: "M9 11a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7zM2.500 20c0-4 2.500-6 6.500-6s6.500 2 6.500 6M16 4.500a3.200 3.200 0 0 1 0 6M18 14.300c2.200.7 3.500 2.700 3.500 5.700",
        play: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 16.500a4.500 4.500 0 1 0 0-9 4.500 4.500 0 0 0 0 9zM12 12h.01",
        explore: "M9 5L3 7.500V20l6-2.500 6 2.500 6-2.500V5l-6 2.500zM9 5v12.500M15 7.500V20",
        crime: "M3 9c3-2 6-1.500 9 0 3-1.500 6-2 9 0 0 5-2 8-4.500 8-2 0-3-1.500-4.500-3-1.500 1.500-2.500 3-4.500 3C5 17 3 14 3 9zM7 11.500h2.500M14.500 11.500H17",
        money: "M3 6h18v12H3zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM6 9v.01M18 15v.01",
        tick: "M5 12.500l4.500 4.500L19 7.500",
        close: "M6 6l12 12M18 6L6 18",
        question: "M8.500 9a3.500 3.500 0 1 1 5 3.200c-1 .5-1.500 1.200-1.500 2.300M12 18v.01",
        search: "M10.500 17a6.500 6.500 0 1 0 0-13 6.500 6.500 0 0 0 0 13zM15.500 15.500L20 20",
        camera: "M4 8h3.500L9 5.500h6L16.500 8H20v11H4zM12 16.500a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7z",
        gear: "M4 7h9M17 7h3M4 12h3M11 12h9M4 17h9M17 17h3M15 9a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM9 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM15 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4z",
        clock: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3.500 2",
        grid: "M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"
    })
    width: size
    height: size
    sourceSize: Qt.size(size * 2, size * 2)
    smooth: true
    function rgb(c) { return "rgb(" + [c.r, c.g, c.b].map(v => Math.round(v * 255)).join(",") + ")"; }
    source: "data:image/svg+xml;utf8," + encodeURIComponent(
        `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="${rgb(color)}" stroke-opacity="${color.a}"`
        + ` stroke-width="${line}" stroke-linecap="round" stroke-linejoin="round"><path d="${paths[name] ?? paths.question}"/></svg>`)
}
