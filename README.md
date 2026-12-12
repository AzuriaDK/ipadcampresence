# CamPresence – Home Assistant kiosk with camera wake-up

A kiosk app for an always-on, wall-mounted iPad running **iOS 14–15** (built for an
iPad mini 4 on iOS 15.8, jailbroken, with TrollStore). It shows your Home Assistant dashboard
full-screen in a web view, so it works on iOS versions where the official Home Assistant
app (which needs iOS 16.4+) can't be installed.

When nobody is around, the screen turns off. When the front camera sees motion, it turns
straight back on – no lock screen, no swipe.

## Features

- **Full-screen Home Assistant dashboard** (WKWebView). The login is stored persistently. Self-signed HTTPS is optional.
- **Several dashboards** with automatic rotation. Rotation pauses while someone uses the screen.
- **Motion wake-up** using the front camera: about 5 fps at low resolution, luma-only frame differencing
  with brightness compensation. Sensitivity is adjustable, and there is a live camera preview and motion meter in the settings.
- **Screen off after X minutes without motion or touch**, using one of two methods:
  - *Backlight off*: turns off the backlight completely via BackBoardServices (needs TrollStore entitlements)
  - *Black + dim*: a black overlay at minimum brightness (works everywhere)
- **Wake on touch.** The first touch on a dark screen is swallowed, so you don't accidentally press a button on the dashboard.
- **Auto-reload & nightly reload** at a set interval or fixed night hour (e.g. 02:00 to keep WebKit RAM clean), auto-retry when Home Assistant can't be reached, and recovery if the web process crashes.
- **Night brightness schedule & auto-dim:** optional night hours (e.g. 22:00–07:00) with capped brightness so the screen doesn't blind you at night, plus optional room-light auto-dimming using the front camera's luma.
- **Hidden admin panel**: hold **three fingers on the screen for 2 seconds**. It opens automatically on first launch.
- **Optional admin password**, stored as a salted SHA-256 hash.
- **Languages:** English, Dansk, Deutsch (automatic or chosen manually).
- **Home Assistant presence, screen & ambient light reporting:** optionally pushes camera motion (`binary_sensor.<prefix>_motion`, with configurable clear delay), screen state (`binary_sensor.<prefix>_screen`), and ambient room light (`sensor.<prefix>_ambient_light`) directly to Home Assistant's REST API in real time.
- **Optional watchdog daemon** (.deb) that relaunches the app after a crash, after iOS kills it, or after a reboot or re-jailbreak.
  It can be switched off in the app.
- URL scheme: `campresence://wake` and `campresence://sleep` (for example over SSH: `uiopen campresence://wake`).

## Why the screen isn't "really" locked

iOS stops camera capture for any app as soon as the device locks, so motion detection
can't run behind a real lock screen. CamPresence therefore never lets iOS auto-lock. It keeps
running in the foreground and turns the display off itself. To someone looking at the iPad, the
result is the same: the screen is dark and lights up when someone walks by.

## Install

See **[ANTIGRAVITY.md](ANTIGRAVITY.md)**. It is written as step-by-step instructions for an AI agent
(Google Antigravity) but works just as well for a human.

Short version:

