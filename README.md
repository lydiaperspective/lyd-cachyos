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

The installer deliberately does not modify GRUB, Plymouth, initramfs, or bootloader configuration on CachyOS.

## Notes

- Requires CachyOS/Arch Linux with pacman and systemd.
- Source revisions are pinned in the installer for reproducible installs.
- Package installation uses pacman and follows the system's pacman configuration.
- No optional services are enabled automatically.
- This is an initial feature set; more CachyOS-specific setup options can be added later.
