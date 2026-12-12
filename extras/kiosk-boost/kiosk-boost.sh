#!/var/jb/bin/sh
# Unloads non-essential Apple background daemons on a dedicated wall-mounted kiosk iPad
# to free up CPU and RAM on older chips (e.g. A8 / iPad mini 4).
# Completely reversible: delete the LaunchDaemon plist and reboot to restore defaults.

sleep 30
for d in \
  com.apple.photoanalysisd \
  com.apple.mediaanalysisd \
  com.apple.duetexpertd \
  com.apple.suggestd \
  com.apple.parsecd \
  com.apple.routined \
  com.apple.triald \
  com.apple.tipsd \
  com.apple.chronod \
  com.apple.itunescloudd; do
  if [ -f "/System/Library/LaunchDaemons/${d}.plist" ]; then
    /bin/launchctl unload "/System/Library/LaunchDaemons/${d}.plist" 2>/dev/null || true
  fi
done
