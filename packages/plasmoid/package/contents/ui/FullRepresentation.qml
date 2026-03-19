import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import "BuildInfo.js" as BuildInfo

Control {
    id: fullControl

    required property PlasmoidItem appletRoot

    property string currentTab: ""
    readonly property int processLimit: Math.max(1, Number(plasmoid.configuration.maxProcesses) || 5)
    readonly property int pageTopInset: Kirigami.Units.smallSpacing
    readonly property int elementTopMargin: Kirigami.Units.smallSpacing
    readonly property int minViewportHeight: Kirigami.Units.gridUnit * 15
    readonly property int screenAvailableHeight: {
        const desktopHeight = Screen.desktopAvailableHeight || 0
        const screenHeight = Screen.height || 0
        return Math.max(desktopHeight, screenHeight, Kirigami.Units.gridUnit * 30)
    }
    readonly property int minPopupWidth: 640
    readonly property int preferredPopupWidth: 700
    readonly property int maxPopupWidth: 820
    readonly property int maxPopupHeight: Math.max(
        Kirigami.Units.gridUnit * 28,
        Math.min(Math.round(screenAvailableHeight * 0.82), 1180)
    )
    readonly property int availableViewportHeight: Math.max(
        minViewportHeight,
        maxPopupHeight - topPadding - bottomPadding - (headerColumn ? headerColumn.implicitHeight : 0) - contentColumn.spacing
    )
    readonly property var tabSpecs: [
        { id: "overview", label: "Overview" },
        { id: "performance", label: "Performance" },
        { id: "network", label: "Network" },
        { id: "processes", label: "Processes" },
        { id: "storage", label: "Storage" },
        { id: "services", label: "Services" },
        { id: "custom", label: "Custom" }
    ]

    function snapshotConfig() {
        return appletRoot.snapshot && appletRoot.snapshot.config ? appletRoot.snapshot.config : {}
    }

    function preferredTab() {
        return plasmoid.configuration.defaultTab || snapshotConfig().default_tab || "overview"
    }

    function gridColumns(pageWidth) {
        return pageWidth >= Kirigami.Units.gridUnit * 28 ? 2 : 1
    }

    function gridColumnsForCount(pageWidth, itemCount) {
        return Math.min(gridColumns(pageWidth), Math.max(1, itemCount || 1))
    }

    function availableTabs() {
        const enabled = snapshotConfig().enabled_tabs
        if (!Array.isArray(enabled) || enabled.length === 0) {
            return tabSpecs
        }
        return tabSpecs.filter(tab => enabled.indexOf(tab.id) !== -1)
    }

    function syncCurrentTab() {
        const tabs = availableTabs()
        if (tabs.length === 0) {
            currentTab = ""
            return
        }
        const preferred = preferredTab()
        if (tabs.some(tab => tab.id === currentTab)) {
            return
        }
        currentTab = tabs.some(tab => tab.id === preferred) ? preferred : tabs[0].id
    }

    function clockText() {
        const timestamp = appletRoot.snapshot && appletRoot.snapshot.timestamp ? appletRoot.snapshot.timestamp : 0
        if (!timestamp) {
            return "Waiting for data"
        }
        return "Updated " + Qt.formatDateTime(new Date(timestamp * 1000), "HH:mm:ss")
    }

    function alphaColor(color, opacity) {
        return Qt.rgba(color.r, color.g, color.b, opacity)
    }

    function sectionColor(section) {
        switch (section) {
        case "cpu":
            return Qt.rgba(0.15, 0.62, 0.57, 1.0)
        case "memory":
            return Qt.rgba(0.85, 0.66, 0.16, 1.0)
        case "gpu":
            return Qt.rgba(0.84, 0.36, 0.48, 1.0)
        case "network":
            return Qt.rgba(0.23, 0.52, 1.0, 1.0)
        case "thermal":
            return Qt.rgba(0.90, 0.54, 0.22, 1.0)
        case "storage":
            return Qt.rgba(0.63, 0.52, 0.40, 1.0)
        case "services":
            return Qt.rgba(0.23, 0.68, 0.42, 1.0)
        case "custom":
            return Qt.rgba(0.50, 0.56, 0.64, 1.0)
        default:
            return Kirigami.Theme.highlightColor
        }
    }

    function usageColor(value) {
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

    function thermalColor(value) {
        if (value >= 85) {
            return Qt.rgba(0.82, 0.29, 0.32, 1.0)
        }
        if (value >= 72) {
            return Qt.rgba(0.90, 0.54, 0.22, 1.0)
        }
        return sectionColor("thermal")
    }

    function serviceColor(statusClass) {
        switch (statusClass) {
        case "active":
            return Qt.rgba(0.23, 0.68, 0.42, 1.0)
        case "standby":
            return Qt.rgba(0.23, 0.52, 1.0, 1.0)
        case "transition":
            return Qt.rgba(0.90, 0.54, 0.22, 1.0)
        case "inactive":
            return Qt.rgba(0.76, 0.62, 0.24, 1.0)
        case "missing":
        case "failed":
            return Qt.rgba(0.82, 0.29, 0.32, 1.0)
        default:
            return Kirigami.Theme.textColor
        }
    }

    function networkColor() {
        const total = (appletRoot.snapshot.network ? appletRoot.snapshot.network.rx_rate_bps : 0)
            + (appletRoot.snapshot.network ? appletRoot.snapshot.network.tx_rate_bps : 0)
        return total > 0 ? sectionColor("network") : Kirigami.Theme.textColor
    }

    function topCpuItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.processes ? appletRoot.snapshot.processes.top_cpu : []
        return Array.isArray(items) ? items.slice(0, processLimit) : []
    }

    function topMemItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.processes ? appletRoot.snapshot.processes.top_mem : []
        return Array.isArray(items) ? items.slice(0, processLimit) : []
    }

    function storageItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.storage ? appletRoot.snapshot.storage.items : []
        return Array.isArray(items) ? items : []
    }

    function thermalItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.thermal ? appletRoot.snapshot.thermal.items : []
        return Array.isArray(items) ? items.slice(0, 10) : []
    }

    function focusedThermalItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.thermal ? appletRoot.snapshot.thermal.focus_items : []
        return Array.isArray(items) && items.length > 0 ? items : thermalItems()
    }

    function overviewThermalItems() {
        return focusedThermalItems().slice(0, 4)
    }

    function serviceItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.services ? appletRoot.snapshot.services.items : []
        return Array.isArray(items) ? items : []
    }

    function overviewServiceItems() {
        return serviceItems().slice(0, 4)
    }

    function customItems() {
        const items = appletRoot.snapshot && appletRoot.snapshot.custom ? appletRoot.snapshot.custom.items : []
        return Array.isArray(items) ? items : []
    }

    function serviceTriggerText(item) {
        if (!item || !Array.isArray(item.triggered_by) || item.triggered_by.length === 0) {
            return item && item.unit_file_state ? item.unit_file_state : "manual"
        }
        return item.triggered_by.join(", ")
    }

    function errorText() {
        if (appletRoot.lastError) {
            return "UI parse error: " + appletRoot.lastError
        }
        if (appletRoot.snapshot && appletRoot.snapshot.config_error) {
            return "Config error: " + appletRoot.snapshot.config_error
        }
        return ""
    }

    function vramPercent() {
        const total = appletRoot.snapshot.gpu ? appletRoot.snapshot.gpu.vram_total_gib : 0.0
        const used = appletRoot.snapshot.gpu ? appletRoot.snapshot.gpu.vram_used_gib : 0.0
        return total > 0 ? used / total * 100 : 0.0
    }

    Component.onCompleted: syncCurrentTab()

    Connections {
        target: appletRoot
        function onSnapshotChanged() {
            fullControl.syncCurrentTab()
        }
    }

    Layout.minimumWidth: (contentItem ? contentItem.Layout.minimumWidth : 0) + leftPadding + rightPadding
    Layout.minimumHeight: (contentItem ? contentItem.Layout.minimumHeight : 0) + topPadding + bottomPadding
    Layout.preferredWidth: (contentItem
            ? (contentItem.Layout.preferredWidth > 0 ? contentItem.Layout.preferredWidth : contentItem.implicitWidth)
            : 0) + leftPadding + rightPadding
    Layout.preferredHeight: (contentItem
            ? (contentItem.Layout.preferredHeight > 0 ? contentItem.Layout.preferredHeight : contentItem.implicitHeight)
            : 0) + topPadding + bottomPadding
    Layout.maximumWidth: (contentItem ? contentItem.Layout.maximumWidth : 0) + leftPadding + rightPadding
    Layout.maximumHeight: (contentItem ? contentItem.Layout.maximumHeight : 0) + topPadding + bottomPadding

    leftPadding: Kirigami.Units.largeSpacing
    topPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    bottomPadding: Kirigami.Units.largeSpacing

    component MetricRow: RowLayout {
        required property string label
        required property string value
        property bool emphasize: false
        property color labelColor: Kirigami.Theme.disabledTextColor
        property color valueColor: Kirigami.Theme.textColor

        spacing: Kirigami.Units.smallSpacing

        Label {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            text: parent.label
            color: parent.labelColor
            wrapMode: Text.Wrap
            verticalAlignment: Text.AlignTop
        }

        Label {
            Layout.alignment: Qt.AlignTop
            text: parent.value
            color: parent.valueColor
            font.bold: parent.emphasize
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
            verticalAlignment: Text.AlignTop
        }
    }

    component EmptyMessage: Label {
        required property string message
        Layout.topMargin: fullControl.elementTopMargin
        text: message
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.Wrap
    }

    component SummaryChip: Rectangle {
        id: chip

        required property string label
        required property string value
        property color accentColor: Kirigami.Theme.highlightColor
        property color valueColor: Kirigami.Theme.textColor

        radius: Kirigami.Units.smallSpacing + 3
        color: fullControl.alphaColor(accentColor, 0.10)
        border.color: fullControl.alphaColor(accentColor, 0.28)
        implicitWidth: chipRow.implicitWidth + Kirigami.Units.largeSpacing
        implicitHeight: chipRow.implicitHeight + Kirigami.Units.smallSpacing

        RowLayout {
            id: chipRow

            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            Label {
                text: chip.label
                color: chip.accentColor
                font.bold: true
            }

            Label {
                text: chip.value
                color: chip.valueColor
                font.bold: true
            }
        }
    }

    component MetricCard: Control {
        id: metricCard

        required property string title
        property color accentColor: Kirigami.Theme.highlightColor
        default property alias bodyData: bodyLayout.data

        Layout.topMargin: fullControl.elementTopMargin

        leftPadding: Kirigami.Units.largeSpacing
        topPadding: Kirigami.Units.largeSpacing
        rightPadding: Kirigami.Units.largeSpacing
        bottomPadding: Kirigami.Units.largeSpacing

        background: Rectangle {
            radius: Kirigami.Units.smallSpacing + 4
            color: fullControl.alphaColor(metricCard.accentColor, 0.08)
            border.color: fullControl.alphaColor(metricCard.accentColor, 0.24)
        }

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.mediumSpacing

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: metricCard.accentColor
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    implicitWidth: 10
                    implicitHeight: 10
                    radius: 5
                    color: metricCard.accentColor
                }

                Label {
                    Layout.fillWidth: true
                    text: metricCard.title
                    font.bold: true
                    color: metricCard.accentColor
                }
            }

            ColumnLayout {
                id: bodyLayout
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
            }

            Item {
                Layout.fillHeight: true
            }
        }
    }

    contentItem: ColumnLayout {
        id: contentColumn

        Layout.minimumWidth: fullControl.minPopupWidth - fullControl.leftPadding - fullControl.rightPadding
        Layout.minimumHeight: headerColumn.implicitHeight + spacing + fullControl.minViewportHeight
        Layout.preferredWidth: fullControl.preferredPopupWidth - fullControl.leftPadding - fullControl.rightPadding
        Layout.preferredHeight: implicitHeight
        Layout.maximumWidth: fullControl.maxPopupWidth - fullControl.leftPadding - fullControl.rightPadding
        Layout.maximumHeight: fullControl.maxPopupHeight - fullControl.topPadding - fullControl.bottomPadding
        spacing: Kirigami.Units.largeSpacing

        ColumnLayout {
            id: headerColumn
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Rectangle {
                Layout.fillWidth: true
                visible: fullControl.errorText().length > 0
                color: fullControl.alphaColor(Qt.rgba(0.82, 0.29, 0.32, 1.0), 0.16)
                border.color: fullControl.alphaColor(Qt.rgba(0.82, 0.29, 0.32, 1.0), 0.28)
                radius: Kirigami.Units.smallSpacing + 3
                implicitHeight: errorLabel.implicitHeight + Kirigami.Units.largeSpacing

                Label {
                    id: errorLabel
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    text: fullControl.errorText()
                    wrapMode: Text.Wrap
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Label {
                        text: "syspanel"
                        font.pointSize: 14
                        font.bold: true
                    }

                    Label {
                        text: fullControl.clockText()
                        color: Kirigami.Theme.disabledTextColor
                    }
                }

                Label {
                    visible: BuildInfo.isDev
                    text: "Build " + BuildInfo.buildId
                    color: Kirigami.Theme.disabledTextColor
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                SummaryChip {
                    label: "CPU"
                    value: appletRoot.snapshot.cpu.usage_percent.toFixed(1) + "%"
                    accentColor: fullControl.sectionColor("cpu")
                    valueColor: fullControl.usageColor(appletRoot.snapshot.cpu.usage_percent)
                }

                SummaryChip {
                    label: "RAM"
                    value: appletRoot.snapshot.memory.used_percent.toFixed(1) + "%"
                    accentColor: fullControl.sectionColor("memory")
                    valueColor: fullControl.usageColor(appletRoot.snapshot.memory.used_percent)
                }

                SummaryChip {
                    label: "GPU"
                    value: appletRoot.snapshot.gpu.busy_percent.toFixed(1) + "%"
                    accentColor: fullControl.sectionColor("gpu")
                    valueColor: fullControl.usageColor(appletRoot.snapshot.gpu.busy_percent)
                }

                SummaryChip {
                    label: "THERM"
                    value: appletRoot.snapshot.thermal.max_celsius.toFixed(1) + " C"
                    accentColor: fullControl.sectionColor("thermal")
                    valueColor: fullControl.thermalColor(appletRoot.snapshot.thermal.max_celsius)
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: fullControl.availableTabs()

                    delegate: Button {
                        id: tabButton

                        required property var modelData

                        text: modelData.label
                        checkable: true
                        checked: fullControl.currentTab === modelData.id
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        topPadding: Kirigami.Units.smallSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                        onClicked: fullControl.currentTab = modelData.id

                        background: Rectangle {
                            radius: Kirigami.Units.smallSpacing + 3
                            color: tabButton.checked
                                ? fullControl.alphaColor(fullControl.sectionColor(tabButton.modelData.id), 0.18)
                                : fullControl.alphaColor(Kirigami.Theme.textColor, 0.04)
                            border.color: tabButton.checked
                                ? fullControl.alphaColor(fullControl.sectionColor(tabButton.modelData.id), 0.34)
                                : fullControl.alphaColor(Kirigami.Theme.textColor, 0.10)
                        }

                        contentItem: Label {
                            text: tabButton.text
                            color: tabButton.checked
                                ? fullControl.sectionColor(tabButton.modelData.id)
                                : Kirigami.Theme.textColor
                            font.bold: tabButton.checked
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }
        }

        ScrollView {
            id: scrollView

            Layout.fillWidth: true
            Layout.minimumHeight: fullControl.minViewportHeight
            Layout.preferredHeight: Math.max(
                fullControl.minViewportHeight,
                Math.min(
                    fullControl.availableViewportHeight,
                    pageLoader.item ? pageLoader.item.implicitHeight + fullControl.pageTopInset : Kirigami.Units.gridUnit * 10
                )
            )
            Layout.maximumHeight: fullControl.availableViewportHeight
            implicitHeight: Layout.preferredHeight
            clip: true

            Item {
                width: scrollView.availableWidth
                implicitHeight: pageLoader.item ? pageLoader.item.implicitHeight + fullControl.pageTopInset : 0

                Loader {
                    id: pageLoader

                    width: parent.width
                    y: fullControl.pageTopInset
                    sourceComponent: {
                        switch (fullControl.currentTab) {
                        case "performance":
                            return performancePage
                        case "network":
                            return networkPage
                        case "processes":
                            return processesPage
                        case "storage":
                            return storagePage
                        case "services":
                            return servicesPage
                        case "custom":
                            return customPage
                        default:
                            return overviewPage
                        }
                    }
                }
            }
        }
    }

    Component {
        id: overviewPage

        GridLayout {
            id: overviewGrid

            width: pageLoader.width
            columns: fullControl.gridColumns(width)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            MetricCard {
                title: "CPU"
                accentColor: fullControl.sectionColor("cpu")
                Layout.fillWidth: true
                Layout.fillHeight: overviewGrid.columns > 1

                MetricRow { label: "Usage"; value: appletRoot.snapshot.cpu.usage_percent.toFixed(1) + "%"; emphasize: true; valueColor: fullControl.usageColor(appletRoot.snapshot.cpu.usage_percent) }
                MetricRow { label: "Load"; value: appletRoot.snapshot.cpu.loadavg.join(" / ") }
                MetricRow { label: "Frequency"; value: appletRoot.snapshot.cpu.frequency_mhz + " MHz"; valueColor: fullControl.sectionColor("cpu") }
            }

            MetricCard {
                title: "Memory"
                accentColor: fullControl.sectionColor("memory")
                Layout.fillWidth: true
                Layout.fillHeight: overviewGrid.columns > 1

                MetricRow { label: "Used"; value: appletRoot.snapshot.memory.used_gib.toFixed(1) + "/" + appletRoot.snapshot.memory.total_gib.toFixed(1) + " GiB"; emphasize: true; valueColor: fullControl.usageColor(appletRoot.snapshot.memory.used_percent) }
                MetricRow { label: "Pressure"; value: appletRoot.snapshot.memory.used_percent.toFixed(1) + "%"; valueColor: fullControl.usageColor(appletRoot.snapshot.memory.used_percent) }
                MetricRow { label: "Swap"; value: appletRoot.snapshot.memory.swap_used_gib.toFixed(1) + "/" + appletRoot.snapshot.memory.swap_total_gib.toFixed(1) + " GiB" }
            }

            MetricCard {
                title: "GPU"
                accentColor: fullControl.sectionColor("gpu")
                Layout.fillWidth: true
                Layout.fillHeight: overviewGrid.columns > 1

                MetricRow { label: "Busy"; value: appletRoot.snapshot.gpu.busy_percent.toFixed(1) + "%"; emphasize: true; valueColor: fullControl.usageColor(appletRoot.snapshot.gpu.busy_percent) }
                MetricRow { label: "VRAM"; value: appletRoot.snapshot.gpu.vram_used_gib.toFixed(1) + "/" + appletRoot.snapshot.gpu.vram_total_gib.toFixed(1) + " GiB"; valueColor: fullControl.usageColor(fullControl.vramPercent()) }
                MetricRow { label: "GPU temp"; value: appletRoot.snapshot.gpu.temperature_celsius.toFixed(1) + " C"; valueColor: fullControl.thermalColor(appletRoot.snapshot.gpu.temperature_celsius) }
            }

            MetricCard {
                title: "Network"
                accentColor: fullControl.sectionColor("network")
                Layout.fillWidth: true
                Layout.fillHeight: overviewGrid.columns > 1

                MetricRow { label: "Interface"; value: appletRoot.snapshot.network.interface || "N/A"; emphasize: true; valueColor: fullControl.sectionColor("network") }
                MetricRow { label: "Download"; value: appletRoot.snapshot.network.rx_rate_human; valueColor: fullControl.networkColor() }
                MetricRow { label: "Upload"; value: appletRoot.snapshot.network.tx_rate_human; valueColor: fullControl.networkColor() }
            }

            MetricCard {
                title: "Thermal"
                accentColor: fullControl.sectionColor("thermal")
                Layout.fillWidth: true
                Layout.fillHeight: overviewGrid.columns > 1

                MetricRow { label: "Max"; value: appletRoot.snapshot.thermal.max_celsius.toFixed(1) + " C"; emphasize: true; valueColor: fullControl.thermalColor(appletRoot.snapshot.thermal.max_celsius) }

                Repeater {
                    model: fullControl.overviewThermalItems()
                    delegate: MetricRow {
                        required property var modelData
                        label: modelData.name
                        value: modelData.celsius.toFixed(1) + " C"
                        valueColor: fullControl.thermalColor(modelData.celsius)
                    }
                }
            }

            MetricCard {
                title: "Services"
                accentColor: fullControl.sectionColor("services")
                Layout.fillWidth: true
                Layout.fillHeight: overviewGrid.columns > 1

                Repeater {
                    model: fullControl.overviewServiceItems()
                    delegate: MetricRow {
                        required property var modelData
                        label: modelData.name
                        value: modelData.detail_text || modelData.active_state
                        emphasize: true
                        valueColor: fullControl.serviceColor(modelData.status_class)
                    }
                }

                EmptyMessage {
                    visible: fullControl.serviceItems().length === 0
                    message: "No watched services configured."
                }
            }
        }
    }

    Component {
        id: performancePage

        GridLayout {
            id: performanceGrid

            width: pageLoader.width
            columns: fullControl.gridColumns(width)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            MetricCard {
                title: "CPU Detail"
                accentColor: fullControl.sectionColor("cpu")
                Layout.fillWidth: true
                Layout.fillHeight: performanceGrid.columns > 1

                MetricRow { label: "Usage"; value: appletRoot.snapshot.cpu.usage_percent.toFixed(1) + "%"; valueColor: fullControl.usageColor(appletRoot.snapshot.cpu.usage_percent) }
                MetricRow { label: "1 min load"; value: appletRoot.snapshot.cpu.loadavg[0].toFixed(2) }
                MetricRow { label: "5 min load"; value: appletRoot.snapshot.cpu.loadavg[1].toFixed(2) }
                MetricRow { label: "15 min load"; value: appletRoot.snapshot.cpu.loadavg[2].toFixed(2) }
                MetricRow { label: "Frequency"; value: appletRoot.snapshot.cpu.frequency_mhz + " MHz"; valueColor: fullControl.sectionColor("cpu") }
            }

            MetricCard {
                title: "Memory Detail"
                accentColor: fullControl.sectionColor("memory")
                Layout.fillWidth: true
                Layout.fillHeight: performanceGrid.columns > 1

                MetricRow { label: "Used"; value: appletRoot.snapshot.memory.used_gib.toFixed(1) + " GiB"; valueColor: fullControl.usageColor(appletRoot.snapshot.memory.used_percent) }
                MetricRow { label: "Total"; value: appletRoot.snapshot.memory.total_gib.toFixed(1) + " GiB" }
                MetricRow { label: "Usage"; value: appletRoot.snapshot.memory.used_percent.toFixed(1) + "%"; valueColor: fullControl.usageColor(appletRoot.snapshot.memory.used_percent) }
                MetricRow { label: "Swap used"; value: appletRoot.snapshot.memory.swap_used_gib.toFixed(1) + " GiB" }
                MetricRow { label: "Swap total"; value: appletRoot.snapshot.memory.swap_total_gib.toFixed(1) + " GiB" }
            }

            MetricCard {
                title: "GPU Detail"
                accentColor: fullControl.sectionColor("gpu")
                Layout.fillWidth: true
                Layout.fillHeight: performanceGrid.columns > 1

                MetricRow { label: "Busy"; value: appletRoot.snapshot.gpu.busy_percent.toFixed(1) + "%"; valueColor: fullControl.usageColor(appletRoot.snapshot.gpu.busy_percent) }
                MetricRow { label: "VRAM used"; value: appletRoot.snapshot.gpu.vram_used_gib.toFixed(1) + " GiB"; valueColor: fullControl.usageColor(fullControl.vramPercent()) }
                MetricRow { label: "VRAM total"; value: appletRoot.snapshot.gpu.vram_total_gib.toFixed(1) + " GiB" }
                MetricRow { label: "Temp"; value: appletRoot.snapshot.gpu.temperature_celsius.toFixed(1) + " C"; valueColor: fullControl.thermalColor(appletRoot.snapshot.gpu.temperature_celsius) }
            }

            MetricCard {
                title: "Thermal Sensors"
                accentColor: fullControl.sectionColor("thermal")
                Layout.fillWidth: true
                Layout.fillHeight: performanceGrid.columns > 1

                Repeater {
                    model: fullControl.thermalItems()
                    delegate: MetricRow {
                        required property var modelData
                        label: modelData.name
                        value: modelData.celsius.toFixed(1) + " C"
                        valueColor: fullControl.thermalColor(modelData.celsius)
                    }
                }

                EmptyMessage {
                    visible: fullControl.thermalItems().length === 0
                    message: "No thermal sensors available."
                }
            }
        }
    }

    Component {
        id: networkPage

        GridLayout {
            id: networkGrid

            width: pageLoader.width
            columns: fullControl.gridColumns(width)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            MetricCard {
                title: "Live Traffic"
                accentColor: fullControl.sectionColor("network")
                Layout.fillWidth: true
                Layout.fillHeight: networkGrid.columns > 1

                MetricRow { label: "Interface"; value: appletRoot.snapshot.network.interface || "N/A"; emphasize: true; valueColor: fullControl.sectionColor("network") }
                MetricRow { label: "Download"; value: appletRoot.snapshot.network.rx_rate_human; valueColor: fullControl.networkColor() }
                MetricRow { label: "Upload"; value: appletRoot.snapshot.network.tx_rate_human; valueColor: fullControl.networkColor() }
            }

            MetricCard {
                title: "Raw Counters"
                accentColor: fullControl.sectionColor("network")
                Layout.fillWidth: true
                Layout.fillHeight: networkGrid.columns > 1

                MetricRow { label: "Download raw"; value: appletRoot.snapshot.network.rx_rate_bps.toFixed(1) + " B/s"; valueColor: fullControl.networkColor() }
                MetricRow { label: "Upload raw"; value: appletRoot.snapshot.network.tx_rate_bps.toFixed(1) + " B/s"; valueColor: fullControl.networkColor() }
            }
        }
    }

    Component {
        id: processesPage

        GridLayout {
            id: processesGrid

            width: pageLoader.width
            columns: fullControl.gridColumns(width)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            MetricCard {
                title: "Top CPU"
                accentColor: fullControl.sectionColor("cpu")
                Layout.fillWidth: true
                Layout.fillHeight: processesGrid.columns > 1

                Repeater {
                    model: fullControl.topCpuItems()
                    delegate: MetricRow {
                        required property var modelData
                        label: modelData.command + " (#" + modelData.pid + ")"
                        value: modelData.cpu_percent.toFixed(1) + "% CPU / " + modelData.mem_percent.toFixed(1) + "% MEM"
                        valueColor: fullControl.usageColor(modelData.cpu_percent)
                    }
                }

                EmptyMessage {
                    visible: fullControl.topCpuItems().length === 0
                    message: "No process data available."
                }
            }

            MetricCard {
                title: "Top Memory"
                accentColor: fullControl.sectionColor("memory")
                Layout.fillWidth: true
                Layout.fillHeight: processesGrid.columns > 1

                Repeater {
                    model: fullControl.topMemItems()
                    delegate: MetricRow {
                        required property var modelData
                        label: modelData.command + " (#" + modelData.pid + ")"
                        value: modelData.mem_percent.toFixed(1) + "% MEM / " + modelData.cpu_percent.toFixed(1) + "% CPU"
                        valueColor: fullControl.usageColor(modelData.mem_percent)
                    }
                }

                EmptyMessage {
                    visible: fullControl.topMemItems().length === 0
                    message: "No process data available."
                }
            }
        }
    }

    Component {
        id: storagePage

        GridLayout {
            id: storageGrid

            width: pageLoader.width
            columns: fullControl.gridColumnsForCount(width, fullControl.storageItems().length)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            Repeater {
                model: fullControl.storageItems()

                delegate: MetricCard {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: storageGrid.columns > 1
                    title: modelData.label + " (" + modelData.path + ")"
                    accentColor: fullControl.sectionColor("storage")

                    MetricRow { label: "Used"; value: modelData.used_gib.toFixed(1) + " GiB"; emphasize: true; valueColor: fullControl.usageColor(modelData.used_percent) }
                    MetricRow { label: "Free"; value: modelData.free_gib.toFixed(1) + " GiB" }
                    MetricRow { label: "Total"; value: modelData.total_gib.toFixed(1) + " GiB" }
                    MetricRow { label: "Usage"; value: modelData.used_percent.toFixed(1) + "%"; valueColor: fullControl.usageColor(modelData.used_percent) }
                }
            }

            EmptyMessage {
                visible: fullControl.storageItems().length === 0
                Layout.columnSpan: storageGrid.columns
                message: "No storage data available."
            }
        }
    }

    Component {
        id: servicesPage

        GridLayout {
            id: servicesGrid

            width: pageLoader.width
            columns: fullControl.gridColumnsForCount(width, fullControl.serviceItems().length)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            Repeater {
                model: fullControl.serviceItems()

                delegate: MetricCard {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: servicesGrid.columns > 1
                    title: modelData.name
                    accentColor: fullControl.serviceColor(modelData.status_class)

                    MetricRow {
                        label: "State"
                        value: modelData.detail_text || modelData.active_state
                        emphasize: true
                        valueColor: fullControl.serviceColor(modelData.status_class)
                    }
                    MetricRow { label: "Scope"; value: modelData.scope }
                    MetricRow { label: "Activation"; value: fullControl.serviceTriggerText(modelData) }
                }
            }

            EmptyMessage {
                visible: fullControl.serviceItems().length === 0
                Layout.columnSpan: servicesGrid.columns
                message: "No watched services configured."
            }
        }
    }

    Component {
        id: customPage

        GridLayout {
            id: customGrid

            width: pageLoader.width
            columns: fullControl.gridColumnsForCount(width, fullControl.customItems().length)
            uniformCellWidths: columns > 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            Repeater {
                model: fullControl.customItems()

                delegate: MetricCard {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: customGrid.columns > 1
                    title: modelData.name
                    accentColor: fullControl.sectionColor("custom")

                    MetricRow { label: "Command"; value: modelData.command; valueColor: fullControl.sectionColor("custom") }

                    Label {
                        Layout.fillWidth: true
                        text: modelData.output || "No output"
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                }
            }

            EmptyMessage {
                visible: fullControl.customItems().length === 0
                Layout.columnSpan: customGrid.columns
                message: "No custom cards configured."
            }
        }
    }
}
