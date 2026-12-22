#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Prismify Launcher - entry point
# See ./launcher.sh --help

set -o pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export ROOT_DIR

for _f in common ui detect state backup pkg gpu power preset install components; do
  # shellcheck source=/dev/null
  source "$ROOT_DIR/lib/$_f.sh" || { printf 'Could not load lib: %s\n' "$_f" >&2; exit 1; }
done
unset _f

settings_load
gpu_init
state_init

cleanup() {
  [[ -t 1 ]] && printf '\033[?25h'
  sudo_keepalive_stop
}
trap cleanup EXIT INT TERM

usage() {
  cat <<EOF
$APP_NAME v$APP_VERSION - Niri + Dux Shell desktop installer and system helper

Usage:
  ./launcher.sh [options]

Interactive:
  (no options)            Open the main menu

Actions:
  --install               Install Prismify (asks for a preset)
  --update                Update packages and Prismify configuration
  --uninstall             Remove Prismify files (asks about packages)
  --preset <name>         Preset: minimal|daily|gaming|developer|all-in-one|custom
  --presets               List available presets
  --gpu <offload|nvidia|integrated|hybrid>
                          Set the GPU mode (nvidia/integrated/hybrid use envycontrol)
  --gpu-doctor            Run GPU diagnostics
  --status                Show system and installation status
  --settings              Open the settings menu
  --install-tools         Install prismify, game-run, gpu-doctor, gpu-mode to /usr/local/bin
  --rollback[=DIR]        Restore a backup (latest if DIR is omitted)
  --self-test             Validate libs/presets/assets (changes nothing)

General:
  --json                  JSON output for --status and --presets
  --dry-run               Do not change anything, only print the plan
  -y, --yes               Assume yes for confirmation prompts
  -h, --help              Show this help
  -V, --version           Show the version

Examples:
  ./launcher.sh
  ./launcher.sh --install --preset gaming
  ./launcher.sh --install --preset developer --dry-run
  ./launcher.sh --presets
  ./launcher.sh --status --json
  ./launcher.sh --gpu offload
  ./launcher.sh --rollback
EOF
}

do_status() {
  detect_all
  local installed installed_at preset gpu_mode ppd_txt installed_json
  installed=$(state_installed)
  [[ -n $installed ]] || installed="no"
  installed_at=$(state_installed_at)
  preset=$(state_get preset none)
  gpu_mode=$(state_get gpu_mode "${GPU_MODE:-offload}")
  ppd_txt="disabled"
  (( ${PPD_ACTIVE:-0} )) && ppd_txt="enabled"

  if (( JSON )); then
    if [[ $installed == yes ]]; then installed_json=true; else installed_json=false; fi
    printf '{"product":"%s","version":"%s","installed":%s,"installed_at":"%s","preset":"%s","compositor":"niri","distro":"%s","kernel":"%s","arch":"%s","aur_helper":"%s","igpu":"%s","dgpu":"%s","gpu_mode":"%s","ppd_active":%s,"bootloader":"%s","state_dir":"%s"}\n' \
      "$APP_NAME" "$APP_VERSION" "$installed_json" "$installed_at" "$preset" \
      "$DISTRO_NAME" "$(uname -r)" "${ARCH:-?}" "${AUR_HELPER:-}" \
      "${IGPU_CARD:-}" "${DGPU_PCI:-}" "$gpu_mode" "$(( ${PPD_ACTIVE:-0} ))" \
      "${BOOTLOADER:-unknown}" "$STATE_DIR"
    return 0
  fi

  ui_header
  ui_title "Status"
  printf '  Distro       : %s\n' "$DISTRO_NAME"
  printf '  Kernel       : %s (%s)\n' "$(uname -r)" "${ARCH:-?}"
  printf '  Version      : %s\n' "$APP_VERSION"
  printf '  Installed    : %s\n' "$installed"
  if [[ $installed == yes ]]; then
    printf '  Installed at : %s\n' "$installed_at"
    printf '  Preset       : %s\n' "$preset"
  fi
  printf '  Compositor   : niri\n'
  printf '  AUR helper   : %s\n' "${AUR_HELPER:-none}"
  printf '  iGPU         : %s (%s)\n' "${IGPU_CARD:-none}" "${IGPU_VENDOR:-?}"
  printf '  dGPU         : %s (%s) / driver %s\n' "${DGPU_PCI:-none}" "${DGPU_CARD:-?}" "${NVIDIA_VERSION:-none}"
  printf '  GPU mode     : %s\n' "$gpu_mode"
  printf '  PPD active   : %s\n' "$ppd_txt"
  printf '  Bootloader   : %s\n' "${BOOTLOADER:-?}"
  printf '  State dir    : %s\n' "$STATE_DIR"
  printf '  Log          : %s\n' "${LOG_FILE:-$LOG_DIR}"
  ui_hr
  printf '%s\n' "Diagnostics: ./launcher.sh --gpu-doctor"
}

