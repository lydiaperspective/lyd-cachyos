#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="lyd-cachyos"
iso_label="LYD_CACHYOS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Lyd CachyOS"
iso_application="Lyd CachyOS bootc installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"

# Archiso 90+ boot mode names.
bootmodes=('uefi.systemd-boot')

# Resolve the package manager configuration from this profile.
pacman_conf="pacman.conf"

# Use the standard compressed live root filesystem.
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')

# Archiso normalizes overlay files to mode 0644 unless explicitly overridden.
file_permissions=(
  ["/root/lyd-install"]="0:0:755"
)
