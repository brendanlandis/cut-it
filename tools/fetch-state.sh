#!/bin/sh
# Print the Organelle's saved state.
#
#   ./tools/fetch-state.sh              print /sdcard/cut-it-state/'s files
#   HOST=music@192.168.1.15 ./tools/...  target by IP if mDNS is flaky
#
# The songs and presets are kept in cut-it-data by tools/sync.py
# (ref/component/data.md); this prints what the card holds, the running values in
# cut-it-auto.txt and the breadcrumb in cut-it-recover.txt among them. A
# `recover` line there means a reload was attempted and never landed.
set -eu

HOST="${HOST:-music@192.168.1.15}"
REMOTE="${REMOTE:-/sdcard/cut-it-state}"

cd "$(dirname "$0")/.."

case "${1:-}" in
    ""|--show) ;;
    *)         echo "unknown option '$1'" >&2; exit 1 ;;
esac

# --- Is it there at all? ---------------------------------------------------
if ! ssh -o ConnectTimeout=8 "$HOST" true 2>/dev/null; then
    echo "Cannot reach $HOST." >&2
    echo >&2
    echo "⚠️  ssh answering is NOT the reachability test on this device — it keeps" >&2
    echo "    working over IPv6 link-local while IPv4 is entirely gone. See" >&2
    echo "    items 133 and 146. The check is:" >&2
    echo "        ip addr show wlan0 | grep 'inet '" >&2
    echo >&2
    echo "Nothing is lost by waiting — the state lives on /sdcard and survives a" >&2
    echo "power cycle. Restart the device and run this again." >&2
    exit 1
fi

if ! ssh "$HOST" "[ -d '$REMOTE' ]" 2>/dev/null; then
    echo "No $REMOTE on the device."
    echo
    echo "That is expected until Cut It has been loaded once with u_state in it —"
    echo "the directory is created at load by state-dir.sh. Run ./tools/deploy.sh first."
    exit 1
fi

echo "=== on the device ================================================="
ssh "$HOST" "ls -la '$REMOTE'" | sed 's/^/  /'

echo
echo "=== contents ======================================================"
ssh "$HOST" "for f in '$REMOTE'/*.txt; do
    [ -f \"\$f\" ] || continue
    echo
    echo \"--- \$f (\$(wc -l < \"\$f\") lines) ---\"
    cat \"\$f\"
done"
