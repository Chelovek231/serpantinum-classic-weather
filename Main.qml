import QtQuick
import Quickshell
import qs as Shell
import qs.sdk

PluginMain {
    id: root

    readonly property bool replaceBuiltin: plugin ? Boolean(plugin.setting("replaceBuiltin", true)) : true
    readonly property bool showBarIcon: plugin ? Boolean(plugin.setting("showBarIcon", true)) : true
    readonly property bool animateOrbit: plugin ? Boolean(plugin.setting("animateOrbit", true)) : true

    property bool popupShown: false
    property bool surfacePatched: false
    property double lastClosedAt: 0
    property bool _intercepting: false
    property var _registryHolder: null
    property var _origCalendarSurface: null

    function noteClosing() {
        root.lastClosedAt = Date.now();
    }

    function _ensureRegistry() {
        if (root._registryHolder) return root._registryHolder.surfaces();
        let myKey = plugin ? ("p:" + plugin.id + "/weather") : "";
        try {
            let comp = Qt.createComponent("RegistryBridge.qml");
            if (comp.status === Component.Ready) {
                let obj = comp.createObject(root);
                if (obj && typeof obj.surfaces === "function") {
                    let s = obj.surfaces();
                    if (s && (!myKey || s[myKey])) {
                        root._registryHolder = obj;
                        return s;
                    }
                }
                if (obj) obj.destroy();
            }
        } catch (e) {
            if (plugin) plugin.log.warn("WindowRegistry bridge unavailable: " + e);
        }
        return null;
    }

    function _dropMasterCalendarCache() {
        let mw = Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null;
        if (!mw) return;
        if (mw.targetActive === "calendar" || mw.currentActive === "calendar") {
            mw.switchWidget("hidden", "");
        }
        // Only evict through masterWindow.evictWidgetCache() so StackView clears currentItem before destroying
        if (!mw.isVisible && !mw.isClosing && mw.currentActive === "hidden" && mw.targetActive === "hidden") {
            if (typeof mw.evictWidgetCache === "function") {
                mw.evictWidgetCache();
            }
        }
        if (mw.componentCache && mw.componentCache["calendar"]) {
            delete mw.componentCache["calendar"];
        }
    }

    function _preloadCalendarInMaster() {
        let mw = Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null;
        if (!mw || !root.surfacePatched) return;
        if (mw.isVisible || mw.isClosing || mw.targetActive !== "hidden") return;
        let surfaces = root._ensureRegistry();
        if (!surfaces || !surfaces["calendar"]) return;
        try {
            mw.ensureWidgetItem("calendar", surfaces["calendar"]);
        } catch (e) {
            if (plugin) plugin.log.warn("Preload failed: " + e);
        }
    }

    function _fitSurfaceSize(scr) {
        let target = _resolveScreen(scr);
        let mw = Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null;
        let uiScale = (mw && mw.globalUiScale > 0) ? mw.globalUiScale : 1.0;
        let scrW = (target && target.width > 0) ? target.width : ((mw && mw.width > 0) ? mw.width : 1920);
        let scrH = (target && target.height > 0) ? target.height : ((mw && mw.height > 0) ? mw.height : 1080);
        let maxW = Math.max(640, (scrW - Math.round(32 * uiScale)) / uiScale);
        let maxH = Math.max(260, (scrH - Math.round(80 * uiScale)) / uiScale);
        let ratio = Math.max(0.5, Math.min(1.0, maxW / 1360, maxH / 510));
        return {
            w: Math.round(1360 * ratio),
            h: Math.round(510 * ratio)
        };
    }

    function _updateSurfaceSizes(scr) {
        if (!plugin) return;
        let surfaces = root._ensureRegistry();
        if (!surfaces) return;
        let dim = _fitSurfaceSize(scr);
        let myKey = "p:" + plugin.id + "/weather";
        if (surfaces[myKey]) {
            surfaces[myKey].w = dim.w;
            surfaces[myKey].h = dim.h;
        }
        if (root.surfacePatched && surfaces["calendar"] && surfaces["calendar"]._classicWeather) {
            surfaces["calendar"].w = dim.w;
            surfaces["calendar"].h = dim.h;
        }
    }

    function _applySurfacePatch() {
        if (!plugin) return;
        let surfaces = root._ensureRegistry();
        if (!surfaces) return;

        // Verify this is the exact shared WindowRegistry.SURFACES singleton
        let myKey = "p:" + plugin.id + "/weather";
        if (!surfaces[myKey]) {
            if (plugin) plugin.log.warn("WindowRegistry bridge did not match shared SURFACES singleton");
            return;
        }

        let cur = surfaces["calendar"];
        if (cur && !cur._classicWeather) {
            root._origCalendarSurface = cur;
        }

        root._dropMasterCalendarCache();

        let dim = _fitSurfaceSize(null);
        surfaces["calendar"] = {
            id: "calendar",
            aliases: ["dashboard"],
            host: "master",
            comp: plugin.dir + "WeatherPopup.qml",
            barRelative: true,
            draggable: false,
            preservePosition: false,
            exclusiveGroup: "popover",
            w: dim.w,
            h: dim.h,
            pos: {
                "top": { anchor: "top-center", mt: 52 },
                "bottom": { anchor: "bottom-center", mb: 52 },
                "left": { anchor: "top-center", mt: 12 },
                "right": { anchor: "top-center", mt: 12 }
            },
            _classicWeather: true
        };

        root.surfacePatched = true;
        root._updateSurfaceSizes(null);
        if (Shell.DashboardController && Shell.DashboardController.isVisible) {
            Shell.DashboardController.hide();
        }
        Qt.callLater(root._preloadCalendarInMaster);
    }

    function _restoreSurfacePatch() {
        rewarmTimer.stop();
        if (root.surfacePatched) {
            root._dropMasterCalendarCache();
            let surfaces = root._ensureRegistry();
            if (surfaces && root._origCalendarSurface) {
                surfaces["calendar"] = root._origCalendarSurface;
            }
            root.surfacePatched = false;
        }
        if (root._registryHolder) {
            root._registryHolder.destroy();
            root._registryHolder = null;
        }
    }

    function _syncReplacement() {
        if (root.replaceBuiltin) {
            root._applySurfacePatch();
        } else {
            root._restoreSurfacePatch();
            root._updateSurfaceSizes(null);
        }
    }

    onReplaceBuiltinChanged: _syncReplacement()
    onLoaded: _syncReplacement()
    onUnloading: _restoreSurfacePatch()
    Component.onDestruction: _restoreSurfacePatch()

    Connections {
        target: Shell.ShellRouter
        function onMasterWindowChanged() {
            if (root.surfacePatched && Shell.ShellRouter.masterWindow) {
                Qt.callLater(root._preloadCalendarInMaster);
            }
        }
    }

    Connections {
        target: Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null

        function _syncMwSize() {
            let mw = Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null;
            root._updateSurfaceSizes(mw ? mw.screen : null);
        }

        function onScreenChanged() { _syncMwSize(); }
        function onWidthChanged() { _syncMwSize(); }
        function onHeightChanged() { _syncMwSize(); }
        function onGlobalUiScaleChanged() { _syncMwSize(); }
        function onTargetActiveChanged() { _syncMwSize(); }

        function onWidgetCacheChanged() {
            if (!root.surfacePatched) return;
            let mw = Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null;
            if (mw && !mw.isVisible && mw.currentActive === "hidden" && mw.widgetCache && !mw.widgetCache["calendar"]) {
                rewarmTimer.restart();
            }
        }
    }

    Timer {
        id: rewarmTimer
        interval: 600
        repeat: false
        onTriggered: root._preloadCalendarInMaster()
    }

    function _resolveScreen(scr) {
        if (scr) return scr;
        if (Shell.Compositor && typeof Shell.Compositor.focusedScreen === "function") {
            let focused = Shell.Compositor.focusedScreen();
            if (focused) return focused;
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function _centerAnchor(scr) {
        let target = _resolveScreen(scr);
        if (!target) return null;
        return {
            "x": Math.round(target.width / 2),
            "y": Math.round(target.height / 2),
            "screen": target
        };
    }

    function openCentered(scr) {
        if (!plugin) return;
        root._updateSurfaceSizes(scr);
        if (root.surfacePatched && Shell.ShellRouter) {
            Shell.ShellRouter.open("calendar", "", scr || null);
            return;
        }
        plugin.popups.open("weather", _centerAnchor(scr));
    }

    function closePopup() {
        if (!plugin) return;
        if (root.surfacePatched && Shell.ShellRouter) {
            Shell.ShellRouter.close("calendar");
            return;
        }
        plugin.popups.close("weather");
    }

    function toggleCentered(scr) {
        if (!plugin) return;
        root._updateSurfaceSizes(scr);
        if (root.surfacePatched && Shell.ShellRouter) {
            Shell.ShellRouter.toggle("calendar", "", scr || null);
            return;
        }
        plugin.popups.toggle("weather", _centerAnchor(scr));
    }

    function refreshWeather(force) {
        if (!plugin || !plugin.permissions.has("weather")) return;
        if (Shell.Weather && typeof Shell.Weather.refresh === "function") {
            Shell.Weather.refresh(Boolean(force));
        }
    }

    // Fallback interceptor if WindowRegistry bridge is unavailable
    Connections {
        target: Shell.DashboardController
        enabled: root.replaceBuiltin && !root.surfacePatched && root.plugin !== null

        function onIsVisibleChanged() {
            if (!Shell.DashboardController.isVisible || root._intercepting) return;
            root._intercepting = true;
            let scr = Shell.DashboardController.screen;
            let wasJustClosed = root.popupShown || (Date.now() - root.lastClosedAt) < 350;
            Shell.DashboardController.hide();
            root._intercepting = false;
            if (!wasJustClosed) {
                Qt.callLater(function() {
                    root.openCentered(scr);
                });
            }
        }
    }

    Ipc {
        function toggle() {
            root.toggleCentered(null);
        }

        function open() {
            root.openCentered(null);
        }

        function close() {
            root.closePopup();
        }

        function refresh() {
            root.refreshWeather(true);
        }
    }
}
