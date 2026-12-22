#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Prismify - install, update and uninstall

# --- Ownership-tracked copy ------------------------------------------------
_track_created_dirs() {
  local d=$1 cur
  local -a missing=()
  cur=$d
  while [[ -n $cur && $cur != "/" && ! -e $cur ]]; do
    missing=("$cur" "${missing[@]}")
    cur=$(dirname "$cur")
  done
  (( DRY_RUN )) || mkdir -p "$d"
  local m
  for m in "${missing[@]}"; do state_add_dir "$m"; done
}

copy_tree_tracked() {
  local src=$1 dst=$2 f rel target
  if [[ ! -e $src && ! -L $src ]]; then
    warn "Source missing, skipped: $src"
    return 1
  fi
  if [[ -d $src ]]; then
    _track_created_dirs "$dst"
    while IFS= read -r -d '' f; do
      rel=${f#"$src"/}
      target="$dst/$rel"
      _track_created_dirs "$(dirname "$target")"
      if [[ -e $target || -L $target ]]; then backup_path "$target"; fi
      if (( DRY_RUN )); then
        printf '%s\n' "${C_DIM}[dry-run] copy:${C_RESET} $f -> $target"
      else
        cp -a "$f" "$target"
      fi
      state_add_path "$target"
    done < <(find "$src" -mindepth 1 \( -type f -o -type l \) -print0)
  else
    if [[ -d $dst || $dst == */ ]]; then
      target="$dst/$(basename "$src")"
    else
      target="$dst"
    fi
    _track_created_dirs "$(dirname "$target")"
    if [[ -e $target || -L $target ]]; then backup_path "$target"; fi
    if (( DRY_RUN )); then
      printf '%s\n' "${C_DIM}[dry-run] copy:${C_RESET} $src -> $target"
    else
      cp -a "$src" "$target"
    fi
    state_add_path "$target"
  fi
}

# --- Package helpers -------------------------------------------------------
_install_list_official() {
  local -a newp=()
  local p
  for p in "$@"; do pkg_installed "$p" || newp+=("$p"); done
  ((${#newp[@]})) || return 0
  pkg_install_official "${newp[@]}" || return 1
  for p in "${newp[@]}"; do state_add_pkg "$p"; done
}

_install_list_aur() {
  local -a newp=()
  local p
  for p in "$@"; do pkg_installed "$p" || newp+=("$p"); done
  ((${#newp[@]})) || return 0
  pkg_install_aur "${newp[@]}" || return 1
  for p in "${newp[@]}"; do state_add_pkg "$p"; done
}

# --- Login manager ---------------------------------------------------------
default_session_cmd() { printf 'niri-session'; }

disable_other_dms() {
  local keep=$1 svc
  for svc in sddm.service gdm.service lightdm.service ly@tty2.service greetd.service; do
    [[ $svc == "$keep" ]] && continue
    if systemctl is-enabled --quiet "$svc" 2>/dev/null; then
      as_root systemctl disable "$svc" 2>/dev/null || true
    fi
  done
}

install_greetd_tuigreet() {
  local cmd=${1:-} content
  [[ -n $cmd ]] || cmd=$(default_session_cmd)
  pkg_install_official greetd greetd-tuigreet || { warn "Could not install greetd/tuigreet."; return 1; }
  content="[terminal]
vt = 1

[default_session]
command = \"tuigreet --time --remember --cmd $cmd\"
user = \"greeter\""
  write_root_file /etc/greetd/config.toml "$content" no
  disable_other_dms greetd.service
  as_root systemctl enable greetd.service 2>/dev/null || true
  ok "Login manager ready: greetd + tuigreet."
}

install_login_manager() {
  detect_display_manager
  if [[ -n ${DM:-} ]]; then
    info "Display manager already present: $DM (kept)."
    return 0
  fi
  info "Installing the recommended login manager: greetd + tuigreet"
  install_greetd_tuigreet
}

# --- Prismify dots copy ----------------------------------------------------
_prismify_copy_dots() {
  local pair src dst
  local -a map=(
    "niri:.config/niri"
    "dms:.config/dms"
    "alacritty:.config/alacritty"
    "wallpapers:.local/share/prismify/wallpapers"
    "bin/prismify-setup:.local/bin/prismify-setup"
  )
  for pair in "${map[@]}"; do
    src="$ROOT_DIR/dots/prismify/${pair%%:*}"
    dst=${pair#*:}
    [[ $dst == /* ]] || dst="$HOME/$dst"
    if [[ ! -e $src ]]; then
      warn "Prismify source missing, skipped: $src"
      continue
    fi
    copy_tree_tracked "$src" "$dst"
  done
}

# --- Install / update / uninstall ------------------------------------------
prismify_install() {
  if [[ $(state_installed) == yes ]]; then
    warn "Prismify is already installed (preset: $(state_get preset none))."
    confirm "Reinstall/update on top of the current installation?" y || return 0
  fi

  choose_preset || return 1
  preset_summary "$PRESET"
  confirm "Start installation?" y || return 1

  sudo_keepalive
  state_init
  pkg_update
  install_niri_essentials
  apply_preset "$PRESET"
  install_login_manager

  info "Installing Prismify configuration..."
  _prismify_copy_dots

  state_set installed yes
  state_set installed_at "$(date -Is)"
  state_set preset "$PRESET"
  state_set gpu_mode "$(state_get gpu_mode "${GPU_MODE:-offload}")"
  log "install complete preset=$PRESET"

  gpu_apply_managed

  ok "Prismify installed (preset: $PRESET)"
  ui_hr
  printf '%s\n' "Next step: log out and start the Niri session (niri-session), then run: prismify-setup"
}

prismify_update() {
  if [[ $(state_installed) != yes ]]; then
    info "Prismify is not installed; starting a fresh install."
    prismify_install
    return 0
  fi

  if [[ -n ${PRESET_ARG:-} ]]; then
    PRESET=$PRESET_ARG
  else
    PRESET=$(state_get preset daily)
    if [[ $PRESET != custom ]] && ! preset_validate "$PRESET"; then
      warn "Stored preset '$PRESET' is invalid; choose a preset."
      choose_preset || return 1
    fi
  fi

  preset_summary "$PRESET"
  confirm "Update packages and Prismify configuration?" y || return 1

  sudo_keepalive
  state_init
  pkg_update
  install_niri_essentials
  apply_preset "$PRESET"
  install_login_manager

  backup_begin "update" >/dev/null
  _prismify_copy_dots

  state_set installed yes
  state_set installed_at "$(date -Is)"
  state_set preset "$PRESET"

  gpu_apply_managed

  ok "Prismify updated (preset: $PRESET)"
}

prismify_uninstall_files() {
  state_init
  [[ $(state_installed) == yes ]] || { warn "Prismify is not installed."; return 0; }
  info "Uninstalling Prismify files..."
  backup_begin "uninstall" >/dev/null
  local p count=0
  if [[ -s $OWNED_PATHS ]]; then
    while IFS= read -r p; do
      [[ -n $p ]] || continue
      [[ -e $p || -L $p ]] || continue
      ((count++))
    done <"$OWNED_PATHS"
  fi
  info "Tracked files to remove: $count"
  if [[ -s $OWNED_PATHS ]]; then
    while IFS= read -r p; do
      [[ -n $p ]] || continue
      [[ -e $p || -L $p ]] || continue
      backup_path "$p"
      if (( DRY_RUN )); then
        printf '%s\n' "${C_DIM}[dry-run] remove:${C_RESET} $p"
      elif [[ $p == "$HOME"/* || $p != /* ]]; then
        rm -f -- "$p"
      else
        as_root rm -f -- "$p"
      fi
    done <"$OWNED_PATHS"
  fi
  if [[ -s $CREATED_DIRS ]]; then
    while IFS= read -r p; do
      [[ -d $p ]] || continue
      if (( DRY_RUN )); then
        printf '%s\n' "${C_DIM}[dry-run] rmdir:${C_RESET} $p"
      else
        rmdir -- "$p" 2>/dev/null || true
      fi
    done < <(awk '{print length"\t"$0}' "$CREATED_DIRS" | sort -rn | cut -f2-)
  fi
  state_clear_owned
  state_clear_installed
  ok "Prismify files removed. Your own files were left untouched."
}

# --- CLI tools -------------------------------------------------------------
install_cli_tools() {
  local tmp b
  if (( DRY_RUN )); then
    printf '%s\n' "${C_DIM}[dry-run] /usr/local/bin/{prismify,game-run,gpu-doctor,gpu-mode}${C_RESET}"
    return 0
  fi
  as_root install -d /usr/local/bin
  tmp=$(mktemp)
  cat >"$tmp" <<EOF
#!/usr/bin/env bash
exec "$ROOT_DIR/launcher.sh" "\$@"
EOF
  as_root install -m755 "$tmp" /usr/local/bin/prismify
  rm -f "$tmp"
  for b in game-run gpu-doctor gpu-mode; do
    if [[ -f "$ROOT_DIR/bin/$b" ]]; then
      as_root install -m755 "$ROOT_DIR/bin/$b" "/usr/local/bin/$b"
    fi
  done
  ok "CLI tools installed: prismify, game-run, gpu-doctor, gpu-mode"
}
