#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Ownership lifecycle test: uninstall removes owned files and keeps user files.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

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
source "$ROOT/lib/backup.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/pkg.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/install.sh"

state_init
mkdir -p "$HOME/.config/prismify-test"
printf 'owned\n' >"$HOME/.config/prismify-test/owned.conf"
printf 'user\n' >"$HOME/.config/prismify-test/user.conf"
state_add_path "$HOME/.config/prismify-test/owned.conf"
state_add_dir "$HOME/.config/prismify-test"
state_set installed yes
state_set installed_at "2026-01-01T00:00:00+00:00"
state_set preset daily

prismify_uninstall_files >/dev/null 2>&1

if [[ -e "$HOME/.config/prismify-test/owned.conf" ]]; then
  printf 'FAIL: owned file was not removed\n'
  exit 1
fi
if [[ ! -e "$HOME/.config/prismify-test/user.conf" ]]; then
  printf 'FAIL: user file was removed\n'
  exit 1
fi
if [[ $(state_installed) == yes ]]; then
  printf 'FAIL: installed state was not cleared\n'
  exit 1
fi
printf 'ok ownership lifecycle\n'
