#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Prismify - installation presets (data-driven from presets/*.preset)

PRESET=""
P_NAME=""
P_DESCRIPTION=""
P_MULTILIB="no"
P_COMPONENTS=()
COMP_OFFICIAL=()
COMP_AUR=()

preset_names() {
  local n f base
  local -a ordered=(minimal daily gaming developer all-in-one)
  local -A seen=()
  for n in "${ordered[@]}"; do
    if [[ -r "$ROOT_DIR/presets/$n.preset" ]]; then
      printf '%s\n' "$n"
      seen["$n"]=1
    fi
  done
  for f in "$ROOT_DIR"/presets/*.preset; do
    [[ -e $f ]] || continue
    base=$(basename "$f" .preset)
    [[ -n ${seen["$base"]:-} ]] && continue
    printf '%s\n' "$base"
  done
}

preset_load() {
  local name=$1 file line k v
  P_NAME=""; P_DESCRIPTION=""; P_MULTILIB="no"; P_COMPONENTS=()
  file="$ROOT_DIR/presets/$name.preset"
  [[ -r $file ]] || return 1
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    [[ -z $line || $line == \#* ]] && continue
    [[ $line == *=* ]] || continue
    k=${line%%=*}; v=${line#*=}
    case $k in
      name)        P_NAME=$v ;;
      description) P_DESCRIPTION=$v ;;
      multilib)    P_MULTILIB=$v ;;
      components)  read -r -a P_COMPONENTS <<< "$v" ;;
    esac
  done <"$file"
  P_NAME=${P_NAME:-$name}
  return 0
}

preset_validate() {
  local name=$1 c
  preset_load "$name" || return 1
  [[ $P_MULTILIB == yes || $P_MULTILIB == no ]] || return 1
  for c in "${P_COMPONENTS[@]}"; do
    [[ -r "$ROOT_DIR/presets/components/$c.pkgs" ]] || return 1
  done
  return 0
}

choose_preset() {
  local n
  if [[ -n ${PRESET_ARG:-} ]]; then
    if [[ $PRESET_ARG == custom ]]; then
      PRESET=custom
      return 0
    fi
    if preset_validate "$PRESET_ARG"; then
      PRESET=$PRESET_ARG
      return 0
    fi
    die "Invalid --preset '$PRESET_ARG' (minimal|daily|gaming|developer|all-in-one|custom)."
  fi

  local -a names=() labels=()
  while IFS= read -r n; do
    preset_load "$n" || continue
    names+=("$n")
    labels+=("$P_NAME - $P_DESCRIPTION")
  done < <(preset_names)
  labels+=("Custom - ask me for each optional component")

  ui_header
  ui_title "Installation preset"
  printf '  Prismify core is installed in every preset; the preset adds supporting packages.\n\n'
  ui_menu "Choose an installation preset" "${labels[@]}" || return 1
  if (( MENU_RESULT == ${#names[@]} )); then
    PRESET=custom
  else
    PRESET=${names[MENU_RESULT]}
  fi
  return 0
}

preset_summary() {
  local name=$1 comps
  ui_header
  ui_title "Preset summary"
  printf '  Product    : %s\n' "$APP_NAME"
  printf '  Compositor : niri\n'
  if [[ $name == custom ]]; then
    printf '  Preset     : custom\n'
    printf '  Extras     : prompted individually\n'
  else
    preset_load "$name" || return 1
    printf '  Preset     : %s (%s)\n' "$P_NAME" "$name"
    printf '  Details    : %s\n' "$P_DESCRIPTION"
    if ((${#P_COMPONENTS[@]})); then
      comps="${P_COMPONENTS[*]}"
    else
      comps="none"
    fi
    printf '  Components : %s\n' "$comps"
    printf '  Multilib   : %s\n' "$P_MULTILIB"
  fi
  printf '  Core       : Niri, Dux Shell, portals, greetd (niri-session)\n'
  printf '  Upgrade    : full system upgrade before install\n'
  ui_hr
}

preset_print() {
  local n
  printf '%-12s  %-16s  %s\n' "ID" "NAME" "DESCRIPTION"
  printf '%-12s  %-16s  %s\n' "------------" "----------------" "-----------"
  while IFS= read -r n; do
    preset_load "$n" || continue
    printf '%-12s  %-16s  %s\n' "$n" "$P_NAME" "$P_DESCRIPTION"
  done < <(preset_names)
}

preset_print_json() {
  local n first=1
  printf '['
  while IFS= read -r n; do
    preset_load "$n" || continue
    (( first )) || printf ','
    first=0
    printf '{"id":"%s","name":"%s","description":"%s","components":"%s","multilib":"%s"}' \
      "$n" "$P_NAME" "$P_DESCRIPTION" "${P_COMPONENTS[*]:-}" "$P_MULTILIB"
  done < <(preset_names)
  printf ']\n'
}

_preset_install_gaming_extras() {
  local have_aur=0
  ensure_aur_helper nonfatal && have_aur=1 || warn "AUR helper missing; skipping AUR-only gaming extras."

  if pacman -Si heroic-games-launcher-bin >/dev/null 2>&1; then
    _install_list_official heroic-games-launcher-bin || warn "heroic-games-launcher-bin could not be installed."
  elif (( have_aur )); then
    _install_list_aur heroic-games-launcher-bin || warn "heroic-games-launcher-bin (AUR) could not be installed."
  fi

  if pacman -Si faugus-launcher >/dev/null 2>&1; then
    _install_list_official faugus-launcher || warn "faugus-launcher could not be installed."
  elif (( have_aur )); then
    _install_list_aur faugus-launcher-bin || warn "faugus-launcher-bin (AUR) could not be installed."
  fi

  if (( MULTILIB )); then
    if pacman -Si wine-cachyos >/dev/null 2>&1; then
      _install_list_official wine-cachyos || warn "wine-cachyos could not be installed."
    else
      _install_list_official wine-staging || warn "wine-staging could not be installed."
    fi

    if pacman -Si proton-cachyos-slr >/dev/null 2>&1; then
      _install_list_official proton-cachyos-slr || warn "proton-cachyos-slr could not be installed."
    elif (( have_aur )); then
      _install_list_aur proton-ge-custom-bin || warn "proton-ge-custom-bin (AUR) could not be installed."
    fi
  else
    warn "Skipping Wine/Proton packages: multilib is required."
  fi
}

_preset_collect_component() {
  local comp=$1 file line kind rest p
  file="$ROOT_DIR/presets/components/$comp.pkgs"
  [[ -r $file ]] || { warn "Component file missing: $file"; return 1; }
  COMP_OFFICIAL=(); COMP_AUR=()
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    [[ -z $line || $line == \#* ]] && continue
    kind=${line%%[[:space:]]*}
    rest=${line#"$kind"}
    rest=${rest#"${rest%%[![:space:]]*}"}
    case $kind in
      official) for p in $rest; do COMP_OFFICIAL+=("$p"); done ;;
      aur)      for p in $rest; do COMP_AUR+=("$p"); done ;;
      *)        warn "Unknown package entry in $comp.pkgs: $line" ;;
    esac
  done <"$file"
  return 0
}

_preset_install_component() {
  local comp=$1
  _preset_collect_component "$comp" || return 1

  case $comp in
    base)
      info "Installing base desktop stack..."
      ((${#COMP_OFFICIAL[@]})) && { _install_list_official "${COMP_OFFICIAL[@]}" || warn "Some base packages could not be installed."; }
      ((${#COMP_AUR[@]})) && { _install_list_aur "${COMP_AUR[@]}" || warn "Some base AUR packages could not be installed."; }
      as_root systemctl enable --now NetworkManager.service 2>/dev/null || true
      as_root systemctl enable --now bluetooth.service 2>/dev/null || true
      ;;
    gaming)
      info "Installing the full gaming stack (this can take a while)..."
      ((${#COMP_OFFICIAL[@]})) && { _install_list_official "${COMP_OFFICIAL[@]}" || warn "Some gaming packages could not be installed."; }
      ((${#COMP_AUR[@]})) && { _install_list_aur "${COMP_AUR[@]}" || warn "Some AUR gaming packages could not be installed."; }
      _preset_install_gaming_extras
      ;;
    gaming-32)
      if (( MULTILIB )); then
        ((${#COMP_OFFICIAL[@]})) && { _install_list_official "${COMP_OFFICIAL[@]}" || warn "Some 32-bit gaming packages could not be installed."; }
        ((${#COMP_AUR[@]})) && { _install_list_aur "${COMP_AUR[@]}" || warn "Some AUR 32-bit gaming packages could not be installed."; }
      else
        warn "multilib disabled: skipping 32-bit gaming packages."
      fi
      ;;
    dev)
      info "Installing developer tools..."
      ((${#COMP_OFFICIAL[@]})) && { _install_list_official "${COMP_OFFICIAL[@]}" || warn "Some developer packages could not be installed."; }
      ((${#COMP_AUR[@]})) && { _install_list_aur "${COMP_AUR[@]}" || warn "Some developer AUR packages could not be installed."; }
      ;;
    *)
      warn "Unknown component: $comp"
      return 1
      ;;
  esac
  return 0
}

preset_apply() {
  local name=${1:-$PRESET} comp
  PRESET=$name
  detect_multilib
  if [[ $name == custom ]]; then
    apply_custom_preset
    return 0
  fi
  preset_validate "$name" || die "Invalid preset: $name"
  preset_load "$name"
  if [[ $P_MULTILIB == yes ]]; then
    ensure_multilib || warn "multilib is unavailable; 32-bit packages may be skipped."
  fi
  for comp in "${P_COMPONENTS[@]}"; do
    _preset_install_component "$comp"
  done
  state_set preset "$name"
  ok "Preset applied: $P_NAME ($name)"
}

apply_preset() { preset_apply "${1:-$PRESET}"; }

install_base_stack() { _preset_install_component base; }

install_game_pkgs() {
  info "Installing the full gaming stack (this can take a while)..."
  ensure_multilib || warn "multilib is unavailable; 32-bit packages may be skipped."
  _preset_install_component gaming
  _preset_install_component gaming-32
}

install_dev_stack() { _preset_install_component dev; }

maybe_install_base_stack() {
  local ans=0
  case ${INSTALL_BASE_STACK:-ask} in
    yes) ans=1 ;;
    no) ans=0 ;;
    *) confirm "Install the base desktop stack? (pipewire, NetworkManager, portals, fonts, alacritty)" y && ans=1 ;;
  esac
  (( ans )) && install_base_stack
  return 0
}

maybe_install_game_pkgs() {
  local ans=0
  case ${INSTALL_GAME_PKGS:-ask} in
    yes) ans=1 ;;
    no) ans=0 ;;
    *) confirm "Install the full gaming stack? (Steam, Wine, Mangohud, 32-bit, launchers)" y && ans=1 ;;
  esac
  (( ans )) && install_game_pkgs
  return 0
}

maybe_install_dev_stack() {
  local ans=0
  case ${INSTALL_DEV_STACK:-ask} in
    yes) ans=1 ;;
    no) ans=0 ;;
    *) confirm "Install developer tools? (base-devel, git, neovim, tmux, CLI tools)" y && ans=1 ;;
  esac
  (( ans )) && install_dev_stack
  return 0
}

apply_custom_preset() {
  info "Preset: custom"
  maybe_install_base_stack
  maybe_install_game_pkgs
  maybe_install_dev_stack
  state_set preset custom
}
