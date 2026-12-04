#!/usr/bin/env bash
manage_main(){
 while true; do
  printf '\nlyd management\n  1) System information\n  2) lyd version\n  0) Exit\n'
  read -r -p 'Select: ' choice
  case "$choice" in
   1) grep -E '^(PRETTY_NAME|BUILD_ID)=' /etc/os-release || true; printf 'Kernel: %s\nDesktop: %s\n' "$(uname -r)" "${XDG_CURRENT_DESKTOP:-unknown}" ;;
   2) printf 'lyd %s\n' "$LYD_VERSION" ;;
   0|q|Q) return 0 ;;
   *) lyd_warn "Invalid selection." ;;
  esac
 done
}
