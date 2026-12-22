<div align="center">

# Prismify

**Custom Niri + Dux Shell dots with a ready-to-use setup and management launcher.**

Built for Arch Linux and Arch-based systems.

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Version](https://img.shields.io/github/v/tag/Stegizm/Prismify?label=version&color=blue)](https://github.com/Stegizm/Prismify/releases)
[![Platform](https://img.shields.io/badge/platform-Arch%20%7C%20Arch--based-1793D1)](https://archlinux.org)
[![Shell](https://img.shields.io/badge/shell-Bash%205.x-4EAA25)](https://www.gnu.org/software/bash/)
[![CI](https://img.shields.io/github/actions/workflow/status/Stegizm/Prismify/ci.yml?branch=main&label=CI)](https://github.com/Stegizm/Prismify/actions)

<img src="assets/screenshot.png" alt="Prismify launcher" width="720">

</div>

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Requirements](#requirements)
- [Quick Start](#quick-start)
- [Usage](#usage)
- [Presets](#presets)
- [Configuration](#configuration)
- [Login Manager](#login-manager)
- [Hybrid GPU](#hybrid-gpu)
- [Components & QoL](#components--qol)
- [Updating](#updating)
- [Runtime Paths](#runtime-paths)
- [Project Structure](#project-structure)
- [Testing](#testing)
- [Roadmap](#roadmap)
- [License](#license)

---

## Overview

Prismify is a **custom dots package** and a **ready-to-use launcher** in one.
It ships a curated Niri + Dux Shell desktop configuration and provides a
single-product launcher that helps you apply that configuration, add
supporting packages through presets, set up a login manager, and configure the
hybrid GPU layer.

Only the core building blocks required for Prismify were adapted from the
[DotsWithRice](https://github.com/Stegizm/DotsWithRice) project. Hyprland
support and the multi-dots registry were intentionally left out.

### Design principles

- **Single product** — Prismify is the only target; no dots switching or
  registry to maintain.
- **Data-driven presets** — package lists live in plain files under
  `presets/`, making them easy to inspect and later manage from Prismify
  Center.
- **Safe by default** — ownership tracking, backups before changes, and
  `--dry-run` previews.
- **No hidden dependencies** — pure Bash and ANSI UI; no `gum`, `whiptail`,
  or `fzf` required.

---

## Features

| Area | What Prismify provides |
|---|---|
| **Custom dots** | Niri config, DMS fragments, DMS settings, browser CSS, DankLauncherKeys plugin, Alacritty theme, and wallpapers |
| **Presets** | `minimal`, `daily`, `gaming`, `developer`, `all-in-one`, `custom` |
| **Ownership tracking** | Only files placed by Prismify are removed on uninstall; your own files are preserved |
| **Backups & rollback** | A backup is taken before install, update, and uninstall; restore with `--rollback` |
| **Hybrid GPU** | Desktop on the iGPU, games on the NVIDIA dGPU via PRIME offload, RTD3 power management, full modes via `envycontrol` |
| **Power profiles** | `power-profiles-daemon` integration with TLP/auto-cpufreq conflict handling |
| **QoL catalog** | Optional Niri/Dux-compatible packages from the Components & QoL menu |
| **CLI & TUI** | Interactive menus plus a non-interactive CLI |
| **Center-ready** | Machine-readable `--json` output and a single `prismify` CLI entry point |

---

## Requirements

| Requirement | Notes |
|---|---|
| Arch Linux or `ID_LIKE=arch` | Arch-based distributions such as CachyOS and EndeavourOS |
| `x86_64` | 32-bit systems are untested |
| `sudo`, `git`, `curl` | Used during setup |
| AUR helper | `paru` or `yay`; if missing, `paru-bin` is bootstrapped with confirmation |
| Niri session | Required for `prismify-setup` and the shell configuration step |

---

## Quick Start

```bash
git clone https://github.com/Stegizm/Prismify.git
cd Prismify
./launcher.sh
```

The launcher guides you through preset selection, package setup, login manager
configuration, and the Prismify configuration files.

To make the CLI tools available system-wide:

```bash
./launcher.sh --install-tools
```

This installs `prismify`, `game-run`, `gpu-doctor`, and `gpu-mode` into
`/usr/local/bin`.

After your first Niri login, run once:

```bash
prismify-setup
```

This generates the DMS fragments with `dms setup`, validates the Niri config,
sets the default wallpaper, updates `~/.config/background`, and reminds you to
restart the shell.

---

## Usage

### Interactive

```bash
./launcher.sh
```

Main menu:

```text
Install Prismify / Reinstall Prismify
Update Prismify - packages and configuration
Uninstall Prismify - remove files (keeps your files)
Presets - install missing packages for a preset
GPU / power settings - offload, full mode, diagnostics
Components & QoL - Niri/Dux setup and QoL packages
Status and diagnostics - system summary
Settings - default behavior
Backups - restore a previous backup
Exit
```

### Command line

| Command | Description |
|---|---|
| `./launcher.sh --install` | Set up Prismify (prompts for a preset) |
| `./launcher.sh --install --preset gaming` | Set up directly with a preset |
| `./launcher.sh --update` | Update packages and Prismify configuration |
| `./launcher.sh --uninstall` | Remove Prismify files |
| `./launcher.sh --presets` | List available presets |
| `./launcher.sh --presets --json` | List presets as JSON |
| `./launcher.sh --status` | Show the status summary |
| `./launcher.sh --status --json` | Show the status summary as JSON |
| `./launcher.sh --gpu offload` | Desktop on iGPU, games on dGPU (recommended) |
| `./launcher.sh --gpu nvidia` | Full NVIDIA mode (envycontrol, reboot required) |
| `./launcher.sh --gpu integrated` | Integrated-only mode |
| `./launcher.sh --gpu hybrid` | Hybrid mode |
| `./launcher.sh --gpu-doctor` | Run GPU diagnostics |
| `./launcher.sh --settings` | Open the settings menu |
| `./launcher.sh --install-tools` | Install CLI tools into `/usr/local/bin` |
| `./launcher.sh --rollback[=DIR]` | Restore a backup (latest if `DIR` is omitted) |
| `./launcher.sh --self-test` | Validate libs, presets, and bundled assets |

General flags: `--dry-run`, `-y/--yes`, `--json`, `-h/--help`, `-V/--version`.

---

## Presets

Preset definitions live in `presets/*.preset` and package lists in
`presets/components/*.pkgs`. The core Prismify stack is included in every
preset.

| Preset | Contents |
|---|---|
| `minimal` | Prismify + Niri + Dux Shell + portals + greetd (no extra packages) |
| `daily` | minimal + PipeWire, NetworkManager, Bluetooth, portals, fonts, Alacritty |
| `gaming` | daily + Steam, Lutris, Heroic/Faugus, Mangohud, Goverlay, Gamescope, Wine/Proton, 32-bit libraries |
| `developer` | daily + base-devel, git, neovim, tmux, ripgrep, fd, fzf, jq |
| `all-in-one` | daily + gaming + developer |
| `custom` | Prompts for each component individually |

Notes:

- The gaming preset requires the `multilib` repository. If it is disabled,
  Prismify asks for confirmation before enabling it.
- CachyOS-specific packages are used when available; otherwise Arch/AUR
  fallbacks are selected automatically.
- Presets are additive: switching presets installs missing packages without
  removing packages already present.

---

## Configuration

The Prismify dots live under `dots/prismify/`:

| Source | Installed to | Purpose |
|---|---|---|
| `dots/prismify/niri/` | `~/.config/niri` | Niri config and DMS KDL fragments |
| `dots/prismify/dms/` | `~/.config/dms` | DMS settings, browser themes, plugin |
| `dots/prismify/alacritty/` | `~/.config/alacritty` | Terminal config and DMS theme |
| `dots/prismify/wallpapers/` | `~/.local/share/prismify/wallpapers` | Default Prismify wallpapers |
| `dots/prismify/bin/prismify-setup` | `~/.local/bin/prismify-setup` | First-run Niri/DMS setup helper |

`prismify-setup`:

1. Runs `dms setup` to generate the DMS fragments.
2. Runs `niri validate`.
3. Sets the default wallpaper (`prismify-3.png`).
4. Copies the wallpaper to `~/.config/background`.
5. Reminds you to run `dms restart`.

---

## Login Manager

- If a display manager is already installed, Prismify keeps it.
- If none is present, Prismify sets up `greetd + tuigreet` and configures
  `/etc/greetd/config.toml` to start `niri-session`.

---

## Hybrid GPU

Offload mode is the default: the desktop renders on the iGPU and the NVIDIA
dGPU wakes only when needed.

Environment variables are written to:

```text
~/.config/environment.d/90-prismify-gpu.conf
```

This layer is independent of the Prismify dots and survives dot updates.

### Running games on the dGPU

```bash
game-run %command%          # Steam -> game properties -> launch options
game-run wine game.exe
```

`game-run` sets the PRIME offload variables and temporarily switches
`power-profiles-daemon` to `performance` while the game runs.

### RTD3 and power files

- `/etc/udev/rules.d/80-prismify-nvidia-pm.rules`
- `/etc/modprobe.d/prismify-nvidia.conf`

Diagnostics:

```bash
./launcher.sh --gpu-doctor
```

---

## Components & QoL

Open **Components & QoL** from the main menu to:

- Set up Niri, Dux Shell, and portals.
- Run the DMS setup helper inside a Niri session.
- Install optional quality-of-life packages by category:
  - Portals & clipboard
  - Screenshots & recording
  - Display & idle
  - Audio & media
  - System integration
  - Wayland & theming

---

## Updating

```bash
./launcher.sh --update
```

The update flow:

1. Runs a full system upgrade (`pacman -Syu`), so `dux-shell` and other
   packages receive upstream updates through the normal package manager.
2. Re-applies the active preset.
3. Re-copies the Prismify configuration with backups and ownership tracking.
4. Re-applies the GPU layer.

Because Prismify customizes Dux Shell through configuration, plugins, and
packaging rather than a fork, upstream Dux Shell updates remain available.
Re-run `prismify-setup` after major Dux Shell updates to regenerate the DMS
fragments and validate the Niri config.

---

## Runtime Paths

| Path | Contents |
|---|---|
| `~/.config/prismify/settings.conf` | Launcher settings |
| `~/.local/state/prismify/state.conf` | Setup state, active preset, GPU mode |
| `~/.local/state/prismify/owned.paths` | Files owned by Prismify |
| `~/.local/state/prismify/owned.pkgs` | Packages installed by Prismify |
| `~/.local/state/prismify/created.dirs` | Directories created by Prismify |
| `~/.local/state/prismify/backups/` | Backups created before changes |
| `~/.local/state/prismify/logs/` | Setup and update logs |

---

## Project Structure

```text
Prismify/
├── launcher.sh
├── lib/
│   ├── common.sh
│   ├── ui.sh
│   ├── detect.sh
│   ├── pkg.sh
│   ├── state.sh
│   ├── backup.sh
│   ├── gpu.sh
│   ├── power.sh
│   ├── preset.sh
│   ├── install.sh
│   └── components.sh
├── presets/
│   ├── minimal.preset
│   ├── daily.preset
│   ├── gaming.preset
│   ├── developer.preset
│   ├── all-in-one.preset
│   └── components/
│       ├── base.pkgs
│       ├── gaming.pkgs
│       ├── gaming-32.pkgs
│       └── dev.pkgs
├── dots/prismify/
│   ├── niri/
│   ├── dms/
│   ├── alacritty/
│   ├── wallpapers/
│   └── bin/prismify-setup
├── bin/
│   ├── game-run
│   ├── gpu-doctor
│   └── gpu-mode
├── tests/
│   ├── smoke.sh
│   ├── ownership.sh
│   └── preset.sh
├── assets/
│   └── screenshot.png
├── .github/workflows/ci.yml
├── CHANGELOG.md
├── LICENSE
└── README.md
```

---

## Testing

```bash
bash tests/smoke.sh
bash tests/ownership.sh
bash tests/preset.sh
```

Tests do not modify the system; they use isolated `HOME` and `XDG_*`
directories. CI runs syntax checks, `shellcheck` (errors only), and all three
test suites.

---

## Roadmap

- **Prismify Center** — a graphical management app for presets, GPU modes,
  components, diagnostics, and backups, built on the existing `prismify` CLI
  and `--json` output.
- **Preset customization** — user-defined presets and per-component selection
  from Prismify Center.
- **Plugin updates** — optional update flow for bundled DMS plugins.

---

## License

Prismify is licensed under the **MIT License**. See [LICENSE](LICENSE) for the
full text.

Copyright (c) 2026 Stegizm.

The core idea and some helper layers were adapted from
[DotsWithRice](https://github.com/Stegizm/DotsWithRice) by the same author.
