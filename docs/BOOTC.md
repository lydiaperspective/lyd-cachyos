# Lyd CachyOS bootc architecture

Lyd CachyOS is moving from a mutable post-install helper to an image-based
operating system. The OCI image is the source of truth for the host's /usr
tree. bootc manages deployment, updates and rollback.

## Image source

- `image/Containerfile` defines the system image.
- `image/packages.txt` is the package manifest.
- `image/files/` contains files installed into the image, including the
  bootc-aware `lyd` command.
- The image is built from the community-maintained Arch bootc base and
  configures the official CachyOS package repository.

Arch bootc support is community-maintained, not an official CachyOS bootc
product. The initial image is experimental and must pass a real boot and
update test before it should be considered suitable for daily use.

## Build and publish

The Build and publish bootc image workflow builds on changes to `image/`
and publishes to:

`ghcr.io/lydiaperspective/lyd-cachyos:latest`

The workflow uses the repository-provided GitHub Actions token. Ensure the
repository's Actions settings allow GitHub Actions to write packages.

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

The installer ISO is a separate deliverable. It must boot a live environment,
pull the published OCI image, clearly identify the target disk, and require
explicit confirmation before starting the destructive installation. It is
not yet part of this initial image foundation; it will be added after the
image passes build, lint, VM boot and bootc update/rollback validation.
