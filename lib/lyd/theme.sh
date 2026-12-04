#!/usr/bin/env bash
# Lyd Mystical theme integration for CachyOS / Plasma 6.
# Theme source is pinned for reproducible installs.
LYD_MYSTICAL_REPO="https://github.com/lydiaperspective/lyd-kde-themes.git"
LYD_MYSTICAL_COMMIT="5b2cad161b12914115d718d36f515a5349ebfd3f"

lyd_theme_install() {
  require_user || return 1
  require_cachyos || return 1
  install_packages git fastfetch librsvg plymouth || return 1

  local work source theme_root
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' RETURN
  git clone --quiet --filter=blob:none --no-checkout "$LYD_MYSTICAL_REPO" "$work/theme" || {
    lyd_error "Could not download the pinned Mystical theme repository."
    return 1
  }
  git -C "$work/theme" checkout --quiet "$LYD_MYSTICAL_COMMIT" || return 1
  source="$work/theme/themes/mystical"
  theme_root="/usr/share/lyd/mystical"

  local required
  for required in \
    "$source/colors/Mystical.colors" \
    "$source/look-and-feel/org.lydark.mystical.desktop/metadata.json" \
    "$source/plasma-style/org.lydark.mystical.desktop/metadata.json" \
    "$source/wallpaper/metadata.json" \
    "$source/plymouth/lyd-mystical.script" \
    "$work/theme/scripts/lyd-mystical-first-login"; do
    [[ -f "$required" ]] || { lyd_error "Pinned theme checkout is missing $required"; return 1; }
  done

  sudo install -d /usr/share/color-schemes /usr/share/plasma/look-and-feel \
    /usr/share/plasma/desktoptheme /usr/share/wallpapers /usr/share/konsole \
    "$theme_root" /usr/libexec/lyd /etc/xdg/autostart
  sudo install -m 0644 "$source/colors/Mystical.colors" /usr/share/color-schemes/Mystical.colors
  sudo cp -a "$source/look-and-feel/org.lydark.mystical.desktop" /usr/share/plasma/look-and-feel/
  sudo cp -a "$source/plasma-style/org.lydark.mystical.desktop" /usr/share/plasma/desktoptheme/
  sudo cp -a "$source/wallpaper" /usr/share/wallpapers/org.lydark.mystical.wallpaper
  sudo install -m 0644 "$work/theme/konsole/Lyd-Mystical.colorscheme" /usr/share/konsole/
  sudo install -m 0644 "$work/theme/konsole/Lyd-Mystical.profile" /usr/share/konsole/
  sudo install -m 0644 "$source/README.md" "$theme_root/README.md"
  sudo install -m 0644 "$work/theme/README.md" "$theme_root/UPSTREAM-README.md"

  # The upstream global-theme defaults select a custom icon theme. Keep the
  # project's established Breeze Dark icon and cursor defaults instead.
  sudo sed -i '/^\[kdeglobals\]\[Icons\]$/,/^$/d' \
    /usr/share/plasma/look-and-feel/org.lydark.mystical.desktop/contents/defaults

  # Provide safe system defaults for new Plasma users without overwriting
  # existing per-user choices.
  sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key ColorScheme Mystical
  sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key AccentColor '152,116,196'
  sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage org.lydark.mystical.desktop
  sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key widgetStyle Breeze
  sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group Icons --key Theme breeze-dark
  sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group Cursor --key Theme breeze_cursors
  sudo kwriteconfig6 --file /etc/xdg/plasmarc --group Theme --key name org.lydark.mystical.desktop
  sudo kwriteconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Theme org.lydark.mystical.desktop
  sudo kwriteconfig6 --file /etc/xdg/konsolerc --group 'Desktop Entry' --key DefaultProfile Lyd-Mystical.profile

  # Install a separate Mystical SDDM theme based on the installed Breeze
  # greeter. This keeps Breeze's tested login/session controls while giving
  # Plasma Login Screen (SDDM) its own selectable theme and Mystical artwork.
  if [[ -d /usr/share/sddm/themes/breeze && -f /usr/share/sddm/themes/breeze/Main.qml ]]; then
    local sddm_theme_dir="/usr/share/sddm/themes/lyd-mystical"
    sudo install -d /usr/share/backgrounds /etc/sddm.conf.d "$sddm_theme_dir"
    sudo cp -a /usr/share/sddm/themes/breeze/. "$sddm_theme_dir/"
    rsvg-convert -w 2560 -h 1440 "$source/wallpaper/contents/images/1920x1080.svg" > "$work/lyd-mystical-sddm.png"
    sudo install -m 0644 "$work/lyd-mystical-sddm.png" /usr/share/backgrounds/lyd-mystical-sddm.png
    sudo install -m 0644 "$source/plymouth/logo.svg" "$sddm_theme_dir/default-logo.svg"
    if [[ -f "$sddm_theme_dir/metadata.desktop" ]]; then
      sudo sed -i \
        -e 's/^Name=.*/Name=Lyd Mystical/' \
        -e 's/^Theme-Id=.*/Theme-Id=lyd-mystical/' \
        "$sddm_theme_dir/metadata.desktop"
    fi
    sudo tee "$sddm_theme_dir/theme.conf.user" >/dev/null <<'SDDM'
[General]
type=image
background=/usr/share/backgrounds/lyd-mystical-sddm.png
color=#171426
showlogo=shown
logo=/usr/share/sddm/themes/lyd-mystical/default-logo.svg
showClock=true
fontSize=10
SDDM
    sudo kwriteconfig6 --file /etc/sddm.conf.d/10-lyd-mystical.conf --group Theme --key Current lyd-mystical
    lyd_info "Installed the Lyd Mystical SDDM theme; it is selectable in Plasma Login Screen (SDDM)."
  else
    lyd_warn "Breeze SDDM theme files were not found; skipping the Mystical login theme."
  fi

  # Build only the upstream Plymouth artwork. The upstream boot-assets helper
  # also installs GRUB and Xcursor assets, which are deliberately not used.
  local plymouth_dir="/usr/share/plymouth/themes/lyd-mystical"
  sudo install -d "$plymouth_dir" /etc/plymouth
  rsvg-convert -w 180 -h 180 "$source/plymouth/logo.svg" > "$work/logo.png"
  sudo install -m 0644 "$work/logo.png" "$plymouth_dir/logo.png"
  sudo install -m 0644 "$source/plymouth/lyd-mystical.plymouth" "$plymouth_dir/"
  sudo install -m 0644 "$source/plymouth/lyd-mystical.script" "$plymouth_dir/"
  local i shade_x
  for i in 0 1 2 3 4 5 6 7; do
    case "$i" in
      0) shade_x=50 ;; 1) shade_x=35 ;; 2) shade_x=20 ;; 3) shade_x=5 ;;
      4) shade_x=-28 ;; 5) shade_x=95 ;; 6) shade_x=80 ;; 7) shade_x=65 ;;
    esac
    cat > "$work/moon-$i.svg" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">
