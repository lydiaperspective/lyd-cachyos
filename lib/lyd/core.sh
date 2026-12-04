#!/usr/bin/env bash
LYD_VERSION=0.3.0
lyd_error(){ printf 'lyd: error: %s\n' "$*" >&2; }
lyd_warn(){ printf 'lyd: warning: %s\n' "$*" >&2; }
lyd_info(){ printf 'lyd: %s\n' "$*"; }
require_cachyos(){
  [[ -r /etc/cachyos-release ]] || grep -qi '^ID=cachyos$' /etc/os-release 2>/dev/null || { lyd_error "CachyOS is required."; return 1; }
}
require_user(){ [[ $EUID -ne 0 ]] || { lyd_error "Run as your desktop user, not root."; return 1; }; }
confirm(){ local a; read -r -p "${1:-Continue?} [y/N] " a; [[ "$a" =~ ^([yY]|[yY][eE][sS])$ ]]; }
pkg_installed(){ pacman -Q "$1" >/dev/null 2>&1; }
install_packages(){
 require_cachyos || return 1
 local p missing=()
 for p in "$@"; do pkg_installed "$p" || missing+=("$p"); done
 (("${#missing[@]}"==0)) && { lyd_info "Requested packages already installed."; return 0; }
 sudo pacman -S --needed "${missing[@]}"
}
remove_packages(){
 local p present=()
 for p in "$@"; do pkg_installed "$p" && present+=("$p"); done
 (("${#present[@]}"==0)) && return 0
 confirm "Remove ${present[*]}?" || return 0
 sudo pacman -Rns "${present[@]}"
}
lyd_help(){
 cat <<'HELP'
lyd - CachyOS setup and management
  lyd setup system
  lyd setup discover flatpak-only|all
  lyd setup plasma save|load <archive>
  lyd setup theme
  lyd setup tuned enable|disable
  lyd setup podman enable|disable
  lyd setup distrobox enable|disable
  lyd setup filebrowser-quantum install|enable|disable
  lyd setup gaming install|remove
  lyd setup virtualization enable|disable
  lyd manage
  lyd help
Aliases: lydm, lydcachyos
HELP
}
