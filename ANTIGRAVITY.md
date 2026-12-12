# Installation guide for Antigravity (AI agent)

You are installing **CamPresence** on a jailbroken iPad mini 4 (iOS 15.8.x, Dopamine or palera1n, Sileo and
TrollStore installed). Follow the steps in order. Use the tools listed below. Don't
build the app yourself unless step 1 fails, because GitHub Actions already builds it.

## Tools to use

| Task | Tool |
|---|---|
| Download build files | `curl -fL` (or `Invoke-WebRequest` in PowerShell) |
| Copy files to the iPad | `scp` (OpenSSH, built into Windows 10+, macOS and Linux) |
| Run commands on the iPad | `ssh` |
| Install the app | `trollstorehelper install` on the iPad (via SSH), with TrollStore's URL scheme or "Open in TrollStore" as fallback |
| Install the watchdog | `dpkg -i` on the iPad (via SSH) |
| Launch the app | `uiopen` on the iPad (package `uikittools`), or ask the user to tap the icon |

Don't use Xcode, AltStore, Sideloadly or any Apple ID signing. TrollStore installs the
app permanently with its own entitlements, so no re-signing every 7 days.

## 0. Gather information from the user (ask, don't guess)

1. **The iPad's IP address** (iPad: Settings › Wi-Fi › (i) next to the network).
2. **SSH access:**
   - Is **OpenSSH** installed in Sileo? If not, ask the user to install the `OpenSSH` package in Sileo.
   - **Rootless** (Dopamine / rootless palera1n): log in as `mobile`, using the password the user set in Dopamine/palera1n/Sileo. Use `sudo` for root.
   - **Rootful** palera1n: log in as `root` (default password `alpine` if the user never changed it).
   - Ask the user for the password. Never store it in files in the repo.
3. **Home Assistant dashboard URL(s)**, e.g. `http://192.168.1.10:8123/lovelace/0`. These are entered in the app in step 5.

Test the connection:

```bash
ssh mobile@IPAD_IP 'uname -a; sw_vers 2>/dev/null; [ -d /var/jb ] && echo ROOTLESS || echo ROOTFUL'
```

(For rootful, use `root@IPAD_IP`. Remember whether it printed ROOTLESS or ROOTFUL.)

## 1. Download the build files

All files are on the fixed "latest" release:

```bash
mkdir -p campresence-dist && cd campresence-dist
BASE=https://github.com/AzuriaDK/ipadcampresence/releases/download/latest
curl -fLO $BASE/CamPresence.tipa
curl -fLO $BASE/dk.azuria.campresence.watchdog_1.0.0_iphoneos-arm64.deb   # rootless
curl -fLO $BASE/dk.azuria.campresence.watchdog_1.0.0_iphoneos-arm.deb     # rootful
```

If the version number in the file name changes, look up the current names with
`gh release view latest -R AzuriaDK/ipadcampresence` or on the release page.

**Fallback if the release is missing:** check the Actions run on GitHub. As a last resort, build on
Linux/WSL with `bash scripts/setup-theos-linux.sh && bash scripts/build.sh` (output in `dist/`).

## 2. Install the app with TrollStore

```bash
scp CamPresence.tipa mobile@IPAD_IP:/var/mobile/Documents/CamPresence.tipa
```

Then on the iPad over SSH. Find TrollStore's helper and install:

```bash
ssh mobile@IPAD_IP
HELPER=$(find /var/containers/Bundle/Application -maxdepth 3 -path '*TrollStore.app/trollstorehelper' 2>/dev/null | head -1)
echo "$HELPER"
sudo "$HELPER" install /var/mobile/Documents/CamPresence.tipa     # rootless (drop sudo for rootful/root)
```

Success: the CamPresence icon appears on the home screen. The command also works for **updates**:
the app is replaced and its settings/login are kept.

**Fallback** if `trollstorehelper` isn't found or fails: ask the user to open the Files app on the
iPad › On My iPad, find `CamPresence.tipa` (Filza: `/var/mobile/Documents`), tap Share › **TrollStore** › Install.

## 3. Install the watchdog (recommended)

The watchdog relaunches the app if it crashes, if iOS kills it, or after a reboot/re-jailbreak.

```bash
# ROOTLESS:
scp dk.azuria.campresence.watchdog_*_iphoneos-arm64.deb mobile@IPAD_IP:/tmp/
ssh mobile@IPAD_IP 'sudo dpkg -i /tmp/dk.azuria.campresence.watchdog_*_iphoneos-arm64.deb'

# ROOTFUL:
scp dk.azuria.campresence.watchdog_*_iphoneos-arm.deb root@IPAD_IP:/tmp/
ssh root@IPAD_IP 'dpkg -i /tmp/dk.azuria.campresence.watchdog_*_iphoneos-arm.deb'
```

Check that it's running:

