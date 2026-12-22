# Prismify

**Prismify** — a custom Niri + Dux Shell dots package with a ready-to-use
launcher that helps set up and manage the desktop on Arch Linux and Arch-based
systems.

![Prismify launcher](assets/screenshot.png)

Prismify is a custom dots collection plus a ready-made launcher: it ships a
curated Niri + Dux Shell configuration, wallpapers, terminal theme, and a
launcher that helps apply the configuration, add supporting packages based on
the selected preset, set up a login manager, and configure the hybrid GPU
layer. Only the core pieces needed for Prismify were taken from the
DotsWithRice project.

## Features

- **Custom Niri + Dux Shell dots** — bundled config, wallpapers, plugin, and terminal theme
- **Ready-to-use setup launcher** — guides configuration and package setup
- **Preset system** — minimal, daily, gaming, developer, all-in-one, custom
- **Ownership tracking** — only files placed by Prismify are removed
- **Backups and rollback** — a backup is taken before every install/removal
- **Hybrid GPU** — desktop on the iGPU, games on the NVIDIA dGPU (PRIME
  offload), RTD3 power management, full modes via `envycontrol`
- **Power profiles** — `power-profiles-daemon`
- **Niri/Dux QoL packages** — optional installs from the Components & QoL menu
- **CLI/TUI** — pure Bash + ANSI interface, no external TUI dependencies
- **Center-ready** — `--json` output and a single `prismify` CLI entry point

## Requirements

| Requirement | Notes |
|---|---|
| Arch or `ID_LIKE=arch` | Arch-based distributions (CachyOS, EndeavourOS, etc.) |
| `x86_64` | 32-bit is untested |
| `sudo`, `git`, `curl` | Used during installation |
| AUR helper | `paru`/`yay`; if missing, `paru-bin` is bootstrapped with confirmation |

## Setup

```bash
git clone https://github.com/Stegizm/Prismify.git
cd Prismify
./launcher.sh
```

To make the CLI tools available system-wide:

```bash
./launcher.sh --install-tools
```

This places `prismify`, `game-run`, `gpu-doctor`, and `gpu-mode` into
`/usr/local/bin`.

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
| `./launcher.sh --install` | Install Prismify (prompts for a preset) |
| `./launcher.sh --install --preset gaming` | Install directly with a preset |
| `./launcher.sh --update` | Update packages and Prismify configuration |
| `./launcher.sh --uninstall` | Remove Prismify files |
| `./launcher.sh --presets` | List presets |
| `./launcher.sh --presets --json` | List presets as JSON |
| `./launcher.sh --status` | Show status summary |
| `./launcher.sh --status --json` | Show status summary (JSON) |
| `./launcher.sh --gpu offload` | Desktop on iGPU, games on dGPU (recommended) |
| `./launcher.sh --gpu nvidia` | Full NVIDIA mode (envycontrol, reboot) |
| `./launcher.sh --gpu integrated` | Integrated-only mode |
| `./launcher.sh --gpu hybrid` | Hybrid mode |
| `./launcher.sh --gpu-doctor` | GPU diagnostics |
| `./launcher.sh --settings` | Open the settings menu |
| `./launcher.sh --install-tools` | Install CLI tools |
| `./launcher.sh --rollback[=DIR]` | Restore a backup |
| `./launcher.sh --self-test` | Validate libs, presets, and assets |

General flags: `--dry-run`, `-y/--yes`, `--json`, `-h/--help`, `-V/--version`.

## Presets

Preset definitions live in `presets/*.preset` and package lists in
`presets/components/*.pkgs`.

| Preset | Contents |
|---|---|
| `minimal` | Prismify + Niri + Dux Shell + portals + greetd (no extra packages) |
| `daily` | minimal + PipeWire, NetworkManager, Bluetooth, portals, fonts, alacritty |
| `gaming` | daily + Steam, Lutris, Heroic/Faugus, Mangohud, Goverlay, Gamescope, Wine/Proton, 32-bit |
| `developer` | daily + base-devel, git, neovim, tmux, ripgrep, fd, fzf, jq |
| `all-in-one` | daily + gaming + developer |
| `custom` | Prompts for each component individually |

The gaming preset requires multilib; it is enabled with confirmation if
disabled. CachyOS-specific packages are used when available, otherwise
Arch/AUR fallbacks are used.

## Login manager

An existing display manager is kept. If none is present, `greetd + tuigreet` is
installed and the session command in `/etc/greetd/config.toml` is set to
`niri-session`.

## Prismify configuration

The working Prismify configuration and default wallpapers live under
`dots/prismify/`:

- `dots/prismify/niri/` → `~/.config/niri` (Niri + DMS KDL fragments)
- `dots/prismify/dms/` → `~/.config/dms` (DMS settings, browser themes, plugin)
- `dots/prismify/alacritty/` → `~/.config/alacritty` (terminal and DMS theme)
- `dots/prismify/wallpapers/` → `~/.local/share/prismify/wallpapers`
- `dots/prismify/bin/prismify-setup` → `~/.local/bin/prismify-setup`

Run this once after the first Niri login:

```bash
prismify-setup
```

This runs `dms setup` to generate DMS fragments, runs `niri validate`, sets the
default wallpaper (`prismify-3.png`), writes the same image to
`~/.config/background`, and reminds you to run `dms restart`.

## Hybrid GPU

Offload mode (default): the desktop runs on the iGPU and the NVIDIA dGPU only
wakes when needed. Environment variables are written to
`~/.config/environment.d/90-prismify-gpu.conf` and remain independent of the
dots files even if Prismify is uninstalled.

```bash
game-run %command%          # Steam -> game properties -> launch options
game-run wine game.exe
```

RTD3/power files:

- `/etc/udev/rules.d/80-prismify-nvidia-pm.rules`
- `/etc/modprobe.d/prismify-nvidia.conf`

## Directory layout

```text
Prismify/
├── launcher.sh
├── lib/{common,ui,detect,pkg,state,backup,gpu,power,preset,install,components}.sh
├── presets/{minimal,daily,gaming,developer,all-in-one}.preset
├── presets/components/{base,gaming,gaming-32,dev}.pkgs
├── dots/prismify/{niri/,dms/,alacritty/,wallpapers/,bin/prismify-setup}
├── bin/{game-run,gpu-doctor,gpu-mode}
├── tests/{smoke,ownership,preset}.sh
└── .github/workflows/ci.yml
```

Runtime paths:

| Path | Contents |
|---|---|
| `~/.config/prismify/settings.conf` | Settings |
| `~/.local/state/prismify/state.conf` | Install state, preset, GPU mode |
| `~/.local/state/prismify/owned.paths` | Files owned by Prismify |
| `~/.local/state/prismify/owned.pkgs` | Installed packages |
| `~/.local/state/prismify/created.dirs` | Directories created by Prismify |
| `~/.local/state/prismify/backups/` | Backups |
| `~/.local/state/prismify/logs/` | Install logs |

## Tests

```bash
bash tests/smoke.sh
bash tests/ownership.sh
bash tests/preset.sh
```

Tests do not modify the system; they use isolated `HOME`/`XDG_*` directories.

## License

This project is licensed under the **MIT License**. Copyright (c) 2026 Stegizm.

The core idea and some helper layers were adapted from the
[DotsWithRice](https://github.com/Stegizm/DotsWithRice) project (same author,
Stegizm).
