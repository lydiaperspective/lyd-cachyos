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
INSTALL_FILEBROWSER=0
FILEBROWSER_ACTION=""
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
  --filebrowser-quantum Set up FileBrowser Quantum with rootless Podman
  --filebrowser        Alias for --filebrowser-quantum
  --filebrowser-enable Start and enable the FileBrowser Quantum service
  --filebrowser-disable Stop and disable the FileBrowser Quantum service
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
  lydcachyos --filebrowser-quantum
  lydcachyos --all
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --tools) INSTALL_TOOLS=1 ;;
    --containers|--podman) INSTALL_CONTAINERS=1 ;;
    --mystic|--theme) INSTALL_MYSTIC=1 ;;
    --filebrowser-quantum|--filebrowser) INSTALL_FILEBROWSER=1 ;;
    --filebrowser-enable|--enable-filebrowser)
      FILEBROWSER_ACTION="enable"
      INSTALL_TOOLS=0; INSTALL_DESKTOP=0; INSTALL_CONTAINERS=0; INSTALL_MYSTIC=0; INSTALL_FILEBROWSER=0; INSTALL_SELF=0
      ;;
    --filebrowser-disable|--disable-filebrowser)
      FILEBROWSER_ACTION="disable"
      INSTALL_TOOLS=0; INSTALL_DESKTOP=0; INSTALL_CONTAINERS=0; INSTALL_MYSTIC=0; INSTALL_FILEBROWSER=0; INSTALL_SELF=0
      ;;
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

if [[ -n "$FILEBROWSER_ACTION" ]]; then
  manage_filebrowser_service "$FILEBROWSER_ACTION"
  exit $?
fi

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
  find /usr/libexec/lyd -type f -exec chmod 0755 {} +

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



manage_filebrowser_service() {
  local action="$1"
  local target_user="${SUDO_USER:-}"
  if [[ -z "$target_user" || "$target_user" == "root" ]]; then
    echo "Run this command from your regular desktop account." >&2
    return 1
  fi

  local passwd_entry target_uid target_home runtime_dir
  passwd_entry="$(getent passwd "$target_user")" || {
    echo "Could not find the invoking user '$target_user'." >&2
    return 1
  }
  IFS=: read -r _ _ target_uid _ _ target_home _ <<< "$passwd_entry"
  runtime_dir="/run/user/$target_uid"
  if [[ ! -S "$runtime_dir/bus" ]]; then
    echo "The user's systemd session bus is unavailable. Run this from the logged-in user's session." >&2
    return 1
  fi

  run_as_target() {
    runuser -u "$target_user" -- env \
      HOME="$target_home" \
      XDG_RUNTIME_DIR="$runtime_dir" \
      DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime_dir/bus" \
      "$@"
  }

  if [[ "$action" == "enable" ]]; then
    loginctl enable-linger "$target_user"
    run_as_target systemctl --user enable --now filebrowser-quantum.service
    echo "FileBrowser Quantum is enabled and running for $target_user."
    echo "Its lingering user service remains independent of Plasma and Gamescope sessions."
  else
    run_as_target systemctl --user disable --now filebrowser-quantum.service
    echo "FileBrowser Quantum is stopped and disabled for $target_user."
    echo "Its data and configuration have been kept."
  fi
}