do_presets_menu() {
  local n
  if [[ $(state_installed) != yes ]]; then
    warn "Install Prismify first (Install Prismify)."
    return 0
  fi
  local -a names=() labels=()
  while IFS= read -r n; do
    preset_load "$n" || continue
    names+=("$n")
    labels+=("$P_NAME - $P_DESCRIPTION")
  done < <(preset_names)
  labels+=("Back")
  ui_header
  ui_title "Presets"
  printf '  Select a preset to install its missing packages and make it active.\n\n'
  ui_menu "Presets" "${labels[@]}" || return 0
  (( MENU_RESULT == ${#names[@]} )) && return 0
  n=${names[MENU_RESULT]}
  preset_summary "$n"
  confirm "Install missing packages for preset '$n'?" y || return 0
  sudo_keepalive
  state_init
  pkg_update
  preset_apply "$n"
  ok "Preset '$n' is now active."
}

do_backup_menu() {
  local b i
  local -a backups=() labels=()
  while IFS= read -r b; do [[ -n $b ]] && backups+=("$b"); done < <(backup_list)
  ui_header
  ui_title "Backups"
  if ((${#backups[@]} == 0)); then
    info "No backups found."
    ui_pause
    return 0
  fi
  for ((i=${#backups[@]}-1; i>=0; i--)); do labels+=("$(basename "${backups[i]}")"); done
  labels+=("Back")
  ui_menu "Restore a backup" "${labels[@]}" || return 0
  (( MENU_RESULT == ${#backups[@]} )) && return 0
  b=${backups[$(( ${#backups[@]} - 1 - MENU_RESULT ))]}
  confirm "Restore backup $(basename "$b")? (current files will be overwritten)" n || return 0
  restore_backup "$b"
}

do_uninstall() {
  local installed; installed=$(state_installed)
  if [[ $installed != yes ]]; then
    warn "Prismify is not installed."
    return 0
  fi
  ui_header
  ui_title "Uninstall Prismify"
  printf '  Preset: %s\n\n' "$(state_get preset none)"
  confirm "Remove Prismify files? (backup taken, your files kept)" n || return 0

  pkg_remove_interactive "$OWNED_PKGS"
  prismify_uninstall_files

  local keep_gpu=0
  detect_gpus
  if [[ -n ${DGPU_CARD:-} ]]; then
    if confirm "Keep the GPU/power settings?" y; then
      keep_gpu=1
      gpu_apply_managed
    fi
  fi
  if (( ! keep_gpu )); then
    power_restore_disabled
  fi
}

do_gpu_menu() {
  while true; do
    ui_header
    ui_title "GPU / power settings"
    detect_gpus
    printf '  iGPU: %s   dGPU: %s (%s)\n' "${IGPU_CARD:-none}" "${DGPU_PCI:-none}" "${NVIDIA_VERSION:-?}"
    printf '  Stored mode: %s\n\n' "$(state_get gpu_mode "${GPU_MODE:-offload}")"
    ui_menu "GPU / power" \
      "Set offload mode (desktop on iGPU, games on dGPU - recommended)" \
      "Full NVIDIA mode (envycontrol, reboot)" \
      "Hybrid mode (envycontrol)" \
      "Integrated-only mode (envycontrol)" \
      "GPU diagnostics (gpu-doctor)" \
      "Change power profile" \
      "Install CLI tools (prismify, game-run, gpu-doctor, gpu-mode)" \
      "Back" || return 0
    case $MENU_RESULT in
      0) state_set gpu_mode offload; gpu_apply_managed ;;
      1) gpu_switch_mode nvidia ;;
      2) gpu_switch_mode hybrid ;;
      3) gpu_switch_mode integrated ;;
      4) gpu_doctor ;;
      5) gpu_power_profile_menu ;;
      6) install_cli_tools ;;
      7) return 0 ;;
    esac
    ui_pause
  done
}

gpu_power_profile_menu() {
  detect_power_daemon
  ui_header
  ui_menu "Power profile" "power-saver" "balanced" "performance" "Back" || return 0
  case $MENU_RESULT in
    0) power_set_profile power-saver ;;
    1) power_set_profile balanced ;;
    2) power_set_profile performance ;;
    3) return 0 ;;
  esac
}

cycle_setting() {
  # cycle_setting <variable> <value...>
  local var=$1; shift
  local -a vals=("$@")
  local cur i next
  eval "cur=\${$var:-}"
  for ((i=0; i<${#vals[@]}; i++)); do
    if [[ ${vals[i]} == "$cur" ]]; then
      next=${vals[$(((i+1)%${#vals[@]}))]}
      eval "$var=\$next"
      return 0
    fi
  done
  eval "$var=\${vals[0]}"
}

do_settings_menu() {
  while true; do
    ui_header
    ui_title "Settings"
    printf '  1) Default GPU mode        : %s\n' "${GPU_MODE}"
    printf '  2) Power daemon            : %s\n' "${POWER_DAEMON}"
    printf '  3) Keep packages on remove : %s\n' "${KEEP_PKGS}"
    printf '  4) Full system upgrade     : %s\n' "${FULL_UPGRADE}"
    printf '  5) Save and return\n\n'
    ui_menu "Change a setting" \
      "Default GPU mode (offload/nvidia)" \
      "Power daemon (ppd/none)" \
      "Keep packages on remove (ask/yes/no)" \
      "Full system upgrade (ask/yes/no)" \
      "Save and return" || return 0
    case $MENU_RESULT in
      0) cycle_setting GPU_MODE offload nvidia ;;
      1) cycle_setting POWER_DAEMON ppd none ;;
      2) cycle_setting KEEP_PKGS ask yes no ;;
      3) cycle_setting FULL_UPGRADE ask yes no ;;
      4) settings_save; ok "Settings saved: $SETTINGS_FILE"; return 0 ;;
    esac
  done
}

self_test() {
  local rc=0 f id
  local pcount=0
  printf '%s\n' "== Prismify self-test =="
  for f in common ui detect state backup pkg gpu power preset install components; do
    if [[ -r "$ROOT_DIR/lib/$f.sh" ]]; then
      printf 'ok   lib/%s.sh\n' "$f"
    else
      printf 'FAIL lib/%s.sh missing\n' "$f"; rc=1
    fi
  done
  for f in launcher.sh dots/prismify/niri/config.kdl dots/prismify/bin/prismify-setup; do
    if [[ -r "$ROOT_DIR/$f" ]]; then
      printf 'ok   %s\n' "$f"
    else
      printf 'FAIL %s missing\n' "$f"; rc=1
    fi
  done
  for f in bin/game-run bin/gpu-doctor bin/gpu-mode; do
    if [[ -x "$ROOT_DIR/$f" ]]; then
      printf 'ok   %s\n' "$f"
    else
      printf 'FAIL %s missing or not executable\n' "$f"; rc=1
    fi
  done
  while IFS= read -r id; do
    pcount=$((pcount+1))
    if preset_validate "$id"; then
      printf 'ok   preset %-12s valid\n' "$id"
    else
      printf 'FAIL preset %-12s invalid\n' "$id"; rc=1
    fi
  done < <(preset_names)
  if (( pcount == 0 )); then
    printf 'FAIL no presets found\n'; rc=1
  fi
  if (( rc == 0 )); then
    printf '%s\n' "== self-test: OK =="
  else
    printf '%s\n' "== self-test: FAILED =="
  fi
  return $rc
}

main_menu() {
  local installed preset gpu_line mode_line ppd_txt inst_line install_label
  while true; do
    ui_clear
    detect_gpus
    detect_power_daemon
    installed=$(state_installed)
    preset=$(state_get preset none)
    mode_line=$(state_get gpu_mode "${GPU_MODE:-offload}")
    ppd_txt="disabled"
    (( ${PPD_ACTIVE:-0} )) && ppd_txt="enabled"

    if [[ $installed == yes ]]; then
      inst_line="yes ($preset)"
    else
      inst_line="no"
    fi
    if [[ -n ${DGPU_PCI:-} ]]; then
      gpu_line="iGPU ${IGPU_CARD:-?} + dGPU ${DGPU_PCI} (${NVIDIA_VERSION:-none})"
    else
      gpu_line="iGPU ${IGPU_CARD:-none}"
    fi

    printf '  %sSTATUS%s\n' "$C_CYAN$C_BOLD" "$C_RESET"
    printf '   %s•%s Installed : %s\n' "$C_GREEN" "$C_RESET" "$inst_line"
    printf '   %s•%s GPU       : %s\n' "$C_GREEN" "$C_RESET" "$gpu_line"
    printf '   %s•%s GPU mode  : %s\n' "$C_GREEN" "$C_RESET" "$mode_line"
    printf '   %s•%s Compositor: niri\n' "$C_GREEN" "$C_RESET"
    printf '   %s•%s Distro    : %s\n' "$C_GREEN" "$C_RESET" "$DISTRO_NAME"
    printf '   %s•%s Version   : %s\n' "$C_GREEN" "$C_RESET" "$APP_VERSION"
    printf '   %s•%s PPD       : %s\n' "$C_GREEN" "$C_RESET" "$ppd_txt"
    printf '\n'
    printf '  %sWHAT IT DOES%s\n' "$C_CYAN$C_BOLD" "$C_RESET"
    printf '   %s•%s Installs Niri + Dux Shell and the Prismify configuration\n' "$C_DIM" "$C_RESET"
    printf '   %s•%s Applies presets: minimal, daily, gaming, developer, all-in-one, custom\n' "$C_DIM" "$C_RESET"
    printf '   %s•%s Configures NVIDIA power management (RTD3, Dynamic Boost, suspend)\n' "$C_DIM" "$C_RESET"
    printf '   %s•%s Offloads games to the dGPU on demand (prime offload)\n' "$C_DIM" "$C_RESET"
    printf '   %s•%s Takes a backup at every step; rollback restores it\n' "$C_DIM" "$C_RESET"
    ui_hr
    ui_banner

    install_label="Install Prismify"
    [[ $installed == yes ]] && install_label="Reinstall Prismify (on top of current)"
    ui_menu "Main menu - what do you want to do?" \
      "$install_label" \
      "Update Prismify - packages and configuration" \
      "Uninstall Prismify - remove files (keeps your files)" \
      "Presets - install missing packages for a preset" \
      "GPU / power settings - offload, full mode, diagnostics" \
      "Components & QoL - Niri/Dux setup and QoL packages" \
      "Status and diagnostics - system summary" \
      "Settings - default behavior" \
      "Backups - restore a previous backup" \
      "Exit" || return 0
    case $MENU_RESULT in
      0) prismify_install ;;
      1) prismify_update ;;
      2) do_uninstall ;;
      3) do_presets_menu ;;
      4) do_gpu_menu ;;
      5) components_menu ;;
      6) do_status ;;
      7) do_settings_menu ;;
      8) do_backup_menu ;;
      9) return 0 ;;
    esac
    ui_pause
  done
}

