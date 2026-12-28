# Classic Weather for Serpantinum

Restores the classic orbital weather & calendar popup from older Serpantinum versions as a plugin for Serpantinum 2.8+.

## Features

- **Classic Orbital Popup** (`1360×510`):
  - 3D-tilting central clock hub with orbiting hourly forecast capsules and dashed elliptical orbit
  - Ambient animated background glow & giant parallax weather icon
  - Interactive monthly calendar with month switching and quick jump back to today
  - 5-day weather forecast with animated rolling temperature (red/blue delta glow), wind, humidity, precipitation probability, and feels-like cards
  - Keyboard navigation (`Left`/`Right` arrows switch calendar months when hovering the calendar or forecast days otherwise) and mouse wheel support
- **Built-in Replacement**: When *Replace built-in weather popup* is enabled (default), clicking the built-in bar clock/weather module or triggering `calendar` opens this classic popup instead
- **Classic Bar Module**: Optional bar weather pill matching the classic design (left-click opens popup, right-click refreshes weather)
- **IPC Commands**: `toggle`, `open`, `close`, `refresh`

## Installation

Install from the Serpantinum Marketplace, or via CLI:

```bash
serpantinum plugin install chelovek231.classic-weather
```

For local development:

```bash
serpantinum plugin link <folder>
```

## Attribution & License

The orbital calendar and weather popup in `WeatherPopup.qml` is adapted from [Serpantinum](https://github.com/ilyamiro/serpantinum)'s classic calendar popup. This plugin is licensed under the **GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)** — see [LICENSE](LICENSE).