install_filebrowser_quantum() {
  echo
  echo "==> Setting up FileBrowser Quantum (rootless Podman)"

  local target_user="${SUDO_USER:-}"
  if [[ -z "$target_user" || "$target_user" == "root" ]]; then
    echo "Run this option from your regular desktop account; the installer will request sudo when needed." >&2
    return 1
  fi

  local passwd_entry target_uid target_gid target_home
  passwd_entry="$(getent passwd "$target_user")" || {
    echo "Could not find the invoking user '$target_user'." >&2
    return 1
  }
  IFS=: read -r _ _ target_uid target_gid _ target_home _ <<< "$passwd_entry"
  [[ -d "$target_home" ]] || {
    echo "The home directory for $target_user does not exist: $target_home" >&2
    return 1
  }

  install_packages podman passt slirp4netns fuse-overlayfs
  command -v runuser >/dev/null 2>&1 || {
    echo "The runuser command is required." >&2
    return 1
  }
  command -v loginctl >/dev/null 2>&1 || {
    echo "systemd-logind is required for the persistent user service." >&2
    return 1
  }

  local subuid_missing=0
  if ! has_subid_range /etc/subuid "$target_user" || ! has_subid_range /etc/subgid "$target_user"; then
    configure_rootless_subids "$target_user"
    subuid_missing=1
  fi
  if (( subuid_missing )); then
    echo "Rootless UID/GID ranges were added for $target_user."
    echo "Log out of your desktop session and back in, then run:"
    echo "  lydcachyos --filebrowser-quantum"
    return 1
  fi

  local runtime_dir="/run/user/$target_uid"
  local data_dir="$target_home/.local/share/lyd-filebrowser-quantum"
  local quadlet_dir="$target_home/.config/containers/systemd"
  local config_file="$data_dir/config.yaml"
  local unit_file="$quadlet_dir/filebrowser-quantum.container"
  local password confirm_password

  if [[ ! -S "$runtime_dir/bus" ]]; then
    echo "The user's systemd session bus is not available at $runtime_dir/bus." >&2
    echo "Run this command from a terminal in the user's logged-in desktop session." >&2
    return 1
  fi

  printf 'FileBrowser Quantum login username: %s\n' "$target_user"
  while :; do
    read -r -s -p "Choose the FileBrowser Quantum password: " password
    printf '\n'
    read -r -s -p "Confirm the password: " confirm_password
    printf '\n'
    if [[ -z "$password" ]]; then
      echo "The password cannot be empty." >&2
    elif [[ "$password" != "$confirm_password" ]]; then
      echo "The passwords do not match. Try again." >&2
    else
      break
    fi
  done
  unset confirm_password

  run_as_target() {
    runuser -u "$target_user" -- env \
      HOME="$target_home" \
      XDG_RUNTIME_DIR="$runtime_dir" \
      DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime_dir/bus" \
      "$@"
  }

  install -d -m 0700 -o "$target_uid" -g "$target_gid" "$data_dir" "$quadlet_dir"
  cat > "$config_file" <<CONFIG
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
  adminUsername: "$target_user"
  methods:
    password:
      enabled: true
CONFIG
  chown "$target_uid:$target_gid" "$config_file"
  chmod 0600 "$config_file"

  cat > "$unit_file" <<'QUADLET'
[Unit]
Description=FileBrowser Quantum personal file manager
Wants=network-online.target
After=network-online.target

[Container]
Image=ghcr.io/gtsteffaniak/filebrowser:stable
ContainerName=filebrowser-quantum
PublishPort=127.0.0.1:8080:80
Volume=%h:/host-home:rw
Volume=%h/.local/share/lyd-filebrowser-quantum:/home/filebrowser/data:rw
PodmanArgs=--userns=keep-id:uid=1000,gid=1000

[Service]
Restart=always
TimeoutStartSec=900

[Install]
WantedBy=default.target
QUADLET
  chown "$target_uid:$target_gid" "$unit_file"
  chmod 0600 "$unit_file"

  loginctl enable-linger "$target_user"
  run_as_target podman pull ghcr.io/gtsteffaniak/filebrowser:stable
  run_as_target systemctl --user stop filebrowser-quantum.service >/dev/null 2>&1 || true

  # Initialize the v2 SQLite database and create/update the account using
  # stdin so the password never appears in the process list or unit file.
  run_as_target podman run --rm \
    --userns=keep-id:uid=1000,gid=1000 \
    -v "$data_dir:/home/filebrowser/data:rw" \
    --entrypoint="" \
    ghcr.io/gtsteffaniak/filebrowser:stable \
    ./filebrowser init -c /home/filebrowser/data/config.yaml

  printf '%s\n' "$password" | run_as_target podman run -i --rm \
    --userns=keep-id:uid=1000,gid=1000 \
    -v "$data_dir:/home/filebrowser/data:rw" \
    --entrypoint="" \
    ghcr.io/gtsteffaniak/filebrowser:stable \
    ./filebrowser user set "$target_user" --password -a -c /home/filebrowser/data/config.yaml
  unset password

  run_as_target systemctl --user daemon-reload
  run_as_target systemctl --user enable --now filebrowser-quantum.service

  echo
  echo "FileBrowser Quantum is running as a rootless Podman user service."
  echo "Login username: $target_user"
  echo "Open: http://127.0.0.1:8080"
  echo "Home directory access: read/write (the entire $target_home directory)."
  echo "Persistent data: $data_dir"
  echo "The service is configured to start automatically, including after reboot."
  echo "Keep this service bound to localhost unless you deliberately configure secure remote access."
}

