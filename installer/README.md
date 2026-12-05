# Lyd CachyOS installer ISO

This Archiso profile creates a small live environment with a text-based
installer. It downloads the OCI system image from GHCR at install time; the
ISO does not embed a second copy of the operating system.

The UEFI boot entry sets Archiso's writable overlay upper limit to 6 GiB
(`cow_spacesize=6G`). This gives Podman more room to download and unpack the
system image in the live session. Actual use is limited by available memory.

## Build

The **Build installer ISO** workflow automatically publishes each successful
build to the **Latest Installer ISO** prerelease. The release includes the ISO
and its SHA-256 checksum. If the ISO exceeds the release upload size threshold,
it is uploaded as numbered parts alongside `recombine-iso.sh`.

## Install

Boot the ISO, connect to the network, log in as root in the live environment,
and run:

```bash
/root/lyd-install
```

The installer lists detected disks and requires a separate confirmation
before it invokes bootc's disk installation. The selected disk is erased.
Only use it on a machine and disk where that is intended.

If the ISO was split, download every `.partNNN` file, the matching `.sha256`
file, and `recombine-iso.sh` into the same directory. Run `bash recombine-iso.sh`;
it joins the parts and verifies the reconstructed ISO before offering to remove
the parts, checksum file, and script.

The default image is
`ghcr.io/lydiaperspective/lyd-cachyos:latest`. The workflow can override
that reference when manually dispatched.

## Current limitations

- The installer is text-based; a graphical installer is not included.
- The image must be publicly pullable from GHCR or registry credentials must
  be added to the live environment.
- This profile has not yet been tested in a VM or on physical hardware.
