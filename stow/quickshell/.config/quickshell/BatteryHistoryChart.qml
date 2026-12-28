pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "BatteryHistory.js" as History
import "WheelInput.js" as WheelInput

Rectangle {
    id: root

    property var samples: []
    property real rangeStart: 0
    property real rangeEnd: 1
    property string deviceName: ""
    property real visibleDuration: 14400
    property var fit: []
    property var forecast: []
    readonly property real rangeSpan: Math.max(1, rangeEnd - rangeStart)
    readonly property var segments: History.segments(samples, 20)
    readonly property var gaps: History.gaps(samples)
    readonly property var hoverPoint: hoverArea.containsMouse ? History.pointAt(samples, rangeStart + (timeline.contentX + hoverArea.mouseX) / timeline.contentWidth * rangeSpan, 48 / 2 / timeline.contentWidth * rangeSpan) : null
    readonly property string timeFormat: "HH:mm"
    readonly property int tickHours: [1, 2, 3, 4, 6, 12].find(hours => hours * 3600 / visibleDuration * timeline.width >= tickMetrics.implicitWidth + 18) ?? 24
    readonly property real tickPage: Math.floor(viewStart / visibleDuration) * visibleDuration
    readonly property var ticks: History.ticks(Math.max(rangeStart, tickPage - visibleDuration), Math.min(rangeEnd, tickPage + visibleDuration * 2), tickHours)
    readonly property bool scrollable: timeline.contentWidth > timeline.width + 6
    readonly property real viewStart: rangeStart + timeline.contentX / Math.max(1, timeline.width) * visibleDuration
    readonly property real viewEnd: Math.min(rangeEnd, viewStart + visibleDuration)
    property bool followLatest: true

    implicitHeight: 48 * 4 + pad * 2 + navigation.height + 9 + (deviceName ? deviceLabel.implicitHeight + 9 : 0)
    radius: 17
    color: Theme.surface
    readonly property real pad: 14
    Accessible.name: qsTr("History")

    onRangeEndChanged: {
        if (followLatest)
            latestTimer.restart();
    }

    function pointX(time) {
        return (time - rangeStart) / rangeSpan * timeline.contentWidth;
    }

    function pointY(value) {
        return 6 + (1 - value / 100) * (timeline.height - 6 * 2);
    }

    function gapPath(kind) {
        return gaps.filter(gap => History.kind(gap[0], 20) === kind).map(gap => `M ${pointX(gap[0][0])} ${pointY(gap[0][1])} L ${pointX(gap[1][0])} ${pointY(gap[1][1])}`).join(" ");
    }

    function kindColor(kind) {
        switch (kind) {
        case "plugged":
            return Theme.aqua;
        case "low":
            return Theme.red;
        default:
            return Theme.green;
        }
    }

    function scrollTo(offset) {
        timeline.cancelFlick();
        const next = Math.max(0, Math.min(timeline.contentWidth - timeline.width, offset));
        if (next === timeline.contentX)
            return false;
        timeline.contentX = next;
        followLatest = timeline.atXEnd;
        return true;
    }

    function showLatest() {
        scrollTo(timeline.contentWidth - timeline.width);
        followLatest = true;
    }

    Timer {
        id: latestTimer
        interval: 0
        onTriggered: root.showLatest()
    }

    Column {
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: 9

        Label {
            id: deviceLabel
            width: parent.width
            text: root.deviceName
            visible: text !== ""
            color: Theme.subtle
            font.pixelSize: 12
            elide: Text.ElideMiddle
        }

        Item {
            id: navigation
            width: parent.width
            height: 26
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            Label {
                anchors.left: parent.left
                anchors.right: actions.left
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    const point = root.hoverPoint;
                    if (point) {
                        const date = new Date(point[0] * 1000);
                        const time = `${date.toLocaleDateString(Qt.locale(), "MMM d")} ${date.toLocaleTimeString(Qt.locale(), root.timeFormat)}`;
                        const state = ["No data","Charging","Discharging","Empty","Full","Pending charge","Pending discharge"][point[2]];
                        return point[2] === 0 ? `${time} · ${state}` : `${time} · ${Math.round(point[1])}% · ${state}`;
                    }
                    const start = new Date(root.viewStart * 1000).toLocaleDateString(Qt.locale(), "MMM d");
                    const end = new Date(root.viewEnd * 1000).toLocaleDateString(Qt.locale(), "MMM d");
                    return start === end ? start : `${start} - ${end}`;
                }
                font.pixelSize: 12
                color: Theme.subtle
            }

            Row {
                id: actions
                anchors.right: parent.right
                spacing: 4
                LayoutMirroring.enabled: false
                LayoutMirroring.childrenInherit: true

                Pill {
                    height: 26; fill: Theme.raised
                    text: "‹"
                    Accessible.name: qsTr("Previous")
                    enabled: !timeline.atXBeginning
                    onClicked: root.scrollTo(timeline.contentX - timeline.width)
                }

                Pill {
                    height: 26; fill: Theme.raised
                    text: "Latest"
                    Accessible.name: qsTr("Today")
                    enabled: !timeline.atXEnd
                    onClicked: root.showLatest()
                }

                Pill {
                    height: 26; fill: Theme.raised
                    text: "›"
                    Accessible.name: qsTr("Next")
                    enabled: !timeline.atXEnd
                    onClicked: root.scrollTo(timeline.contentX + timeline.width)
                }
            }
        }

        Item {
            id: chart
            width: parent.width
            height: parent.height - navigation.height - timeLabels.height - parent.spacing * 2 - (deviceLabel.visible ? deviceLabel.height + parent.spacing : 0)
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            Repeater {
                model: 3

                Rectangle {
                    required property int index
                    width: timeline.width
                    height: 1
                    y: 6 + index * (chart.height - 6 * 2) / 2
                    color: Theme.edge
                }
            }

            Flickable {
                id: timeline
                width: parent.width - percentLabel.implicitWidth - 9
                height: parent.height
                contentWidth: width * Math.max(1, (root.rangeEnd - root.rangeStart) / root.visibleDuration)
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                interactive: root.scrollable
                clip: true
                activeFocusOnTab: root.scrollable
                Accessible.role: Accessible.Chart
                Accessible.name: qsTr("History")

                onContentWidthChanged: {
                    if (root.followLatest)
                        latestTimer.restart();
                }
                onMovementStarted: root.followLatest = false
                onMovementEnded: root.followLatest = atXEnd

                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Left:
                        root.scrollTo(contentX - width / 2);
                        break;
                    case Qt.Key_Right:
                        root.scrollTo(contentX + width / 2);
                        break;
                    case Qt.Key_Home:
                        root.scrollTo(0);
                        break;
                    case Qt.Key_End:
                        root.showLatest();
                        break;
                    default:
                        return;
                    }
                    event.accepted = true;
                }

                Item {
                    width: timeline.contentWidth
                    height: timeline.height

                    Shape {
                        anchors.fill: parent
                        ShapePath {
                            strokeWidth: -1
                            fillColor: Qt.alpha(Theme.amber, 0.16)
                            PathSvg {
                                path: {
                                    const f=root.forecast
                                    if (!f.length) return ""
                                    const line = (r,i) => root.pointX(r[0])+" "+root.pointY(r[i])
                                    return "M "+f.map(r=>line(r,2)).join(" L ")+" L "+f.slice().reverse().map(r=>line(r,3)).join(" L ")+" Z"
                                }
                            }
                        }
                    }
                    Repeater {
                        model: [root.fit, root.forecast]
                        DSparkline {
                            required property var modelData
                            required property int index
                            anchors.fill: parent
                            values: modelData.map(r=>r[1])
                            xValues: modelData.map(r=>r[0])
                            minimumX: root.rangeStart
                            maximumX: root.rangeEnd
                            maximum: 100
                            insetTop: 6
                            insetBottom: 6
                            fillOpacity: 0
                            lineWidth: 2
                            lineColor: index ? Theme.amber : Theme.subtle
                        }
                    }
                    Repeater {
                        model: root.segments

                        DSparkline {
                            required property var modelData
                            anchors.fill: parent
                            values: modelData.samples.map(sample => sample[1])
                            xValues: modelData.samples.map(sample => sample[0])
                            minimumX: root.rangeStart
                            maximumX: root.rangeEnd
                            maximum: 100
                            curved: false
                            lineColor: root.kindColor(modelData.kind)
                            lineWidth: 2
                            insetTop: 6
                            insetBottom: 6
                            showDots: values.length === 1
                            dotRadius: 4
                        }
                    }

                    Repeater {
                        model: ["plugged", "normal", "low"]

                        Shape {
                            id: gapShape
                            required property string modelData
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                strokeColor: root.kindColor(gapShape.modelData)
                                strokeWidth: 2
                                strokeStyle: ShapePath.DashLine
                                dashPattern: [2, 2]
                                fillColor: "transparent"
                                capStyle: ShapePath.FlatCap

                                PathSvg {
                                    path: root.gapPath(gapShape.modelData)
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.hoverPoint !== null
                        x: root.pointX(root.hoverPoint?.[0] ?? 0) - width / 2
                        width: 1
                        height: parent.height
                        color: Theme.subtle
                    }

                    Rectangle {
                        visible: root.hoverPoint !== null && root.hoverPoint[2] !== 0
                        x: root.pointX(root.hoverPoint?.[0] ?? 0) - width / 2
                        y: root.pointY(root.hoverPoint?.[1] ?? 0) - height / 2
                        width: 9
                        height: width
                        radius: width / 2
                        color: root.hoverPoint ? root.kindColor(History.kind(root.hoverPoint, 20)) : "transparent"
                    }
                }
            }

            MouseArea {
                id: hoverArea
                anchors.fill: timeline
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                onWheel: wheel => {
                    if (!WheelInput.isHorizontal(wheel) || !root.scrollable) {
                        wheel.accepted = false;
                        return;
                    }
                    const pixels = WheelInput.isTouchpad(wheel) ? WheelInput.dominantDelta(wheel.pixelDelta) : 0;
                    const steps = WheelInput.dominantDelta(wheel.angleDelta) / 120;
                    root.scrollTo(timeline.contentX - (pixels || steps * 60));
                    wheel.accepted = true;
                }
            }

            Rectangle {
                color: "transparent"
                border.color: Theme.aqua
                anchors.fill: timeline
                radius: 6
                visible: timeline.activeFocus
            }

            Label {
                id: percentLabel
                anchors.right: parent.right
                y: 6 - height / 2
                text: "100%"
                font.pixelSize: 12
                color: Theme.subtle
            }

            Repeater {
                model: [50, 0]

                Label {
                    required property int modelData
                    anchors.right: parent.right
                    y: 6 + (1 - modelData / 100) * (chart.height - 6 * 2) - height / 2
                    text: modelData + "%"
                    font.pixelSize: 12
                    color: Theme.subtle
                }
            }
        }

        Item {
            id: timeLabels
            width: timeline.width
            height: tickMetrics.height
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            Label {
                id: tickMetrics
                text: new Date(2000, 0, 1, 12).toLocaleTimeString(Qt.locale(), root.timeFormat)
                font.pixelSize: 12
                visible: false
            }

            Label {
                id: nowLabel
                anchors.right: parent.right
                visible: timeline.atXEnd
                text: root.forecast.length ? qsTr("Forecast") : qsTr("now")
                font.pixelSize: 12
                color: Theme.subtle
            }

            Repeater {
                model: root.ticks

                Label {
                    required property real modelData
                    x: root.pointX(modelData) - timeline.contentX - width / 2
                    visible: x >= 0 && x + width <= (nowLabel.visible ? nowLabel.x - 9 : timeLabels.width)
                    text: {
                        const time = new Date(modelData * 1000);
                        return time.getHours() === 0 ? time.toLocaleDateString(Qt.locale(), "MMM d") : time.toLocaleTimeString(Qt.locale(), root.timeFormat);
                    }
                    font.pixelSize: 12
                    color: Theme.subtle
                }
            }
        }
    }
}
