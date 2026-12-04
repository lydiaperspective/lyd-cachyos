# lyd-cachyos

A modular CachyOS setup and management utility adapted from lyd-arch. It uses pacman, targets CachyOS, and keeps Lyd Atomic/bootc-only operations out of the project.

## Install

```bash
git clone https://github.com/lydiaperspective/lyd-cachyos.git
cd lyd-cachyos
sudo bash ./install.sh
```

Installs `lyd`, `lydm`, and the backwards-compatible `lydcachyos` alias.

## Commands

```text
lyd setup system
lyd setup discover flatpak-only|all
lyd setup plasma save <name>|load <archive>
lyd setup theme
lyd setup tuned enable|disable
lyd setup podman enable|disable
lyd setup distrobox enable|disable
lyd setup filebrowser-quantum install|enable|disable
lyd setup gaming install|remove
lyd setup virtualization enable|disable
lyd manage
lyd update
lyd help
```

## Features

- KDE utilities, Flatpak/Flathub and Waterfox Flatpak default-browser setup.
- Discover Flatpak-only launcher override without disabling host package services.
- Plasma configuration export/import with a pre-restore backup.
- Mystical Plasma Global Theme, wallpaper, Konsole styling, Breeze-derived Lyd Mystical SDDM login theme, animated Mystical Plymouth splash for systemd-boot, and Fastfetch banner. Breeze Dark icons/cursors are retained.
- Rootless Podman and Distrobox configuration, Docker Hub as the default unqualified registry.
- FileBrowser Quantum in a rootless Podman Quadlet, using the current login account as its username, prompting for a password, and granting read/write access to that account's home folder. Its lingering user service continues through Plasma/Gamescope session switches and logout. It listens on localhost only.
- Optional TuneD power management with the `tuned-ppd` compatibility service for KDE Power Profiles, replacing the standard `power-profiles-daemon` implementation. Enable with `lyd setup tuned enable`; disable with `lyd setup tuned disable` (this does not reinstall `power-profiles-daemon`).
- Optional Steam/Lutris/GameMode and QEMU/libvirt setup.

## Safety and compatibility

- Requires CachyOS, pacman, systemd and Plasma 6 for the KDE theme features.
- Does not rewrite CachyOS repositories, mirrors, kernel choices, or bootloader configuration.
- No bootc image update/switch/rollback commands are included.
- AUR packages require an existing paru or yay helper.
- Disabling services preserves containers, virtual machines and user data.
- FileBrowser's full-home read/write access is powerful; it is bound to 127.0.0.1:8080 by default. Do not expose it directly to untrusted networks.
