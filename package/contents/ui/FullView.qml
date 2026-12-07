import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

Item {
    id: fullRoot

    required property var parentRef

    readonly property int activeSection: fullRoot.parentRef.selectedSection >= 0 ? fullRoot.parentRef.selectedSection : 0

    // Fixed popup width; height grows with the selected section content.
    implicitWidth: Kirigami.Units.gridUnit * 20
    implicitHeight: mainColumn.implicitHeight
    Layout.minimumWidth: fullRoot.implicitWidth
    Layout.preferredWidth: fullRoot.implicitWidth
    Layout.maximumWidth: fullRoot.implicitWidth
    Layout.minimumHeight: fullRoot.implicitHeight
    Layout.preferredHeight: fullRoot.implicitHeight
    Layout.maximumHeight: fullRoot.implicitHeight

    ColumnLayout {
        id: mainColumn

        anchors.left: fullRoot.left
        anchors.right: fullRoot.right
        anchors.top: fullRoot.top
        height: mainColumn.implicitHeight
        spacing: 0

        PlasmaComponents.TabBar {
            Layout.alignment: Qt.AlignHCenter
            Layout.minimumWidth: 0
            Layout.maximumWidth: fullRoot.width
            currentIndex: fullRoot.activeSection

            Repeater {
                model: ["CPU", "RAM", "Network", "Storage", "Sensors", "GPU"]

                PlasmaComponents.TabButton {
                    id: tab

                    required property string modelData
                    required property int index

                    text: modelData
                    leftPadding: Kirigami.Units.smallSpacing
                    rightPadding: Kirigami.Units.smallSpacing
                    // Give each label its full width. The native tab bar scrolls if the labels cannot all fit.
                    width: Math.ceil(labelMetrics.advanceWidth + leftPadding + rightPadding) + 2
                    onClicked: fullRoot.parentRef.selectedSection = index

                    TextMetrics {
                        id: labelMetrics
                        font: tab.font
                        text: tab.text
                    }
                }
            }
        }

        // CPU
        DetailHeader {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 0
            title: "CPU"
            icon: ""
        }

        CpuDetail {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 0
            Layout.fillWidth: true
        }

        // GPU
        DetailHeader {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 5
            title: "GPU"
            icon: "am-gpu-symbolic"
            value: fullRoot.parentRef.gpuUsageText()
            barValue: (fullRoot.parentRef.gpuUsage ?? 0) / 100
            barColor: fullRoot.parentRef.gpuUsage > 85 ? "#ff4444" : "#00aaff"
        }

        GpuDetail {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 5
            Layout.fillWidth: true
        }

        // RAM
        DetailHeader {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 1
            title: "RAM"
            icon: "am-memory-symbolic"
            value: fullRoot.parentRef.ramFraction !== null ? fullRoot.parentRef.memory(fullRoot.parentRef.ramUsed) + " / " + fullRoot.parentRef.memory(fullRoot.parentRef.ramTotal) : "N/A"
            barValue: fullRoot.parentRef.ramTotal > 0 ? fullRoot.parentRef.ramUsed / fullRoot.parentRef.ramTotal : 0
            barColor: fullRoot.parentRef.ramTotal > 0 && (fullRoot.parentRef.ramUsed / fullRoot.parentRef.ramTotal) > 0.85 ? "#ff4444" : "#00aaff"
        }

        RamDetail {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 1
            Layout.fillWidth: true
        }

        // Network
        DetailHeader {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 2
            title: "Network"
            icon: "am-network-symbolic"
            value: "↑ " + fullRoot.parentRef.netUploadSpeed + "  ↓ " + fullRoot.parentRef.netDownloadSpeed
            showBar: false
        }

        NetworkDetail {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 2
            Layout.fillWidth: true
        }

        // Storage
        DetailHeader {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 3
            title: "Storage"
            icon: "am-harddisk-symbolic"
            value: fullRoot.parentRef.storageDevices.length > 0 ? fullRoot.parentRef.storageDevices[0].used + " / " + fullRoot.parentRef.storageDevices[0].size : "..."
            barValue: fullRoot.parentRef.storageDevices.length > 0 ? fullRoot.parentRef.storageDevices[0].percent / 100 : 0
            barColor: fullRoot.parentRef.storageDevices.length > 0 && fullRoot.parentRef.storageDevices[0].percent > 85 ? "#ff4444" : "#00aaff"
        }

        StorageDetail {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 3
            Layout.fillWidth: true
        }

        // Temperatures
        DetailHeader {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 4
            title: "Sensors"
            icon: "am-temperature-symbolic"
            value: fullRoot.parentRef.temperatures.length > 0 ? fullRoot.parentRef.temp(fullRoot.parentRef.temperatures[0].value) : "N/A"
            barValue: fullRoot.parentRef.temperatures.length > 0 ? fullRoot.parentRef.temperatures[0].value / 100 : 0
            barColor: fullRoot.parentRef.temperatures.length > 0 && fullRoot.parentRef.temperatures[0].value > 80 ? "#ff4444" : "#ffaa00"
        }

        TempDetail {
            parentRef: fullRoot.parentRef
            visible: fullRoot.activeSection === 4
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.ToolButton {
                id: systemMonitorButton

                Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2
                Accessible.name: "Open System Monitor"
                onClicked: fullRoot.parentRef.openSystemResourceMonitor()
                PlasmaComponents.ToolTip.text: systemMonitorButton.Accessible.name

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                contentItem: Item {
                    id: systemMonitorButtonContent

                    SvgIcon {
                        anchors.centerIn: systemMonitorButtonContent
                        width: Kirigami.Units.iconSizes.smallMedium
                        height: Kirigami.Units.iconSizes.smallMedium
                        name: "am-system-monitor-symbolic"
                    }
                }

                background: Rectangle {
                    radius: 3
                    color: systemMonitorButton.hovered ? fullRoot.parentRef.themeHoverColor : "transparent"
                }
            }

            PlasmaComponents.ToolButton {
                id: settingsButton

                Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2
                Accessible.name: "Configure Plasmoid"
                onClicked: fullRoot.parentRef.openConfigurationWindow()
                PlasmaComponents.ToolTip.text: settingsButton.Accessible.name

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                contentItem: Item {
                    id: settingsButtonContent

                    SvgIcon {
                        anchors.centerIn: settingsButtonContent
                        width: Kirigami.Units.iconSizes.smallMedium
                        height: Kirigami.Units.iconSizes.smallMedium
                        name: "am-settings-symbolic"
                    }
                }

                background: Rectangle {
                    radius: 3
                    color: settingsButton.hovered ? fullRoot.parentRef.themeHoverColor : "transparent"
                }
            }
        }
    }
}
