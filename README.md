# Prismify

**Prismify** — Niri + Dux Shell tabanlı, hazır sistem sunan bir Arch/Arch-based
masaüstü kurulum ve yönetim aracı.

![Prismify launcher](assets/screenshot.png)

Tek ürünlü bir launcher'dır: Prismify yapılandırmasını, seçilen preset'e göre
destekleyici paketleri, giriş yöneticisini ve hibrit GPU katmanını kurar.
DotsWithRice projesinden yalnızca Prismify için gerekli çekirdek parçalar
alınmıştır.

## Özellikler

- **Niri + Dux Shell** tabanlı, tek ürün kurulumu
- **Preset sistemi** — minimal, daily, gaming, developer, all-in-one, custom
- **Sahiplik takibi** — yalnızca Prismify'ın yerleştirdiği dosyalar kaldırılır
- **Yedekleme ve rollback** — her kurulum/kaldırma öncesi yedek
- **Hibrit GPU** — iGPU'da masaüstü, oyunlarda NVIDIA dGPU (PRIME offload),
  RTD3 güç yönetimi, `envycontrol` ile tam modlar
- **Güç profilleri** — `power-profiles-daemon`
- **Niri/Dux QoL paketleri** — Components & QoL menüsünden seçmeli kurulum
- **CLI/TUI** — saf Bash + ANSI arayüz, harici TUI bağımlılığı yok
- **Center hazırlığı** — `--json` çıktıları ve tek `prismify` CLI giriş noktası

## Gereksinimler

| Gereksinim | Not |
|---|---|
| Arch veya `ID_LIKE=arch` | Arch tabanlı dağıtımlar (CachyOS, EndeavourOS vb.) |
| `x86_64` | 32-bit test edilmedi |
| `sudo`, `git`, `curl` | Kurulum sırasında kullanılır |
| AUR helper | `paru`/`yay`; yoksa onayla `paru-bin` kurulur |

## Kurulum

```bash
git clone <prismify-repo> Prismify
cd Prismify
./launcher.sh
```

CLI araçlarını sistem geneline kurmak için:

```bash
./launcher.sh --install-tools
```

Bu komut `/usr/local/bin` altına `prismify`, `game-run`, `gpu-doctor` ve
`gpu-mode` yerleştirir.

## Kullanım

### Etkileşimli

```bash
./launcher.sh
```

Ana menü:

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

### Komut satırı

| Komut | Açıklama |
|---|---|
| `./launcher.sh --install` | Prismify kur (preset sorar) |
| `./launcher.sh --install --preset gaming` | Preset ile doğrudan kur |
| `./launcher.sh --update` | Paketleri ve Prismify yapılandırmasını güncelle |
| `./launcher.sh --uninstall` | Prismify dosyalarını kaldır |
| `./launcher.sh --presets` | Preset'leri listele |
| `./launcher.sh --presets --json` | Preset'leri JSON olarak listele |
| `./launcher.sh --status` | Durum özeti |
| `./launcher.sh --status --json` | Durum özeti (JSON) |
| `./launcher.sh --gpu offload` | Masaüstü iGPU, oyunlar dGPU (önerilen) |
| `./launcher.sh --gpu nvidia` | Tam NVIDIA modu (envycontrol, reboot) |
| `./launcher.sh --gpu integrated` | Sadece iGPU modu |
| `./launcher.sh --gpu hybrid` | Hibrit mod |
| `./launcher.sh --gpu-doctor` | GPU tanılama |
| `./launcher.sh --settings` | Ayarlar menüsü |
| `./launcher.sh --install-tools` | CLI araçlarını kur |
| `./launcher.sh --rollback[=DIR]` | Yedeği geri yükle |
| `./launcher.sh --self-test` | Lib/preset/asset doğrulaması |

Genel bayraklar: `--dry-run`, `-y/--yes`, `--json`, `-h/--help`, `-V/--version`.

## Presetler

Preset tanımları `presets/*.preset`, paket listeleri
`presets/components/*.pkgs` dosyalarındadır.

