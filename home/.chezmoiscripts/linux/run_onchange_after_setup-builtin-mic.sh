#!/bin/bash
# The built-in microphone of the M1 MacBook Air records silence until the Secure
# Enclave driver runs. omarchy-mac starts it read-only at boot if this file
# exists; start it now too, so no restart is needed.
#
# This keeps the Mac in light sleep. For deep sleep: omarchy-mac-deep-sleep on.
# To undo: remove the file and restart.
set -euo pipefail

grep -qzx 'apple,j313' /proc/device-tree/compatible 2>/dev/null || exit 0
[ -x /usr/lib/omarchy-mac/sep-readonly ] || exit 0

optin=/etc/omarchy-mac/m1-microphone
[ ! -e "$optin" ] || exit 0

echo "[builtin-mic]: turning on the built-in microphone ..."
sudo sh -c "install -d '${optin%/*}' && touch '$optin' && systemctl start omarchy-mac-sep-readonly.service"