<circle cx="50" cy="50" r="39" fill="#E9E1D5"/>
<circle cx="$shade_x" cy="50" r="39" fill="#30203F"/>
<circle cx="50" cy="50" r="39" fill="none" stroke="#B69A55" stroke-width="2"/>
</svg>
SVG
    rsvg-convert -w 100 -h 100 "$work/moon-$i.svg" > "$work/moon-$i.png"
    sudo install -m 0644 "$work/moon-$i.png" "$plymouth_dir/moon-$i.png"
  done
  sudo tee /etc/plymouth/plymouthd.conf >/dev/null <<'PLYMOUTH'
[Daemon]
Theme=lyd-mystical
ShowDelay=0
PLYMOUTH
  sudo plymouth-set-default-theme lyd-mystical

  # Add the Plymouth initramfs hook only when it can be done without changing
  # disk-encryption unlock ordering. Preserve a timestamped config backup.
  if command -v mkinitcpio >/dev/null 2>&1 && [[ -f /etc/mkinitcpio.conf ]]; then
    if grep -Eq '(^|[[:space:]])(encrypt|sd-encrypt|plymouth-encrypt)([[:space:]]|$)' /etc/mkinitcpio.conf; then
      lyd_warn "Encrypted-root hook detected. Plymouth was installed, but initramfs hooks were left unchanged to protect unlock configuration."
    else
      local mkconf_backup="/etc/mkinitcpio.conf.lyd-backup-$(date +%Y%m%d-%H%M%S)"
      sudo cp -a /etc/mkinitcpio.conf "$mkconf_backup" || return 1
      sudo python3 - /etc/mkinitcpio.conf <<'PY'
from pathlib import Path
import re, sys
path = Path(sys.argv[1])
text = path.read_text()
match = re.search(r'(?m)^HOOKS=\(([^)]*)\)', text)
if not match:
    raise SystemExit("Could not safely locate the HOOKS array; no change made.")
hooks = match.group(1).split()
if "plymouth" not in hooks:
    anchor = "systemd" if "systemd" in hooks else "udev"
    if anchor not in hooks:
        raise SystemExit("No systemd or udev hook found; no change made.")
    hooks.insert(hooks.index(anchor) + 1, "plymouth")
    text = text[:match.start(1)] + " ".join(hooks) + text[match.end(1):]
    path.write_text(text)
