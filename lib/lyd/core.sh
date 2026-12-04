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
lyd_update(){
  require_user || return 1
  require_cachyos || return 1
  command -v curl >/dev/null 2>&1 || { lyd_error "curl is required to update lyd."; return 1; }
  command -v tar >/dev/null 2>&1 || { lyd_error "tar is required to update lyd."; return 1; }

  local work archive root file
  work="$(mktemp -d)" || return 1
  trap 'rm -rf "$work"' RETURN
  archive="$work/lyd-cachyos.tar.gz"
  root="$work/source"

  lyd_info "Downloading the latest lyd-cachyos scripts from GitHub..."
  curl --fail --location --silent --show-error \
    "https://codeload.github.com/lydiaperspective/lyd-cachyos/tar.gz/refs/heads/main" \
    --output "$archive" || { lyd_error "Download failed; installed files were not changed."; return 1; }
  mkdir -p "$root"
  tar -xzf "$archive" --strip-components=1 -C "$root" || {
    lyd_error "Could not extract the update; installed files were not changed."
    return 1
  }

  for file in bin/lyd lib/lyd/core.sh lib/lyd/setup.sh lib/lyd/theme.sh lib/lyd/manage.sh; do
    [[ -s "$root/$file" ]] || {
      lyd_error "Update archive is missing $file; installed files were not changed."
      return 1
    }
  done

  lyd_info "Installing the updated Lyd command and library scripts..."
  sudo install -Dm755 "$root/bin/lyd" /usr/bin/lyd || return 1
  sudo install -Dm644 "$root/lib/lyd/core.sh" /usr/lib/lyd/core.sh || return 1
  sudo install -Dm644 "$root/lib/lyd/setup.sh" /usr/lib/lyd/setup.sh || return 1
  sudo install -Dm644 "$root/lib/lyd/theme.sh" /usr/lib/lyd/theme.sh || return 1
  sudo install -Dm644 "$root/lib/lyd/manage.sh" /usr/lib/lyd/manage.sh || return 1

  lyd_info "Lyd scripts updated successfully. Run 'lyd version' to check the installed version."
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
  lyd update
  lyd help
Aliases: lydm, lydcachyos
HELP
}
