# Changelog

## 0.1.1

- Sistemden alınan Niri/DMS/alacritty config'i, DankLauncherKeys plugin'i ve
  Prismify duvar kağıtları `dots/prismify/` altına eklendi
- Varsayılan duvar kağıdı `prismify-3.png`; `~/.config/background` da bu görselle güncelleniyor
- Lisans MIT olarak değiştirildi; README ekran görüntüsü güncellendi

## 0.1.0

- Prismify launcher iskeleti: Niri + Dux Shell tek ürün kurulumu
- DotsWithRice'dan sadece gerekli çekirdek parçalar alındı (Hyprland ve çoklu
  dots sistemi çıkarıldı)
- Veri tabanlı preset sistemi: minimal, daily, gaming, developer, all-in-one,
  custom (`presets/*.preset`, `presets/components/*.pkgs`)
- Kurulum, güncelleme, kaldırma ve sahiplik takibi
- greetd + tuigreet + `niri-session` otomatik giriş yöneticisi kurulumu
- Hibrit GPU / RTD3 / `game-run` / `gpu-doctor` / `gpu-mode`
- Niri/Dux uyumlu Components & QoL menüsü
- `--status --json`, `--presets --json` ile Center hazırlığı
- Testler: smoke, ownership, preset; CI güncellendi
