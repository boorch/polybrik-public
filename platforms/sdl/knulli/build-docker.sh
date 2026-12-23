#!/bin/sh
# One-command build of the Knulli port in Docker, without crosstool-NG (needs Docker and ~1 GB of disk):
# Arm's GCC 10.3 cross toolchain (the compiler generation of Polyend's synth archives) in an arm64
# or x86_64 Debian container, Debian buster's static glibc 2.28 (kernel floor 3.2, via deps.sh),
# static SDL 2.30.8 and alsa-lib 1.1.9. Output: build-knulli/PolyBrik-knulli.zip.
#   platforms/sdl/knulli/build-docker.sh [--install [ssh host]]   (default host root@knulli.local)
set -eu
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
case "$(docker info --format '{{.Architecture}}')" in
    aarch64|arm64) HOSTARCH=aarch64 ;;
    *) HOSTARCH=x86_64 ;;
esac
TCNAME=gcc-arm-10.3-2021.07-$HOSTARCH-arm-none-linux-gnueabihf
TC="$ROOT/build-knulli-toolchain/$TCNAME"
if [ ! -x "$TC/bin/arm-none-linux-gnueabihf-gcc" ]; then
    mkdir -p "$ROOT/build-knulli-toolchain" && cd "$ROOT/build-knulli-toolchain"
    URL=https://developer.arm.com/-/media/Files/downloads/gnu-a/10.3-2021.07/binrel/$TCNAME.tar.xz
    curl -fL --retry 3 -o "$TCNAME.tar.xz" "$URL"
    curl -fL --retry 3 -o "$TCNAME.tar.xz.asc" "$URL.asc"   # Arm's md5 of the archive
    [ "$(cut -d' ' -f1 "$TCNAME.tar.xz.asc")" = "$( (md5sum "$TCNAME.tar.xz" 2>/dev/null || md5 -r "$TCNAME.tar.xz") | cut -d' ' -f1)" ] || { echo "toolchain checksum mismatch"; exit 1; }
    tar xf "$TCNAME.tar.xz" && rm -f "$TCNAME.tar.xz" "$TCNAME.tar.xz.asc"
fi
docker run --rm -v "$ROOT":/src -v "$TC":/tc:ro -w /src debian:bookworm-slim sh -c '
set -e
apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends cmake make perl bzip2 xz-utils curl ca-certificates binutils file zip patch >/dev/null
export T32_PREFIX=/tc/bin/arm-none-linux-gnueabihf- T32_GLIBC=debian
sh platforms/sdl/t32/deps.sh build-t32
cmake -S platforms/sdl -B build-t32/app -DCMAKE_TOOLCHAIN_FILE=$PWD/platforms/sdl/cmake/t32-armhf.cmake -DT32_DEPS=$PWD/build-t32/deps
cmake --build build-t32/app -j"$(nproc)"
STRIP=/tc/bin/arm-none-linux-gnueabihf-strip sh platforms/sdl/knulli/package.sh --stage-only build-t32/app
chown -R '"$(id -u):$(id -g)"' build-t32 build-knulli'
[ "${1:-}" = "--install" ] && sh "$ROOT/platforms/sdl/knulli/package.sh" --install-only "${2:-${KNULLI_HOST:-root@knulli.local}}"
echo "built: $ROOT/build-knulli/PolyBrik-knulli.zip"
