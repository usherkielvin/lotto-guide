#!/bin/bash
# Build (and, with --install, install) the app with xtool from WSL Ubuntu.
# Usage, from Ubuntu:  scripts/xbuild.sh            compile only with xtool dev build
#                      scripts/xbuild.sh --install  also install on the phone (needs the Windows USB relay)
export PATH="$HOME/.local/bin:$HOME/.local/share/swiftly/bin:$PATH"
cd "$(dirname "$0")/.." || exit 1
if [ "$1" = "--install" ]; then
  export USBMUXD_SOCKET_ADDRESS="$(ip route list default | awk '{print $3}'):27015"
  ideviceinfo 2>&1 | grep -q ActivationState || { echo "PHONE NOT REACHABLE (check the relay)"; exit 2; }
  timeout 400 xtool dev 2>&1 | grep -vE '^\[.*\] [0-9]+%$' | tail -30
else
  xtool dev build
fi
