#!/bin/bash
# PolyBrik for Knulli (Anbernic RG35XX Pro): Polyend Tracker CE in Ports.
# Installed as /userdata/roms/ports/PolyBrik.sh next to the app folder /userdata/roms/ports/polybrik/.
# Projects, samples and patches live in /userdata/polybrik and survive updates of the app folder.
# Log: /userdata/polybrik/log.txt. Quit: hold Select + Start for two seconds.
APP=/userdata/roms/ports/polybrik
SD=/userdata/polybrik
mkdir -p "$SD"
exec > "$SD/log.txt" 2>&1
echo "=== $(date) PolyBrik start"
cd "$APP" || exit 1

# Factory content (see platforms/sdl/pak/launch.sh): sample packs are replaced whole when the
# content version changes; every other file is copied only where it does not exist yet.
if [ -d "$APP/content" ] && [ "$(cat "$SD/.factory-content" 2>/dev/null)" != "$(cat "$APP/content.version" 2>/dev/null)" ]; then
    for d in "$APP"/content/Samples/*/; do
        [ -d "$d" ] || continue
        rel="Samples/$(basename "$d")"
        rm -rf "$SD/$rel"; mkdir -p "$SD/Samples"; cp -R "$APP/content/$rel" "$SD/$rel"
    done
    (cd "$APP/content" && find . -type f ! -path './Samples/*') | while IFS= read -r f; do
        [ -e "$SD/$f" ] || { mkdir -p "$SD/$(dirname "$f")"; cp "$APP/content/$f" "$SD/$f"; }
    done
    cp "$APP/content.version" "$SD/.factory-content"
fi

# Sound: the app links alsa-lib statically and opens the codec directly (44.1 kHz). Knulli's
# PipeWire holds it open, so its sink for the codec is suspended while the app runs.
SINK=$(pactl list short sinks 2>/dev/null | grep card0 | cut -f1)
[ -n "$SINK" ] && pactl suspend-sink "$SINK" 1 && sleep 0.5
export AUDIODEV="${AUDIODEV:-hw:0,0}"
export DEVICE=rg35xxpro

GOVS=/sys/devices/system/cpu/cpu*/cpufreq/scaling_governor
OLD_GOV=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)
cleanup() {
    [ -n "$OLD_GOV" ] && for g in $GOVS; do echo "$OLD_GOV" > "$g" 2>/dev/null; done
    [ -n "$SINK" ] && pactl suspend-sink "$SINK" 0
    cat /dev/zero > /dev/fb0 2>/dev/null
}
trap cleanup EXIT INT TERM HUP QUIT
for g in $GOVS; do echo performance > "$g" 2>/dev/null; done

while :; do
    ./tracker-sdl --sd "$SD" --fullscreen --device rg35xxpro $TRACKER_ARGS
    rc=$?
    echo "exit code $rc"
    [ "$rc" = "42" ] || break   # 42: the firmware asked to restart itself
done
