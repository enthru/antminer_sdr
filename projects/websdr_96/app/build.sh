#!/bin/sh
# Build the web receiver application (OpenZynqSDRApp, a KiwiSDR/WEB-888 fork) for the
# websdr_96 gateware. Run on the board (Ubuntu armhf), needs network for the git clone.
#
#   sudo apt install build-essential cmake pkgconf git libfdk-aac-dev libgps-dev \
#     libfftw3-dev libunwind-dev libsqlite3-dev libcurl4-openssl-dev libconfig++-dev zlib1g-dev
#   ./build.sh                    # -> OpenZynqSDRApp/build/websdr.bin
#   sudo ./install.sh             # -> /opt/websdr
#
# WEBSDR_DIR (default /opt/websdr) is compiled in as the config directory.
# The clone in OpenZynqSDRApp/ is managed by this script: it is reset to $COMMIT on every run.

set -e

COMMIT=ba5c15b0b90769ebef9562bc251f3f947fab6b32
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$HERE/OpenZynqSDRApp
WEBSDR_DIR=${WEBSDR_DIR:-/opt/websdr}

if [ ! -d "$SRC/.git" ]; then
  git clone https://github.com/iliasam/OpenZynqSDRApp "$SRC"
fi

cd "$SRC"
# re-checkout only if the tree is not exactly $COMMIT + patch (keeps file times, so a
# rebuild compiles only what changed)
if [ "$(git rev-parse HEAD)" != "$COMMIT" ] || \
   ! git diff -- . ':!zynq/peri.cpp' | cmp -s - "$HERE/openzynqsdrapp.patch"; then
  git fetch -q origin || true
  git reset -q --hard $COMMIT
  git submodule update --init -q
  git apply "$HERE/openzynqsdrapp.patch"
fi
cmp -s "$HERE/peri.cpp" zynq/peri.cpp || cp "$HERE/peri.cpp" zynq/peri.cpp

cmake -S . -B build -DWEBSDR_DIR="$WEBSDR_DIR" $CMAKE_ARGS
cmake --build build -j${JOBS:-2}

echo "built: $SRC/build/websdr.bin"
