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
- **Auto-reload** at a set interval, auto-retry when Home Assistant can't be reached, and recovery if the web process crashes.
- **Hidden admin panel**: hold **three fingers on the screen for 2 seconds**. It opens automatically on first launch.
- **Optional admin password**, stored as a salted SHA-256 hash.
- **Languages:** English, Dansk, Deutsch (automatic or chosen manually).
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
                      CPMotionDetector (camera), CPScreenController (screen off/on), CPSettings
  Resources/          Info.plist, icons, en/da/de localizations
  entitlements.plist  Entitlements applied by TrollStore (backlight control)
watchdog/             LaunchDaemon that keeps the app running (rootful + rootless .deb)
scripts/              Toolchain setup + build script
.github/workflows/    CI build and releases
```
