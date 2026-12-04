# Lyd CachyOS

A small installer for bringing selected Lyd Atomic tools and desktop features to CachyOS. The installer is designed to grow with additional CachyOS-specific features.

## First install

Clone the repository and run the installer:

    git clone https://github.com/lydiaperspective/lyd-cachyos.git
    cd lyd-cachyos
    bash install.sh

The default installation:

- Installs the Lyd command-line tools
- Installs KDE Discover and Flatpak
- Adds Flathub as a system-wide Flatpak remote
- Configures Discover to use its Flatpak backend
- Installs the persistent `lydcachyos` command

After this first run, the original checkout is no longer needed for normal use.

## Use the installed command

Run `lydcachyos` directly whenever you want to add another feature. It automatically requests your sudo password when it needs administrative access:

    lydcachyos --containers
    lydcachyos --mystic
    lydcachyos --filebrowser-quantum
    lydcachyos --filebrowser-enable
    lydcachyos --filebrowser-disable
    lydcachyos --all

The command and its script are installed at:

- `/usr/local/bin/lydcachyos`
- `/usr/local/lib/lyd-cachyos/lydcachyos`

Running the installer again updates the installed command. Use `--no-self-install` to skip installing or updating it during a run.

## Options

| Option | What it does |
| --- | --- |
| `--tools` | Install/update the Lyd command-line tools (default) |
| `--containers` / `--podman` | Install and configure Podman, Distrobox and supporting container tools |
| `--mystic` / `--theme` | Install the Mystical KDE Plasma theme |
| `--filebrowser-quantum` / `--filebrowser` | Install/configure FileBrowser Quantum with rootless Podman and full home-folder access |
| `--filebrowser-enable` | Enable and start the FileBrowser Quantum user service |
| `--filebrowser-disable` | Stop and disable the FileBrowser Quantum user service |
| `--all` | Install tools, Discover/Flatpak, container tools and Mystical theme |
| `--containers-only` | Install only the container stack and persistent command |
| `--no-self-install` | Do not install/update the persistent command |
| `--help` | Show usage |

## Container setup

The optional container setup installs:

- Podman
- Distrobox
- Buildah and Skopeo
- podman-compose
- Rootless networking and storage helpers

It also:

- Configures subordinate UID/GID ranges for the invoking desktop user when needed
- Sets Docker Hub (`docker.io`) as the default registry for unqualified image names
- Configures Distrobox to use Podman

Run the option from your normal desktop account. The command prompts for sudo access, while retaining your desktop-user identity for rootless Podman configuration:

    lydcachyos --containers

The script does not enable the Podman API socket or user services automatically. If subordinate ID ranges are added, log out and back in before creating containers. The Fedora-specific Distrobox mount patch used by Lyd Atomic is intentionally not applied to CachyOS.

## FileBrowser Quantum

Set up FileBrowser Quantum as a rootless Podman container with a persistent systemd user service:

    lydcachyos --filebrowser-quantum

The installer prompts twice for the web login password without displaying it. The login username is the invoking desktop user's account name. It mounts that user's entire home directory read/write, so the web interface can view, upload, modify, and delete files the desktop account can access.

- Image: `ghcr.io/gtsteffaniak/filebrowser:stable`
- URL: `http://127.0.0.1:8080` (localhost only by default)
- Container runs rootlessly as the desktop user.
- Data and configuration persist in `~/.local/share/lyd-filebrowser-quantum`.
- A systemd user Quadlet starts the container automatically; user lingering is enabled so it can run after logout and reboot.
- If subordinate UID/GID ranges are missing, the installer adds them and asks you to log out and back in before rerunning the command.

Control the service without reinstalling it:

    lydcachyos --filebrowser-enable
    lydcachyos --filebrowser-disable

The user service is enabled under the persistent systemd user manager, with lingering enabled. It has no dependency on Plasma, a graphical login, or Gamescope, so it keeps running when you switch into a Gamescope session and even after logging out. Disabling it stops and disables the service but preserves its data and configuration.

The service is deliberately bound to localhost. Do not expose this full-home file manager directly to an untrusted network; use a properly secured remote-access or reverse-proxy setup if remote access is needed. Re-running the setup command updates the account password and refreshes the container definition.

## Discover and Flatpak

Discover and Flatpak are part of the default install. Flathub is added system-wide, and Discover is launched with its Flatpak backend so it functions as a Flathub application store rather than a host package updater.

The installer adds the Flathub remote but does not install a bundle of applications automatically.

## Lyd tools

The installer verifies and installs all six command entry points:

- `lydhelp` — command reference
- `lydmanage` — system management, Flatpak, storage, drive, and Plasma-layout helpers
- `lydm` — short alias for `lydmanage`
- `lydsetup` — firewall, Tailscale, network sharing, hostname, and related setup helpers
- `lydev` — shortcut for the Lyd development Distrobox
- `lyd-remote` — Lyd HTPC remote helper

It also installs the complete shared `/usr/libexec/lyd` helper directory, the Lyd remote web assets, and the two Lyd systemd unit files. The remote-server helper is marked executable for its systemd service.

Run `lydmanage` and `lydsetup` as your regular desktop user; those tools request sudo for individual administrative actions as needed. Some functions depend on optional services or packages (for example, firewalld, Samba, Cockpit, or bootc) and are only available when those components exist. The bootc image operations remain Lyd Atomic-specific.

Some commands are specific to Lyd Atomic/bootc images. In particular, bootc image update, switch, and rollback operations are not available on a normal CachyOS installation.

## Mystical KDE theme

The optional theme installation includes:

- Mystical Plasma Look-and-Feel package and desktop theme
- Mystical colour scheme and wallpaper
- First-login wallpaper helper (applies once per user)
- Konsole colour scheme and profile
- System-wide KDE defaults while retaining Breeze Dark icons and Breeze cursors
- Matching Breeze SDDM background when the Breeze SDDM theme is installed
- Animated Mystical Plymouth boot splash with the lunar-phase animation
- Mystical Limine menu wallpaper and matching plum, lavender, and antique-gold colours when a Limine configuration is detected

The boot setup installs Plymouth assets, selects the Mystical splash, adds the Plymouth mkinitcpio hook after `udev` or `systemd` when a supported, unencrypted hook layout is detected, and rebuilds the initramfs. For Limine, it also adds the `splash` kernel flag, installs the wallpaper on the same filesystem as the active Limine configuration, and applies the theme settings at the top of that configuration. Existing boot entries and unrelated settings are preserved. Encrypted-root hook layouts are left unchanged so the existing unlock path is not disrupted; those systems may need a manually configured Plymouth encryption hook. If no Limine configuration is found, the installer still installs the Plymouth splash and leaves the bootloader configuration alone.

## Notes

- Requires CachyOS/Arch Linux with pacman and systemd.
- Source revisions are pinned in the installer for reproducible installs.
- Package installation uses pacman and follows the system's pacman configuration.
- No optional services are enabled automatically.
- This is an initial feature set; more CachyOS-specific setup options can be added later.
