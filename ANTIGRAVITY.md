# Installation guide for Antigravity (AI agent)

You are installing **CamPresence** on a jailbroken iPad mini 4 (iOS 15.8.x, palera1n, Sileo and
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
   - **Rootless** palera1n: log in as `mobile`, using the password the user set in palera1n/Sileo. Use `sudo` for root.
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
