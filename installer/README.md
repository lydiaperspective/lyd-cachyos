# Lyd CachyOS installer ISO

This Archiso profile creates a self-contained, offline installer for the
current Lyd CachyOS Workstation image. The ISO includes a prepared raw disk
image produced from the exact bootc image selected by the ISO build workflow.
Installation does not pull an image from GHCR and does not require a network
connection.

## Build

The **Build installer ISO** workflow:

1. Builds or retrieves the requested workstation OCI image.
2. Uses `bootc install to-disk --via-loopback` to create a generic 16 GiB
   Btrfs disk image in CI.
3. Calculates a SHA-256 checksum and embeds the disk image in the live ISO.
4. Builds and publishes the ISO as the **Latest Installer ISO** prerelease.

The prepared disk image is compressed as part of the Archiso live root
filesystem. The installer verifies its checksum before writing it.

## Install

Boot the ISO, log in as root in the live environment, and run:

```bash
/root/lyd-install
```

Choose a target disk of at least 16 GiB. The installer excludes the detected
installer boot disk when possible, verifies the embedded image, and asks for
confirmation before overwriting the selected disk. **Every existing partition
and file on the selected target disk will be destroyed.**

After writing the prepared disk image, the installer expands the Btrfs root
partition and filesystem to use the target disk's remaining capacity. No
second data disk, registry download, Podman image import, or large RAM-backed
image store is required.

If the ISO was split for GitHub Release upload, download every `.partNNN`
file, the matching `.sha256` file, and `recombine-iso.sh` into the same
directory. Run `bash recombine-iso.sh`; it joins the parts and verifies the
reconstructed ISO before offering to remove the parts, checksum file, and
script.

## Current limitations

- This ISO installs the Workstation image only; other variants are not yet
  included.
- The prepared raw image is 16 GiB, so the target disk must be at least 16 GiB.
- The ISO and installation flow have not yet been validated in a VM or on
  physical hardware. The first successful CI build only validates image
  generation and ISO assembly, not a completed installation or first boot.
