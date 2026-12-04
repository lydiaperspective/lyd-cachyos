# Architecture

The project is a modular CachyOS port of lyd-arch.

## Installed layout

- `/usr/bin/lyd`: dispatcher
- `/usr/bin/lydm`: management alias
- `/usr/bin/lydcachyos`: compatibility alias
- `/usr/lib/lyd/core.sh`: CachyOS guard, pacman helpers and shared functions
- `/usr/lib/lyd/setup.sh`: setup features
- `/usr/lib/lyd/theme.sh`: pinned Mystical theme integration
- `/usr/lib/lyd/manage.sh`: interactive management menu

## Design differences from lyd-arch

CachyOS is explicitly detected before system modifications. Pacman is used for package operations. The project avoids editing CachyOS repository configuration, kernel choices or bootloader configuration. Lyd Atomic bootc image operations are excluded.

## Safety

- Plasma restore creates a timestamped backup.
- Service disable operations preserve persistent user data.
- FileBrowser Quantum runs rootlessly and binds only to localhost by default; its home-folder source is read/write.
- The FileBrowser user service uses systemd lingering so it is independent of the active Plasma or Gamescope session.
- The Mystical theme uses a pinned upstream theme commit. The SDDM theme is copied from the installed Breeze greeter and selected as `lyd-mystical`.
- The systemd-boot menu itself is not themeable; only the kernel's Plymouth splash parameter is added to standard Type #1 entries, with backups. UKI entries are left alone.
- AUR installation requires an existing paru/yay helper; no helper is bootstrapped.
