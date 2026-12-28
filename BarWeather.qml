import QtQuick
import qs as Shell
import qs.sdk
import qs.reusables

BarFace {
    id: root

    readonly property var main: plugin ? plugin.main : null
    readonly property var theme: plugin ? plugin.theme : Shell.ThemeBackend
    readonly property bool hasWeatherPerm: plugin ? plugin.permissions.has("weather") : false
    readonly property var weatherApi: (hasWeatherPerm && plugin) ? plugin.weather : null
    readonly property var weatherData: weatherApi ? weatherApi.data : null

    readonly property bool isWeatherLoading: !isPreview && hasWeatherPerm && (Shell.Weather.isLoading || (weatherApi ? !weatherApi.ready : false))
    readonly property bool showIcon: main ? main.showBarIcon : true

    readonly property string weatherIcon: {
        if (isPreview) return "󰖕";
        if (!hasWeatherPerm) return "󰖐";
        return weatherApi ? weatherApi.icon : "";
    }

    readonly property string weatherTemp: {
        if (isPreview) return isVertical ? "22°" : "22°C";
        if (!hasWeatherPerm) return "--°";
        let formatted = weatherApi ? weatherApi.temperature : "--°";
        if (!isVertical) return formatted;
        let raw = (weatherData && weatherData.current_temp !== undefined && weatherData.current_temp !== "") ? String(weatherData.current_temp) : formatted;
        if (!raw || raw === "") return "--°";
        let intPart = raw.split(".")[0].replace(/[^\d-]/g, "");
        return (intPart !== "" ? intPart : "--") + "°";
    }

    readonly property color weatherHex: {
        if (isPreview) return theme.yellow;
        if (weatherData && weatherData.current_hex) return weatherData.current_hex;
        return theme.yellow;
    }

    readonly property string iconFont: (theme && theme.iconFont) ? theme.iconFont : "Iosevka Nerd Font"
    readonly property string uiFont: (theme && theme.fontFamily) ? theme.fontFamily : "sans-serif"

    padding: isVertical ? root.s(isCompact ? 10 : 12) : root.s(isCompact ? 12 : 14)

    tooltip: {
        if (isPreview || isWeatherLoading) return "";
        if (!hasWeatherPerm) return plugin ? plugin.t("no_weather", "No weather data") : "No weather data";
        if (!weatherData) return "";
        if (weatherData.offline === true) return plugin ? plugin.t("offline", "Offline") : "Offline";
        let parts = [];
        let city = (plugin && plugin.location && plugin.location.city) ? plugin.location.city : (weatherData.city || "");
        if (city !== "") parts.push(city);
        let desc = (weatherData.forecast && weatherData.forecast[0] && weatherData.forecast[0].desc) ? weatherData.forecast[0].desc : (weatherApi ? weatherApi.condition : "");
        if (desc !== "") parts.push(desc);
        let feels = (weatherData.forecast && weatherData.forecast[0] && weatherData.forecast[0].feels_like !== undefined) ? weatherData.forecast[0].feels_like : "";
        if (feels !== "") parts.push((plugin ? plugin.t("feels_like_tip", "Feels like") : "Feels like") + " " + feels + "°");
        return parts.join(" · ");
    }

    onClicked: {
        if (main) main.toggleCentered(barWindow ? barWindow.screen : null);
        else root.togglePopup("weather");
    }

    onRightClicked: {
        if (!isPreview && hasWeatherPerm && main) main.refreshWeather(true);
    }

    AxisFlow {
        id: weatherLayout
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: root.isVertical ? root.s(root.isCompact ? 2 : 3) : root.s(root.isCompact ? 6 : 8)

        LoaderIcon {
            width: root.isVertical ? root.s(root.isCompact ? 18 : 20) : root.s(root.isCompact ? 20 : 22)
            height: width
            accentColor: root.theme.mauve
            running: root.isWeatherLoading
            visible: root.isWeatherLoading
        }

        Text {
            text: root.weatherIcon
            font.family: root.iconFont
            font.pixelSize: root.isVertical ? root.s(root.isCompact ? 16 : 18) : root.s(root.isCompact ? 18 : 20)
            color: Qt.tint(root.weatherHex, Qt.rgba(root.theme.mauve.r, root.theme.mauve.g, root.theme.mauve.b, root.isCompact ? 0.3 : 0.4))
            visible: root.showIcon && !root.isWeatherLoading && root.weatherIcon !== ""
        }

        Text {
            text: root.weatherTemp
            font.family: root.uiFont
            font.pixelSize: root.isVertical ? root.s(root.isCompact ? 11 : 12) : root.s(root.isCompact ? 14 : 15)
            font.weight: Font.Black
            color: root.isCompact ? Qt.lighter(root.theme.peach, 1.1) : root.theme.peach
            visible: !root.isWeatherLoading
        }
    }
}
