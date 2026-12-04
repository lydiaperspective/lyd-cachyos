#!/usr/bin/env bash
LYD_MYSTICAL_COMMIT=5b2cad161b12914115d718d36f515a5349ebfd3f
lyd_theme_install(){
 require_user || return 1
 require_cachyos || return 1
 install_packages git librsvg fastfetch konsole || return 1
 local work source
 work="$(mktemp -d)"
 trap 'rm -rf "$work"' RETURN
 git clone --quiet --filter=blob:none --no-checkout https://github.com/lydiaperspective/lyd-kde-themes.git "$work/theme" || return 1
 git -C "$work/theme" checkout --quiet "$LYD_MYSTICAL_COMMIT" || return 1
 source="$work/theme/themes/mystical"
 [[ -f "$source/colors/Mystical.colors" && -f "$source/look-and-feel/org.lydark.mystical.desktop/metadata.json" ]] || { lyd_error "Mystical theme source is incomplete."; return 1; }
 sudo install -d /usr/share/color-schemes /usr/share/plasma/look-and-feel /usr/share/plasma/desktoptheme /usr/share/wallpapers /usr/share/konsole /etc/xdg/autostart
 sudo install -m 0644 "$source/colors/Mystical.colors" /usr/share/color-schemes/
 sudo cp -a "$source/look-and-feel/org.lydark.mystical.desktop" /usr/share/plasma/look-and-feel/
 sudo cp -a "$source/plasma-style/org.lydark.mystical.desktop" /usr/share/plasma/desktoptheme/
 sudo cp -a "$source/wallpaper" /usr/share/wallpapers/org.lydark.mystical.wallpaper
 sudo install -m 0644 "$work/theme/konsole/Lyd-Mystical.colorscheme" /usr/share/konsole/
 sudo install -m 0644 "$work/theme/konsole/Lyd-Mystical.profile" /usr/share/konsole/
 sudo sed -i '/^\[kdeglobals\]\[Icons\]$/,/^$/d' /usr/share/plasma/look-and-feel/org.lydark.mystical.desktop/contents/defaults
 sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key ColorScheme Mystical
 sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage org.lydark.mystical.desktop
 sudo kwriteconfig6 --file /etc/xdg/kdeglobals --group Icons --key Theme breeze-dark
 sudo kwriteconfig6 --file /etc/xdg/kcminputrc --group Mouse --key cursorTheme Breeze
 # Dedicated SDDM theme based on Breeze, selectable in Plasma Login Screen.
 if [[ -d /usr/share/sddm/themes/breeze && -f /usr/share/sddm/themes/breeze/Main.qml ]]; then
  local sd=/usr/share/sddm/themes/lyd-mystical
  sudo install -d "$sd" /usr/share/backgrounds /etc/sddm.conf.d
  sudo cp -a /usr/share/sddm/themes/breeze/. "$sd/"
  if [[ -f "$sd/metadata.desktop" ]]; then
   sudo sed -i -e 's/^Name=.*/Name=Lyd Mystical/' -e 's/^Theme-Id=.*/Theme-Id=lyd-mystical/' "$sd/metadata.desktop"
  fi
  rsvg-convert -w 2560 -h 1440 "$source/wallpaper/contents/images/1920x1080.svg" > "$work/sddm.png"
  sudo install -m 0644 "$work/sddm.png" /usr/share/backgrounds/lyd-mystical-sddm.png
  sudo tee "$sd/theme.conf.user" >/dev/null <<'SDDM'
[General]
type=image
background=/usr/share/backgrounds/lyd-mystical-sddm.png
color=#171426
SDDM
  sudo kwriteconfig6 --file /etc/sddm.conf.d/10-lyd-mystical.conf --group Theme --key Current lyd-mystical
 else
  lyd_warn "Breeze SDDM theme was not found; SDDM was left unchanged."
 fi
 # Install the first-login wallpaper helper if upstream provides it.
 if [[ -f "$work/theme/scripts/lyd-mystical-first-login" ]]; then
  sudo install -D -m 0755 "$work/theme/scripts/lyd-mystical-first-login" /usr/libexec/lyd/lyd-mystical-first-login
  sudo tee /etc/xdg/autostart/lyd-mystical-wallpaper.desktop >/dev/null <<'AUTO'
[Desktop Entry]
Type=Application
Name=Lyd Mystical Wallpaper
Exec=/usr/libexec/lyd/lyd-mystical-first-login
OnlyShowIn=KDE;
X-KDE-autostart-phase=2
AUTO
 fi
 mkdir -p "$HOME/.config/lyd" "$HOME/.local/bin"
 cat > "$HOME/.config/lyd/mystic-logo.txt" <<'LOGO'
      .  *  .      .  *
        .-""""-.
      .'  .--.  '.
     /   /    \   \
    ;   |  ✦   |   ;
    |   |      |   |
     \   '----'   /
      '.        .'
        '-....-'
      L Y D   M Y S T I C
LOGO
 cat > "$HOME/.local/bin/lyd-mystic-banner" <<'BANNER'
#!/usr/bin/env bash
fastfetch --logo-type file --logo "$HOME/.config/lyd/mystic-logo.txt"
BANNER
 chmod +x "$HOME/.local/bin/lyd-mystic-banner"
 if command -v lookandfeeltool >/dev/null; then lookandfeeltool --apply org.lydark.mystical.desktop || true; fi
 if command -v plasma-apply-colorscheme >/dev/null; then plasma-apply-colorscheme Mystical || true; fi
 lyd_info "Mystical Plasma theme and dedicated SDDM login theme installed."
 lyd_info "Breeze Dark icons and Breeze cursor are preserved."
 lyd_warn "This setup does not theme the systemd-boot menu."
}
