#!/bin/sh
# Build websdr.bin on a PC: x86 Ubuntu 20.04 container with the armhf cross compiler
# (gcc 9, glibc 2.31 = same as the board) and armhf libraries via multiarch.
# Result: OpenZynqSDRApp/build/websdr.bin (+ libfdk-aac.so); copy app/ to the board, run install.sh.
#
# Needs docker and qemu-user binfmt for arm (Arch: qemu-user-static qemu-user-static-binfmt),
# the build runs one armhf helper (eibi_proc).

set -e

HERE=$(cd "$(dirname "$0")" && pwd)
IMAGE=websdr96-cross

docker build --pull --platform linux/amd64 --network host -t $IMAGE "$HERE"

docker run --rm --platform linux/amd64 --network host \
  -u "$(id -u):$(id -g)" -e HOME=/tmp \
  -e JOBS="${JOBS:-$(nproc)}" -e WEBSDR_DIR="${WEBSDR_DIR:-/opt/websdr}" \
  -e CMAKE_ARGS="-DCMAKE_TOOLCHAIN_FILE=/toolchain-armhf.cmake" \
  -v "$HERE":/app -w /app $IMAGE ./build.sh
