# Lyd CachyOS installer ISO

This Archiso profile creates a small live environment with a text-based
installer. It downloads the OCI system image from GHCR at install time; the
ISO does not embed a second copy of the operating system.

## Build

Run the **Build installer ISO** workflow from GitHub Actions. A manual run
produces an Actions artifact. Publishing a GitHub Release also attaches the
ISO to that release.

## Install

Boot the ISO, connect to the network, log in as root in the live environment,
and run:

```bash
/root/lyd-install
```

The installer lists detected disks and requires a separate confirmation
before it invokes bootc's disk installation. The selected disk is erased.
Only use it on a machine and disk where that is intended.

The default image is
`ghcr.io/lydiaperspective/lyd-cachyos:latest`. The workflow can override
that reference when manually dispatched.

## Current limitations

- The installer is text-based; a graphical installer is not included.
- The image must be publicly pullable from GHCR or registry credentials must
  be added to the live environment.
- This profile has not yet been tested in a VM or on physical hardware.
