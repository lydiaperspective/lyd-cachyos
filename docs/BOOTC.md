# Lyd CachyOS bootc architecture

Lyd CachyOS is moving from a mutable post-install helper to an image-based
operating system. The OCI image is the source of truth for the host's /usr
tree. bootc manages deployment, updates and rollback.

## Image source

- `image/Containerfile` defines the system image.
- `image/packages.txt` is the package manifest.
- `image/files/` contains files installed into the image, including the
  bootc-aware `lyd` command.
- The image derives from the community-maintained Arch bootc base and
  configures the official CachyOS package repository.

Arch bootc support is community-maintained, not an official CachyOS bootc
product. The first image is experimental. It still needs a validated
CachyOS-kernel/initramfs integration and VM boot/update testing.

## Build and publish

The **Build and publish bootc image** workflow builds on changes to
`image/` and publishes to:

`ghcr.io/lydiaperspective/lyd-cachyos:latest`

The workflow uses the repository-provided GitHub Actions token. Ensure the
repository's Actions settings allow GitHub Actions to write packages. Make
the GHCR package public before relying on anonymous pulls from the installer.

## Installed filesystem

The image declares Btrfs as its default bootc root filesystem in
`/usr/lib/bootc/install/50-lyd.toml`. The live installer also passes
`--filesystem btrfs` explicitly when running `bootc install to-disk`.
The image includes `btrfs-progs` so bootc can create the root filesystem.
This does not change bootc's image-based update or rollback model. Snapper
and automatic filesystem snapshots are not configured by default.

## Updating an installed system

The included Lyd command wraps the bootc lifecycle:

- `sudo lyd update` stages an update from the configured image reference.
- `sudo lyd rollback` stages the previous deployment.
- `sudo lyd reboot` reboots to activate a staged deployment.
- `lyd status` displays deployment state.

The image reference and registry authentication policy must be configured
before first installation. Do not publish registry credentials inside the
image.

## Installer ISO

The **Build installer ISO** workflow creates an Archiso live environment.
The ISO downloads the published OCI image when installing; it does not embed
a second copy of the OS. The text installer lists disks, asks the user to
select one, and requires a second confirmation before starting the
destructive disk installation.

A manual workflow run produces an Actions artifact. Publishing a GitHub
Release also attaches the ISO to that release. The installer is currently a
basic TUI and has not yet been validated in a VM or on physical hardware.

## Validation gates

Before calling this a stable distribution, verify:

1. The OCI build completes and `bootc container lint` passes.
2. The image boots in a UEFI VM and reaches the Plasma desktop.
3. The CachyOS kernel and initramfs are included and bootc-compatible.
4. An update stages and boots successfully.
5. Rollback returns to the previous working deployment.
6. The live ISO boots, pulls the public GHCR image and installs successfully
   in a disposable VM.
