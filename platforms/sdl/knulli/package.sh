#!/bin/sh
# Stages the Knulli port (the 32-bit app with the Polyend synths) and, unless --stage-only,
# installs it on the device over SSH.
#   platforms/sdl/knulli/package.sh [--stage-only] [build dir, default build-t32/app] [ssh host, default $KNULLI_HOST or root@knulli.local]
# Output: build-knulli/PolyBrik-knulli.zip, which unzips onto the SD card's roms/ports folder:
#   PolyBrik.sh   the Ports launcher
#   polybrik/     the app: tracker-sdl, factory content, licenses
#   platforms/sdl/knulli/package.sh --install-only [ssh host]   installs what is already staged
set -eu
STAGE_ONLY=0 INSTALL_ONLY=0
[ "${1:-}" = "--stage-only" ] && { STAGE_ONLY=1; shift; }
[ "${1:-}" = "--install-only" ] && { INSTALL_ONLY=1; shift; }
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
if [ "$INSTALL_ONLY" = 1 ]; then BUILD=; HOST="${1:-${KNULLI_HOST:-root@knulli.local}}"; else
BUILD="${1:-$ROOT/build-t32/app}"
HOST="${2:-${KNULLI_HOST:-root@knulli.local}}"; fi
OUT="$ROOT/build-knulli"
STAGE="$OUT/ports"
install_on_device() {
    ssh -o ConnectTimeout=5 "$HOST" "echo device ok" || { echo "cannot reach $HOST"; exit 1; }
    ssh "$HOST" "rm -rf /userdata/roms/ports/polybrik && mkdir -p /userdata/roms/ports"
    (cd "$STAGE" && COPYFILE_DISABLE=1 tar --no-xattrs -cf - PolyBrik.sh polybrik) | ssh "$HOST" "cd /userdata/roms/ports && tar xf - --no-same-owner 2>/dev/null; find PolyBrik.sh polybrik -name '._*' -delete; sync"
    ssh "$HOST" "curl -s http://127.0.0.1:1234/reloadgames >/dev/null; ls -la /userdata/roms/ports/polybrik"
    echo "installed: open Ports > PolyBrik on the device; log at /userdata/polybrik/log.txt"
}
if [ "$INSTALL_ONLY" = 1 ]; then [ -d "$STAGE/polybrik" ] || { echo "nothing staged in $STAGE"; exit 1; }; install_on_device; exit 0; fi
STRIP="${STRIP:-${T32_PREFIX:-arm-unknown-linux-gnueabihf-}strip}"

[ -x "$BUILD/tracker-sdl" ] || { echo "no $BUILD/tracker-sdl (build with cmake/t32-armhf.cmake first)"; exit 1; }
file "$BUILD/tracker-sdl" | grep -q "ELF 32-bit.*ARM.*statically linked" || { echo "$BUILD/tracker-sdl is not a static armhf binary"; exit 1; }
rm -rf "$OUT"; mkdir -p "$STAGE/polybrik/LICENSES"
cp "$ROOT/platforms/sdl/knulli/PolyBrik.sh" "$STAGE/"
"$STRIP" -o "$STAGE/polybrik/tracker-sdl" "$BUILD/tracker-sdl"
chmod +x "$STAGE/PolyBrik.sh" "$STAGE/polybrik/tracker-sdl"
cp -R "$ROOT/platforms/sdl/pak/content" "$STAGE/polybrik/content"
if command -v md5 >/dev/null; then MD5R="md5 -r"; MD5Q="md5 -q"; else MD5R="md5sum"; MD5Q="md5sum"; fi   # macOS or Linux
(cd "$STAGE/polybrik/content" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 $MD5R | $MD5Q | cut -d" " -f1) > "$STAGE/polybrik/content.version"
cp "$ROOT/tracker-ce/LICENSE" "$STAGE/polybrik/LICENSES/TrackerCE-LICENSE.txt"
cp "$ROOT/tracker-ce/synth/lib/LICENSE-PROPRIETARY.txt" "$STAGE/polybrik/LICENSES/Polyend-synth-libraries-LICENSE.txt"
cp "$ROOT/tracker-ce/NOTICE.md" "$STAGE/polybrik/LICENSES/TrackerCE-NOTICE.md"
cp "$ROOT"/licenses/* "$STAGE/polybrik/LICENSES/"
cp "$ROOT/platforms/sdl/knulli/README.md" "$STAGE/polybrik/README.md"
(cd "$STAGE" && COPYFILE_DISABLE=1 zip -qrX "$OUT/PolyBrik-knulli.zip" PolyBrik.sh polybrik)
ls -la "$STAGE" "$OUT"
[ "$STAGE_ONLY" = 1 ] && { echo "staged $OUT/PolyBrik-knulli.zip (not deployed)"; exit 0; }

install_on_device
