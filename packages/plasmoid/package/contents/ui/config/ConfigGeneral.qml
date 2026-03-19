import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

import "../BuildInfo.js" as BuildInfo

Kirigami.FormLayout {
    id: page

    property alias cfg_refreshInterval: refreshInterval.value
    property alias cfg_fontSize: fontSize.value
    property alias cfg_showBackground: showBackground.checked
    property alias cfg_maxProcesses: maxProcesses.value
    property string cfg_defaultTab: "overview"
    property string storageConfigStatus: ""
    readonly property bool showDeveloperFields: BuildInfo.isDev
    readonly property string helperPath: decodeURIComponent(String(Qt.resolvedUrl("../../bin/syspanel-config-helper.py")).replace("file://", ""))
    readonly property string configPath: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/syspanel/config.yaml"
    readonly property string homePath: StandardPaths.writableLocation(StandardPaths.HomeLocation)

    readonly property var tabs: [
        { text: i18n("Overview"), value: "overview" },
        { text: i18n("Performance"), value: "performance" },
        { text: i18n("Network"), value: "network" },
        { text: i18n("Processes"), value: "processes" },
        { text: i18n("Storage"), value: "storage" },
        { text: i18n("Services"), value: "services" },
        { text: i18n("Custom"), value: "custom" }
    ]

    function indexForValue(items, value, fallback) {
        for (let index = 0; index < items.length; index += 1) {
            if (items[index].value === value) {
                return index
            }
        }
        return fallback
    }

    function syncCombos() {
        defaultTab.currentIndex = indexForValue(tabs, cfg_defaultTab || "overview", 0)
    }

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\"'\"'") + "'"
    }

    function normalizedStoragePaths() {
        return String(storagePathsEditor.text || "")
            .split(/[\n,]+/)
            .map(path => path.trim())
            .filter(path => path.length > 0)
    }

    function loadStoragePaths() {
        page.storageConfigStatus = i18n("Loading storage paths...")
        configHelper.exec("python3 " + shellQuote(helperPath) + " read-storage-paths")
    }

    function saveStoragePaths() {
        const paths = normalizedStoragePaths()
        const args = paths.map(path => shellQuote(path)).join(" ")
        page.storageConfigStatus = i18n("Saving storage paths...")
        configHelper.exec("python3 " + shellQuote(helperPath) + " write-storage-paths" + (args.length > 0 ? " " + args : ""))
    }

    Component.onCompleted: {
        syncCombos()
        loadStoragePaths()
    }
    onCfg_defaultTabChanged: syncCombos()

    Plasma5Support.DataSource {
        id: configHelper

        engine: "executable"
        connectedSources: []

        function exec(command) {
            if (command) {
                connectSource(command)
            }
        }

        onNewData: (sourceName, data) => {
            const stdout = String(data["stdout"] || "").trim()
            const stderr = String(data["stderr"] || "").trim()
            const exitCode = Number(data["exit code"] || 0)
            if (sourceName.indexOf("read-storage-paths") !== -1) {
                if (exitCode === 0) {
                    storagePathsEditor.text = stdout
                    page.storageConfigStatus = i18n("Loaded from %1", page.configPath)
                } else {
                    page.storageConfigStatus = stderr || i18n("Failed to load storage paths")
                }
            } else if (sourceName.indexOf("write-storage-paths") !== -1) {
                if (exitCode === 0) {
                    storagePathsEditor.text = stdout
                    page.storageConfigStatus = i18n("Saved to %1; daemon picks this up on the next refresh.", page.configPath)
                } else {
                    page.storageConfigStatus = stderr || i18n("Failed to save storage paths")
                }
            }
            disconnectSource(sourceName)
        }
    }

    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: i18n("These settings control the local syspanel instance running in Plasma.")
    }

    SpinBox {
        id: refreshInterval

        Kirigami.FormData.label: i18n("Refresh interval:")
        from: 500
        to: 10000
        stepSize: 100
        editable: true
        textFromValue: value => i18n("%1 ms", value)
        valueFromText: text => {
            const parsed = Number(String(text).replace(/[^0-9]/g, ""))
            return Number.isFinite(parsed) ? parsed : value
        }
    }

    ComboBox {
        id: defaultTab

        Kirigami.FormData.label: i18n("Default tab:")
        Layout.fillWidth: true
        model: page.tabs
        textRole: "text"
        onActivated: page.cfg_defaultTab = page.tabs[currentIndex].value
    }

    SpinBox {
        id: fontSize

        Kirigami.FormData.label: i18n("Compact font size:")
        from: 8
        to: 18
        editable: true
    }

    SpinBox {
        id: maxProcesses

        Kirigami.FormData.label: i18n("Max processes:")
        from: 3
        to: 12
    }

    CheckBox {
        id: showBackground

        Kirigami.FormData.label: i18n("Background:")
        text: i18n("Show popup background")
    }

    Item {
        Kirigami.FormData.isSection: true
        implicitHeight: Kirigami.Units.gridUnit
    }

    Label {
        Kirigami.FormData.label: i18n("Storage paths:")
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: i18n("One path per line. These paths are written to %1 and the sampler reloads them automatically.", page.configPath)
    }

    ScrollView {
        Layout.fillWidth: true
        implicitHeight: Kirigami.Units.gridUnit * 5

        TextArea {
            id: storagePathsEditor

            wrapMode: TextEdit.WrapAnywhere
            placeholderText: "/\n" + page.homePath
            selectByMouse: true
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Button {
            text: i18n("Reload paths")
            onClicked: page.loadStoragePaths()
        }

        Button {
            text: i18n("Save paths")
            highlighted: true
            onClicked: page.saveStoragePaths()
        }

        Item {
            Layout.fillWidth: true
        }
    }

    Label {
        Kirigami.FormData.label: i18n("Storage status:")
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: page.storageConfigStatus || i18n("No storage path change yet.")
        color: Kirigami.Theme.disabledTextColor
    }

    Item {
        visible: page.showDeveloperFields
        Kirigami.FormData.isSection: true
        implicitHeight: Kirigami.Units.gridUnit
    }

    Label {
        visible: page.showDeveloperFields
        Kirigami.FormData.label: i18n("Build info:")
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: i18n("Developer build metadata for verifying which syspanel package Plasma has actually loaded.")
    }

    TextField {
        visible: page.showDeveloperFields
        Kirigami.FormData.label: i18n("Package version:")
        Layout.fillWidth: true
        readOnly: true
        selectByMouse: true
        text: BuildInfo.packageVersion
    }

    TextField {
        visible: page.showDeveloperFields
        Kirigami.FormData.label: i18n("Build ID:")
        Layout.fillWidth: true
        readOnly: true
        selectByMouse: true
        text: BuildInfo.buildId
    }

    TextField {
        visible: page.showDeveloperFields
        Kirigami.FormData.label: i18n("Git head:")
        Layout.fillWidth: true
        readOnly: true
        selectByMouse: true
        text: BuildInfo.gitHead
    }

    TextField {
        visible: page.showDeveloperFields
        Kirigami.FormData.label: i18n("Built at:")
        Layout.fillWidth: true
        readOnly: true
        selectByMouse: true
        text: BuildInfo.builtAt
    }
}
