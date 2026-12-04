# Lyd CachyOS

Lyd CachyOS is evolving into a custom immutable CachyOS-based desktop distribution.
The operating system is built as an OCI image, published to GitHub Container
Registry, and managed on installed systems with [bootc](https://bootc.dev/).

> **Experimental:** this is an active migration from the original mutable
> setup utility. The first bootc image foundation is on the
> `bootc-foundation` branch. It is not yet a supported daily-driver release.
> The installer ISO and real-hardware validation are still in progress.

## Architecture

- `image/Containerfile` builds the bootable system image.
- `image/packages.txt` defines the desktop, CachyOS integration and utilities.
- `image/files/` contains the Lyd tool installed in the image.
- `.github/workflows/build-image.yml` builds and publishes the OCI image.
- `docs/BOOTC.md` explains the image and update model.

The initial image derives from the community-maintained
`ghcr.io/bootcrew/arch-bootc` base and configures the official CachyOS
package repository. Arch bootc support is community-maintained; this is not
an official CachyOS bootc edition.

## Build and publish

Push changes to `image/` on `main`, publish a GitHub Release, or manually
run **Build and publish bootc image** from the Actions tab. Successful
non-PR builds publish:

```text
ghcr.io/lydiaperspective/lyd-cachyos:latest
```

GitHub Actions needs package write permission, which the workflow requests
through its repository-scoped `GITHUB_TOKEN`.

## Lyd commands

The image includes a bootc-aware `lyd` command:

```text
lyd status
sudo lyd update
sudo lyd rollback
sudo lyd reboot
lyd version
```

System software is part of the image. Use Flatpak or Distrobox for applications
that should be managed independently; do not use pacman to modify the deployed
host's image-managed `/usr` tree.

## Installation

A bootable installer ISO is a planned deliverable. It will boot a live
environment, fetch the published image and require explicit confirmation
before installing to a selected disk. Until that workflow and the image have
passed VM boot, update and rollback tests, do not use this repository as an
installer for a machine containing important data.

## License

See [LICENSE](LICENSE).