```bash
ssh mobile@IPAD_IP 'ps ax | grep -v grep | grep campresence-watchdog'
```

The watchdog waits 45 seconds after it starts, then launches CamPresence automatically.

## 4. Launch the app

Either wait for the watchdog, or:

```bash
ssh mobile@IPAD_IP 'uiopen campresence://wake'
```

(If `uiopen` is missing: `sudo apt install uikittools`, or just ask the user to tap the icon.)

## 5. First setup on the iPad (the user does this, you guide)

1. Tap **Allow** when the app asks for camera access (and local network access).
2. The settings open automatically on first launch. Under **Dashboards** › *Add dashboard*,
   enter the URL from step 0.
3. Tap **Done**. Log in to Home Assistant and **tick "Keep me logged in"**.
4. Open the settings again at any time: **hold three fingers on the screen for 2 seconds**.
5. Recommended settings:
   - *Turn screen off after*: 2–5 min
   - *Sensitivity*: start at 60 and adjust with the live motion meter in the settings
   - *Screen-off method*: **Backlight off**. Test with *Test: turn screen off for 5 seconds*.
     If the screen still glows faintly, the backlight API isn't available and the app is dimming instead. That's fine.
   - Optional: *Password protection*

## 6. Recommended iPadOS settings

Ask the user to set these up on the iPad:

- **Settings › Touch ID & Passcode › Turn Passcode Off.** Otherwise the iPad asks for the passcode after a reboot,
  and the watchdog can't launch the app until it's unlocked.
- **Settings › Accessibility › Display & Text Size › Auto-Brightness: Off** (so the app controls brightness).
- **Settings › Focus › Do Not Disturb: on** (no notifications over the dashboard).
- Optional, true kiosk mode: **Settings › Accessibility › Guided Access: on**, then open CamPresence and
  triple-click the Home button › Start. This locks the iPad to the app.
- **Battery:** an iPad on 100% charge 24/7 wears the battery (risk of swelling over time). If possible, use a
  smart plug controlled by Home Assistant that keeps the charge between about 30–80%.

## 7. Verify

```bash
ssh mobile@IPAD_IP 'ps ax | grep -v grep | grep -E "CamPresence|campresence-watchdog"'
```

Both processes should be listed. Logs (if `oslog` is installed from Sileo):

```bash
ssh mobile@IPAD_IP 'oslog | grep -i campresence'
```

Look for `[CamPresence] screen off` / `screen on` and `[CamPresenceWatchdog]`.

## 8. Optional: Home Assistant sensors, automations & performance boost (ask the user!)

After CamPresence is running, **ask the user** if they also want to set up any of these optional features:

1. **Camera presence, screen & ambient light sensors in Home Assistant** (built into CamPresence):
   - Exposes `binary_sensor.<prefix>_motion` (triggers immediately on camera motion, clears after a configurable delay, default 15 s), `binary_sensor.<prefix>_screen` (`on`/`off`), and `sensor.<prefix>_ambient_light` (`%` from front camera luma).
   - Also mention CamPresence's built-in **Nightly reload** (e.g. 02:00), **Night brightness schedule** (e.g. 22:00–07:00 at 15%), and **Auto-dim in dark room**.
2. **Battery, temperature & CPU telemetry + overheat auto-shutdown** (`extras/ipad-telemetry/`):
   - Lightweight LaunchDaemon running every 60 s via `ioreg` (never suspended by iOS).
   - Exposes `sensor.<prefix>_battery`, `sensor.<prefix>_battery_temperature`, `binary_sensor.<prefix>_charging`, `binary_sensor.<prefix>_plugged_in`, `sensor.<prefix>_cpu_load`, and `binary_sensor.<prefix>_overheat`.
   - Includes a local safety failsafe: if battery temperature stays **≥ 48.0 °C** for 2 consecutive readings (2 min), the iPad alerts Home Assistant (fires `<prefix>_overheat` event) and force-shuts itself down (`/var/jb/sbin/halt`).
3. **Home Assistant smart-plug charging (30–80%) & overheat automation** (`extras/home-assistant/battery-and-overheat-automation.yaml`):
   - Automatically turns the charger plug ON below 30% (only if temp < 40 °C), OFF above 80%, and immediately cuts power + sends a notification above 42 °C or on critical overheat.
   - Ask if they already have a smart plug entity (`switch.*`) or want a temporary dummy helper (`input_boolean`) created until they connect a real plug.
4. **Kiosk performance boost** (`extras/kiosk-boost/` + `extras/home-assistant/ipad-fast-theme.yaml`):
   - Reversible LaunchDaemon that unloads 10 non-essential Apple background daemons (`photoanalysisd`, `mediaanalysisd`, `duetexpertd`, `suggestd`, `parsecd`, `routined`, `triald`, `tipsd`, `chronod`, `itunescloudd`) on rootless iOS 15.
   - Optional `ipad_fast` Home Assistant theme that disables heavy CSS `backdrop-filter: blur` and shadows for faster Mushroom cards & popups on A8 / iOS 15 WebKit.

