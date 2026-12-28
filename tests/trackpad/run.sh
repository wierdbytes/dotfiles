#!/bin/bash
# Checks the libinput plugin for the Magic Trackpad against a made-up finger with
# late Bluetooth packets. Needs only lua.
set -euo pipefail
cd "$(dirname "$0")"
exec lua test.lua ../../home/dot_config/libinput/plugins/50-magic-trackpad.lua
