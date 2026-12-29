import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import qs as Shell
import qs.sdk
import qs.reusables

Popup {
    id: window
    focus: true

    readonly property var ctx: plugin ? plugin : Shell.PluginManager.contextFor("chelovek231.classic-weather")

    readonly property real baseScale: ctx ? ctx.s(1) : Shell.Scaler.s(1)
    readonly property var activeScreen: {
        let mw = Shell.ShellRouter ? Shell.ShellRouter.masterWindow : null;
        return (mw && mw.screen) ? mw.screen : null;
    }
    readonly property real screenW: (activeScreen && activeScreen.width > 0) ? activeScreen.width : (Screen.width > 0 ? Screen.width : 1920)
    readonly property real screenH: (activeScreen && activeScreen.height > 0) ? activeScreen.height : (Screen.height > 0 ? Screen.height : 1080)
    readonly property real fitScale: {
        let bs = baseScale > 0 ? baseScale : 1.0;
        let maxW = Math.max(640 * bs, screenW - 32 * bs);
        let maxH = Math.max(260 * bs, screenH - 80 * bs);
        return Math.max(0.5, Math.min(1.0, maxW / (1360 * bs), maxH / (510 * bs)));
    }

    function s(val) {
        return val * baseScale * fitScale;
    }

    onFitScaleChanged: orbitCanvas.requestPaint()

    function tr(key, fallback) {
        return ctx ? ctx.t(key, fallback) : (fallback !== undefined ? fallback : key);
    }

    readonly property var main: ctx ? ctx.main : null
    readonly property var theme: ctx ? ctx.theme : Shell.ThemeBackend
    readonly property bool liquidGlass: Shell.ThemeBackend ? Boolean(Shell.ThemeBackend.liquidGlass) : false
    readonly property real panelOpacity: (Shell.ThemeBackend && Shell.ThemeBackend.elementOpacity !== undefined) ? Shell.ThemeBackend.elementOpacity : 1.0
    readonly property bool animEnabled: main ? main.animateOrbit : true

    readonly property string uiFont: theme && theme.fontFamily ? theme.fontFamily : "sans-serif"
    readonly property string iconFont: theme && theme.iconFont ? theme.iconFont : uiFont
    readonly property real cornerRadius: theme ? theme.borderRadius : window.s(12)

    property real targetMasterHeight: window.s(510)
    property real targetMasterWidth: window.s(1360)
    implicitWidth: targetMasterWidth
    implicitHeight: targetMasterHeight

    Binding {
        target: window.main
        property: "popupShown"
        value: window.visible
        when: window.main !== null
    }

    Timer {
        id: focusTimer
        interval: 50
        repeat: false
        onTriggered: window.forceActiveFocus()
    }

    Shortcut {
        sequence: "Left"
        enabled: window.visible
        onActivated: {
            if (calHover.hovered) {
                window.setMonthOffset(window.targetMonthOffset - 1);
            } else {
                window.setWeatherView(window.targetWeatherView - 1);
            }
        }
    }

    Shortcut {
        sequence: "Right"
        enabled: window.visible
        onActivated: {
            if (calHover.hovered) {
                window.setMonthOffset(window.targetMonthOffset + 1);
            } else {
                window.setWeatherView(window.targetWeatherView + 1);
            }
        }
    }

    readonly property color base: theme.base
    readonly property color mantle: theme.mantle
    readonly property color crust: theme.crust
    readonly property color text: theme.text
    readonly property color subtext1: theme.subtext1
    readonly property color subtext0: theme.subtext0
    readonly property color overlay2: theme.overlay2
    readonly property color overlay1: theme.overlay1
    readonly property color overlay0: theme.overlay0
    readonly property color surface2: theme.surface2
    readonly property color surface1: theme.surface1
    readonly property color surface0: theme.surface0

    readonly property color mauve: theme.mauve
    readonly property color pink: theme.pink
    readonly property color blue: theme.blue
    readonly property color sapphire: theme.sapphire
    readonly property color peach: theme.peach
    readonly property color yellow: theme.yellow
    readonly property color teal: theme.teal
    readonly property color green: theme.green
    readonly property color red: theme.red

    readonly property color timeColor: {
        let h = window.currentTime.getHours();
        if (h >= 5 && h < 12) return window.peach;
        if (h >= 12 && h < 17) return window.sapphire;
        if (h >= 17 && h < 21) return window.mauve;
        return window.blue;
    }

    readonly property color timeAccent: {
        let h = window.currentTime.getHours();
        if (h >= 5 && h < 12) return window.yellow;
        if (h >= 12 && h < 17) return window.teal;
        if (h >= 17 && h < 21) return window.pink;
        return window.mauve;
    }

    readonly property color textAccent: Qt.tint(window.timeAccent, Qt.alpha(window.text, 0.35))

    onTextAccentChanged: orbitCanvas.requestPaint()

    property bool startupComplete: false
    property real introMain: 0
    property real introAmbient: 0
    property real introClock: 0
    property real introCalendar: 0
    property real introWeather: 0
    property var exitCallback: null

    function finishExit() {
        let cb = window.exitCallback;
        window.exitCallback = null;
        if (cb) cb();
    }

    function startExit(done) {
        if (window.main) window.main.noteClosing();
        introAnim.stop();
        window.exitCallback = done;
        if (!window.visible) {
            window.finishExit();
            return;
        }
        exitAnim.restart();
    }

    function resetAndPlayIntro() {
        exitAnim.stop();
        startupComplete = false;
        introMain = 0;
        introAmbient = 0;
        introClock = 0;
        introCalendar = 0;
        introWeather = 0;
        transitionSpin = 0.0;
        transitionScale = 1.0;
        weatherContentOpacity = 1.0;
        weatherContentOffset = 0.0;
        calendarContentOpacity = 1.0;
        calendarContentOffset = 0.0;
        introAnim.restart();
    }

    property double _lastWeatherRefresh: 0
    property bool _orbitPainted: false
    property string _calGridKey: ""

    onVisibleChanged: {
        if (visible) {
            forceActiveFocus();
            focusTimer.restart();
            window.currentTime = new Date();
            updateCalendarGrid();
            let now = Date.now();
            if (window.main && (now - window._lastWeatherRefresh > 15000)) {
                window._lastWeatherRefresh = now;
                window.main.refreshWeather(false);
            }
            if (!window._orbitPainted) {
                window._orbitPainted = true;
                orbitCanvas.requestPaint();
            }
            resetAndPlayIntro();
        } else {
            focusTimer.stop();
            if (window.main) window.main.noteClosing();
            introAnim.stop();
            exitAnim.stop();
            weatherTransitionAnim.stop();
            calendarTransitionAnim.stop();
            startupComplete = false;
            introMain = 0;
            introAmbient = 0;
            introClock = 0;
            introCalendar = 0;
            introWeather = 0;
            transitionSpin = 0.0;
            transitionScale = 1.0;
            weatherContentOpacity = 1.0;
            weatherContentOffset = 0.0;
            calendarContentOpacity = 1.0;
            calendarContentOffset = 0.0;
        }
    }

    SequentialAnimation {
        id: introAnim
        running: false

        ParallelAnimation {
            NumberAnimation { target: window; property: "introMain"; from: 0; to: 1.0; duration: 800; easing.type: Easing.OutQuart }

            SequentialAnimation {
                PauseAnimation { duration: 150 }
                NumberAnimation { target: window; property: "introAmbient"; from: 0; to: 1.0; duration: 1000; easing.type: Easing.OutSine }
            }

            SequentialAnimation {
                PauseAnimation { duration: 250 }
                NumberAnimation { target: window; property: "introClock"; from: 0; to: 1.0; duration: 900; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
            }

            SequentialAnimation {
                PauseAnimation { duration: 350 }
                NumberAnimation { target: window; property: "introCalendar"; from: 0; to: 1.0; duration: 850; easing.type: Easing.OutQuint }
            }

            SequentialAnimation {
                PauseAnimation { duration: 400 }
                NumberAnimation { target: window; property: "introWeather"; from: 0; to: 1.0; duration: 850; easing.type: Easing.OutQuint }
            }
        }
        ScriptAction {
            script: {
                window.startupComplete = true;
                if (typeof bgBlur !== "undefined" && bgBlur && typeof bgBlur.pokeTrack === "function") {
                    bgBlur.pokeTrack();
                }
            }
        }
    }

    SequentialAnimation {
        id: exitAnim
        running: false

        ParallelAnimation {
            NumberAnimation { target: window; property: "introMain"; to: 0; duration: 220; easing.type: Easing.InQuart }
            NumberAnimation { target: window; property: "introAmbient"; to: 0; duration: 140; easing.type: Easing.InQuart }
            NumberAnimation { target: window; property: "introClock"; to: 0; duration: 170; easing.type: Easing.InQuart }
            NumberAnimation { target: window; property: "introCalendar"; to: 0; duration: 190; easing.type: Easing.InQuart }
            NumberAnimation { target: window; property: "introWeather"; to: 0; duration: 190; easing.type: Easing.InQuart }
        }
        ScriptAction { script: window.finishExit() }
    }

    property real globalOrbitOffset: 0
    NumberAnimation on globalOrbitOffset {
        from: 0; to: -360; duration: 60000; loops: Animation.Infinite; running: window.visible && window.animEnabled
    }

    property real globalOscPhase: 0
    NumberAnimation on globalOscPhase {
        from: 0; to: Math.PI * 2; duration: 9000; loops: Animation.Infinite; running: window.visible && window.animEnabled
    }

    property var currentTime: new Date()

    property real secondPulse: 1.0
    NumberAnimation on secondPulse {
        id: pulseReset
        to: 1.0; duration: 600; easing.type: Easing.OutQuint; running: false
    }

    Timer {
        interval: 1000; running: window.visible; repeat: true
        onTriggered: {
            window.currentTime = new Date();
            window.secondPulse = 1.02;
            pulseReset.start();

            if (window.currentTime.getHours() === 0 && window.currentTime.getMinutes() === 0 && window.currentTime.getSeconds() === 0) {
                updateCalendarGrid();
            }
        }
    }

    readonly property bool hasWeatherPerm: ctx ? ctx.permissions.has("weather") : false
    readonly property var weatherData: (hasWeatherPerm && ctx && ctx.weather && ctx.weather.data) ? ctx.weather.data : null
    readonly property var forecastList: (weatherData && Array.isArray(weatherData.forecast)) ? weatherData.forecast : []
    readonly property bool isOffline: Boolean(weatherData && weatherData.offline === true)
    readonly property string unitSym: (weatherData && weatherData.unit_sym) ? String(weatherData.unit_sym) : "°C"
    readonly property string weatherUnit: (weatherData && weatherData.unit) ? String(weatherData.unit) : "metric"
    readonly property string cityName: {
        if (ctx && ctx.location && ctx.location.city && ctx.location.city !== "") {
            return String(ctx.location.city);
        }
        if (weatherData && weatherData.city) return String(weatherData.city);
        return "";
    }

    property int weatherView: 0
    readonly property var activeForecast: (weatherView >= 0 && weatherView < forecastList.length) ? forecastList[weatherView] : null
    readonly property var targetForecast: (targetWeatherView >= 0 && targetWeatherView < forecastList.length) ? forecastList[targetWeatherView] : null

    property color activeWeatherHex: {
        if (!window.weatherData || window.isOffline) return window.mauve;
        if (window.weatherView === 0 && window.weatherData.current_hex) return window.weatherData.current_hex;
        if (window.activeForecast && window.activeForecast.hex) return window.activeForecast.hex;
        return window.mauve;
    }

    property int targetWeatherView: 0
    property real weatherContentOpacity: 1.0
    property real weatherContentOffset: 0.0
    property int weatherAnimDirection: 1

    property real transitionSpin: 0.0
    property real transitionScale: 1.0

    readonly property bool hasTemp: {
        if (!window.weatherData || window.isOffline) return false;
        if (window.targetWeatherView === 0 && window.weatherData.current_temp !== undefined && window.weatherData.current_temp !== "") {
            return !isNaN(Number(window.weatherData.current_temp));
        }
        if (window.targetForecast && window.targetForecast.max !== undefined && window.targetForecast.max !== "") {
            return !isNaN(Number(window.targetForecast.max));
        }
        return false;
    }

    property real targetTemp: {
        if (!window.hasTemp) return 0;
        if (window.targetWeatherView === 0 && window.weatherData.current_temp !== undefined) {
            return Number(window.weatherData.current_temp);
        }
        if (window.targetForecast) {
            return Number(window.targetForecast.max);
        }
        return 0;
    }

    property real displayedTemp: targetTemp

    Behavior on displayedTemp {
        enabled: window.visible
        NumberAnimation {
            id: tempAnim
            duration: 800
            easing.type: Easing.OutQuart
        }
    }

    property bool isTempAnimating: tempAnim.running
    property color tempGlowColor: {
        if (!isTempAnimating || !window.startupComplete) return window.text;
        if (window.targetTemp > window.displayedTemp) return window.red;
        if (window.targetTemp < window.displayedTemp) return window.blue;
        return window.text;
    }

    SequentialAnimation {
        id: weatherTransitionAnim
        ParallelAnimation {
            NumberAnimation { target: window; property: "weatherContentOpacity"; to: 0.0; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "weatherContentOffset"; to: -window.s(40) * weatherAnimDirection; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "transitionSpin"; to: 180 * weatherAnimDirection; duration: 300; easing.type: Easing.InBack }
            NumberAnimation { target: window; property: "transitionScale"; to: 0.8; duration: 300; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                window.weatherView = window.targetWeatherView;
                window.weatherContentOffset = window.s(40) * weatherAnimDirection;
                window.transitionSpin = -180 * weatherAnimDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: window; property: "weatherContentOpacity"; to: 1.0; duration: 450; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "weatherContentOffset"; to: 0.0; duration: 450; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "transitionSpin"; to: 0.0; duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            NumberAnimation { target: window; property: "transitionScale"; to: 1.0; duration: 500; easing.type: Easing.OutBack }
        }
    }

    function setWeatherView(idx) {
        let maxIdx = Math.min(4, window.forecastList.length - 1);
        if (idx < 0 || idx > maxIdx || !window.weatherData) return;
        if (idx === window.targetWeatherView) return;

        if (weatherTransitionAnim.running) {
            weatherTransitionAnim.stop();
            window.weatherView = window.targetWeatherView;
            window.transitionSpin = 0.0;
            window.transitionScale = 1.0;
            window.weatherContentOpacity = 1.0;
            window.weatherContentOffset = 0.0;
        }

        window.weatherAnimDirection = idx > window.weatherView ? 1 : -1;
        window.targetWeatherView = idx;
        weatherTransitionAnim.start();
    }

    property int activeHourIndex: {
        if (window.weatherView !== 0 || window.forecastList.length === 0 || !window.forecastList[0].hourly) return -1;

        let ch = window.currentTime.getHours();
        let hrArr = window.forecastList[0].hourly.slice(0, 8);
        let bestIdx = -1;
        let minDiff = 999;

        for (let i = 0; i < hrArr.length; i++) {
            let timeStr = String(hrArr[i].time || "00:00");
            let parts = timeStr.trim().split(" ");
            let clockPart = parts.length > 1 && parts[0].indexOf("-") !== -1 ? parts[1] : parts[0];
            let h = parseInt(clockPart.split(":")[0], 10);
            if (isNaN(h)) h = 0;
            let diff = Math.abs(h - ch);
            if (diff < minDiff) {
                minDiff = diff;
                bestIdx = i;
            }
        }
        return bestIdx !== -1 ? bestIdx : 0;
    }

    property real centerOffset: 0
    property int monthOffset: 0
    property int targetMonthOffset: 0
    property string targetMonthName: ""
    ListModel { id: calendarModel }

    property real calendarContentOpacity: 1.0
    property real calendarContentOffset: 0.0
    property int calendarAnimDirection: 1

    SequentialAnimation {
        id: calendarTransitionAnim
        ParallelAnimation {
            NumberAnimation { target: window; property: "calendarContentOpacity"; to: 0.0; duration: 200; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "calendarContentOffset"; to: -window.s(20) * calendarAnimDirection; duration: 200; easing.type: Easing.InSine }
        }
        ScriptAction {
            script: {
                window.monthOffset = window.targetMonthOffset;
                window.calendarContentOffset = window.s(20) * calendarAnimDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: window; property: "calendarContentOpacity"; to: 1.0; duration: 350; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "calendarContentOffset"; to: 0.0; duration: 350; easing.type: Easing.OutQuart }
        }
    }

    function setMonthOffset(newOffset) {
        if (newOffset === window.targetMonthOffset) return;

        if (calendarTransitionAnim.running) {
            calendarTransitionAnim.stop();
            window.monthOffset = window.targetMonthOffset;
            window.calendarContentOpacity = 1.0;
            window.calendarContentOffset = 0.0;
        }

        window.calendarAnimDirection = newOffset > window.targetMonthOffset ? 1 : -1;
        window.targetMonthOffset = newOffset;
        calendarTransitionAnim.start();
    }

    function updateCalendarGrid() {
        let d = new Date(window.currentTime.getTime());
        d.setDate(1);
        d.setMonth(d.getMonth() + window.monthOffset);

        let targetMonth = d.getMonth();
        let targetYear = d.getFullYear();

        let actualToday = new Date();
        let isRealCurrentMonth = (actualToday.getMonth() === targetMonth && actualToday.getFullYear() === targetYear);
        let todayDate = actualToday.getDate();

        let gridKey = targetYear + "-" + targetMonth + "-" + (isRealCurrentMonth ? todayDate : 0) + "-" + Shell.I18n.qtLocaleName;
        if (gridKey === window._calGridKey && calendarModel.count > 0) return;
        window._calGridKey = gridKey;

        let monthLoc = Qt.locale(Shell.I18n.qtLocaleName);
        let monthName = monthLoc.standaloneMonthName(d.getMonth(), Locale.LongFormat);
        window.targetMonthName = monthName.charAt(0).toUpperCase() + monthName.slice(1) + " " + d.getFullYear();

        let firstDay = new Date(targetYear, targetMonth, 1).getDay();
        firstDay = (firstDay === 0) ? 6 : firstDay - 1;

        let daysInMonth = new Date(targetYear, targetMonth + 1, 0).getDate();
        let daysInPrevMonth = new Date(targetYear, targetMonth, 0).getDate();

        calendarModel.clear();

        for (let i = firstDay - 1; i >= 0; i--) {
            calendarModel.append({ dayNum: (daysInPrevMonth - i).toString(), isCurrentMonth: false, isToday: false });
        }
        for (let i = 1; i <= daysInMonth; i++) {
            calendarModel.append({ dayNum: i.toString(), isCurrentMonth: true, isToday: (isRealCurrentMonth && i === todayDate) });
        }
        let remaining = 42 - calendarModel.count;
        for (let i = 1; i <= remaining; i++) {
            calendarModel.append({ dayNum: i.toString(), isCurrentMonth: false, isToday: false });
        }
    }

    onMonthOffsetChanged: updateCalendarGrid()

    Connections {
        target: Shell.I18n
        function onLanguageChanged() {
            window.updateCalendarGrid();
        }
    }

    Component.onCompleted: {
        updateCalendarGrid();
        if (visible) {
            forceActiveFocus();
            focusTimer.restart();
            if (window.main) window.main.refreshWeather(false);
            resetAndPlayIntro();
        }
    }

    Item {
        anchors.fill: parent
        scale: 0.95 + (0.05 * introMain)
        opacity: introMain

        Rectangle {
            id: innerBg
            anchors.fill: parent
            radius: window.cornerRadius
            color: Qt.alpha(window.base, window.panelOpacity)
            border.color: window.surface0
            border.width: (window.liquidGlass || window.panelOpacity < 0.999) ? 0 : 1
            readonly property Item glassBackdropItem: bgBlur

            WallpaperBlur {
                id: bgBlur
                z: -1
                anchors.fill: parent
                radius: parent.radius
                surfaceEnabled: window.visible
            }

            // Clipped ambient glows (only active when solid opaque so blur/glass stays crisp)
            Item {
                anchors.fill: parent
                clip: true
                visible: !window.liquidGlass && window.panelOpacity >= 0.999

            Rectangle {
                width: parent.width * 0.5; height: width; radius: width / 2
                x: parent.width * 0.75 - width / 2
                y: parent.height * 0.3 - height / 2
                opacity: 0.012 * window.introAmbient
                color: window.activeWeatherHex
                Behavior on color { ColorAnimation { duration: 1000 } }

                transform: Translate {
                    SequentialAnimation on x {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled && !window.liquidGlass && window.panelOpacity >= 0.999
                        NumberAnimation { from: window.s(350); to: -window.s(350); duration: 30000; easing.type: Easing.InOutSine }
                        NumberAnimation { from: -window.s(350); to: window.s(350); duration: 30000; easing.type: Easing.InOutSine }
                    }
                    SequentialAnimation on y {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled && !window.liquidGlass && window.panelOpacity >= 0.999
                        NumberAnimation { from: 0; to: window.s(200); duration: 15000; easing.type: Easing.OutSine }
                        NumberAnimation { from: window.s(200); to: -window.s(200); duration: 30000; easing.type: Easing.InOutSine }
                        NumberAnimation { from: -window.s(200); to: 0; duration: 15000; easing.type: Easing.InSine }
                    }
                }
            }

            Rectangle {
                width: parent.width * 0.6; height: width; radius: width / 2
                x: parent.width * 0.25 - width / 2
                y: parent.height * 0.7 - height / 2
                opacity: 0.01 * window.introAmbient
                color: window.timeColor
                Behavior on color { ColorAnimation { duration: 1000 } }

                transform: Translate {
                    SequentialAnimation on x {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled && !window.liquidGlass && window.panelOpacity >= 0.999
                        NumberAnimation { from: 0; to: -window.s(300); duration: 18750; easing.type: Easing.OutSine }
                        NumberAnimation { from: -window.s(300); to: window.s(300); duration: 37500; easing.type: Easing.InOutSine }
                        NumberAnimation { from: window.s(300); to: 0; duration: 18750; easing.type: Easing.InSine }
                    }
                    SequentialAnimation on y {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled && !window.liquidGlass && window.panelOpacity >= 0.999
                        NumberAnimation { from: -window.s(250); to: window.s(250); duration: 37500; easing.type: Easing.InOutSine }
                        NumberAnimation { from: window.s(250); to: -window.s(250); duration: 37500; easing.type: Easing.InOutSine }
                    }
                }
            }

            Rectangle {
                width: parent.width * 0.45; height: width; radius: width / 2
                x: parent.width * 0.5 - width / 2
                y: parent.height * 0.5 - height / 2
                opacity: 0.007 * window.introAmbient
                color: window.timeAccent
                Behavior on color { ColorAnimation { duration: 1000 } }

                transform: Translate {
                    SequentialAnimation on x {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled && !window.liquidGlass && window.panelOpacity >= 0.999
                        NumberAnimation { from: window.s(400); to: -window.s(400); duration: 25000; easing.type: Easing.InOutSine }
                        NumberAnimation { from: -window.s(400); to: window.s(400); duration: 25000; easing.type: Easing.InOutSine }
                    }
                    SequentialAnimation on y {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled && !window.liquidGlass && window.panelOpacity >= 0.999
                        NumberAnimation { from: 0; to: -window.s(350); duration: 12500; easing.type: Easing.OutSine }
                        NumberAnimation { from: -window.s(350); to: window.s(350); duration: 25000; easing.type: Easing.InOutSine }
                        NumberAnimation { from: window.s(350); to: 0; duration: 12500; easing.type: Easing.InSine }
                    }
                }
            }
            }

            Item {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: window.centerOffset
                z: 0
                opacity: window.introAmbient * window.weatherContentOpacity

                Text {
                    id: parallaxIcon
                    anchors.centerIn: parent
                    text: {
                        if (!window.weatherData || window.isOffline) return "";
                        if (window.weatherView === 0 && window.weatherData.current_icon) return window.weatherData.current_icon;
                        if (window.activeForecast && window.activeForecast.icon) return window.activeForecast.icon;
                        return "";
                    }
                    font.family: window.iconFont
                    font.pixelSize: window.s(520)
                    color: window.activeWeatherHex
                    Behavior on color { ColorAnimation { duration: 1500 } }

                    opacity: 0.015
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled
                        NumberAnimation { from: 0.015; to: 0.018; duration: 5625; easing.type: Easing.OutSine }
                        NumberAnimation { from: 0.018; to: 0.012; duration: 11250; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.012; to: 0.015; duration: 5625; easing.type: Easing.InSine }
                    }

                    transform: [
                        Translate {
                            SequentialAnimation on y {
                                loops: Animation.Infinite
                                running: window.visible && window.animEnabled
                                NumberAnimation { to: -window.s(8); duration: 6000; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0; duration: 6000; easing.type: Easing.InOutSine }
                            }
                        },
                        Translate { x: window.weatherContentOffset * 2 }
                    ]
                }
            }

            Item {
                id: centralHub
                anchors.centerIn: parent
                anchors.verticalCenterOffset: window.centerOffset
                width: window.s(1)
                height: window.s(1)
                z: 5

                opacity: introClock
                scale: 0.85 + (0.15 * introClock)

                transform: [
                    Translate { y: window.s(25) * (1.0 - introClock) },
                    Translate {
                        SequentialAnimation on y {
                            loops: Animation.Infinite
                            running: window.visible && window.animEnabled
                            NumberAnimation { to: -window.s(6); duration: 4500; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0; duration: 4500; easing.type: Easing.InOutSine }
                        }
                    },
                    Rotation {
                        axis { x: 1; y: 0; z: 0 }
                        SequentialAnimation on angle {
                            loops: Animation.Infinite
                            running: window.visible && window.animEnabled
                            NumberAnimation { to: 1.5; duration: 4800; easing.type: Easing.InOutSine }
                            NumberAnimation { to: -1.5; duration: 4800; easing.type: Easing.InOutSine }
                        }
                    },
                    Rotation {
                        axis { x: 0; y: 1; z: 0 }
                        SequentialAnimation on angle {
                            loops: Animation.Infinite
                            running: window.visible && window.animEnabled
                            NumberAnimation { to: 1.2; duration: 5500; easing.type: Easing.InOutSine }
                            NumberAnimation { to: -1.2; duration: 5500; easing.type: Easing.InOutSine }
                        }
                    },
                    Rotation {
                        axis { x: 0; y: 0; z: 1 }
                        SequentialAnimation on angle {
                            loops: Animation.Infinite
                            running: window.visible && window.animEnabled
                            NumberAnimation { to: 0.8; duration: 6200; easing.type: Easing.InOutSine }
                            NumberAnimation { to: -0.8; duration: 6200; easing.type: Easing.InOutSine }
                        }
                    }
                ]

                Canvas {
                    id: orbitCanvas
                    z: -10
                    anchors.centerIn: parent
                    width: window.s(680)
                    height: window.s(320)
                    opacity: 0.35

                    SequentialAnimation on scale {
                        loops: Animation.Infinite
                        running: window.visible && window.animEnabled
                        NumberAnimation { to: 1.012; duration: 4000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 4000; easing.type: Easing.InOutSine }
                    }

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        var currentRx = window.s(268);
                        var currentRy = window.s(124);
                        for (var i = 0; i <= Math.PI * 2; i += 0.05) {
                            var xx = width / 2 + Math.cos(i) * currentRx;
                            var yy = height / 2 + Math.sin(i) * currentRy;
                            if (i === 0) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy);
                        }
                        ctx.strokeStyle = Qt.alpha(window.textAccent, 0.45);
                        ctx.lineWidth = Math.max(1, window.s(2));
                        ctx.lineCap = "round";
                        ctx.setLineDash([window.s(4), window.s(12)]);
                        ctx.stroke();
                    }
                    Behavior on opacity { NumberAnimation { duration: 1500 } }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 0
                    z: 0
                    scale: 0.98 + (0.02 * window.secondPulse)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Shell.DateTime.time
                        font.family: window.uiFont
                        font.weight: Font.Black
                        font.pixelSize: {
                            let baseSize = window.s(84);
                            let len = (Shell.DateTime.time || "").length;
                            if (len <= 5) return baseSize;
                            let scaleFactor = Math.min(1.0, Math.pow(5 / len, 0.7));
                            return Math.round(Math.max(window.s(36), baseSize * scaleFactor));
                        }
                        color: window.text
                        style: Text.Outline
                        styleColor: Qt.alpha(window.crust, 0.4)
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Shell.DateTime.fullDate
                        font.family: window.uiFont
                        font.weight: Font.Bold
                        font.pixelSize: window.s(16)
                        color: window.subtext0
                        opacity: 0.9
                    }
                }

                Item {
                    anchors.fill: parent
                    opacity: window.weatherContentOpacity
                    scale: window.transitionScale
                    transform: Translate { x: window.weatherContentOffset * 1.5 }

                    Repeater {
                        id: hourRepeater
                        model: (!window.isOffline && window.activeForecast && window.activeForecast.hourly) ? window.activeForecast.hourly.slice(0, 8) : []

                        delegate: Item {
                            required property var modelData
                            required property int index

                            property int mCount: hourRepeater.count
                            property bool isToday: window.weatherView === 0
                            property bool isHighlighted: isToday && index === window.activeHourIndex

                            property real rx: window.s(268) * orbitCanvas.scale
                            property real ry: window.s(124) * orbitCanvas.scale

                            property int relIdx: isToday ? (index - window.activeHourIndex) : index
                            property real targetAngleDeg: isToday ? (65 + (relIdx * 30)) : (index * (360 / Math.max(1, mCount)))
                            property real orbitOffset: isToday ? 0 : window.globalOrbitOffset
                            property real osc: (isToday && window.animEnabled) ? (Math.sin(window.globalOscPhase + index) * 2.5) : 0
                            property real rad: (targetAngleDeg + orbitOffset + osc + window.transitionSpin) * (Math.PI / 180)

                            property real depthFactor: (Math.sin(rad) + 1.0) / 2.0

                            x: Math.cos(rad) * rx - width / 2
                            y: Math.sin(rad) * ry - height / 2
                            z: isHighlighted ? (Math.sin(rad) * window.s(100) + 10) : (Math.sin(rad) * window.s(100))

                            property real baseScale: isHighlighted ? (0.80 + 0.55 * depthFactor) : (0.68 + 0.42 * depthFactor)
                            property real hoverScale: hrMa.containsMouse && !isHighlighted ? 1.04 : 1.0
                            Behavior on hoverScale { NumberAnimation { duration: 150 } }

                            scale: baseScale * hoverScale

                            opacity: isHighlighted ? (0.75 + 0.25 * depthFactor) : (0.55 + 0.45 * depthFactor)

                            width: window.s(52)
                            height: window.s(86)

                            Rectangle {
                                id: hourPillRect
                                readonly property bool glassActive: hourGlassLoader.item !== null && hourGlassLoader.item.active
                                anchors.fill: parent
                                radius: Math.min(window.s(26), window.cornerRadius * 1.75)
                                color: glassActive ? "transparent" : (isHighlighted ? window.textAccent : (hrMa.containsMouse ? Qt.lighter(window.surface0, 1.12) : window.surface0))
                                border.color: isHighlighted ? Qt.lighter(window.textAccent, 1.1) : (hrMa.containsMouse ? Qt.alpha(window.surface2, 0.9) : Qt.alpha(window.surface1, 0.6))
                                border.width: glassActive ? 0 : 1

                                Behavior on color { ColorAnimation { duration: 180 } }
                                Behavior on border.color { ColorAnimation { duration: 180 } }

                                Loader {
                                    id: hourGlassLoader
                                    anchors.fill: parent
                                    active: window.liquidGlass
                                    sourceComponent: Component {
                                        GlassFill {
                                            anchors.fill: parent
                                            radius: hourPillRect.radius
                                            tintColor: isHighlighted ? window.textAccent : window.surface0
                                            tintAmount: isHighlighted ? 0.52 : 0.25
                                            press: hrMa.pressed ? 0.7 : (hrMa.containsMouse ? 0.25 : 0)
                                        }
                                    }
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(3)

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData ? modelData.time : ""
                                        font.family: window.uiFont
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(11.5)
                                        color: (isHighlighted && !hourPillRect.glassActive) ? window.base : ((hrMa.containsMouse || isHighlighted) ? window.text : window.overlay1)
                                        Behavior on color { ColorAnimation { duration: 180 } }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData ? (modelData.icon || (window.activeForecast ? window.activeForecast.icon : "")) : ""
                                        font.family: window.iconFont
                                        font.pixelSize: window.s(16.5)
                                        color: (isHighlighted && !hourPillRect.glassActive) ? window.base : (modelData ? (modelData.hex || window.text) : window.text)
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData ? (modelData.temp + "°") : ""
                                        font.family: window.uiFont
                                        font.weight: Font.Black
                                        font.pixelSize: window.s(12.5)
                                        color: (isHighlighted && !hourPillRect.glassActive) ? window.base : window.text
                                    }
                                }
                            }
                            MouseArea { id: hrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }
            }

            Rectangle {
                id: calendarRect
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: window.s(40)
                width: window.s(310)
                height: window.s(350)
                color: calendarGlass.active ? "transparent" : Qt.alpha(window.surface0, 0.2)
                radius: window.cornerRadius
                border.color: Qt.alpha(window.surface1, 0.4)
                border.width: calendarGlass.active ? 0 : 1
                z: 10

                opacity: introCalendar
                transform: Translate { x: -window.s(40) * (1.0 - introCalendar) }

                GlassFill {
                    id: calendarGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: window.surface0
                    tintAmount: 0.25
                }

                HoverHandler { id: calHover }

                WheelHandler {
                    onWheel: function(event) {
                        if (event.angleDelta.y > 0) window.setMonthOffset(window.targetMonthOffset - 1);
                        else if (event.angleDelta.y < 0) window.setMonthOffset(window.targetMonthOffset + 1);
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.topMargin: window.s(12)
                    anchors.bottomMargin: window.s(12)
                    anchors.leftMargin: window.s(16)
                    anchors.rightMargin: window.s(16)
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: window.s(14)
                        layoutDirection: Shell.I18n.layoutDirection

                        IconButton {
                            Layout.preferredWidth: window.s(28)
                            Layout.preferredHeight: window.s(28)
                            size: window.s(28)
                            cornerRadius: window.s(8)
                            buttonIcon: "󰃭"
                            iconFontSize: window.s(14)
                            accentColor: window.surface0
                            textColor: window.text
                            opacity: window.targetMonthOffset !== 0 ? 1.0 : 0.0
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            onClicked: { if (window.targetMonthOffset !== 0) window.setMonthOffset(0) }
                        }

                        IconButton {
                            Layout.preferredWidth: window.s(28)
                            Layout.preferredHeight: window.s(28)
                            size: window.s(28)
                            cornerRadius: window.s(8)
                            buttonIcon: Shell.I18n.rtl ? "" : ""
                            iconFontSize: window.s(14)
                            accentColor: window.surface0
                            textColor: window.text
                            onClicked: window.setMonthOffset(window.targetMonthOffset - 1)
                        }

                        Text {
                            Layout.fillWidth: true
                            text: window.targetMonthName.toUpperCase()
                            font.family: window.uiFont
                            font.weight: Font.Black
                            font.pixelSize: window.s(14)
                            fontSizeMode: Text.Fit
                            minimumPixelSize: window.s(8)
                            color: window.text
                            horizontalAlignment: Text.AlignHCenter

                            opacity: window.calendarContentOpacity
                            transform: Translate { x: window.calendarContentOffset }
                        }

                        IconButton {
                            Layout.preferredWidth: window.s(28)
                            Layout.preferredHeight: window.s(28)
                            size: window.s(28)
                            cornerRadius: window.s(8)
                            buttonIcon: Shell.I18n.rtl ? "" : ""
                            iconFontSize: window.s(14)
                            accentColor: window.surface0
                            textColor: window.text
                            onClicked: window.setMonthOffset(window.targetMonthOffset + 1)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: window.s(4)
                        layoutDirection: Shell.I18n.layoutDirection

                        Repeater {
                            model: [
                                window.tr("days.mo", "Mo"),
                                window.tr("days.tu", "Tu"),
                                window.tr("days.we", "We"),
                                window.tr("days.th", "Th"),
                                window.tr("days.fr", "Fr"),
                                window.tr("days.sa", "Sa"),
                                window.tr("days.su", "Su")
                            ]
                            Text {
                                required property string modelData
                                Layout.fillWidth: true
                                text: modelData
                                font.family: window.uiFont
                                font.weight: Font.Black
                                font.pixelSize: window.s(11.5)
                                color: window.overlay0
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 7
                        rowSpacing: window.s(2)
                        columnSpacing: window.s(3)
                        layoutDirection: Shell.I18n.layoutDirection

                        opacity: window.calendarContentOpacity
                        transform: Translate { x: window.calendarContentOffset }

                        Repeater {
                            model: calendarModel
                            Rectangle {
                                id: dayCellRect
                                required property string dayNum
                                required property bool isCurrentMonth
                                required property bool isToday
                                readonly property bool glassActive: dayGlassLoader.item !== null && dayGlassLoader.item.active

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 1
                                radius: window.s(5)
                                color: glassActive ? "transparent" : (isToday ? window.textAccent : "transparent")

                                Loader {
                                    id: dayGlassLoader
                                    anchors.fill: parent
                                    active: window.liquidGlass && dayCellRect.isToday
                                    sourceComponent: Component {
                                        GlassFill {
                                            anchors.fill: parent
                                            radius: dayCellRect.radius
                                            tintColor: window.textAccent
                                            tintAmount: 0.65
                                        }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: dayNum
                                    font.family: window.uiFont
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(11.5)
                                    color: (isToday && !dayCellRect.glassActive) ? window.base : (isCurrentMonth ? window.text : window.subtext0)
                                }
                            }
                        }
                    }
                }
            }

            Item {
                id: weatherContainer
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: window.s(40)
                width: window.s(320)
                height: window.s(430)
                z: 10

                opacity: introWeather
                transform: Translate { x: window.s(40) * (1.0 - introWeather) }

                WheelHandler {
                    onWheel: function(event) {
                        if (event.angleDelta.y > 0) window.setWeatherView(window.targetWeatherView - 1);
                        else if (event.angleDelta.y < 0) window.setWeatherView(window.targetWeatherView + 1);
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: window.s(12)

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignRight | Qt.AlignTop
                        spacing: window.s(14)
                        layoutDirection: Shell.I18n.layoutDirection

                        IconButton {
                            Layout.preferredWidth: window.s(28)
                            Layout.preferredHeight: window.s(28)
                            size: window.s(28)
                            cornerRadius: window.s(8)
                            buttonIcon: Shell.I18n.rtl ? "" : ""
                            iconFontSize: window.s(12)
                            accentColor: window.surface0
                            textColor: isHoveredOrHighlighted ? window.textAccent : window.overlay1
                            enabled: window.targetWeatherView > 0
                            onClicked: window.setWeatherView(window.targetWeatherView - 1)
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (!window.hasWeatherPerm) return window.tr("no_weather", "No weather data").toUpperCase();
                                if (window.isOffline) return window.tr("offline", "Offline").toUpperCase();
                                if (window.activeForecast && window.activeForecast.day_full) return String(window.activeForecast.day_full).toUpperCase();
                                return window.tr("loading", "Loading...").toUpperCase();
                            }
                            font.family: window.uiFont
                            font.weight: Font.Black
                            font.pixelSize: window.s(15)
                            fontSizeMode: Text.Fit
                            minimumPixelSize: window.s(8)
                            color: window.text
                        }

                        IconButton {
                            Layout.preferredWidth: window.s(28)
                            Layout.preferredHeight: window.s(28)
                            size: window.s(28)
                            cornerRadius: window.s(8)
                            buttonIcon: Shell.I18n.rtl ? "" : ""
                            iconFontSize: window.s(12)
                            accentColor: window.surface0
                            textColor: isHoveredOrHighlighted ? window.textAccent : window.overlay1
                            enabled: window.targetWeatherView < Math.min(4, window.forecastList.length - 1)
                            onClicked: window.setWeatherView(window.targetWeatherView + 1)
                        }
                    }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignRight
                        spacing: 0

                        Text {
                            Layout.alignment: Qt.AlignRight
                            text: window.hasTemp ? (window.displayedTemp.toFixed(1) + window.unitSym) : "--°"
                            font.family: window.uiFont
                            font.weight: Font.Black
                            font.pixelSize: window.s(68)
                            color: window.tempGlowColor
                            style: Text.Outline
                            styleColor: window.isTempAnimating ? Qt.alpha(window.tempGlowColor, 0.5) : Qt.alpha(window.crust, 0.4)

                            Behavior on color { ColorAnimation { duration: 300 } }
                            Behavior on styleColor { ColorAnimation { duration: 300 } }
                        }

                        Text {
                            Layout.alignment: Qt.AlignRight
                            Layout.maximumWidth: window.s(320)
                            horizontalAlignment: Text.AlignRight
                            text: window.cityName
                            font.family: window.uiFont
                            font.weight: Font.Bold
                            font.pixelSize: window.s(14)
                            color: window.text
                            elide: Text.ElideRight
                            visible: text !== ""
                        }

                        Text {
                            Layout.alignment: Qt.AlignRight
                            Layout.maximumWidth: window.s(320)
                            Layout.topMargin: window.s(4)
                            horizontalAlignment: Text.AlignRight
                            text: {
                                if (window.isOffline) return window.tr("offline", "Offline");
                                if (window.activeForecast && window.activeForecast.desc) return String(window.activeForecast.desc);
                                return "";
                            }
                            font.family: window.uiFont
                            font.weight: Font.Medium
                            font.pixelSize: window.s(13)
                            wrapMode: Text.WordWrap
                            color: window.textAccent
                            Behavior on color { ColorAnimation { duration: 1000 } }

                            opacity: window.weatherContentOpacity
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    GridLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignBottom
                        columns: 2
                        rowSpacing: window.s(8)
                        columnSpacing: window.s(8)

                        Repeater {
                            model: 4

                            ClickButton {
                                required property int index

                                Layout.preferredWidth: window.s(128)
                                Layout.preferredHeight: window.s(42)
                                cornerRadius: window.s(9)
                                horizontalPadding: window.s(8)

                                readonly property var forecast: window.targetForecast

                                buttonIcon: index === 0 ? "" : index === 1 ? "" : index === 2 ? "" : ""
                                buttonText: (forecast && !window.isOffline) ? (
                                    index === 0 ? forecast.wind + " " + (window.weatherUnit === "imperial" ? "mph" : "km/h") :
                                    index === 1 ? forecast.humidity + "%" :
                                    index === 2 ? forecast.pop + "%" :
                                    forecast.feels_like + "°"
                                ) : "--"
                                subText: index === 0 ? window.tr("weather.wind", "Wind")
                                       : index === 1 ? window.tr("weather.humid", "Humid")
                                       : index === 2 ? window.tr("weather.rain", "Rain")
                                       : window.tr("weather.feels", "Feels")

                                iconFontSize: window.s(14)
                                textFontSize: window.s(11.5)

                                accentColor: window.surface0
                                textColor: isHoveredOrHighlighted ? window.textAccent : window.overlay0
                            }
                        }
                    }
                }
            }
        }
    }
}