install_mystical_boot_assets() {
  local theme_source="$1"
  local plymouth_dir=/usr/share/plymouth/themes/lyd-mystical
  local asset_dir="$WORK/mystical-boot"
  local limine_conf=""
  local limine_mount=""
  local limine_image_uri=""
  local config_tmp=""
  local phase shade_x

  echo
  echo "==> Installing the Mystical Plymouth boot splash and Limine theme"
  install_packages plymouth librsvg perl

  command -v rsvg-convert >/dev/null 2>&1 || {
    echo "librsvg is installed but rsvg-convert is unavailable." >&2
    return 1
  }
  command -v plymouth-set-default-theme >/dev/null 2>&1 || {
    echo "The Plymouth theme selector is unavailable; cannot activate the boot splash." >&2
    return 1
  }

  install -d -m 0755 "$asset_dir/plymouth" "$plymouth_dir"
  rsvg-convert -w 180 -h 180 "$theme_source/plymouth/logo.svg" -o "$asset_dir/plymouth/logo.png"
  for phase in 0 1 2 3 4 5 6 7; do
    case "$phase" in
      0) shade_x=50 ;; 1) shade_x=35 ;; 2) shade_x=20 ;; 3) shade_x=5 ;;
      4) shade_x=-28 ;; 5) shade_x=95 ;; 6) shade_x=80 ;; 7) shade_x=65 ;;
    esac
    cat > "$asset_dir/plymouth/moon-$phase.svg" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">
