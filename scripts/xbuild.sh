#!/bin/bash
# Build (and, with --install, install) the app with xtool from WSL Ubuntu.
# Usage, from Ubuntu:  scripts/xbuild.sh            compile only; prints errors and the final line
#                      scripts/xbuild.sh --install  also install on the phone (needs the Windows USB relay)
# Compile-only runs end at "Waiting for device" and are stopped by the timeout; "Build complete!" means success.
export PATH="$HOME/.local/bin:$HOME/.local/share/swiftly/bin:$PATH"
cd "$(dirname "$0")/.." || exit 1
if [ "$1" = "--install" ]; then
  export USBMUXD_SOCKET_ADDRESS="$(ip route list default | awk '{print $3}'):27015"
  ideviceinfo 2>&1 | grep -q ActivationState || { echo "PHONE NOT REACHABLE (check the relay)"; exit 2; }
  timeout 400 xtool dev 2>&1 | grep -vE '^\[.*\] [0-9]+%$' | tail -30
else
  timeout 300 xtool dev 2>&1 | grep -E "error|warning:|Build complete|Waiting for device" | head -60
fi
