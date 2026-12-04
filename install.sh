#!/usr/bin/env bash
set -Eeuo pipefail

# Lyd CachyOS installer and persistent system command.
VERSION="0.2.0"
ATOMIC_REPO="https://codeload.github.com/lydiaperspective/lyd-kde-atomic/tar.gz/dba453ef08bcd540405a4b423f91d829cdb9a98d"
THEME_REPO="https://codeload.github.com/lydiaperspective/lyd-kde-themes/tar.gz/5b2cad161b12914115d718d36f515a5349ebfd3f"
FLATHUB_URL="https://flathub.org/repo/flathub.flatpakrepo"

INSTALL_TOOLS=1
INSTALL_DESKTOP=1
INSTALL_CONTAINERS=0
INSTALL_MYSTIC=0
INSTALL_SELF=1

usage() {
  cat <<'USAGE'
Lyd CachyOS setup

Usage:
  ./install.sh [options]
  lydcachyos [options]

Options:
  --tools              Install/update the Lyd command-line tools (default)
  --containers         Set up rootless Podman, Distrobox and container tools
  --podman             Alias for --containers
  --mystic, --theme    Install the Mystical KDE Plasma theme
  --all                Install tools, Discover/Flatpak, containers and theme
  --containers-only    Install only the container stack (plus the command)
  --no-self-install    Do not install/update the persistent lydcachyos command
  --help               Show this help

By default, the installer installs the Lyd tools, KDE Discover, Flatpak,
and configures Flathub as a system-wide Flatpak remote. The container stack
and Mystical theme are opt-in.

After the first run, use the installed command directly; it will request
your sudo password when administrative access is needed:
  lydcachyos --containers
  lydcachyos --mystic
  lydcachyos --all
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --tools) INSTALL_TOOLS=1 ;;
    --containers|--podman) INSTALL_CONTAINERS=1 ;;
    --mystic|--theme) INSTALL_MYSTIC=1 ;;
    --all)
      INSTALL_TOOLS=1
      INSTALL_DESKTOP=1
      INSTALL_CONTAINERS=1
      INSTALL_MYSTIC=1
      ;;
    --containers-only)
      INSTALL_TOOLS=0
      INSTALL_DESKTOP=0
      INSTALL_CONTAINERS=1
      ;;
    --no-self-install) INSTALL_SELF=0 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

# Elevate only the installer process. sudo prompts in the terminal and keeps
# SUDO_USER set to the desktop account for rootless Podman configuration.
if (( EUID != 0 )); then
  command -v sudo >/dev/null 2>&1 || {
    echo "sudo is required to install system-wide features." >&2
    exit 1
  }
  exec sudo -- bash "$0" "$@"
fi