<circle cx="50" cy="50" r="39" fill="#E9E1D5"/>
<circle cx="$shade_x" cy="50" r="39" fill="#30203F"/>
<circle cx="50" cy="50" r="39" fill="none" stroke="#B69A55" stroke-width="2"/>
</svg>
SVG
    rsvg-convert -w 100 -h 100 "$asset_dir/plymouth/moon-$phase.svg" -o "$asset_dir/plymouth/moon-$phase.png"
  done
  install -m 0644 "$theme_source/plymouth/lyd-mystical.plymouth" "$plymouth_dir/lyd-mystical.plymouth"
  install -m 0644 "$theme_source/plymouth/lyd-mystical.script" "$plymouth_dir/lyd-mystical.script"
  install -m 0644 "$asset_dir/plymouth/"*.png "$plymouth_dir/"

  plymouth-set-default-theme lyd-mystical

  # CachyOS uses mkinitcpio. Add the Plymouth hook after udev when a
  # conventional HOOKS array is present; never rewrite an unknown layout.
  if [[ -f /etc/mkinitcpio.conf ]]; then
    if ! grep -Eq '^HOOKS=.*(^|[[:space:]])plymouth([[:space:]]|[)])' /etc/mkinitcpio.conf; then
      if grep -Eq '^HOOKS=.*[[:space:]](encrypt|sd-encrypt)([[:space:]]|[)])' /etc/mkinitcpio.conf; then
        echo "Warning: encrypted-root hooks were detected. Left HOOKS unchanged to avoid disrupting the unlock prompt; configure the appropriate Plymouth encryption hook manually." >&2
      elif grep -Eq '^HOOKS=.*[[:space:]]udev([[:space:]]|[)])' /etc/mkinitcpio.conf; then
        perl -0pi -e 's/(^HOOKS=\([^)]*\budev\b)/$1 plymouth/m' /etc/mkinitcpio.conf
      elif grep -Eq '^HOOKS=.*[[:space:]]systemd([[:space:]]|[)])' /etc/mkinitcpio.conf; then
        perl -0pi -e 's/(^HOOKS=\([^)]*\bsystemd\b)/$1 plymouth/m' /etc/mkinitcpio.conf
      else
        echo "Warning: no supported udev or systemd hook was found in /etc/mkinitcpio.conf; left HOOKS unchanged." >&2
      fi
    fi
  fi

  # Apply the wallpaper and palette only when a real Limine config is found.
  # The image is stored at the root of the volume containing that config.
  for candidate in \
    /boot/limine.conf \
    /boot/limine/limine.conf \
    /efi/limine.conf \
    /efi/EFI/BOOT/limine.conf \
    /boot/EFI/BOOT/limine.conf \
    /boot/EFI/limine/limine.conf; do
    if [[ -f "$candidate" ]]; then
      limine_conf="$candidate"
      break
    fi
  done

  if [[ -n "$limine_conf" ]]; then
    command -v findmnt >/dev/null 2>&1 || {
      echo "findmnt is required to safely place the Limine wallpaper." >&2
      return 1
    }
    limine_mount="$(findmnt -T "$limine_conf" -n -o TARGET)"
    [[ -n "$limine_mount" ]] || {
      echo "Could not determine the filesystem containing $limine_conf." >&2
      return 1
    }
    rsvg-convert -w 1920 -h 1080 "$theme_source/grub/background.svg" -o "$limine_mount/lyd-mystical-limine.png"
    limine_image_uri="boot():/lyd-mystical-limine.png"
    config_tmp="$(mktemp)"
    awk '
      /^# BEGIN LYD MYSTICAL LIMINE THEME$/ { skip=1; next }
      /^# END LYD MYSTICAL LIMINE THEME$/ { skip=0; next }
      !skip { print }
    ' "$limine_conf" > "$config_tmp"
    {
      cat <<LIMINE_THEME
# BEGIN LYD MYSTICAL LIMINE THEME
wallpaper: $limine_image_uri
wallpaper_style: stretched
backdrop: 21152E
interface_branding: LYD ARK LINUX
interface_branding_colour: D7C8E8
interface_help_colour: B69A55
interface_help_colour_bright: 9874C4
term_background: 8021152E
term_foreground: D7C8E8
term_foreground_bright: E9E1D5
# END LYD MYSTICAL LIMINE THEME

LIMINE_THEME
      cat "$config_tmp"
    } > "$limine_conf"
    rm -f "$config_tmp"
    echo "Applied the Mystical wallpaper and colour palette to $limine_conf."
  else
    echo "No Limine configuration was found; installed Plymouth, but left the bootloader configuration unchanged."
  fi

  # Add the Plymouth kernel flag to Limine's default kernel command line.
  if [[ -n "$limine_conf" && -f /etc/default/limine ]] && ! grep -Eq 'KERNEL_CMDLINE\[default\].*splash' /etc/default/limine; then
    printf '\nKERNEL_CMDLINE[default]+=" splash"\n' >> /etc/default/limine
  fi

  # Regenerate the initramfs using CachyOS's Limine-aware helper when present.
  if [[ -n "$limine_conf" ]] && command -v limine-mkinitcpio >/dev/null 2>&1; then
    limine-mkinitcpio
  elif command -v mkinitcpio >/dev/null 2>&1; then
    mkinitcpio -P
  else
    echo "Warning: neither limine-mkinitcpio nor mkinitcpio is available; rebuild the initramfs before rebooting." >&2
  fi

  # limine-mkinitcpio may regenerate its menu file, so re-apply the theme
  # block afterward to keep the wallpaper and palette in the final config.
  if [[ -n "$limine_conf" && -f "$limine_conf" ]]; then
    config_tmp="$(mktemp)"
    awk '
      /^# BEGIN LYD MYSTICAL LIMINE THEME$/ { skip=1; next }
      /^# END LYD MYSTICAL LIMINE THEME$/ { skip=0; next }
      !skip { print }
    ' "$limine_conf" > "$config_tmp"
    {
      cat <<LIMINE_THEME
# BEGIN LYD MYSTICAL LIMINE THEME
wallpaper: $limine_image_uri
wallpaper_style: stretched
backdrop: 21152E
interface_branding: LYD ARK LINUX
interface_branding_colour: D7C8E8
interface_help_colour: B69A55
interface_help_colour_bright: 9874C4
term_background: 8021152E
term_foreground: D7C8E8
term_foreground_bright: E9E1D5
# END LYD MYSTICAL LIMINE THEME

LIMINE_THEME
      cat "$config_tmp"
    } > "$limine_conf"
    rm -f "$config_tmp"
  fi
}

install_mystic() {
  echo
  echo "==> Installing the Mystical KDE theme"

  install_packages curl librsvg konsole

  mkdir -p "$WORK/theme"
  download_archive "$THEME_REPO" "$WORK/theme/source.tar.gz"
  local theme_source="$WORK/theme/themes/mystical"

  [[ -s "$theme_source/plymouth/logo.svg" && -s "$theme_source/plymouth/lyd-mystical.script" && -s "$theme_source/grub/background.svg" ]] || {
    echo "The Mystical Plymouth or Limine artwork is missing from the downloaded theme." >&2
    exit 1
  }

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

  install_mystical_boot_assets "$theme_source"

  echo "Installed the Mystical Plasma theme, wallpaper, Konsole profile and Plymouth boot splash."
  echo "When Limine is installed, its menu receives the Mystical wallpaper and matching purple/lavender palette."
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

if (( INSTALL_FILEBROWSER )); then
  install_filebrowser_quantum
fi

if (( INSTALL_SELF )); then
  install_self
fi

echo
echo "Lyd CachyOS setup finished (version $VERSION)."
