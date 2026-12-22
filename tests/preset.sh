#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Preset validation and package component parsing tests.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

pass() { printf 'ok   %s\n' "$*"; }
bad()  { printf 'FAIL %s\n' "$*"; fail=$((fail+1)); }

export HOME="$tmp/home"
export XDG_STATE_HOME="$tmp/state"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
ROOT_DIR="$ROOT"

# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/ui.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/state.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/pkg.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/preset.sh"

for n in minimal daily gaming developer all-in-one; do
  if preset_validate "$n"; then
    pass "preset $n valid"
  else
    bad "preset $n invalid"
  fi
done

if preset_validate does-not-exist; then
  bad "unknown preset rejected"
else
  pass "unknown preset rejected"
fi

preset_load gaming
if [[ ${P_MULTILIB} == yes && " ${P_COMPONENTS[*]} " == *" base "* && " ${P_COMPONENTS[*]} " == *" gaming-32 "* ]]; then
  pass "gaming preset metadata"
else
  bad "gaming preset metadata"
fi

_preset_collect_component base
if [[ " ${COMP_OFFICIAL[*]} " == *" pipewire "* && " ${COMP_OFFICIAL[*]} " == *" alacritty "* ]]; then
  pass "base component packages"
else
  bad "base component packages"
fi

_preset_collect_component gaming-32
if [[ " ${COMP_OFFICIAL[*]} " == *" steam "* && " ${COMP_AUR[*]} " == *" lib32-giflib "* ]]; then
  pass "gaming-32 component packages"
else
  bad "gaming-32 component packages"
fi

_preset_collect_component dev
if [[ " ${COMP_OFFICIAL[*]} " == *" neovim "* && " ${COMP_OFFICIAL[*]} " == *" jq "* ]]; then
  pass "dev component packages"
else
  bad "dev component packages"
fi

if HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" \
   XDG_DATA_HOME="$tmp/data" "$ROOT/launcher.sh" --preset does-not-exist --presets >/dev/null 2>&1; then
  bad "CLI rejects invalid preset"
else
  pass "CLI rejects invalid preset"
fi

if (( fail )); then
  printf '\n%d test(s) failed.\n' "$fail"
  exit 1
fi
printf '\nAll preset tests passed.\n'
