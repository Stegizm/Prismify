#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Prismify - smoke tests (do not modify the system)
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

pass() { printf 'ok   %s\n' "$*"; }
bad()  { printf 'FAIL %s\n' "$*"; fail=$((fail+1)); }

printf '== bash -n ==\n'
while IFS= read -r -d '' f; do
  if bash -n "$f"; then pass "${f#"$ROOT"/}"; else bad "${f#"$ROOT"/}"; fi
done < <(find "$ROOT" -path "$ROOT/DotsWithRice" -prune -o -type f \
  \( -name '*.sh' -o -path "$ROOT/bin/*" -o -path "$ROOT/dots/prismify/bin/*" \) -print0)

printf '\n== self-test (isolated XDG/HOME) ==\n'
if HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" \
   XDG_DATA_HOME="$tmp/data" "$ROOT/launcher.sh" --self-test; then
  pass "self-test"
else
  bad "self-test"
fi

printf '\n== preset parser ==\n'
(
  export HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
  ROOT_DIR="$ROOT"
  # shellcheck source=/dev/null
  source "$ROOT/lib/common.sh"
  # shellcheck source=/dev/null
  source "$ROOT/lib/ui.sh"
  # shellcheck source=/dev/null
  source "$ROOT/lib/preset.sh"
  preset_load gaming
  [[ ${P_NAME} == Gaming && ${P_MULTILIB} == yes && " ${P_COMPONENTS[*]} " == *" gaming-32 "* ]]
) && pass "gaming preset metadata" || bad "gaming preset metadata"

printf '\n== bundled Prismify config ==\n'
for f in \
  dots/prismify/niri/config.kdl \
  dots/prismify/niri/dms/binds.kdl \
  dots/prismify/dms/settings.json \
  dots/prismify/dms/plugins.lock.json \
  dots/prismify/alacritty/alacritty.toml \
  dots/prismify/wallpapers/prismify-3.png \
  dots/prismify/bin/prismify-setup; do
  if [[ -f "$ROOT/$f" ]]; then
    pass "$f"
  else
    bad "$f missing"
  fi
done
if [[ -L "$ROOT/dots/prismify/dms/plugins/dankLauncherKeys" ]]; then
  pass "dankLauncherKeys symlink"
else
  bad "dankLauncherKeys symlink"
fi

printf '\n== presets and status CLI ==\n'
presets_out=$(HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" \
  XDG_DATA_HOME="$tmp/data" "$ROOT/launcher.sh" --presets)
if [[ $presets_out == *Gaming* && $presets_out == *Developer* && $presets_out == *all-in-one* ]]; then
  pass "presets listing"
else
  bad "presets listing"
fi
status_json=$(HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" \
  XDG_DATA_HOME="$tmp/data" "$ROOT/launcher.sh" --status --json)
if [[ $status_json == *'"product":"Prismify"'* && $status_json == *'"compositor":"niri"'* && $status_json == *'"installed":false'* ]]; then
  pass "status json"
else
  bad "status json"
fi

if (( fail )); then
  printf '\n%d test(s) failed.\n' "$fail"
  exit 1
fi
printf '\nAll smoke tests passed.\n'
