// SPDX-License-Identifier: MIT
import QtQuick

Canvas {
    id: icon
    property string glyph: ""
    property color ink: "white"
    implicitWidth: 20
    implicitHeight: 20
    onGlyphChanged: requestPaint()
    onInkChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const g = getContext("2d")
        g.reset()
        g.clearRect(0, 0, width, height)
        g.scale(width / 24, height / 24)
        g.strokeStyle = ink
        g.lineWidth = 1.65
        g.lineCap = "round"
        g.lineJoin = "round"
        const shapes = {
            home: "M3 10l9-7 9 7v10h-6v-6H9v6H3z",
            overview: "M4 4h7v7H4z M15 4h5v4h-5z M4 15h7v5H4z M15 12h5v8h-5z",
            phone: "M9 3h6q2 0 2 2v14q0 2-2 2H9q-2 0-2-2V5q0-2 2-2z M11 17h2",
            tablet: "M6 3h12q1 0 1 1v16q0 1-1 1H6q-1 0-1-1V4q0-1 1-1z M11 18h2",
            desktop: "M4 5h16q1 0 1 1v10q0 1-1 1H4q-1 0-1-1V6q0-1 1-1z M12 17v4 M8 21h8",
            mirror: "M3 8V5a1 1 0 0 1 1-1h16a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-5 M3 17a4 4 0 0 1 4 4 M3 12a9 9 0 0 1 9 9 M3 21h.01",
            plus: "M12 5v14 M5 12h14",
            transfer: "M4 8h15m-4-4 4 4-4 4 M20 16H5m4-4-4 4 4 4",
            message: "M21 11.5a8.5 8.5 0 0 1-8.5 8.5H4l1.8-3.4A8.5 8.5 0 1 1 21 11.5z",
            bell: "M5 16h14l-2-3V9a5 5 0 0 0-10 0v4z M10 20h4",
            media: "M9 17V6l11-3v10 M9 17a2.5 2.5 0 1 1-2.5-2.5Q9 14.5 9 17z M20 13a2.5 2.5 0 1 1-2.5-2.5Q20 10.5 20 13z M9 9l11-3",
            settings: "M10 4h4l.7 2 2 .9 2.2-.6 1.7 2.8-1.5 1.6v2.6l1.5 1.6-1.7 2.8-2.2-.6-2 .9-.7 2h-4l-.7-2-2-.9-2.2.6-1.7-2.8 1.5-1.6v-2.6L3.4 9.1l1.7-2.8 2.2.6 2-.9z M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0z",
            send: "M13 3H6q-1 0-1 1v16q0 1 1 1h12q1 0 1-1V9z M13 3v6h6 M12 17v-5m-3 3 3-3 3 3",
            receive: "M13 3H6q-1 0-1 1v16q0 1 1 1h12q1 0 1-1V9z M13 3v6h6 M12 12v5m-3-3 3 3 3-3",
            clipboard: "M9 5H6q-1 0-1 1v14q0 1 1 1h12q1 0 1-1V6q0-1-1-1h-3 M9 3h6v5H9z",
            ring: "M5 7h4v10H5z M12 8q4 4 0 8 M15 5q7 7 0 14 M18 3q8 9 0 18",
            folder: "M3 19V6q0-1 1-1h5l2 2h8q1 0 1 1v2 M3 19l3-9h16l-3 9z",
            link: "M10 8l3-3a4 4 0 0 1 6 6l-3 3 M14 16l-3 3a4 4 0 0 1-6-6l3-3 M8 16l8-8",
            lock: "M7 11V8a5 5 0 0 1 10 0v3 M6 11h12q1 0 1 1v7q0 1-1 1H6q-1 0-1-1v-7q0-1 1-1z M12 15v2",
            network: "M3 9a14 14 0 0 1 18 0 M6 12a9 9 0 0 1 12 0 M9 15a4.5 4.5 0 0 1 6 0 M12 19h.01",
            battery: "M3 8h16v9H3z M21 11v3 M11 9l-2 4h4l-2 3",
            up: "M12 19V6 M6 11l6-6 6 6",
            back: "M15 5l-7 7 7 7",
            circle: "M20 12a8 8 0 1 1-16 0 8 8 0 0 1 16 0z",
            square: "M6 5h12q1 0 1 1v12q0 1-1 1H6q-1 0-1-1V6q0-1 1-1z",
            quieter: "M4 9h4l5-4v14l-5-4H4z M17 12h4",
            louder: "M4 9h4l5-4v14l-5-4H4z M17 12h5 M19.5 9.5v5",
            power: "M12 3v9 M7 6.5a8 8 0 1 0 10 0",
            file: "M13 3H6q-1 0-1 1v16q0 1 1 1h12q1 0 1-1V9z M13 3v6h6",
            text: "M13 3H6q-1 0-1 1v16q0 1 1 1h12q1 0 1-1V9z M13 3v6h6 M8.5 13h7 M8.5 16.5h5",
            pdf: "M13 3H6q-1 0-1 1v16q0 1 1 1h12q1 0 1-1V9z M13 3v6h6 M8.5 17l3.5-5 3.5 5z",
            image: "M4 5h16q1 0 1 1v12q0 1-1 1H4q-1 0-1-1V6q0-1 1-1z M4 17l5-5 4 4 3-3 4 4 M15.5 9h.01",
            video: "M4 6h11q1 0 1 1v10q0 1-1 1H4q-1 0-1-1V7q0-1 1-1z M16 11l5-3v8l-5-3",
            check: "M5 12l4 4L19 6",
            checkCircle: "M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0z M8 12l3 3 5-6",
            arrow: "M7 12h10m-4-4 4 4-4 4",
            chevron: "M7 10l5 5 5-5",
            minimize: "M6 15h12",
            maximize: "M6 6h12v12H6z",
            close: "M7 7l10 10M17 7 7 17"
        }
        if (shapes[glyph]) {
            g.path = shapes[glyph]
            g.stroke()
        }
    }
}
