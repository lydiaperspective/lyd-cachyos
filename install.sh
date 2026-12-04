#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
[[ $EUID -eq 0 ]] || { echo "Run with sudo: sudo bash $0" >&2; exit 1; }
[[ -r /etc/cachyos-release ]] || grep -qi '^ID=cachyos$' /etc/os-release || { echo "This installer targets CachyOS." >&2; exit 1; }
command -v pacman >/dev/null
install -Dm755 "$ROOT/bin/lyd" /usr/bin/lyd
install -Dm644 "$ROOT/lib/lyd/core.sh" /usr/lib/lyd/core.sh
install -Dm644 "$ROOT/lib/lyd/setup.sh" /usr/lib/lyd/setup.sh
install -Dm644 "$ROOT/lib/lyd/theme.sh" /usr/lib/lyd/theme.sh
install -Dm644 "$ROOT/lib/lyd/manage.sh" /usr/lib/lyd/manage.sh
ln -sfn /usr/bin/lyd /usr/bin/lydm
ln -sfn /usr/bin/lyd /usr/bin/lydcachyos
echo "lyd for CachyOS installed. Run 'lyd help'."