1. Download `CamPresence.tipa` from the [latest release](https://github.com/AzuriaDK/ipadcampresence/releases/tag/latest) and install it with **TrollStore**.
2. Optional: install the watchdog `.deb` (`iphoneos-arm64` for rootless, `iphoneos-arm` for rootful).
3. Open CamPresence, allow camera access, add your dashboard URL and log in to Home Assistant (tick *Keep me logged in*).

## Optional extras (`extras/`)

Beyond the app itself, the `extras/` directory contains ready-to-use scripts and Home Assistant configs for a dedicated 24/7 wall-mounted iPad (tested on iPad mini 4, iPadOS 15.8.x, rootless Dopamine / palera1n):

### 1. Battery, Temperature & CPU Telemetry + Overheat Auto-Shutdown (`extras/ipad-telemetry/`)
A lightweight LaunchDaemon that runs every 60 seconds via `ioreg` (no companion app needed, never suspended by iOS) and pushes:

- `sensor.<prefix>_battery` (`%`, with `is_charging`, `external_connected`, `temperature_c`, `cycle_count`, `voltage_mv`, `raw_capacity_mah`, `max_capacity_mah`)
- `sensor.<prefix>_battery_temperature` (`°C`)
- `binary_sensor.<prefix>_charging` & `binary_sensor.<prefix>_plugged_in`
- `sensor.<prefix>_cpu_load` (1/5/15 min load averages + `campresence_running`)
- `binary_sensor.<prefix>_overheat`

**Local overheat failsafe:** if battery temperature reaches **≥ 48.0 °C**, the first reading immediately alerts Home Assistant (`binary_sensor.<prefix>_overheat = on` + event `<prefix>_overheat`) so HA can cut power to the smart plug. If it stays **≥ 48.0 °C** on the next reading (1 minute later), the iPad alerts HA again and **force-shuts itself down** (`/var/jb/sbin/halt`).

Install on a rootless jailbreak (requires `curl` from Sileo / `sudo apt-get install -y curl`):

```bash
# Copy files from extras/ipad-telemetry/ to the iPad, then over SSH:
sudo mkdir -p /var/jb/etc /var/jb/usr/local/bin /var/jb/Library/LaunchDaemons
sudo cp ha-telemetry.conf.example /var/jb/etc/ha-telemetry.conf   # edit HA_URL & HA_TOKEN
sudo chmod 600 /var/jb/etc/ha-telemetry.conf
sudo cp ha-telemetry.sh /var/jb/usr/local/bin/ha-telemetry.sh
sudo chmod 755 /var/jb/usr/local/bin/ha-telemetry.sh
sudo cp dk.azuria.ha-telemetry.plist /var/jb/Library/LaunchDaemons/
sudo launchctl load /var/jb/Library/LaunchDaemons/dk.azuria.ha-telemetry.plist
```

### 2. Smart-Plug Charging (30–80%), Overheat & Offline Automations (`extras/home-assistant/`)
- **`battery-and-overheat-automation.yaml`**: Keeps battery between **30% and 80%** via a smart plug (refuses to charge if ≥ 40 °C), cuts power and notifies above **42 °C**, and alerts on critical overheat (`≥ 48 °C`).
- **`offline-alarm-automation.yaml`**: Sends a notification if `sensor.<prefix>_battery` stops updating for > 15 minutes (Wi-Fi drop / reboot), and automatically dismisses it when the iPad returns online.

### 3. Performance Boost for Older iPads (`extras/kiosk-boost/` & `extras/home-assistant/ipad-fast-theme.yaml`)
- **`extras/kiosk-boost/`**: Reversible LaunchDaemon that unloads 10 non-essential Apple background daemons (`photoanalysisd`, `mediaanalysisd`, `duetexpertd`, `suggestd`, `parsecd`, `routined`, `triald`, `tipsd`, `chronod`, `itunescloudd`) 30 seconds after jailbreak boot. Delete the plist and reboot to revert.
- **`extras/home-assistant/ipad-fast-theme.yaml`**: Lightweight Home Assistant theme (`ipad_fast`) that disables CSS `backdrop-filter: blur(...)` and card shadows, dramatically improving responsiveness for Mushroom cards and popups on A8 / iOS 15 WebKit.

## Building

Every push to `main` is built by GitHub Actions and published as the `latest` release.

To build locally on Linux or WSL:

```bash
export THEOS=~/theos
bash scripts/setup-theos-linux.sh   # one-time: Theos + toolchain + iOS 15.6 SDK
bash scripts/build.sh               # -> dist/
```

## Repository layout

```
app/                  The CamPresence app (Objective-C, Theos)
  Sources/            CPAppDelegate, CPKioskViewController (web view), CPAdminViewController,
                      CPMotionDetector (camera), CPScreenController (screen off/on),
                      CPHomeAssistantReporter (HA REST presence/screen), CPSettings
  Resources/          Info.plist, icons, en/da/de localizations
  entitlements.plist  Entitlements applied by TrollStore (backlight control)
watchdog/             LaunchDaemon that keeps the app running (rootful + rootless .deb)
extras/               Optional iPad telemetry/overheat daemon, kiosk boost daemon, and HA YAML
scripts/              Toolchain setup + build script
.github/workflows/    CI build and releases
```
