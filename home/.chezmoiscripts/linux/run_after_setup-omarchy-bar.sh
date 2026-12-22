#!/bin/bash
# Per-widget Omarchy bar settings. Omarchy rewrites ~/.config/omarchy/shell.json
# itself (and it holds personal data), so set single options instead of
# managing the whole file.
set -euo pipefail

# Not every Linux machine runs Omarchy.
command -v omarchy >/dev/null || exit 0

# Calendar weeks start on Monday, whatever the locale says.
# An option that was never set reads as empty.
current=$(omarchy bar get omarchy.clock weekStartDay 2>/dev/null || true)
if [ "$current" != "monday" ]; then
  echo "[omarchy]: calendar week start: ${current:-unset} -> monday"
  omarchy bar set omarchy.clock weekStartDay monday
fi
