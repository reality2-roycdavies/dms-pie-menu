import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Qt5Compat.GraphicalEffects
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    // --- Settings ---
    property int pieIconSize: pluginData.iconSize !== undefined ? pluginData.iconSize : 48
    property real iconSpacing: pluginData.iconSpacing !== undefined ? pluginData.iconSpacing : 75.0
    property bool showLabels: pluginData.showLabels !== undefined ? pluginData.showLabels : false
    property bool showBackground: pluginData.showBackground !== undefined ? pluginData.showBackground : true
    property real hoverOffset: pluginData.hoverOffset !== undefined ? pluginData.hoverOffset : 25.0
    property real animationSpeed: (pluginData.animationSpeed !== undefined ? pluginData.animationSpeed : 25) / 100.0
    property bool iconOnlyHighlight: pluginData.iconOnlyHighlight !== undefined ? pluginData.iconOnlyHighlight : false
    property bool showSegments: pluginData.showSegments !== undefined ? pluginData.showSegments : true
    property bool glowEnabled: pluginData.glowEnabled !== undefined ? pluginData.glowEnabled : true
    property int glowRadius: pluginData.glowRadius !== undefined ? pluginData.glowRadius : 12
    property real segmentOpacity: (pluginData.segmentOpacity !== undefined ? pluginData.segmentOpacity : 92) / 100.0
    property real backgroundDim: (pluginData.backgroundDim !== undefined ? pluginData.backgroundDim : 35) / 100.0

    // --- Runtime state ---
    // States: "idle" -> "tracking" -> "showing"
    // tracking: nearly-invisible overlay captures cursor position
    // showing: pie menu rendered at captured position
    property string menuState: "idle"
    property real cursorX: 0
    property real cursorY: 0

    // --- Click bar icon to show pie menu ---
    pillClickAction: function() {
        root.showPieMenu()
    }

    // --- Bar pill (horizontal) ---
    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingS
            DankIcon {
                name: "radio_button_unchecked"
                size: Theme.iconSize
                color: Theme.primary
            }
        }
    }

    // --- Bar pill (vertical) ---
    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS
            DankIcon {
                name: "radio_button_unchecked"
                size: Theme.iconSize
                color: Theme.primary
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // --- Control Center widget ---
    ccWidgetIcon: "radio_button_unchecked"
    ccWidgetPrimaryText: "Pie Menu"
    ccWidgetSecondaryText: SessionData.pinnedApps.length + " apps"
    ccWidgetIsActive: false
    onCcWidgetToggled: showPieMenu()

    // =========================================================
    // Stage 1: Cursor tracker overlay (nearly invisible)
    // Captures mouse position on first move, then transitions
    // to Stage 2 with the pie menu at that position.
    // =========================================================
    PanelWindow {
        id: trackerOverlay
        visible: root.menuState === "tracking"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.namespace: "dms:plugins:pie-tracker"
        WlrLayershell.layer: WlrLayershell.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: root.menuState === "tracking" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        color: "transparent"

        // Nearly-invisible background so Wayland registers cursor events
        // Completely transparent surfaces sometimes don't receive pointer events
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.01)

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.CrossCursor

                onPositionChanged: mouse => {
                    // Capture cursor position and transition to showing state
                    root.cursorX = mouse.x
                    root.cursorY = mouse.y
                    root.menuState = "showing"
                }

                onClicked: mouse => {
                    // If clicked without moving, use click position
                    root.cursorX = mouse.x
                    root.cursorY = mouse.y
                    root.menuState = "showing"
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        root.menuState = "idle"
                        event.accepted = true
                    }
                }
            }
        }
    }

    // =========================================================
    // Stage 2: Pie menu overlay at captured cursor position
    // =========================================================
    PanelWindow {
        id: pieOverlay
        visible: root.menuState === "showing"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.namespace: "dms:plugins:pie-menu"
        WlrLayershell.layer: WlrLayershell.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: root.menuState === "showing" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        color: "transparent"

        // App model
        property var appModel: []

        function getCoreAppData(appId) {
            if (typeof AppSearchService === "undefined") return null
            var coreApps = AppSearchService.coreApps || []
            for (var i = 0; i < coreApps.length; i++) {
                if (coreApps[i].builtInPluginId === appId)
                    return coreApps[i]
            }
            return null
        }

        function buildAppModel() {
            var apps = []
            var seen = {}

            // 1. Pinned apps (same order as dock)
            var pinnedApps = SessionData.pinnedApps || []
            for (var i = 0; i < pinnedApps.length; i++) {
                var rawId = pinnedApps[i]
                var appId = Paths.moddedAppId(rawId)
                if (seen[appId]) continue
                seen[appId] = true

                var coreApp = getCoreAppData(appId)
                var entry = coreApp ? null : DesktopEntries.heuristicLookup(appId)
                var iconPath = coreApp
                    ? Quickshell.iconPath(coreApp.icon || "settings", true)
                    : Paths.getAppIcon(rawId, entry)
                var name = coreApp
                    ? (coreApp.name || appId)
                    : Paths.getAppName(rawId, entry)

                apps.push({
                    appId: rawId,
                    name: name,
                    iconPath: iconPath,
                    desktopEntry: entry,
                    isCoreApp: coreApp !== null,
                    coreAppData: coreApp
                })
            }

            // 2. Running apps not in pinned list
            var toplevels = CompositorService.sortedToplevels || []
            for (var j = 0; j < toplevels.length; j++) {
                var toplevel = toplevels[j]
                var tRawId = toplevel.appId || "unknown"
                var tAppId = Paths.moddedAppId(tRawId)
                if (seen[tAppId]) continue
                seen[tAppId] = true

                var tEntry = DesktopEntries.heuristicLookup(tAppId)
                var tIconPath = Paths.getAppIcon(tRawId, tEntry)
                var tName = tEntry && tEntry.name ? tEntry.name : (toplevel.title || tAppId)

                apps.push({
                    appId: tRawId,
                    name: tName,
                    iconPath: tIconPath,
                    desktopEntry: tEntry,
                    isCoreApp: false,
                    coreAppData: null
                })
            }

            appModel = apps
        }

        // Dimmed background - click to dismiss
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, root.showBackground ? root.backgroundDim : 0.01)

            MouseArea {
                anchors.fill: parent
                onClicked: root.hidePieMenu()
            }
        }

        // Keyboard handler
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.hidePieMenu()
                event.accepted = true
            }
        }

        // Pie container - positioned at cursor
        Item {
            id: pieContainer

            // Clamp position so menu doesn't go off-screen
            property real menuDiam: pieCanvas.menuDiameter
            property real targetX: root.cursorX - menuDiam / 2
            property real targetY: root.cursorY - menuDiam / 2
            property real clampedX: Math.max(8, Math.min(targetX, pieOverlay.width - menuDiam - 8))
            property real clampedY: Math.max(8, Math.min(targetY, pieOverlay.height - menuDiam - 8))

            x: clampedX
            y: clampedY
            width: menuDiam
            height: menuDiam

            Canvas {
                id: pieCanvas
                anchors.fill: parent

                property int appCount: pieOverlay.appModel.length
                property real menuRadius: Math.max(120, (appCount * root.iconSpacing) / (2 * Math.PI))
                property real menuDiameter: menuRadius * 2 + root.pieIconSize + 60
                property real innerRadius: Math.max(40, menuRadius * 0.35)
                property real iconRadius: innerRadius + (menuRadius - innerRadius) * 0.65
                property int hoveredIndex: -1

                onHoveredIndexChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d")
                    var cx = width / 2
                    var cy = height / 2
                    var n = appCount
                    if (n === 0) return

                    ctx.clearRect(0, 0, width, height)

                    if (!root.showSegments) return

                    var sliceAngle = (2 * Math.PI) / n
                    var startOffset = -Math.PI / 2

                    for (var i = 0; i < n; i++) {
                        var angleStart = startOffset + i * sliceAngle
                        var angleEnd = angleStart + sliceAngle
                        var isHovered = (i === hoveredIndex)

                        // Draw slice
                        ctx.beginPath()
                        ctx.moveTo(
                            cx + innerRadius * Math.cos(angleStart),
                            cy + innerRadius * Math.sin(angleStart)
                        )
                        ctx.arc(cx, cy, menuRadius, angleStart, angleEnd, false)
                        ctx.lineTo(
                            cx + innerRadius * Math.cos(angleEnd),
                            cy + innerRadius * Math.sin(angleEnd)
                        )
                        ctx.arc(cx, cy, innerRadius, angleEnd, angleStart, true)
                        ctx.closePath()

                        if (isHovered && !root.iconOnlyHighlight) {
                            ctx.fillStyle = Qt.rgba(
                                Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.85
                            )
                        } else {
                            ctx.fillStyle = Qt.rgba(
                                Theme.surfaceContainer.r,
                                Theme.surfaceContainer.g,
                                Theme.surfaceContainer.b,
                                root.segmentOpacity
                            )
                        }
                        ctx.fill()

                        // Divider line
                        ctx.beginPath()
                        ctx.moveTo(
                            cx + innerRadius * Math.cos(angleStart),
                            cy + innerRadius * Math.sin(angleStart)
                        )
                        ctx.lineTo(
                            cx + menuRadius * Math.cos(angleStart),
                            cy + menuRadius * Math.sin(angleStart)
                        )
                        ctx.strokeStyle = Qt.rgba(
                            Theme.surfaceText.r, Theme.surfaceText.g, Theme.surfaceText.b, 0.12
                        )
                        ctx.lineWidth = 1
                        ctx.stroke()
                    }

                    // Outer ring
                    ctx.beginPath()
                    ctx.arc(cx, cy, menuRadius, 0, 2 * Math.PI)
                    ctx.strokeStyle = Qt.rgba(
                        Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.4
                    )
                    ctx.lineWidth = 2
                    ctx.stroke()

                    // Inner ring
                    ctx.beginPath()
                    ctx.arc(cx, cy, innerRadius, 0, 2 * Math.PI)
                    ctx.stroke()

                    // Center fill
                    ctx.beginPath()
                    ctx.arc(cx, cy, innerRadius - 2, 0, 2 * Math.PI)
                    ctx.fillStyle = Qt.rgba(
                        Theme.surfaceContainer.r,
                        Theme.surfaceContainer.g,
                        Theme.surfaceContainer.b,
                        0.85
                    )
                    ctx.fill()
                }

                // Mouse interaction on the pie
                MouseArea {
                    id: pieMouseArea
                    anchors.fill: parent
                    hoverEnabled: true

                    onPositionChanged: mouse => {
                        pieCanvas.hoveredIndex = getSliceAt(mouse.x, mouse.y)
                    }

                    onClicked: mouse => {
                        var idx = getSliceAt(mouse.x, mouse.y)
                        if (idx >= 0 && idx < pieOverlay.appModel.length) {
                            root.launchApp(idx)
                        } else {
                            root.hidePieMenu()
                        }
                    }

                    function getSliceAt(mx, my) {
                        var cx = pieCanvas.width / 2
                        var cy = pieCanvas.height / 2
                        var dx = mx - cx
                        var dy = my - cy
                        var dist = Math.sqrt(dx * dx + dy * dy)

                        if (dist < pieCanvas.innerRadius || dist > pieCanvas.menuRadius)
                            return -1

                        var angle = Math.atan2(dy, dx) + Math.PI / 2
                        if (angle < 0) angle += 2 * Math.PI

                        var n = pieCanvas.appCount
                        var idx = Math.floor(angle / ((2 * Math.PI) / n))
                        return idx >= 0 && idx < n ? idx : -1
                    }
                }
            }

            // App icons
            Repeater {
                model: pieOverlay.appModel

                Item {
                    id: iconDelegate
                    width: root.pieIconSize + 20
                    height: root.pieIconSize + (root.showLabels ? 20 : 0)

                    property real sliceAngle: {
                        var n = pieOverlay.appModel.length
                        if (n === 0) return 0
                        return (-Math.PI / 2) + index * (2 * Math.PI / n) + (Math.PI / n)
                    }
                    property bool isHovered: pieCanvas.hoveredIndex === index
                    property real currentOffset: isHovered ? root.hoverOffset : 0

                    Behavior on currentOffset {
                        NumberAnimation { duration: root.animationSpeed * 1000; easing.type: Easing.OutCubic }
                    }

                    x: (pieCanvas.width / 2) + (pieCanvas.iconRadius + currentOffset) * Math.cos(sliceAngle) - width / 2
                    y: (pieCanvas.height / 2) + (pieCanvas.iconRadius + currentOffset) * Math.sin(sliceAngle) - height / 2

                    Column {
                        anchors.centerIn: parent
                        spacing: 2

                        Image {
                            id: appIcon
                            width: root.pieIconSize * (iconDelegate.isHovered ? 1.2 : 1.0)
                            height: width
                            source: modelData.iconPath || ""
                            fillMode: Image.PreserveAspectFit
                            anchors.horizontalCenter: parent.horizontalCenter
                            smooth: true
                            mipmap: true

                            Behavior on width {
                                NumberAnimation { duration: root.animationSpeed * 1000; easing.type: Easing.OutCubic }
                            }

                            // Icon-shaped glow (when segments hidden or icon-only mode)
                            property bool glowActive: iconDelegate.isHovered && root.glowEnabled && (!root.showSegments || root.iconOnlyHighlight)
                            property real glowOpacity: glowActive ? 1.0 : 0.0

                            Behavior on glowOpacity {
                                NumberAnimation { duration: root.animationSpeed * 800; easing.type: Easing.OutCubic }
                            }

                            // Hidden source: colorized copy of the icon
                            Image {
                                id: glowSource
                                anchors.centerIn: parent
                                width: appIcon.width + 16
                                height: width
                                source: appIcon.source
                                fillMode: Image.PreserveAspectFit
                                visible: false
                                smooth: true
                                mipmap: true
                            }

                            // Icon-shaped glow effect
                            Glow {
                                anchors.centerIn: parent
                                width: glowSource.width
                                height: glowSource.height
                                radius: root.glowRadius
                                samples: root.glowRadius * 2 + 1
                                spread: 0.3
                                color: Theme.primary
                                source: glowSource
                                opacity: appIcon.glowOpacity * 0.85
                                visible: opacity > 0
                                z: -1
                            }

                            // Fallback icon
                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: Theme.primary
                                visible: appIcon.status === Image.Error || appIcon.source == ""
                                opacity: 0.7

                                StyledText {
                                    anchors.centerIn: parent
                                    text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "?"
                                    color: Theme.onPrimary
                                    font.pixelSize: root.pieIconSize * 0.4
                                    font.bold: true
                                }
                            }
                        }

                        StyledText {
                            text: modelData.name || ""
                            color: Theme.surfaceText
                            font.pixelSize: 11
                            width: root.pieIconSize + 20
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            visible: root.showLabels
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }

                    // Staggered appear animation
                    scale: root.menuState === "showing" ? 1.0 : 0.3
                    opacity: root.menuState === "showing" ? 1.0 : 0.0

                    Behavior on scale {
                        NumberAnimation {
                            duration: (root.animationSpeed * 1000) + index * 25
                            easing.type: Easing.OutBack
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: (root.animationSpeed * 800) + index * 20
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            // Center label (hovered app name)
            StyledText {
                anchors.centerIn: parent
                text: {
                    if (pieCanvas.hoveredIndex >= 0 && pieCanvas.hoveredIndex < pieOverlay.appModel.length)
                        return pieOverlay.appModel[pieCanvas.hoveredIndex].name
                    return ""
                }
                color: Theme.surfaceText
                font.pixelSize: 13
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                width: pieCanvas.innerRadius * 1.6
                wrapMode: Text.WordWrap
            }

            // Canvas appear animation
            scale: root.menuState === "showing" ? 1.0 : 0.7
            opacity: root.menuState === "showing" ? 1.0 : 0.0

            Behavior on scale {
                NumberAnimation { duration: root.animationSpeed * 1200; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: root.animationSpeed * 1000; easing.type: Easing.OutCubic }
            }
        }
    }

    // --- Functions ---
    function showPieMenu() {
        if (menuState !== "idle") {
            hidePieMenu()
            return
        }
        pieOverlay.buildAppModel()
        if (pieOverlay.appModel.length === 0) {
            ToastService.showInfo("Pie Menu", "No pinned apps found")
            return
        }
        pieCanvas.hoveredIndex = -1
        pieCanvas.requestPaint()
        // Start in tracking mode to capture cursor position
        menuState = "tracking"
    }

    function hidePieMenu() {
        menuState = "idle"
    }

    function launchApp(index) {
        if (index < 0 || index >= pieOverlay.appModel.length) return
        var app = pieOverlay.appModel[index]
        hidePieMenu()

        console.info("[PieMenu] Launch:", app.appId, "name:", app.name,
            "hasEntry:", app.desktopEntry !== null, "isCoreApp:", app.isCoreApp)

        // Core DMS app (settings, notepad, etc.)
        if (app.isCoreApp && app.coreAppData) {
            AppSearchService.executeCoreApp(app.coreAppData)
            return
        }

        // Desktop entry found - use SessionService (same as dock)
        if (app.desktopEntry) {
            SessionService.launchDesktopEntry(app.desktopEntry)
            return
        }

        // Fallback: try flatpak run with proper env, then gtk-launch
        console.info("[PieMenu] Fallback launch for:", app.appId)
        Quickshell.execDetached({
            command: ["flatpak", "run", app.appId],
            environment: {
                "DISPLAY": Quickshell.env("DISPLAY") || ":1",
                "WAYLAND_DISPLAY": Quickshell.env("WAYLAND_DISPLAY") || "wayland-1"
            }
        })
    }

    // --- External trigger via named pipe (FIFO) ---
    property string fifoPath: {
        var home = Quickshell.env("HOME") || "/home/" + Quickshell.env("USER")
        return home + "/.cache/dms-pie-menu.fifo"
    }

    Process {
        id: fifoListener
        running: true
        command: ["sh", "-c",
            "rm -f '" + root.fifoPath + "' && " +
            "mkfifo '" + root.fifoPath + "' && " +
            "while true; do cat '" + root.fifoPath + "'; done"
        ]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "show") {
                    root.showPieMenu()
                } else if (line.trim() === "hide") {
                    root.hidePieMenu()
                } else {
                    if (root.menuState !== "idle") root.hidePieMenu()
                    else root.showPieMenu()
                }
            }
        }
        onExited: {
            Qt.callLater(function() { fifoListener.running = true })
        }
    }

    Component.onCompleted: {
        console.info("[PieMenu] Plugin loaded, pinned apps:", SessionData.pinnedApps.length)
        console.info("[PieMenu] Trigger: echo toggle >", fifoPath)
    }
}
