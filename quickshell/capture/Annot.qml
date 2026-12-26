// One annotation (capture overlay and editor).
//   d: { type, c (colour), w (stroke), x1, y1, x2, y2 | x, y | points, text, fs, n }
//   types: arrow rect ellipse pen text step highlight blur pixel erase
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.bar

Item {
    id: a
    property var d: ({})
    property Item source                   // the screenshot, for blur and pixelate
    property point origin: Qt.point(0, 0)  // where source's top left is, in d's coordinates
    readonly property real rx: Math.min(d.x1 ?? 0, d.x2 ?? 0)
    readonly property real ry: Math.min(d.y1 ?? 0, d.y2 ?? 0)
    readonly property real rw: Math.abs((d.x2 ?? 0) - (d.x1 ?? 0))
    readonly property real rh: Math.abs((d.y2 ?? 0) - (d.y1 ?? 0))
    // dark text on light colours, light on dark
    function ink(c) { const q = Qt.color(c); return (q.r * 0.3 + q.g * 0.59 + q.b * 0.11) > 0.6 ? "#161210" : "#ffffff"; }

    Loader {                                // no size: a sized Loader would stretch what it loads
        sourceComponent: ({ arrow: arrowC, rect: rectC, ellipse: ellipseC, pen: penC, text: textC, step: stepC,
                            highlight: highlightC, blur: blurC, pixel: pixelC, erase: eraseC })[a.d.type] ?? null
    }

    Component {
        id: rectC
        Rectangle {
            x: a.rx; y: a.ry; width: a.rw; height: a.rh
            color: "transparent"
            border.width: a.d.w; border.color: a.d.c
        }
    }
    Component {
        id: eraseC
        Rectangle { x: a.rx; y: a.ry; width: a.rw; height: a.rh; color: a.d.c }
    }
    Component {
        id: highlightC
        Rectangle { x: a.rx; y: a.ry; width: a.rw; height: a.rh; color: Qt.alpha(a.d.c, 0.35) }
    }
    Component {
        id: ellipseC
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: a.d.c; strokeWidth: a.d.w; fillColor: "transparent"
                PathAngleArc {
                    centerX: a.rx + a.rw / 2; centerY: a.ry + a.rh / 2
                    radiusX: Math.max(1, a.rw / 2 - a.d.w / 2); radiusY: Math.max(1, a.rh / 2 - a.d.w / 2)
                    startAngle: 0; sweepAngle: 360
                }
            }
        }
    }
    Component {
        id: arrowC
        Shape {
            id: arr
            preferredRendererType: Shape.CurveRenderer
            readonly property real ang: Math.atan2(a.d.y2 - a.d.y1, a.d.x2 - a.d.x1)
            readonly property real len: Math.hypot(a.d.x2 - a.d.x1, a.d.y2 - a.d.y1)
            readonly property real head: Math.min(len * 0.6, Math.max(14, a.d.w * 4.5))
            readonly property real half: head * 0.55
            // where the shaft stops, under the head
            readonly property real bx: a.d.x2 - Math.cos(ang) * head * 0.8
            readonly property real by: a.d.y2 - Math.sin(ang) * head * 0.8
            ShapePath {
                strokeColor: a.d.c; strokeWidth: a.d.w; fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: a.d.x1; startY: a.d.y1
                PathLine { x: arr.bx; y: arr.by }
            }
            ShapePath {
                strokeColor: a.d.c; strokeWidth: 1; fillColor: a.d.c
                joinStyle: ShapePath.MiterJoin
                startX: a.d.x2; startY: a.d.y2
                PathLine { x: a.d.x2 - Math.cos(arr.ang) * arr.head - Math.sin(arr.ang) * arr.half; y: a.d.y2 - Math.sin(arr.ang) * arr.head + Math.cos(arr.ang) * arr.half }
                PathLine { x: a.d.x2 - Math.cos(arr.ang) * arr.head + Math.sin(arr.ang) * arr.half; y: a.d.y2 - Math.sin(arr.ang) * arr.head - Math.cos(arr.ang) * arr.half }
                PathLine { x: a.d.x2; y: a.d.y2 }
            }
        }
    }
    Component {
        id: penC
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: a.d.c; strokeWidth: a.d.w; fillColor: "transparent"
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathPolyline { path: (a.d.points ?? []).map(p => Qt.point(p[0], p[1])) }
            }
        }
    }
    Component {
        id: textC
        Text {
            x: a.d.x; y: a.d.y
            text: a.d.text ?? ""
            color: a.d.c
            style: Text.Outline
            styleColor: a.ink(a.d.c) === "#ffffff" ? Qt.rgba(1, 1, 1, 0.9) : Qt.rgba(0.09, 0.07, 0.06, 0.9)
            font { family: Style.font; pixelSize: a.d.fs; weight: 600 }
        }
    }
    Component {
        id: stepC
        Rectangle {
            readonly property real r: a.d.fs * 0.75
            x: a.d.x - r; y: a.d.y - r; width: r * 2; height: r * 2
            radius: r
            color: a.d.c
            border.width: Math.max(2, r * 0.12); border.color: Qt.alpha(a.ink(a.d.c), 0.9)
            Text {
                anchors.centerIn: parent
                text: a.d.n
                color: a.ink(a.d.c)
                font { family: Style.font; pixelSize: parent.r * 1.15; weight: 700 }
            }
        }
    }
    Component {
        id: blurC
        Item {
            x: a.rx; y: a.ry; width: Math.max(1, a.rw); height: Math.max(1, a.rh)
            clip: true
            ShaderEffectSource {
                id: part
                anchors.fill: parent
                sourceItem: a.source
                sourceRect: Qt.rect(a.rx - a.origin.x, a.ry - a.origin.y, Math.max(1, a.rw), Math.max(1, a.rh))
                textureSize: Qt.size(Math.max(1, a.rw / 3), Math.max(1, a.rh / 3))   // softer, and cheaper
                smooth: true
            }
            MultiEffect {
                anchors.fill: parent
                source: part
                autoPaddingEnabled: false
                blurEnabled: true; blur: 1.0; blurMax: 48
            }
        }
    }
    Component {
        id: pixelC
        ShaderEffectSource {
            readonly property real blk: Math.max(8, Math.min(a.rw, a.rh) / 12)
            x: a.rx; y: a.ry; width: Math.max(1, a.rw); height: Math.max(1, a.rh)
            sourceItem: a.source
            sourceRect: Qt.rect(a.rx - a.origin.x, a.ry - a.origin.y, Math.max(1, a.rw), Math.max(1, a.rh))
            textureSize: Qt.size(Math.max(1, Math.round(a.rw / blk)), Math.max(1, Math.round(a.rh / blk)))
            smooth: false
        }
    }
}
