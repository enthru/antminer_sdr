#!/bin/sh
# Load the websdr_96 gateware and start the web receiver (run as root).
# The FPGA can hold one design: this stops the HPSDR transceiver server if it runs.

cd "$(dirname "$0")"

killall server websdr.bin 2>/dev/null
sleep 1

fpgautil -b websdr_96.bit.bin || exit 1

export LD_LIBRARY_PATH=$(pwd):$LD_LIBRARY_PATH
exec ./websdr.bin "$@"