# --- Argument parsing ------------------------------------------------------
ACTION=""
PRESET_ARG=""
ROLLBACK_DIR=""
GPU_ARG=""
JSON=0

while (($#)); do
  case $1 in
    -h|--help) usage; exit 0 ;;
    -V|--version)
      hash=""
      if have git && [[ -d "$ROOT_DIR/.git" ]]; then
        hash=$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null)
      fi
      printf '%s %s%s\n' "$APP_NAME" "$APP_VERSION" "${hash:+ ($hash)}"
      exit 0
      ;;
    --install) ACTION=install ;;
    --update) ACTION=update ;;
    --uninstall) ACTION=uninstall ;;
    --presets) ACTION=presets ;;
    --status) ACTION=status ;;
    --self-test) ACTION=self-test ;;
    --dry-run) DRY_RUN=1 ;;
    -y|--yes) ASSUME_YES=1 ;;
    --json) JSON=1 ;;
    --gpu-doctor) ACTION=gpu-doctor ;;
    --settings) ACTION=settings ;;
    --install-tools) ACTION=install-tools ;;
    --preset)
      [[ -n ${2:-} ]] || die "--preset requires a name."
      PRESET_ARG=$2; shift ;;
    --preset=*) PRESET_ARG=${1#*=} ;;
    --gpu)
      [[ -n ${2:-} ]] || die "--gpu requires a mode."
      ACTION=gpu; GPU_ARG=$2; shift ;;
    --gpu=*) ACTION=gpu; GPU_ARG=${1#*=} ;;
    --rollback) ACTION=rollback; ROLLBACK_DIR="" ;;
    --rollback=*) ACTION=rollback; ROLLBACK_DIR=${1#*=} ;;
    *) die "Unknown argument: $1 (see --help)" ;;
  esac
  shift
