pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

ColumnLayout {
    id: gpuDetailRoot

    required property var parentRef

    readonly property int axisLabelGap: 2
    readonly property int axisLabelWidth: Math.ceil(axisLabelSizer.implicitWidth) + 2

    spacing: Kirigami.Units.smallSpacing
    Layout.fillWidth: true

    PlasmaComponents.Label {
        id: axisLabelSizer

        visible: false
        text: "100%"
        font.pixelSize: 10
    }

    Item {
        height: Kirigami.Units.smallSpacing
    }

    PlasmaComponents.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        visible: gpuDetailRoot.parentRef.selectedGpu === null
        text: "Configured GPU unavailable"
    }

    ColumnLayout {
        id: gpuDeviceDelegate

        readonly property var modelData: gpuDetailRoot.parentRef.selectedGpu || ({
            name: "", usage: null, clockMHz: null, memoryUsedMiB: null, memoryTotalMiB: null,
            temperature: null, hotspot: null, power: null, memoryTemperature: null,
            fan: null, fanUnit: "rpm", history: []
        })

        visible: gpuDetailRoot.parentRef.selectedGpu !== null

        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.smallSpacing
        Layout.rightMargin: Kirigami.Units.smallSpacing
        spacing: 2

        PlasmaComponents.Label {
            Layout.fillWidth: true
            text: gpuDeviceDelegate.modelData.name
            font.pixelSize: 11
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }

        StatRow {
            label: "Clock:"
            value: gpuDetailRoot.parentRef.gpuDeviceClockText(gpuDeviceDelegate.modelData)
        }

        StatRow {
            label: "Memory:"
            value: gpuDetailRoot.parentRef.gpuDeviceMemoryText(gpuDeviceDelegate.modelData)
        }

        StatRow {
            label: "Edge temperature:"
            value: gpuDetailRoot.parentRef.temp(gpuDeviceDelegate.modelData.temperature)
        }

        StatRow {
            visible: !!gpuDetailRoot.parentRef.settings.gpuTemperatureSensor
            label: "Hotspot:"
            value: gpuDetailRoot.parentRef.temp(gpuDeviceDelegate.modelData.hotspot)
        }

        StatRow {
            readonly property var monitor: gpuDetailRoot.parentRef
            label: monitor.settings.gpuTemperatureSensor ? "Selected temperature:" : "Hotspot:"
            value: monitor.temp(monitor.gpuTemperature)
            valueColor: monitor.temperatureColor(monitor.gpuTemperature, monitor.settings.gpuWarning,
                monitor.settings.gpuCritical, Kirigami.Theme.textColor)
        }

        StatRow {
            label: "Power:"
            value: gpuDetailRoot.parentRef.metric(gpuDeviceDelegate.modelData.power, "W")
        }

        StatRow {
            visible: !!gpuDetailRoot.parentRef.settings.vramTemperatureSensor
            label: "VRAM temperature:"
            value: gpuDetailRoot.parentRef.temp(gpuDeviceDelegate.modelData.memoryTemperature)
        }

        StatRow {
            readonly property var monitor: gpuDetailRoot.parentRef
            label: monitor.settings.vramTemperatureSensor ? "Selected VRAM temperature:" : "VRAM temperature:"
            value: monitor.temp(monitor.vramTemperature)
            valueColor: monitor.temperatureColor(monitor.vramTemperature, monitor.settings.vramWarning,
                monitor.settings.vramCritical, Kirigami.Theme.textColor)
        }

        StatRow {
            label: "Fan:"
            value: gpuDetailRoot.parentRef.metric(gpuDeviceDelegate.modelData.fan, gpuDeviceDelegate.modelData.fanUnit)
        }

        StatRow {
            label: "Usage:"
            value: gpuDetailRoot.parentRef.gpuUsageText()
        }

        Item {
            id: gpuUsageRow
            visible: gpuDeviceDelegate.modelData.usage !== null

            readonly property int rightInset: gpuDetailRoot.axisLabelWidth + gpuDetailRoot.axisLabelGap

            Layout.fillWidth: true
            Layout.preferredHeight: 16
            Layout.minimumHeight: 16

            Rectangle {
                id: gpuUsageTrack

                x: 0
                anchors.verticalCenter: gpuUsageRow.verticalCenter
                width: Math.max(0, gpuUsageRow.width - gpuUsageRow.rightInset)
                height: 6
                radius: height / 2
                color: gpuDetailRoot.parentRef.themeTrackColor

                readonly property real targetUsageRatio: {
                    let usage = gpuDeviceDelegate.modelData.usage || 0;
                    return usage >= 99.5 ? 1 : Math.min(1, Math.max(0, usage / 100));
                }
                readonly property color fillColor: (gpuDeviceDelegate.modelData.usage || 0) > 85 ? "#ff4444" : "#00aaff"
                property real fillWidth: 0

                onTargetUsageRatioChanged: fillWidth = gpuUsageTrack.width * targetUsageRatio
                onWidthChanged: fillWidth = gpuUsageTrack.width * targetUsageRatio

                Component.onCompleted: {
                    fillWidth = gpuUsageTrack.width * targetUsageRatio;
                }

                Behavior on fillWidth {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.InOutQuad
                    }
                }

                Item {
                    id: gpuUsageFill

                    anchors.left: gpuUsageTrack.left
                    anchors.verticalCenter: gpuUsageTrack.verticalCenter
                    width: Math.max(0, Math.min(gpuUsageTrack.width, gpuUsageTrack.fillWidth))
                    height: gpuUsageTrack.height
                    visible: width > 0

                    Rectangle {
                        anchors.left: gpuUsageFill.left
                        anchors.verticalCenter: gpuUsageFill.verticalCenter
                        width: gpuUsageFill.width
                        height: gpuUsageFill.height
                        radius: Math.min(height / 2, width / 2)
                        color: gpuUsageTrack.fillColor
                        visible: gpuUsageFill.width < gpuUsageTrack.height
                    }

                    Rectangle {
                        anchors.left: gpuUsageFill.left
                        anchors.verticalCenter: gpuUsageFill.verticalCenter
                        width: gpuUsageTrack.height
                        height: gpuUsageTrack.height
                        radius: height / 2
                        color: gpuUsageTrack.fillColor
                        visible: gpuUsageFill.width >= gpuUsageTrack.height
                    }

                    Rectangle {
                        anchors.left: gpuUsageFill.left
                        anchors.leftMargin: gpuUsageTrack.height / 2
                        anchors.verticalCenter: gpuUsageFill.verticalCenter
                        width: Math.max(0, gpuUsageFill.width - gpuUsageTrack.height)
                        height: gpuUsageTrack.height
                        color: gpuUsageTrack.fillColor
                        visible: gpuUsageFill.width >= gpuUsageTrack.height
                    }

                    Rectangle {
                        x: gpuUsageFill.width - gpuUsageTrack.height
                        anchors.verticalCenter: gpuUsageFill.verticalCenter
                        width: gpuUsageTrack.height
                        height: gpuUsageTrack.height
                        radius: height / 2
                        color: gpuUsageTrack.fillColor
                        visible: gpuUsageFill.width >= gpuUsageTrack.height
                    }
                }
            }

            PlasmaComponents.Label {
                anchors.right: gpuUsageRow.right
                anchors.verticalCenter: gpuUsageRow.verticalCenter
                width: gpuDetailRoot.axisLabelWidth
                text: (gpuDeviceDelegate.modelData.usage || 0).toFixed(0) + "%"
                font.pixelSize: 10
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
            }
        }

        Item {
            id: gpuGraphContainer
            visible: gpuDetailRoot.parentRef.settings.showGraphs

            Layout.fillWidth: true
            Layout.preferredHeight: 80
            Layout.minimumHeight: 80

            Canvas {
                id: gpuGraph

                property color themeTextColor: Kirigami.Theme.textColor

                anchors.fill: gpuGraphContainer
                property color primaryColor: gpuDetailRoot.parentRef.graphColor
                property color secondaryColor: gpuDetailRoot.parentRef.graphSecondaryColor
                onPrimaryColorChanged: gpuGraph.requestPaint()
                onSecondaryColorChanged: gpuGraph.requestPaint()
                onThemeTextColorChanged: gpuGraph.requestPaint()
                onPaint: {
                    let ctx = gpuGraph.getContext("2d");
                    let rightInset = gpuDetailRoot.axisLabelWidth + gpuDetailRoot.axisLabelGap;
                    let plotWidth = Math.max(0, gpuGraph.width - rightInset);
                    ctx.clearRect(0, 0, gpuGraph.width, gpuGraph.height);
                    ctx.fillStyle = gpuDetailRoot.parentRef.themeGraphBackgroundColor;
                    ctx.fillRect(0, 0, plotWidth, gpuGraph.height);
                    ctx.strokeStyle = gpuDetailRoot.parentRef.themeGraphGridColor;
                    ctx.lineWidth = 1;
                    for (let g = 0.25; g <= 1; g += 0.25) {
                        ctx.beginPath();
                        ctx.moveTo(0, gpuGraph.height * (1 - g));
                        ctx.lineTo(plotWidth, gpuGraph.height * (1 - g));
                        ctx.stroke();
                    }
                    ctx.strokeStyle = gpuDetailRoot.parentRef.themeBorderColor;
                    ctx.lineWidth = 1;
                    ctx.strokeRect(0.5, 0.5, plotWidth - 1, gpuGraph.height - 1);
                    let history = gpuDeviceDelegate.modelData.history || [];
                    if (history.length < 2)
                        return;

                    ctx.fillStyle = gpuDetailRoot.parentRef.withAlpha(gpuDetailRoot.parentRef.graphColor, 0.2);
                    ctx.beginPath();
                    ctx.moveTo(0, gpuGraph.height);
                    for (let i = 0; i < history.length; i++) {
                        let x = i / (history.length - 1) * plotWidth;
                        let y = gpuGraph.height - history[i] * gpuGraph.height;
                        ctx.lineTo(x, y);
                    }
                    ctx.lineTo(plotWidth, gpuGraph.height);
                    ctx.closePath();
                    ctx.fill();
                    ctx.strokeStyle = gpuDetailRoot.parentRef.graphColor;
                    ctx.lineWidth = 1.5;
                    ctx.beginPath();
                    for (let j = 0; j < history.length; j++) {
                        let x2 = j / (history.length - 1) * plotWidth;
                        let y2 = gpuGraph.height - history[j] * gpuGraph.height;
                        if (j === 0)
                            ctx.moveTo(x2, y2);
                        else
                            ctx.lineTo(x2, y2);
                    }
                    ctx.stroke();
                }

                Connections {
                    function onSelectedGpuChanged() {
                        gpuGraph.requestPaint();
                    }

                    target: gpuDetailRoot.parentRef
                }
            }

            ColumnLayout {
                anchors.top: gpuGraphContainer.top
                anchors.bottom: gpuGraphContainer.bottom
                anchors.right: gpuGraphContainer.right
                width: gpuDetailRoot.axisLabelWidth

                Text {
                    Layout.fillWidth: true
                    text: "100%"
                    color: gpuDetailRoot.parentRef.themeGraphLabelColor
                    font.pixelSize: 9
                    horizontalAlignment: Text.AlignLeft
                }

                Item {
                    Layout.fillHeight: true
                }

                Text {
                    Layout.fillWidth: true
                    text: "50%"
                    color: gpuDetailRoot.parentRef.themeGraphLabelColor
                    font.pixelSize: 9
                    horizontalAlignment: Text.AlignLeft
                }

                Item {
                    Layout.fillHeight: true
                }

                Text {
                    Layout.fillWidth: true
                    text: "0%"
                    color: gpuDetailRoot.parentRef.themeGraphLabelColor
                    font.pixelSize: 9
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }

        RowLayout {
            visible: gpuDetailRoot.parentRef.settings.showGraphs
            Layout.fillWidth: true

            Item {
                id: gpuXAxisContainer

                Layout.fillWidth: true
                Layout.preferredHeight: 10
                Layout.minimumHeight: 10

                Text {
                    anchors.left: gpuXAxisContainer.left
                    text: gpuDetailRoot.parentRef.historySpan(gpuDeviceDelegate.modelData.history.length)
                    color: gpuDetailRoot.parentRef.themeGraphLabelColor
                    font.pixelSize: 9
                }

                Text {
                    anchors.right: gpuXAxisContainer.right
                    anchors.rightMargin: gpuDetailRoot.axisLabelWidth + gpuDetailRoot.axisLabelGap
                    text: "now"
                    color: gpuDetailRoot.parentRef.themeGraphLabelColor
                    font.pixelSize: 9
                }
            }
        }
    }
    PlasmaComponents.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "Top GPU processes"
        visible: gpuDetailRoot.parentRef.gpuProcesses.length > 0
        font.bold: true
        font.pixelSize: 12
    }

    Repeater {
        model: gpuDetailRoot.parentRef.gpuProcesses

        delegate: RowLayout {
            id: gpuProcessRow

            required property var modelData

            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing

            PlasmaComponents.Label {
                text: gpuProcessRow.modelData.name
                Layout.fillWidth: true
                font.bold: true
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            PlasmaComponents.Label {
                text: gpuDetailRoot.parentRef.memory(gpuProcessRow.modelData.memoryMiB)
                font.pixelSize: 11
                horizontalAlignment: Text.AlignRight
            }
        }
    }

    Item {
        height: Kirigami.Units.smallSpacing
    }
}
