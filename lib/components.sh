#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Prismify - Niri/Dux essentials and QoL packages

install_niri_essentials() {
  info "Installing Niri + Dux Shell + portals..."
  pkg_install_official niri dux-shell xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-gnome \
    || warn "Could not install Niri/Dux packages."
}

niri_dux_setup() {
  if [[ -z ${NIRI_SOCKET:-} ]]; then
    warn "Run this inside a Niri session."
    return 1
  fi
  have dms || { warn "Dux Shell (dms) is not installed."; return 1; }
  info "Configuring Prismify / Dux Shell for Niri..."
  dms setup || warn "dms setup reported an error."
  niri validate || warn "niri validate reported an error."
  ok "Prismify shell configuration applied. Restart it with: dms restart"
}

# --- QoL catalog -----------------------------------------------------------
_qol_category_count=6

_qol_category_name() {
  case $1 in
    0) printf 'Portals & clipboard' ;;
    1) printf 'Screenshots & recording' ;;
    2) printf 'Display & idle' ;;
    3) printf 'Audio & media' ;;
    4) printf 'System integration' ;;
    5) printf 'Wayland & theming' ;;
  esac
}

_qol_category_items() {
  case $1 in
    0) printf '%s\n' \
      'xdg-desktop-portal-gnome|GNOME portal (screencast for Niri)' \
      'xdg-desktop-portal-gtk|GTK file pickers' \
      'wl-clipboard|Wayland clipboard CLI' \
      'cliphist|Clipboard history' ;;
    1) printf '%s\n' \
      'grim|Screenshot tool' \
      'slurp|Region selector' \
      'satty|Screenshot annotation' \
      'wf-recorder|Screen recorder' \
      'gpu-screen-recorder|GPU screen recorder' ;;
    2) printf '%s\n' \
      'swayidle|Idle daemon' \
      'swaybg|Wallpaper daemon' \
      'brightnessctl|Brightness control' \
      'wlsunset|Night light' ;;
    3) printf '%s\n' \
      'playerctl|Media control' \
      'pamixer|Volume CLI' \
      'pavucontrol|Audio GUI' ;;
    4) printf '%s\n' \
      'upower|Battery and power info' \
      'network-manager-applet|Network tray' \
      'blueman|Bluetooth manager' ;;
    5) printf '%s\n' \
      'qt5-wayland|Qt5 Wayland support' \
      'qt6-wayland|Qt6 Wayland support' \
      'xdg-utils|XDG utilities' \
      'nwg-look|GTK settings editor' ;;
  esac
}

_qol_install_category() {
  local c=$1 line pkg desc
  local -a pkgs=() labels=()
  while IFS='|' read -r pkg desc; do
    [[ -n $pkg ]] || continue
    pkgs+=("$pkg")
    if pkg_installed "$pkg"; then
      labels+=("$pkg - $desc [installed]")
    else
      labels+=("$pkg - $desc")
    fi
  done < <(_qol_category_items "$c")

  ui_header
  ui_title "QoL: $(_qol_category_name "$c")"
  ui_multiselect "Select packages to install (Space toggles)" "${labels[@]}" || return 0
  ((${#MULTI_RESULT[@]})) || { info "No packages selected."; ui_pause; return 0; }

  local -a chosen=()
  local idx
  for idx in "${MULTI_RESULT[@]}"; do chosen+=("${pkgs[idx]}"); done
  info "Installing: ${chosen[*]}"
  pkg_install_official "${chosen[@]}" || warn "Some packages could not be installed."
  ok "QoL install finished."
  ui_pause
}

components_qol_menu() {
  local c label total inst line pkg
  while true; do
    local -a cat_labels=()
    for ((c=0; c<_qol_category_count; c++)); do
      total=0; inst=0
      while IFS='|' read -r pkg _; do
        [[ -n $pkg ]] || continue
        ((total++))
        pkg_installed "$pkg" && ((inst++))
      done < <(_qol_category_items "$c")
      cat_labels+=("$(_qol_category_name "$c")  ($inst/$total installed)")
    done
    cat_labels+=("Back")
    ui_header
    ui_title "Install QoL packages"
    ui_menu "Choose a QoL category" "${cat_labels[@]}" || return 0
    (( MENU_RESULT == _qol_category_count )) && return 0
    _qol_install_category "$MENU_RESULT"
  done
}

# --- Components & QoL menu -------------------------------------------------
components_menu() {
  local sess
  while true; do
    ui_header
    ui_title "Components & QoL"
    sess="no"
    [[ -n ${NIRI_SOCKET:-} ]] && sess="yes"
    printf '  Compositor: niri    Niri session: %s\n\n' "$sess"
    ui_menu "Components & QoL" \
      "Install Niri/Dux essentials (niri, dux-shell, portals)" \
      "Configure Prismify shell (dms setup, requires a Niri session)" \
      "Install QoL packages" \
      "Back" || return 0
    case $MENU_RESULT in
      0) install_niri_essentials ;;
      1) niri_dux_setup ;;
      2) components_qol_menu ;;
      3) return 0 ;;
    esac
    ui_pause
  done
}
