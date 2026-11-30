#!/bin/bash
# Run the Cut It app in the iOS Simulator against phone/standin.py, a stand-in for the Organelle on the Mac
# (ref/device/phone.md, The app in the Simulator answers a stand-in). A Simulator build sends to 127.0.0.1, never the rig.
#
#   phone/simulator.sh                     build, boot a Simulator, install, start the stand-in, launch the app
#   phone/simulator.sh --page patch:2      the page on show at the start: perform, songs, patch:<row>, setup:<row>
#   phone/simulator.sh --port 9101 --app-port 8101    a second copy beside the first, on ports of its own
#   SIM=<udid> phone/simulator.sh          which Simulator; the first iPhone available otherwise
#   DERIVED=<folder> phone/simulator.sh    where Xcode builds; phone/build otherwise
#
# The stand-in runs in the foreground and logs each message the app sends; ^C stops it and leaves the Simulator.
set -euo pipefail
cd "$(dirname "$0")"
port=9001 listen=8001
args=("$@")
while [ $# -gt 0 ]; do
  case "$1" in
    --port) port=$2; shift ;;
    --app-port) listen=$2; shift ;;
  esac
  shift
done
derived=${DERIVED:-build}
xcodegen generate >/dev/null
xcodebuild -project CutIt.xcodeproj -scheme CutIt -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$derived" -quiet build
app="$derived/Build/Products/Debug-iphonesimulator/Cut It.app"
# Link.host is 127.0.0.1 in a Simulator build, and app-assert holds it so; this is the last look before it runs.
if grep -qa '192\.168\.1\.15' "$app/Cut It"*; then
  echo "simulator.sh: this build has the Organelle's address in it, so it could press the rig's buttons: not launched" >&2
  exit 1
fi
sim=${SIM:-$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/ { print $2; exit }')}
xcrun simctl boot "$sim" 2>/dev/null || true
xcrun simctl bootstatus "$sim" -b >/dev/null
# Its window, behind whatever has the focus.
open -g -a Simulator
xcrun simctl install "$sim" "$app"
python3 standin.py ${args[@]+"${args[@]}"} &
standin=$!
trap 'kill $standin 2>/dev/null' EXIT
xcrun simctl launch --terminate-running-process "$sim" com.velellalabs.cutit -port "$port" -listen "$listen" >/dev/null
wait $standin
