#!/bin/bash
# Install the already built app on the phone, with visible output. Run from Ubuntu: scripts/reinstall.sh
export PATH="$HOME/.local/bin:$HOME/.local/share/swiftly/bin:$PATH"
cd "$(dirname "$0")/.." || exit 1
export USBMUXD_SOCKET_ADDRESS="$(ip route list default | awk '{print $3}'):27015"
ideviceinfo -k DeviceName || { echo "PHONE NOT REACHABLE (check the relay)"; exit 2; }
timeout 300 xtool install xtool/LottoSim.app 2>&1 | grep -vE '^\[.*\] [0-9]+%$' | tail -20
echo "xtool exit: ${PIPESTATUS[0]}"