| Preset | İçerik |
|---|---|
| `minimal` | Prismify + Niri + Dux Shell + portaller + greetd (ek paket yok) |
| `daily` | minimal + PipeWire, NetworkManager, Bluetooth, portaller, fontlar, alacritty |
| `gaming` | daily + Steam, Lutris, Heroic/Faugus, Mangohud, Goverlay, Gamescope, Wine/Proton, 32-bit |
| `developer` | daily + base-devel, git, neovim, tmux, ripgrep, fd, fzf, jq |
| `all-in-one` | daily + gaming + developer |
| `custom` | Her bileşen için tek tek sorar |

Gaming preset'i multilib gerektirir; kapalıysa onayla açılır. CachyOS'e özel
paketler mevcutsa onlar, aksi halde Arch/AUR yedekleri kullanılır.

## Giriş yöneticisi

Mevcut bir görüntü yöneticisi varsa korunur. Yoksa `greetd + tuigreet` kurulur
ve `/etc/greetd/config.toml` içinde oturum komutu `niri-session` olarak
yazılır.

## Prismify yapılandırması

`dots/prismify/` altında çalışan Prismify yapılandırması ve varsayılan duvar
kağıtları bulunur:

- `dots/prismify/niri/` → `~/.config/niri` (Niri + DMS KDL parçaları)
- `dots/prismify/dms/` → `~/.config/dms` (DMS ayarları, browser temaları, plugin)
- `dots/prismify/alacritty/` → `~/.config/alacritty` (terminal ve DMS teması)
- `dots/prismify/wallpapers/` → `~/.local/share/prismify/wallpapers`
- `dots/prismify/bin/prismify-setup` → `~/.local/bin/prismify-setup`

İlk Niri girişinden sonra bir kez çalıştırın:

```bash
prismify-setup
```

Bu komut `dms setup` ile DMS parçalarını üretir, `niri validate` çalıştırır,
varsayılan duvar kağıdını (`prismify-3.png`) ayarlar, aynı görseli
`~/.config/background` dosyasına yazar ve `dms restart` hatırlatır.

## Hibrit GPU

Offload modu (varsayılan): masaüstü iGPU üzerinde çalışır, NVIDIA dGPU yalnızca
gerektiğinde uyanır. Ortam değişkenleri
`~/.config/environment.d/90-prismify-gpu.conf` dosyasına yazılır ve Prismify
kaldırılsa bile dots dosyalarından bağımsızdır.

```bash
game-run %command%          # Steam -> oyun özellikleri -> başlatma seçenekleri
game-run wine game.exe
```

RTD3/power dosyaları:

- `/etc/udev/rules.d/80-prismify-nvidia-pm.rules`
- `/etc/modprobe.d/prismify-nvidia.conf`

## Dizin yapısı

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

Çalışma zamanı yolları:

| Yol | İçerik |
|---|---|
| `~/.config/prismify/settings.conf` | Ayarlar |
| `~/.local/state/prismify/state.conf` | Kurulum durumu, preset, GPU modu |
| `~/.local/state/prismify/owned.paths` | Prismify'a ait dosyalar |
| `~/.local/state/prismify/owned.pkgs` | Kurulan paketler |
| `~/.local/state/prismify/created.dirs` | Oluşturulan dizinler |
| `~/.local/state/prismify/backups/` | Yedekler |
| `~/.local/state/prismify/logs/` | Kurulum logları |

## Testler

```bash
bash tests/smoke.sh
bash tests/ownership.sh
bash tests/preset.sh
```

Testler sistemde değişiklik yapmaz; izole `HOME`/`XDG_*` dizinleri kullanır.

## Lisans ve atıf

Bu proje **GNU General Public License v3.0 (GPL-3.0-or-later)** altında
lisanslanmıştır.

Çekirdek fikir ve bazı yardımcı katmanlar
[DotsWithRice](https://github.com/Stegizm/DotsWithRice) projesinden
(GPL-3.0-or-later, Copyright (C) 2026 Stegizm) uyarlanmıştır.