### If the user says yes to any Home Assistant feature (1, 2, or 3):

Ask the user for:
1. **Home Assistant base URL** (e.g. `http://192.168.1.10:8123`).
2. **Preferred entity prefix** (default: `ipad_mini_4`).
3. **A Home Assistant Long-Lived Access Token** — guide the user to create one:
   > In Home Assistant: click your **user profile** (bottom-left) › **Security** tab › scroll to **Long-Lived Access Tokens** › **Create Token** › give it a name (e.g. `CamPresence iPad`) and copy the token.

**Never store the token or SSH password in any repository file.** Only write them to `chmod 600` config files on the iPad.

### Installing the chosen extras

**A. Configure CamPresence's built-in HA presence reporting:**
Either guide the user to enter the URL, token, prefix and motion clear delay under **CamPresence Settings (3-finger hold) › Home Assistant**, OR set `haEnabled` (`true`), `haURL`, `haToken`, `haEntityPrefix`, and `haMotionTimeout` (`15`) in `dk.azuria.campresence.plist` (stop CamPresence first, update plist, `chmod 600`, `sudo killall cfprefsd`, relaunch with `uiopen campresence://wake`). Verify `binary_sensor.<prefix>_motion` and `binary_sensor.<prefix>_screen` via `GET /api/states/...`.

**B. Install iPad battery/temperature telemetry (`extras/ipad-telemetry/`):**
```bash
# Ensure curl is installed on the iPad (avoid apt-get update if unsigned repos are present):
ssh mobile@IPAD_IP 'sudo apt-get install -y curl'

# Upload ha-telemetry.sh and dk.azuria.ha-telemetry.plist from extras/ipad-telemetry/
# Create /var/jb/etc/ha-telemetry.conf (chmod 600, root:wheel) with HA_URL, HA_TOKEN, ENTITY_PREFIX, FRIENDLY_PREFIX
# Install to /var/jb/usr/local/bin/ha-telemetry.sh (chmod 755) and /var/jb/Library/LaunchDaemons/dk.azuria.ha-telemetry.plist (chmod 644)
# Load & test:
ssh mobile@IPAD_IP 'sudo launchctl load /var/jb/Library/LaunchDaemons/dk.azuria.ha-telemetry.plist && sudo /var/jb/usr/local/bin/ha-telemetry.sh'
```
Verify all 6 entities via `GET <HA_URL>/api/states/<entity_id>`.

**C. Create the charging & overheat automation in Home Assistant:**
Use `extras/home-assistant/battery-and-overheat-automation.yaml` as template. You can create it directly via HA's REST API (`POST <HA_URL>/api/config/automation/config/<id>` with Bearer token). If the user wants a dummy plug first, create an `input_boolean` helper via HA's WebSocket API (`input_boolean/create`) and wire it into the automation.

**D. Install kiosk performance boost (`extras/kiosk-boost/`):**
Copy `kiosk-boost.sh` to `/var/jb/usr/local/bin/kiosk-boost.sh` (`chmod 755`) and `dk.azuria.kiosk-boost.plist` to `/var/jb/Library/LaunchDaemons/dk.azuria.kiosk-boost.plist` (`chmod 644`), and optionally run it once immediately.

## Troubleshooting

| Problem | Solution |
|---|---|
| Black screen with "Cannot load…" | Check the URL, and that the iPad is on the same network as Home Assistant. The app retries every 10 s. |
| Self-signed HTTPS fails | Settings › *Accept self-signed HTTPS certificates*. |
| Has to log in again all the time | Tick "Keep me logged in" in HA. Don't use *Clear website data*. |
| Screen doesn't turn on with motion | Settings › raise *Sensitivity*, and check the motion meter. Check camera access in iPadOS Settings › CamPresence. |
| Screen turns on by itself | Lower *Sensitivity*. Avoid pointing at TVs, curtains in a draft, or direct sunlight. |
| App doesn't come back after a reboot | palera1n is semi-tethered: re-jailbreak after a reboot, after which the watchdog starts it. Without the jailbreak the app can still be started manually (TrollStore apps survive a reboot). |
| Forgot the admin password | Over SSH: delete the app's preferences (`find /var/mobile/Containers/Data/Application -name dk.azuria.campresence.plist`, remove the keys `passwordHash`/`passwordSalt`, or delete the file and restart the app). |

## Uninstall

```bash
ssh mobile@IPAD_IP 'sudo dpkg -r dk.azuria.campresence.watchdog'
```

The app is removed in TrollStore (long press › Uninstall) or with
`sudo "$HELPER" uninstall dk.azuria.campresence`.
