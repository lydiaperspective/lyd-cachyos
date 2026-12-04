# Architecture

Lyd CachyOS is transitioning from a mutable CachyOS setup utility to an
image-based operating system built and updated with bootc.

## System image

- `image/Containerfile`: OCI bootable image recipe.
- `image/packages.txt`: package manifest.
- `image/files/usr/bin/lyd`: bootc-aware system management CLI.
- `docs/BOOTC.md`: build, update and installer design.

The initial image derives from the community-maintained
`ghcr.io/bootcrew/arch-bootc` base, then configures the official CachyOS
package repository and desktop packages. This is experimental community
integration, not an official CachyOS bootc product.

## Image lifecycle

The OCI image is the source of truth for the host's image-managed filesystem.
GitHub Actions builds and publishes it to GHCR. Installed systems use bootc
to stage updates and roll back to a previous deployment.

The Lyd CLI provides a concise interface to bootc status, upgrade, rollback
and reboot. The former mutable setup scripts are not installed in the immutable
host image because package installation and arbitrary host mutations do not
fit its image-managed lifecycle.

## Installer

The installer ISO will be a separate live environment. It will pull the
published OCI image and invoke the image's bootc installation logic only after
the user confirms the target disk. The ISO workflow is not implemented yet.

## Validation status

The initial repository foundation has not yet been validated by a completed
GHCR build, VM boot, update or rollback test. Do not treat it as a stable
release until those checks pass.