PY
      if sudo mkinitcpio -P; then
        lyd_info "Plymouth initramfs hook enabled; backup: $mkconf_backup"
      else
        lyd_error "mkinitcpio failed. Restoring its previous configuration."
        sudo cp -a "$mkconf_backup" /etc/mkinitcpio.conf
        sudo mkinitcpio -P || lyd_error "The previous initramfs configuration also failed to rebuild; inspect mkinitcpio output before rebooting."
        return 1
      fi
    fi
  else
    lyd_warn "mkinitcpio was not found. Plymouth assets are installed, but your initramfs generator was not changed."
  fi

  # Add only the splash flag to ordinary systemd-boot Type #1 entries. UKI
  # entries embed their command line and are intentionally left untouched.
  local entry_dir=""
  for candidate in /boot/loader/entries /efi/loader/entries /boot/efi/loader/entries; do
    if [[ -d "$candidate" ]]; then entry_dir="$candidate"; break; fi
  done
  if [[ -n "$entry_dir" ]]; then
    local entry
    for entry in "$entry_dir"/*.conf; do
      [[ -f "$entry" ]] || continue
      if grep -qE '^options[[:space:]]' "$entry" && ! grep -Eq '^options[[:space:]].*([[:space:]]|^)splash([[:space:]]|$)' "$entry"; then
        sudo cp -a "$entry" "$entry.lyd-backup-$(date +%Y%m%d-%H%M%S)" || return 1
        sudo sed -i '/^options[[:space:]]/ s/$/ splash/' "$entry" || return 1
      fi
    done
    lyd_info "Added the Plymouth splash flag to standard systemd-boot entries."
  else
    lyd_warn "No standard systemd-boot Type #1 entries directory was found; kernel command lines were not changed."
  fi

  # Install the upstream one-time wallpaper helper. It marks completion only
  # after the wallpaper command succeeds, so user wallpaper choices persist.
  sudo install -D -m 0755 "$work/theme/scripts/lyd-mystical-first-login" /usr/libexec/lyd/lyd-mystical-first-login
  sudo tee /etc/xdg/autostart/lyd-mystical-wallpaper.desktop >/dev/null <<'AUTOSTART'
[Desktop Entry]
Type=Application
Name=Lyd Mystical Wallpaper
Comment=Set the Mystical moonlit garden wallpaper once
Exec=/usr/libexec/lyd/lyd-mystical-first-login
OnlyShowIn=KDE;
X-KDE-autostart-phase=2
AUTOSTART

  # Install the matching Fastfetch terminal identity and system summary.
  local config_dir="$HOME/.config/lyd" bin_dir="$HOME/.local/bin"
  mkdir -p "$config_dir" "$bin_dir"
  cat > "$config_dir/mystic-logo.txt" <<'LOGO'
             .       *
        *         .
              .-.
           .-'   \\
         .'       \\
        /          )
       ;         .'
       |       .'
       ;     .'
        \\  /
         \\/       *
      *       .
       L Y D   M Y S T I C
LOGO
  cat > "$bin_dir/lyd-mystic-banner" <<'BANNER'
#!/usr/bin/env bash
set -u
logo="$HOME/.config/lyd/mystic-logo.txt"
if command -v fastfetch >/dev/null 2>&1; then
  fastfetch --logo-type file --logo "$logo" \
    --logo-color-1 '#9874c4' --logo-color-2 '#b69a55' \
    --structure 'Title:Separator:OS:Host:Kernel:Uptime:Packages:Shell:Display:DE:WM:Terminal:CPU:GPU:Memory:Disk'
fi
BANNER
  chmod 0755 "$bin_dir/lyd-mystic-banner"
  local shell_rc marker
  marker='# >>> lyd-mystic-terminal >>>'
  for shell_rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [[ -e "$shell_rc" ]] || touch "$shell_rc"
    if ! grep -Fq "$marker" "$shell_rc"; then
      cat >> "$shell_rc" <<'RC'

# >>> lyd-mystic-terminal >>>
if [[ $- == *i* ]] && [[ -x "$HOME/.local/bin/lyd-mystic-banner" ]]; then
  "$HOME/.local/bin/lyd-mystic-banner"
fi
# <<< lyd-mystic-terminal <<<
RC
    fi
  done

  # Apply the theme to the current Plasma session when the KDE tools exist.
  if command -v lookandfeeltool >/dev/null 2>&1; then
    lookandfeeltool --apply org.lydark.mystical.desktop || lyd_warn "Could not apply the Plasma Global Theme automatically; select Mystical in System Settings."
  fi
  if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
    plasma-apply-colorscheme Mystical || true
  fi
  if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
    plasma-apply-wallpaperimage /usr/share/wallpapers/org.lydark.mystical.wallpaper/contents/images/1920x1080.svg || true
  fi
  if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file "$HOME/.config/kdeglobals" --group Icons --key Theme breeze-dark
    kwriteconfig6 --file "$HOME/.config/kdeglobals" --group Cursor --key Theme breeze_cursors
  fi

  sudo install -d /usr/share/lyd
  printf '%s\n' "$LYD_MYSTICAL_COMMIT" | sudo tee /usr/share/lyd/mystical-theme-version >/dev/null
  lyd_info "Mystical Plasma, wallpaper, Konsole, SDDM theme (when Breeze is available), Plymouth, and Fastfetch assets installed."
  lyd_info "Breeze Dark icons and Breeze cursors have been preserved."
  lyd_warn "systemd-boot's menu remains unchanged; the animated Mystical Plymouth splash appears after the kernel starts."
  lyd_info "Theme source pinned to $LYD_MYSTICAL_COMMIT"
}
