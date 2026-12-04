# Lyd CachyOS

Installer scripts for bringing selected Lyd additions to CachyOS.

## Install

Clone this repository and run the installer as root:

    git clone https://github.com/lydiaperspective/lyd-cachyos.git
    cd lyd-cachyos
    sudo bash install.sh

The default installs the Lyd command-line tools. Choose the Mystical theme or both features with:

    sudo bash install.sh --mystic
    sudo bash install.sh --all

Run sudo bash install.sh --help for all options.

## What is installed

### Lyd tools

- lydhelp — command reference
- lydmanage / lydm — system, Flatpak, Podman storage, drive, and Plasma-layout helpers
- lydsetup — Tailscale, firewall, network-share, Sunshine, and other setup helpers
- lydev — shortcut for the Lyd development Distrobox
- Lyd helper scripts and optional systemd units
- Lyd HTPC remote files and service unit

The installer adds the common integration packages needed by these tools using pacman. It does not enable Tailscale, firewalld, the HTPC remote, or any other service automatically.

Some commands are specific to Lyd Atomic/bootc images. In particular, bootc image update, switch, and rollback operations are not available on a normal CachyOS installation. Other tool features check for their required services and packages when invoked.

### Mystical KDE theme

- Mystical Plasma Look-and-Feel package and desktop theme
- Mystical colour scheme and wallpaper
- First-login wallpaper helper (applies once per user)
- Konsole colour scheme and profile
- System-wide KDE defaults, retaining Breeze Dark icons and Breeze cursors
- Matching Breeze SDDM background when the Breeze SDDM theme is installed

The installer deliberately does not modify GRUB, Plymouth, initramfs, or bootloader configuration on CachyOS.

## Safety and scope

- Requires a CachyOS/Arch-based system with pacman and systemd.
- The source revisions are pinned in install.sh for reproducible installs.
- Package installation is performed through pacman and prompts according to the local pacman configuration.
- No services are enabled automatically.
- This is an initial feature set; the installer is structured so more CachyOS-specific additions can be added later.
