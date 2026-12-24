#!/bin/bash
# Copy the current OBS setup into the chezmoi source (home/).
#
# OBS rewrites its own files, so chezmoi only creates them where they are
# missing (create_) and never overwrites them. Run this to save changes made
# in OBS, with OBS closed: it writes some settings only on exit.
#
# The repository is public: the stream key, account tokens and the
# obs-websocket password are left out. See home/dot_config/obs-studio/README.md.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
src=${OBS_CONFIG:-$HOME/.config/obs-studio}
lens=${OBS_PLUGINS:-$HOME/.local/share/obs-studio/plugins}

[ -d "$src/basic" ] || { echo "no OBS config in $src" >&2; exit 1; }
if pgrep -x obs >/dev/null; then
  echo "warning: OBS is running, its latest changes may not be on disk yet" >&2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
out=$work/config
mkdir -p "$out"

# seed RELATIVE_PATH FILTER...: store a file as a create_ template, so that
# paths into the home directory work for any user.
seed() {
  local rel=$1 to
  shift
  [ -f "$src/$rel" ] || return 0
  to="$out/$(dirname "$rel")/create_$(basename "$rel").tmpl"
  mkdir -p "$(dirname "$to")"
  "$@" <"$src/$rel" >"$work/file"
  if grep -qF '{{' "$work/file"; then
    echo "$rel contains '{{', which chezmoi would read as a template" >&2
    exit 1
  fi
  sed "s|$HOME/|{{ .chezmoi.homeDir }}/|g; s|=$HOME\$|={{ .chezmoi.homeDir }}|" "$work/file" >"$to"
}

# Account tokens and per-install ids.
ini() { sed -E '/^[^=]*(token|password|secret|cookieid|expiretime)[^=]*=/Id'; }
# The screen capture permission is only valid on the machine that gave it.
scene() { jq 'walk(if type == "object" then del(.RestoreToken) else . end)'; }
# Only the fields known to be safe: the rest may hold a key or a login.
service() { jq '{type, settings: (.settings | {service, server, protocol} | with_entries(select(.value != null)))}'; }

seed global.ini ini
seed user.ini ini
seed plugin_manager/modules.json jq .
seed plugin_config/lenslink/settings.json jq .
cd "$src"
for f in basic/profiles/*/basic.ini; do seed "$f" ini; done
for f in basic/profiles/*/*Encoder.json; do [ ! -f "$f" ] || seed "$f" jq .; done
for f in basic/profiles/*/service.json; do [ ! -f "$f" ] || seed "$f" service; done
for f in basic/scenes/*.json; do seed "$f" scene; done

# Files OBS only reads: managed as usual, binaries go to Git LFS.
for d in masks plugins; do [ ! -d "$d" ] || cp -r "$d" "$out/"; done
[ ! -d "$lens" ] || cp -r "$lens" "$work/plugins"

# Last line of defence: none of the real secrets may be in the result.
{
  jq -r '.settings | .key, .password, .bearer_token | strings' basic/profiles/*/service.json 2>/dev/null || true
  jq -r '.server_password | strings' plugin_config/obs-websocket/config.json 2>/dev/null || true
} | sed '/^$/d' >"$work/secrets"
if [ -s "$work/secrets" ] && grep -rqFf "$work/secrets" "$out"; then
  echo "a secret ended up in the saved files, nothing was changed" >&2
  exit 1
fi

find "$work" -type f -name '*.bak' -delete
# chezmoi keeps the executable bit in the file name.
find "$work" -type f -name '*.so' -perm -u+x -execdir bash -c 'mv "$1" "executable_${1#./}"' _ {} \;

config=$repo/home/dot_config/obs-studio
mkdir -p "$config"
find "$config" -mindepth 1 -maxdepth 1 ! -name README.md -exec rm -rf {} +
cp -r "$out/." "$config/"
if [ -d "$work/plugins" ]; then
  plugins=$repo/home/dot_local/share/obs-studio/plugins
  rm -rf "$plugins"
  mkdir -p "$plugins"
  cp -r "$work/plugins/." "$plugins/"
fi
git -C "$repo" status --short -- home/dot_config/obs-studio home/dot_local/share/obs-studio