done

if [[ -n ${PRESET_ARG:-} ]]; then
  case $PRESET_ARG in
    custom) ;;
    *)
      preset_validate "$PRESET_ARG" \
        || die "Invalid --preset '$PRESET_ARG' (minimal|daily|gaming|developer|all-in-one|custom)."
      ;;
  esac
fi

case $ACTION in
  presets)
    if (( JSON )); then
      preset_print_json
    else
      preset_print
    fi
    ;;
  status)
    do_status
    ;;
  self-test)
    self_test || exit 1
    ;;
  rollback)
    preflight
    restore_backup "$ROLLBACK_DIR"
    ;;
  install)
    preflight
    prismify_install
    ;;
  update)
    preflight
    prismify_update
    ;;
  uninstall)
    preflight
    do_uninstall
    ;;
  gpu)
    preflight
    case ${GPU_ARG:-} in
      offload) state_set gpu_mode offload; gpu_apply_managed ;;
      nvidia|integrated|hybrid) gpu_switch_mode "$GPU_ARG" ;;
      *) die "--gpu expects: offload|nvidia|integrated|hybrid" ;;
    esac
    ;;
  gpu-doctor)
    preflight
    gpu_doctor
    ;;
  settings)
    preflight
    do_settings_menu
    ;;
  install-tools)
    preflight
    install_cli_tools
    ;;
  "")
    preflight
    main_menu
    ;;
esac
