#!/usr/bin/env bash
iso_name="lyd-cachyos"
iso_label="LYD_CACHYOS_$(date +%Y%m)"
iso_publisher="Lyd CachyOS"
iso_application="Lyd CachyOS bootc installer"
iso_version="$(date +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
bootmodes=('uefi-x64.systemd-boot.esp' 'bios.syslinux.mbr')
