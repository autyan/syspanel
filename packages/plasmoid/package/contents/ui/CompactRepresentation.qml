pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

Item {
    id: compactRoot

    required property PlasmoidItem appletRoot
    readonly property int configuredFontSize: Math.max(8, Number(plasmoid.configuration.fontSize) || 9)
    readonly property var summarySegments: appletRoot.snapshot.summary && Array.isArray(appletRoot.snapshot.summary.segments)
        ? appletRoot.snapshot.summary.segments
        : []

    Layout.minimumWidth: contentRow.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: contentRow.implicitHeight + Kirigami.Units.smallSpacing
    Layout.preferredWidth: Layout.minimumWidth
    Layout.preferredHeight: Layout.minimumHeight
    implicitWidth: Layout.minimumWidth
    implicitHeight: Layout.minimumHeight

    anchors.fill: parent

    function toggleExpanded() {
        appletRoot.expanded = !appletRoot.expanded
    }

    function alphaColor(color, opacity) {
        return Qt.rgba(color.r, color.g, color.b, opacity)
    }

    function accentColor(label) {
        switch (label) {
        case "CPU":
            return Qt.rgba(0.15, 0.62, 0.57, 1.0)
        case "RAM":
            return Qt.rgba(0.85, 0.66, 0.16, 1.0)
        case "GPU":
            return Qt.rgba(0.84, 0.36, 0.48, 1.0)
        case "VRAM":
            return Qt.rgba(0.32, 0.55, 0.94, 1.0)
        case "NET":
            return Qt.rgba(0.23, 0.52, 1.0, 1.0)
        default:
            return Kirigami.Theme.highlightColor
        }
    }

    function usageColor(label) {
        switch (label) {
        case "CPU":
            return compactRoot.metricSeverityColor(appletRoot.snapshot.cpu ? appletRoot.snapshot.cpu.usage_percent : 0.0)
        case "RAM":
            return compactRoot.metricSeverityColor(appletRoot.snapshot.memory ? appletRoot.snapshot.memory.used_percent : 0.0)
        case "GPU":
            return compactRoot.metricSeverityColor(appletRoot.snapshot.gpu ? appletRoot.snapshot.gpu.busy_percent : 0.0)
        case "VRAM": {
            const total = appletRoot.snapshot.gpu ? appletRoot.snapshot.gpu.vram_total_gib : 0.0
            const used = appletRoot.snapshot.gpu ? appletRoot.snapshot.gpu.vram_used_gib : 0.0
            return compactRoot.metricSeverityColor(total > 0 ? used / total * 100 : 0.0)
        }
        case "NET":
            return compactRoot.accentColor(label)
        default:
            return Kirigami.Theme.textColor
        }
    }

    function metricSeverityColor(value) {
        if (value >= 90) {
            return Qt.rgba(0.82, 0.29, 0.32, 1.0)
        }
        if (value >= 75) {
            return Qt.rgba(0.90, 0.54, 0.22, 1.0)
        }
        if (value >= 55) {
            return Qt.rgba(0.88, 0.72, 0.26, 1.0)
        }
        return Kirigami.Theme.textColor
    }

    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.smallSpacing + 2
        color: compactRoot.alphaColor(Kirigami.Theme.highlightColor, mouseArea.containsMouse || appletRoot.expanded ? 0.10 : 0.0)
        border.color: compactRoot.alphaColor(Kirigami.Theme.highlightColor, mouseArea.containsMouse || appletRoot.expanded ? 0.18 : 0.0)
    }

    Row {
        id: contentRow

        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: compactRoot.summarySegments.length > 0 ? compactRoot.summarySegments : [{ label: "SYS", value: "panel" }]

            delegate: Row {
                required property var modelData

                spacing: 4

                Rectangle {
                    radius: 6
                    color: compactRoot.alphaColor(compactRoot.accentColor(modelData.label), mouseArea.containsMouse ? 0.20 : 0.12)
                    border.color: compactRoot.alphaColor(compactRoot.accentColor(modelData.label), 0.30)
                    implicitWidth: segmentLabel.implicitWidth + 10
                    implicitHeight: segmentLabel.implicitHeight + 4

                    Text {
                        id: segmentLabel
                        anchors.centerIn: parent
                        text: modelData.label
                        color: compactRoot.accentColor(modelData.label)
                        font.pointSize: Math.max(7, compactRoot.configuredFontSize - 1)
                        font.bold: true
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.value
                    color: compactRoot.usageColor(modelData.label)
                    font.pointSize: compactRoot.configuredFontSize
                    font.bold: true
                }
            }
        }
    }

    MouseArea {
        id: mouseArea

        parent: compactRoot
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        preventStealing: true
        onPressed: mouse => mouse.accepted = true
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                compactRoot.toggleExpanded()
            }
        }
    }
}
