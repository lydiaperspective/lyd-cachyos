#!/usr/bin/env bash
set -Eeuo pipefail

# Lyd additions installer for CachyOS.
# Source revisions are pinned so a future upstream change cannot silently
# change what this installer deploys.
ATOMIC_REPO="https://codeload.github.com/lydiaperspective/lyd-kde-atomic/tar.gz/dba453ef08bcd540405a4b423f91d829cdb9a98d"
THEME_REPO="https://codeload.github.com/lydiaperspective/lyd-kde-themes/tar.gz/5b2cad161b12914115d718d36f515a5349ebfd3f"

INSTALL_TOOLS=1
INSTALL_MYSTIC=0
for arg in "$@"; do
  case "$arg" in
    --tools) INSTALL_TOOLS=1 ;;
    --mystic|--theme) INSTALL_MYSTIC=1 ;;
    --all) INSTALL_TOOLS=1; INSTALL_MYSTIC=1 ;;
    --help|-h)
      cat <<'USAGE'
Lyd additions installer for CachyOS

Usage:
  sudo ./install.sh [option]

Options:
  --tools       Install the Lyd command-line tools (default)
  --mystic      Install the Mystical KDE Plasma theme
  --theme       Alias for --mystic
  --all         Install both tools and theme
  --help        Show this help

Examples:
  sudo ./install.sh
  sudo ./install.sh --mystic
  sudo ./install.sh --all

The installer does not enable firewalld, Tailscale, or any optional service.
Bootloader and Plymouth branding are not changed.
USAGE
      exit 0
      ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

if (( EUID != 0 )); then
  echo "Run this installer as root, for example: sudo $0 --all" >&2
  exit 1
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
  if ((${#missing[@]})); then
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

install_tools() {
  echo
  echo "==> Installing Lyd additions tools"

  # These packages cover the tool suite's commonly used integrations.
  # Optional features still check for their own services before acting.
  install_packages curl jq flatpak git rsync unzip zenity podman distrobox tailscale fuse2 fwupd python-aiohttp python-evdev qrencode kmod

  mkdir -p "$WORK/atomic"
  download_archive "$ATOMIC_REPO" "$WORK/atomic/source.tar.gz"

  local source="$WORK/atomic"
  local command_name
  for command_name in lydhelp lydmanage lydev lydsetup lyd-remote; do
    install -D -m 0755 "$source/files/system/usr/bin/$command_name" "/usr/local/bin/$command_name"
  done

  # Keep the short alias portable instead of relying on the Fedora /usr/bin path.
  cat > /usr/local/bin/lydm <<'ALIAS'
#!/usr/bin/env bash
exec lydmanage "$@"
ALIAS
  chmod 0755 /usr/local/bin/lydm

  install -d -m 0755 /usr/libexec/lyd
  if [[ -d "$source/files/system/usr/libexec/lyd" ]]; then
    cp -a "$source/files/system/usr/libexec/lyd/." /usr/libexec/lyd/
    find /usr/libexec/lyd -type f -exec chmod 0755 {} +
  fi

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
  echo "Also installed the Lyd HTPC remote files and optional systemd units."
  echo "No services were enabled. Use 'lydhelp' and 'lydsetup --help' to get started."
  echo
  echo "Note: bootc image update/switch/rollback commands are Lyd Atomic features"
  echo "and will report that bootc is unavailable on a standard CachyOS install."
}

install_mystic() {
  echo
  echo "==> Installing the Mystical KDE theme"

  install_packages curl librsvg konsole

  mkdir -p "$WORK/theme"
  download_archive "$THEME_REPO" "$WORK/theme/source.tar.gz"
  local source="$WORK/theme/themes/mystical"

  [[ -s "$source/colors/Mystical.colors" ]] || {
    echo "The downloaded Mystical theme is missing its KDE colour scheme." >&2
    exit 1
  }
  [[ -s "$source/look-and-feel/org.lydark.mystical.desktop/metadata.json" ]] || {
    echo "The downloaded Mystical look-and-feel package is incomplete." >&2
    exit 1
  }

  install -d /usr/share/color-schemes /usr/share/plasma/look-and-feel
  install -d /usr/share/plasma/desktoptheme /usr/share/wallpapers
  install -d /usr/share/lyd/mystical

  install -m 0644 "$source/colors/Mystical.colors" /usr/share/color-schemes/
  cp -a "$source/look-and-feel/org.lydark.mystical.desktop" /usr/share/plasma/look-and-feel/
  # Keep Breeze Dark icons and Breeze cursors; the theme changes Plasma styling only.
  sed -i '/^\[kdeglobals\]\[Icons\]$/,/^$/d' \
    /usr/share/plasma/look-and-feel/org.lydark.mystical.desktop/contents/defaults
  cp -a "$source/plasma-style/org.lydark.mystical.desktop" /usr/share/plasma/desktoptheme/
  cp -a "$source/wallpaper" /usr/share/wallpapers/org.lydark.mystical.wallpaper

  install -m 0644 "$source/README.md" /usr/share/lyd/mystical/README.md

  # The wallpaper helper applies the theme wallpaper once, then leaves later
  # user wallpaper choices alone.
  install -D -m 0755 "$WORK/theme/scripts/lyd-mystical-first-login" \
    /usr/libexec/lyd/lyd-mystical-first-login
  install -d /etc/xdg/autostart
  cat > /etc/xdg/autostart/lyd-mystical-wallpaper.desktop <<'AUTOSTART'
[Desktop Entry]
Type=Application
Name=Lyd Mystical Wallpaper
Comment=Set the Mystical wallpaper once on first Plasma login
Exec=/usr/libexec/lyd/lyd-mystical-first-login
OnlyShowIn=KDE;
X-KDE-autostart-phase=2
AUTOSTART

  if [[ -d "$WORK/theme/konsole" ]]; then
    install -d /usr/share/konsole
    [[ ! -f "$WORK/theme/konsole/Lyd-Mystical.colorscheme" ]] ||
      install -m 0644 "$WORK/theme/konsole/Lyd-Mystical.colorscheme" /usr/share/konsole/
    [[ ! -f "$WORK/theme/konsole/Lyd-Mystical.profile" ]] ||
      install -m 0644 "$WORK/theme/konsole/Lyd-Mystical.profile" /usr/share/konsole/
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

  # Configure the Breeze SDDM theme only when that theme is actually installed.
  if [[ -d /usr/share/sddm/themes/breeze ]]; then
    install -d /usr/share/backgrounds /etc/sddm.conf.d
    rsvg-convert -w 2560 -h 1440 \
      "$source/wallpaper/contents/images/1920x1080.svg" \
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

  echo "$THEME_REPO" >/usr/share/lyd/mystical/source
  echo "Installed the Mystical Plasma theme, colour scheme, wallpaper and Konsole profile."
  echo "GRUB and Plymouth configuration were intentionally left unchanged on CachyOS."
  echo "Log out and back in to apply the system-wide Plasma defaults."
}

if (( INSTALL_TOOLS )); then
  install_tools
fi

if (( INSTALL_MYSTIC )); then
  install_mystic
fi

echo
echo "Lyd CachyOS installation finished."
