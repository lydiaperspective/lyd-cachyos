# Lyd CachyOS

Lyd CachyOS is evolving into a custom immutable CachyOS-based desktop distribution.
The operating system is built as an OCI image, published to GitHub Container
Registry, and managed on installed systems with [bootc](https://bootc.dev/).

> **Experimental:** this is an active migration from the original mutable
> setup utility. The bootc image and text-based installer are initial
> foundations, not yet validated daily-driver releases.

## Architecture

- `image/Containerfile` builds the bootable system image.
- `image/packages.txt` defines the desktop, CachyOS integration and utilities.
- `image/files/` contains the Lyd tool installed in the system image.
- `.github/workflows/build-image.yml` builds and publishes the OCI image.
- `installer/` contains the Archiso live installer profile.
- `.github/workflows/build-iso.yml` builds the bootable installer ISO.
- `docs/BOOTC.md` explains the image and update model.

The initial image derives from the community-maintained
`ghcr.io/bootcrew/arch-bootc` base and configures the official CachyOS
package repository. Arch bootc support is community-maintained; this is not
an official CachyOS bootc edition. CachyOS kernel/initramfs integration still
needs validation.

## Build and publish

Push changes to `image/` on `main`, publish a GitHub Release, or manually
run **Build and publish bootc image** from the Actions tab. Successful
non-PR builds publish:

```text
ghcr.io/lydiaperspective/lyd-cachyos:latest
```

The workflow uses the repository-scoped `GITHUB_TOKEN`. Ensure Actions has
permission to write packages and make the resulting GHCR package public if
the installer should pull it without credentials.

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

## Installer ISO

Run **Build installer ISO** from GitHub Actions to create an Archiso live
installer. A manual run produces an Actions artifact; publishing a GitHub
Release also attaches the ISO to the release. The ISO contains a prepared raw disk image generated from the exact bootc
image built by CI. Installation verifies the embedded checksum and writes the
image directly to the selected target disk; it does not download or import the
OCI image in the live environment. The prepared system uses Btrfs and the
Composefs bootc backend with systemd-boot. Bootc continues to manage
image-based updates and rollback. Snapper snapshots are not enabled by default.
The installer requires explicit confirmation because installation erases the
selected disk. The ISO and installation path still need VM validation.

## License

See [LICENSE](LICENSE).
