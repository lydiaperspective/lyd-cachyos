#!/usr/bin/env bash
_LYD_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
[[ -r "$_LYD_DIR/theme.sh" ]] && source "$_LYD_DIR/theme.sh"
unset _LYD_DIR
setup_main(){
 local f="${1:-}"; shift || true
 case "$f" in
  system) setup_system "$@" ;;
  discover) setup_discover "$@" ;;
  plasma) setup_plasma "$@" ;;
  theme) lyd_theme_install "$@" ;;
  tuned) setup_tuned "$@" ;;
  podman) setup_podman "$@" ;;
  distrobox) setup_distrobox "$@" ;;
  filebrowser-quantum|filebrowser) setup_filebrowser "$@" ;;
  gaming) setup_gaming "$@" ;;
  virtualization) setup_virtualization "$@" ;;
  *) lyd_error "Unknown setup feature: $f"; lyd_help; return 2 ;;
 esac
}
setup_system(){
 require_user || return 1
 install_packages flatpak discover ark dolphin konsole kate gwenview spectacle okular filelight partitionmanager plasma-systemmonitor kcalc packagekit-qt6 xdg-utils || return 1
 # Prefer Haruna and Nano; remove the superseded/undesired desktop applications.
 install_packages haruna nano || return 1
 remove_packages alacritty btop cachyos-micro-settings meld micro shelly-ui vim || return 1
 flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
 flatpak install --user --noninteractive -y flathub net.waterfox.waterfox || return 1
 # Register Waterfox directly in the XDG MIME defaults. Avoid xdg-mime/xdg-settings:
 # some xdg-utils releases call the Qt 5-only "qtpaths" command on Plasma 6.
 if command -v kwriteconfig6 >/dev/null 2>&1; then
  for m in x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml; do
   kwriteconfig6 --file mimeapps.list --group "Default Applications" --key "$m" net.waterfox.waterfox.desktop
  done
 else
  lyd_warn "kwriteconfig6 not found; Waterfox was installed but browser defaults were not changed."
 fi
}
setup_discover(){
 require_user || return 1
 local src=/usr/share/applications/org.kde.discover.desktop dst=/usr/local/share/applications/org.kde.discover.desktop
 case "${1:-}" in
  flatpak-only)
   [[ -f "$src" ]] || { lyd_error "Install Discover first."; return 1; }
   sudo install -d /usr/local/share/applications; sudo cp -n "$src" "$dst" || true
   sudo sed -i -E '/^Exec=plasma-discover([[:space:]]|$)/s|^Exec=plasma-discover|Exec=plasma-discover --backends flatpak|' "$dst"
   ;;
  all) sudo rm -f "$dst" ;;
  *) lyd_error "Usage: lyd setup discover flatpak-only|all"; return 2 ;;
 esac
}
PLASMA_PATHS=(.config/kdeglobals .config/kwinrc .config/kwinrulesrc .config/plasma-org.kde.plasma.desktop-appletsrc .config/plasmarc .config/plasma-localerc .config/konsolerc .config/kscreenlockerrc .config/kscreen .local/share/plasma)
setup_plasma(){
 require_user || return 1
 local action="${1:-}" file="${2:-}" p found=()
 [[ -n "$file" ]] || { lyd_error "Usage: lyd setup plasma save <name>|load <archive>"; return 2; }
 [[ "$file" == */* ]] || file="$HOME/$file"
 case "$action" in
  save)
   [[ "$file" == *.tar.gz ]] || file="$file.tar.gz"
   for p in "${PLASMA_PATHS[@]}"; do [[ -e "$HOME/$p" ]] && found+=("$p"); done
   (("${#found[@]}")) || { lyd_error "No Plasma settings found."; return 1; }
   tar -czf "$file" -C "$HOME" "${found[@]}"; lyd_info "Saved $file"
   ;;
  load)
   [[ -f "$file" ]] && tar -tzf "$file" >/dev/null || { lyd_error "Invalid or missing archive."; return 1; }
   confirm "Restore Plasma settings? A safety backup will be created." || return 0
   for p in "${PLASMA_PATHS[@]}"; do [[ -e "$HOME/$p" ]] && found+=("$p"); done
   (("${#found[@]}")) && tar -czf "$HOME/lyd-plasma-before-restore-$(date +%Y%m%d-%H%M%S).tar.gz" -C "$HOME" "${found[@]}"
   tar -xzf "$file" -C "$HOME" --no-same-owner
   ;;
  *) lyd_error "Usage: lyd setup plasma save|load <archive>"; return 2 ;;
 esac
}
setup_tuned(){
 require_user || return 1
 require_cachyos || return 1
 case "${1:-}" in
  enable)
   # Stop the existing PPD implementation before installing its replacement.
   sudo systemctl disable --now power-profiles-daemon.service 2>/dev/null || true
   install_packages tuned-cachy tuned-cachy-ppd || return 1
   sudo systemctl enable --now tuned.service tuned-ppd.service || return 1
   lyd_info "TuneD and tuned-ppd are enabled; KDE keeps its Power Profiles interface through the PPD compatibility service."
   ;;
  disable)
   sudo systemctl disable --now tuned-ppd.service tuned.service
   lyd_info "TuneD services are disabled. power-profiles-daemon is not automatically restored."
   ;;
  *)
   lyd_error "Usage: lyd setup tuned enable|disable"
   return 2
   ;;
 esac
}
setup_podman(){
 require_user || return 1
 case "${1:-}" in
  enable)
   install_packages podman podman-compose fuse-overlayfs slirp4netns passt || return 1
   local u="$USER"
   grep -q "^$u:" /etc/subuid 2>/dev/null || sudo usermod --add-subuids 100000-165535 "$u"
   grep -q "^$u:" /etc/subgid 2>/dev/null || sudo usermod --add-subgids 100000-165535 "$u"
   sudo loginctl enable-linger "$u"
   systemctl --user enable --now podman.socket
   sudo install -d /etc/containers/registries.conf.d
   printf 'unqualified-search-registries = ["docker.io"]\n' | sudo tee /etc/containers/registries.conf.d/10-lyd-dockerhub.conf >/dev/null
   ;;
  disable) systemctl --user disable --now podman.socket 2>/dev/null || true ;;
  *) lyd_error "Usage: lyd setup podman enable|disable"; return 2 ;;
 esac
}
setup_distrobox(){
 require_user || return 1
 case "${1:-}" in
  enable) setup_podman enable || return 1; install_packages distrobox ;;
  disable) lyd_warn "Distrobox has no persistent service. Existing containers are preserved." ;;
  *) lyd_error "Usage: lyd setup distrobox enable|disable"; return 2 ;;
 esac
}
setup_gaming(){
 require_user || return 1
 case "${1:-}" in
  install) install_packages steam lutris gamemode || return 1; flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo; flatpak install --user -y flathub com.vysp3r.ProtonPlus ;;
  remove) flatpak uninstall --user -y com.vysp3r.ProtonPlus 2>/dev/null || true; remove_packages steam lutris gamemode ;;
  *) lyd_error "Usage: lyd setup gaming install|remove"; return 2 ;;
 esac
}
setup_virtualization(){
 require_user || return 1
 case "${1:-}" in
  enable) install_packages qemu-full libvirt virt-manager dnsmasq edk2-ovmf || return 1; sudo usermod -aG libvirt,kvm "$USER"; sudo systemctl enable --now libvirtd.service ;;
  disable) sudo systemctl disable --now libvirtd.service 2>/dev/null || true ;;
  *) lyd_error "Usage: lyd setup virtualization enable|disable"; return 2 ;;
 esac
}
setup_filebrowser(){
 require_user || return 1
 local action="${1:-install}" u="$USER" uid home runtime data quadlet pass pass2
 uid="$(id -u "$u")"; home="$HOME"; runtime="/run/user/$uid"; data="$home/.local/share/lyd-filebrowser-quantum"; quadlet="$home/.config/containers/systemd/filebrowser-quantum.container"
 [[ -S "$runtime/bus" ]] || { lyd_error "Run inside the logged-in desktop session."; return 1; }
 runu(){ sudo -u "$u" env HOME="$home" XDG_RUNTIME_DIR="$runtime" DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus" "$@"; }
 case "$action" in
  install)
   install_packages podman passt slirp4netns fuse-overlayfs || return 1
   if ! grep -q "^$u:" /etc/subuid 2>/dev/null || ! grep -q "^$u:" /etc/subgid 2>/dev/null; then sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$u"; lyd_warn "Log out and back in, then rerun this command."; return 1; fi
   while :; do read -r -s -p "Choose FileBrowser password: " pass; echo; read -r -s -p "Confirm password: " pass2; echo; [[ -n "$pass" && "$pass" == "$pass2" ]] && break; lyd_warn "Passwords must match and not be empty."; done
   unset pass2
   mkdir -p "$data" "$(dirname "$quadlet")"; chmod 700 "$data"
   cat > "$data/config.yaml" <<CFG
http:
  listen: "0.0.0.0"
  port: 80
server:
  database:
    path: /home/filebrowser/data/database.sqlite
  cacheDir: /home/filebrowser/data/tmp
  sources:
    - path: /host-home
      name: Home
      config:
        defaultEnabled: true
        defaultPermissions:
          view: true
          download: true
          modify: true
          create: true
          delete: true
auth:
  adminUsername: "$u"
  methods:
    password:
      enabled: true
CFG
   chmod 600 "$data/config.yaml"
   cat > "$quadlet" <<UNIT
[Unit]
Description=FileBrowser Quantum personal file manager
Wants=network-online.target
After=network-online.target
[Container]
Image=ghcr.io/gtsteffaniak/filebrowser:stable
ContainerName=filebrowser-quantum
PublishPort=127.0.0.1:8080:80
Volume=$home:/host-home:rw
Volume=$data:/home/filebrowser/data:rw
PodmanArgs=--userns=keep-id
[Service]
Restart=always
TimeoutStartSec=900
[Install]
WantedBy=default.target
UNIT
   chmod 600 "$quadlet"; sudo loginctl enable-linger "$u"
   runu podman pull ghcr.io/gtsteffaniak/filebrowser:stable
   runu podman run --rm --userns=keep-id -v "$data:/home/filebrowser/data:rw" --entrypoint="" ghcr.io/gtsteffaniak/filebrowser:stable ./filebrowser init -c /home/filebrowser/data/config.yaml
   printf '%s\n' "$pass" | runu podman run -i --rm --userns=keep-id -v "$data:/home/filebrowser/data:rw" --entrypoint="" ghcr.io/gtsteffaniak/filebrowser:stable ./filebrowser user set "$u" --password -a -c /home/filebrowser/data/config.yaml
   unset pass; runu systemctl --user daemon-reload; runu systemctl --user enable --now filebrowser-quantum.service
   lyd_info "FileBrowser Quantum running at http://127.0.0.1:8080; login username: $u"
   ;;
  enable) sudo loginctl enable-linger "$u"; runu systemctl --user enable --now filebrowser-quantum.service ;;
  disable) runu systemctl --user disable --now filebrowser-quantum.service ;;
  *) lyd_error "Usage: lyd setup filebrowser-quantum install|enable|disable"; return 2 ;;
 esac
}
