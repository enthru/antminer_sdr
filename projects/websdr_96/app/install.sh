#!/bin/sh
# Install the receiver into WEBSDR_DIR (default /opt/websdr). Run as root after build.sh.
# Expects websdr_96.bit.bin next to this script (see README.md). An existing config/ is kept.

set -e

HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$HERE/OpenZynqSDRApp
WEBSDR_DIR=${WEBSDR_DIR:-/opt/websdr}

mkdir -p "$WEBSDR_DIR"

for f in websdr.bin libfdk-aac.so; do
  [ -f "$WEBSDR_DIR/$f" ] && cp "$WEBSDR_DIR/$f" "$WEBSDR_DIR/$f.old"
  cp "$SRC/build/$f" "$WEBSDR_DIR/"
done

if [ -f "$HERE/websdr_96.bit.bin" ]; then
  [ -f "$WEBSDR_DIR/websdr_96.bit.bin" ] && cp "$WEBSDR_DIR/websdr_96.bit.bin" "$WEBSDR_DIR/websdr_96.bit.bin.old"
  cp "$HERE/websdr_96.bit.bin" "$WEBSDR_DIR/"
fi

if [ ! -d "$WEBSDR_DIR/config" ]; then
  cp -r "$SRC/config" "$WEBSDR_DIR/config"
  # web UI on port 80 instead of the KiwiSDR default 8073
  sed -i 's/"port": *8073/"port": 80/; s/"port_ext": *8073/"port_ext": 80/' "$WEBSDR_DIR/config/admin.json"
fi
# extensions' test samples (ALE, DRM, FT8, ...), the app panics without them
mkdir -p "$WEBSDR_DIR/config/samples"
cp -rn "$SRC/build/config/samples/." "$WEBSDR_DIR/config/samples/"

cp "$HERE/start.sh" "$HERE/stop.sh" "$WEBSDR_DIR/"
chmod +x "$WEBSDR_DIR/start.sh" "$WEBSDR_DIR/stop.sh"

echo "installed to $WEBSDR_DIR, run: sudo $WEBSDR_DIR/start.sh"