command -v pacman >/dev/null 2>&1 || {
  echo "This installer targets CachyOS/Arch Linux and requires pacman." >&2
  exit 1
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

install_packages() {
  local package
  local -a packages=("$@")
  local -a missing=()
  for package in "${packages[@]}"; do
    pacman -Q "$package" >/dev/null 2>&1 || missing+=("$package")
  done
  if (("${#missing[@]}")); then
    echo "Installing required CachyOS packages: ${missing[*]}"
    pacman -S --needed "${missing[@]}"
  fi
}

download_archive() {
  local url="$1"
  local destination="$2"
  mkdir -p "$(dirname "$destination")"
  curl --fail --location --silent --show-error --retry 3 "$url" --output "$destination"
  [[ -s "$destination" ]] || {
    echo "Download was empty: $url" >&2
    exit 1
  }
  tar -xzf "$destination" -C "$(dirname "$destination")" --strip-components=1
}

install_discover_flatpak() {
  echo
  echo "==> Installing KDE Discover and configuring Flathub"
  install_packages discover flatpak

  flatpak remote-add --system --if-not-exists flathub "$FLATHUB_URL"

  # Match the Lyd Atomic workstation: Discover is a Flathub/Flatpak store,
  # not a front end for host package updates.
  local desktop_file=/usr/share/applications/org.kde.discover.desktop
  if [[ -f "$desktop_file" ]]; then
    if ! grep -q '^Exec=plasma-discover --backends flatpak' "$desktop_file"; then
      sed -i -E '/^Exec=plasma-discover([[:space:]]|$)/s|^Exec=plasma-discover|Exec=plasma-discover --backends flatpak|' "$desktop_file"
    fi
  else
    echo "Warning: Discover desktop launcher was not found; Flatpak and Flathub are installed." >&2
  fi

  echo "Discover is configured to use its Flatpak backend; Flathub is available system-wide."
}

install_tools() {
  echo
  echo "==> Installing Lyd additions tools"

  install_packages sudo curl jq flatpak git rsync unzip zenity tailscale fuse2 fwupd python-aiohttp python-evdev qrencode kmod iproute2

  mkdir -p "$WORK/atomic"
  download_archive "$ATOMIC_REPO" "$WORK/atomic/source.tar.gz"

  local source="$WORK/atomic"
  local command_name
  local -a lyd_commands=(lydhelp lydmanage lydev lydsetup lyd-remote)
  for command_name in "${lyd_commands[@]}"; do
    [[ -s "$source/files/system/usr/bin/$command_name" ]] || {
      echo "Required Lyd command is missing from the source archive: $command_name" >&2
      exit 1
    }
    install -D -m 0755 "$source/files/system/usr/bin/$command_name" "/usr/local/bin/$command_name"
  done
  cat > /usr/local/bin/lydm <<'ALIAS'
#!/usr/bin/env bash
exec /usr/local/bin/lydmanage "$@"
ALIAS
  chmod 0755 /usr/local/bin/lydm

  # Install every shared helper used by the Lyd management/setup tools and
  # their optional systemd integrations, preserving data-file permissions.
  [[ -d "$source/files/system/usr/libexec/lyd" ]] || {
    echo "The Lyd helper directory is missing from the source archive." >&2
    exit 1
  }
  install -d -m 0755 /usr/libexec/lyd
  cp -a "$source/files/system/usr/libexec/lyd/." /usr/libexec/lyd/
  find /usr/libexec/lyd -type f -exec chmod 0644 {} +
  [[ ! -f /usr/libexec/lyd/remote-server.py ]] ||
    chmod 0755 /usr/libexec/lyd/remote-server.py

  install -D -m 0644 \
    "$source/files/system/usr/lib/systemd/system/lyd-systemd-daemon-reload.service" \
    /usr/lib/systemd/system/lyd-systemd-daemon-reload.service
  install -D -m 0644 \
    "$source/files/system/usr/lib/systemd/system/lyd-htpc-remote.service" \
    /usr/lib/systemd/system/lyd-htpc-remote.service

  install -d -m 0755 /usr/share/lyd-remote
  cp -a "$source/files/system/usr/share/lyd-remote/." /usr/share/lyd-remote/
  chmod 0644 /usr/share/lyd-remote/*

  systemctl daemon-reload

  echo "Installed: lydhelp, lydmanage, lydm, lydev, lydsetup and lyd-remote."
  echo "No optional services were enabled."
  echo "bootc image update/switch/rollback commands remain Lyd Atomic-specific."
}

range_is_free() {
  local file="$1"
  local start="$2"
  local end="$3"
  [[ ! -f "$file" ]] && return 0
  awk -F: -v start="$start" -v end="$end" '
    NF >= 3 {
      existing_start=$2
      existing_end=$2+$3-1
      if (start <= existing_end && end >= existing_start) exit 1
    }
    END { if (NR == 0) exit 0 }
  ' "$file"
}

has_subid_range() {
  local file="$1"
  local user="$2"
  [[ -f "$file" ]] || return 1
  awk -F: -v user="$user" '
    $1 == user && $3 >= 65536 { found=1 }
    END { exit !found }
  ' "$file"
}

configure_rootless_subids() {
  local user="$1"
  local start=100000
  local end
  local subuid=/etc/subuid
  local subgid=/etc/subgid

  if has_subid_range "$subuid" "$user" && has_subid_range "$subgid" "$user"; then
    echo "Rootless UID/GID ranges already exist for $user."
    return
  fi

  while :; do
    end=$((start + 65535))
    if range_is_free "$subuid" "$start" "$end" && range_is_free "$subgid" "$start" "$end"; then
      break
    fi
    start=$((start + 65536))
    if (( start > 2000000000 )); then
      echo "Could not find a free subordinate UID/GID range." >&2
      return 1
    fi
  done

  echo "Adding rootless container UID/GID range $start-$end for $user."
  usermod --add-subuids "$start-$end" --add-subgids "$start-$end" "$user"
}

install_containers() {
  echo
  echo "==> Setting up Podman and Distrobox"

  local target_user="${SUDO_USER:-}"
  if [[ -z "$target_user" || "$target_user" == "root" ]]; then
    echo "Run this option with sudo from your regular desktop account so its rootless Podman setup can be configured." >&2
    echo "Example: sudo lydcachyos --containers" >&2
    return 1
  fi

  getent passwd "$target_user" >/dev/null || {
    echo "Could not find the invoking user '$target_user'." >&2
    return 1
  }

  install_packages podman distrobox buildah skopeo podman-compose fuse-overlayfs slirp4netns passt crun
  command -v usermod >/dev/null 2>&1 || {
    echo "The usermod command is required to configure rootless Podman." >&2
    return 1
  }

  configure_rootless_subids "$target_user"

  # Match the Lyd Atomic default: unqualified image names resolve through Docker Hub.
  install -d -m 0755 /etc/containers/registries.conf.d
  cat > /etc/containers/registries.conf.d/10-lyd-dockerhub.conf <<'REGISTRY'
unqualified-search-registries = ["docker.io"]
REGISTRY

  # Distrobox uses Podman explicitly and does not silently fall back to Docker.
  install -d -m 0755 /etc/distrobox
  local distrobox_config=/etc/distrobox/distrobox.conf
  if [[ -f "$distrobox_config" ]]; then
    if grep -q '^container_manager=' "$distrobox_config"; then
      sed -i 's/^container_manager=.*/container_manager="podman"/' "$distrobox_config"
    else
      printf '\ncontainer_manager="podman"\n' >> "$distrobox_config"
    fi
  else
    printf 'container_manager="podman"\n' > "$distrobox_config"
  fi

  chmod 0644 /etc/containers/registries.conf.d/10-lyd-dockerhub.conf "$distrobox_config"

  echo "Podman and Distrobox are installed for rootless use by $target_user."
  echo "Docker Hub is configured as the default registry; Distrobox is set to use Podman."
  echo "No Podman socket or persistent user service was enabled."
  echo "If subordinate ID ranges were added, log out and back in before creating containers."
  echo "Distrobox uses the installed CachyOS package defaults; the Fedora-specific Lyd Atomic mount patch is not applied."
}

install_mystic() {
  echo
  echo "==> Installing the Mystical KDE theme"

  install_packages curl librsvg konsole

  mkdir -p "$WORK/theme"
  download_archive "$THEME_REPO" "$WORK/theme/source.tar.gz"
  local theme_source="$WORK/theme/themes/mystical"

  [[ -s "$theme_source/colors/Mystical.colors" ]] || {
    echo "The downloaded Mystical theme is missing its KDE colour scheme." >&2
    exit 1
  }
  [[ -s "$theme_source/look-and-feel/org.lydark.mystical.desktop/metadata.json" ]] || {
    echo "The downloaded Mystical look-and-feel package is incomplete." >&2
    exit 1
  }
  [[ -s "$WORK/theme/scripts/lyd-mystical-first-login" ]] || {
    echo "The downloaded Mystical first-login helper is missing." >&2
    exit 1
  }

  install -d /usr/share/color-schemes /usr/share/plasma/look-and-feel
  install -d /usr/share/plasma/desktoptheme /usr/share/wallpapers
  install -d /usr/share/lyd/mystical

  install -m 0644 "$theme_source/colors/Mystical.colors" /usr/share/color-schemes/Mystical.colors
  cp -a "$theme_source/look-and-feel/org.lydark.mystical.desktop" /usr/share/plasma/look-and-feel/
  # Keep Breeze Dark icons and Breeze cursors, matching the Atomic workstation.
  sed -i '/^\[kdeglobals\]\[Icons\]$/,/^$/d' \
    /usr/share/plasma/look-and-feel/org.lydark.mystical.desktop/contents/defaults
  cp -a "$theme_source/plasma-style/org.lydark.mystical.desktop" /usr/share/plasma/desktoptheme/
  cp -a "$theme_source/wallpaper" /usr/share/wallpapers/org.lydark.mystical.wallpaper
  install -m 0644 "$theme_source/README.md" /usr/share/lyd/mystical/README.md

  install -D -m 0755 "$WORK/theme/scripts/lyd-mystical-first-login" \
    /usr/libexec/lyd/lyd-mystical-first-login
  install -d /etc/xdg/autostart
  cat > /etc/xdg/autostart/lyd-mystical-wallpaper.desktop <<'AUTOSTART'
[Desktop Entry]
Type=Application
Name=Lyd Mystical Wallpaper
Comment=Set the Mystical moonlit garden wallpaper on first login
Exec=/usr/libexec/lyd/lyd-mystical-first-login
OnlyShowIn=KDE;
X-KDE-autostart-phase=2
AUTOSTART

  local konsole_dir="$WORK/theme/konsole"
  if [[ -d "$konsole_dir" ]]; then
    install -d /usr/share/konsole
    [[ ! -f "$konsole_dir/Lyd-Mystical.colorscheme" ]] ||
      install -m 0644 "$konsole_dir/Lyd-Mystical.colorscheme" /usr/share/konsole/
    [[ ! -f "$konsole_dir/Lyd-Mystical.profile" ]] ||
      install -m 0644 "$konsole_dir/Lyd-Mystical.profile" /usr/share/konsole/
  fi

  if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key ColorScheme Mystical
    kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key AccentColor 152,116,196
    kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage org.lydark.mystical.desktop
    kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key widgetStyle Breeze
    kwriteconfig6 --file /etc/xdg/kdeglobals --group Icons --key Theme breeze-dark
    kwriteconfig6 --file /etc/xdg/plasmarc --group Theme --key name org.lydark.mystical.desktop
    kwriteconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Theme org.lydark.mystical.desktop
    kwriteconfig6 --file /etc/xdg/kcminputrc --group Mouse --key cursorTheme Breeze
  else
    echo "Warning: kwriteconfig6 was not found; theme assets are installed, but system defaults were not changed." >&2
  fi

  if [[ -d /usr/share/sddm/themes/breeze ]] && command -v rsvg-convert >/dev/null 2>&1; then
    install -d /usr/share/backgrounds /etc/sddm.conf.d
    rsvg-convert -w 2560 -h 1440 \
      "$theme_source/wallpaper/contents/images/1920x1080.svg" \
      -o /usr/share/backgrounds/lyd-mystical-sddm.png
    cat > /usr/share/sddm/themes/breeze/theme.conf.user <<'SDDM'
[General]
type=image
background=/usr/share/backgrounds/lyd-mystical-sddm.png
color=#171426
SDDM
    cat > /etc/sddm.conf.d/10-lyd-mystical.conf <<'SDDM_CONFIG'
[Theme]
Current=breeze
SDDM_CONFIG
  else
    echo "Breeze SDDM theme not found; leaving the current login-screen theme unchanged."
  fi

  echo "Installed the Mystical Plasma theme, wallpaper and Konsole profile."
  echo "GRUB, Plymouth and the bootloader were intentionally left unchanged."
  echo "Log out and back in to apply the system-wide Plasma defaults."
}

install_self() {
  local source_path
  source_path="$(readlink -f "${BASH_SOURCE[0]}")"
  local install_dir=/usr/local/lib/lyd-cachyos
  local installed_script="$install_dir/lydcachyos"
  local command_path=/usr/local/bin/lydcachyos

  install -d -m 0755 "$install_dir" /usr/local/bin
  if [[ "$source_path" != "$installed_script" ]]; then
    install -m 0755 "$source_path" "$installed_script"
  fi

  cat > "$command_path" <<'WRAPPER'
#!/usr/bin/env bash
exec /usr/local/lib/lyd-cachyos/lydcachyos "$@"
WRAPPER
  chmod 0755 "$command_path"
  echo "Installed the persistent command: $command_path"
}

if (( INSTALL_TOOLS )); then
  install_tools
fi

if (( INSTALL_DESKTOP )); then
  install_discover_flatpak
fi

if (( INSTALL_CONTAINERS )); then
  install_containers
fi

if (( INSTALL_MYSTIC )); then
  install_mystic
fi

if (( INSTALL_SELF )); then
  install_self
fi

echo
echo "Lyd CachyOS setup finished (version $VERSION)."
