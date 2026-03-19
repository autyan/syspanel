import QtQuick
import QtQuick.Layouts
import QtQuick.Window

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

import "BuildInfo.js" as BuildInfo

PlasmoidItem {
    id: root

    property var snapshot: ({
        summary: { compact_text: "syspanel", hover_lines: [] },
        cpu: { usage_percent: 0.0, loadavg: [0, 0, 0] },
        memory: { used_gib: 0.0, total_gib: 0.0, used_percent: 0.0, swap_used_gib: 0.0, swap_total_gib: 0.0 },
        gpu: { busy_percent: 0.0, vram_used_gib: 0.0, vram_total_gib: 0.0, temperature_celsius: 0.0 },
        network: { tx_rate_human: "0 B/s", rx_rate_human: "0 B/s" },
        thermal: { max_celsius: 0.0, items: [] },
        storage: { items: [] },
        processes: { top_cpu: [], top_mem: [] },
        services: { items: [] },
        custom: { items: [] },
        config: { default_tab: "overview", enabled_tabs: [], hover_enabled: true }
    })
    property string lastError: ""
    readonly property int refreshInterval: Math.max(500, Number(plasmoid.configuration.refreshInterval) || 1000)

    Plasmoid.title: "syspanel"
    Plasmoid.backgroundHints: plasmoid.configuration.showBackground
        ? (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)
        : PlasmaCore.Types.NoBackground
    function switchSizeFromSize(formFactor, compactMax, fullMin) {
        if (Plasmoid.formFactor === PlasmaCore.Types.Planar) {
            return -1
        }
        if (Plasmoid.formFactor === formFactor) {
            return 1
        }
        if (!Number.isFinite(compactMax)) {
            compactMax = Kirigami.Units.iconSizes.enormous - 1
        }
        if (fullMin <= 0) {
            fullMin = Kirigami.Units.iconSizes.enormous - 1
        }
        return Math.max(compactMax, fullMin)
    }

    switchWidth: switchSizeFromSize(PlasmaCore.Types.Horizontal, compactRepresentationItem?.Layout.maximumWidth ?? Infinity, fullRepresentationItem?.Layout.minimumWidth ?? -1)
    switchHeight: switchSizeFromSize(PlasmaCore.Types.Vertical, compactRepresentationItem?.Layout.maximumHeight ?? Infinity, fullRepresentationItem?.Layout.minimumHeight ?? -1)

    toolTipMainText: snapshot.summary && snapshot.summary.compact_text ? snapshot.summary.compact_text : "syspanel"
    toolTipSubText: {
        const lines = snapshot.summary && snapshot.summary.hover_lines ? snapshot.summary.hover_lines.slice() : []
        if (snapshot.config_error) {
            lines.push("Config error: " + snapshot.config_error)
        }
        if (lastError) {
            lines.push("UI parse error: " + lastError)
        }
        if (BuildInfo.isDev) {
            lines.push("Build: " + BuildInfo.buildId)
        }
        return lines.join("\n")
    }
    toolTipTextFormat: Text.PlainText

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : null

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        function exec(command) {
            if (command) {
                connectSource(command)
            }
        }

        onNewData: (sourceName, data) => {
            const stdout = data["stdout"] || "{}"
            try {
                root.snapshot = JSON.parse(stdout)
                root.lastError = ""
            } catch (error) {
                root.lastError = String(error)
            }
            disconnectSource(sourceName)
        }
    }

    function refresh() {
        executable.exec("bash -lc 'cat \"${XDG_RUNTIME_DIR:-/tmp}/syspanel/snapshot.json\" 2>/dev/null || echo \"{}\"'")
    }

    Timer {
        id: refreshTimer
        interval: root.refreshInterval
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    compactRepresentation: CompactRepresentation {
        appletRoot: root
    }
    fullRepresentation: FullRepresentation {
        appletRoot: root
    }
}
