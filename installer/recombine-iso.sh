#!/usr/bin/env bash
set -Eeuo pipefail

# Reassemble an ISO split into <image>.part000, <image>.part001, ...
# Keep this script beside the downloaded parts and matching <image>.sha256.

SCRIPT_PATH="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname -- "$SCRIPT_PATH")"
shopt -s nullglob
parts=( "$SCRIPT_DIR"/*.iso.part[0-9][0-9][0-9] )

if (( ${#parts[@]} == 0 )); then
  printf 'No split ISO parts found in: %s\n' "$SCRIPT_DIR" >&2
  exit 1
fi

first_part="${parts[0]}"
output="${first_part%.part???}"
checksum="${output}.sha256"
output_tmp="${output}.reassembling"

if [[ ! -f "$checksum" ]]; then
  printf 'Missing checksum file: %s\n' "$checksum" >&2
  exit 1
fi

# Release checksum files may contain a path from the CI workspace (for
# example, out/image.iso). Only the digest is portable across download dirs.
read -r expected_hash _ < "$checksum" || true
if [[ ! "$expected_hash" =~ ^[[:xdigit:]]{64}$ ]]; then
  printf 'Invalid SHA-256 checksum file: %s\n' "$checksum" >&2
  exit 1
fi

if [[ -e "$output" ]]; then
  printf 'Output already exists: %s\n' "$output" >&2
  read -r -p 'Replace it? [y/N] ' answer
  case "$answer" in
    [yY]|[yY][eE][sS]) rm -f -- "$output" ;;
    *) printf 'Leaving existing file unchanged.\n'; exit 1 ;;
  esac
fi

cleanup_tmp() { rm -f -- "$output_tmp"; }
trap cleanup_tmp EXIT

printf 'Reassembling %d parts into %s ...\n' "${#parts[@]}" "$output"
cat -- "${parts[@]}" > "$output_tmp"
mv -- "$output_tmp" "$output"
trap - EXIT

printf 'Verifying SHA-256 ...\n'
if ! (cd -- "$SCRIPT_DIR" && printf '%s  %s\n' "$expected_hash" "$(basename -- "$output")" | sha256sum --check --status); then
  printf 'Checksum verification FAILED. The reconstructed ISO may be incomplete or corrupt.\n' >&2
  rm -f -- "$output"
  exit 1
fi

printf 'Verified: %s\n' "$output"
printf 'The split parts, checksum file, and this script can now be deleted.\n'
read -r -p 'Delete all of those helper files? [y/N] ' answer
case "$answer" in
  [yY]|[yY][eE][sS])
    rm -f -- "${parts[@]}" "$checksum" "$SCRIPT_PATH"
    printf 'Deleted split parts, checksum file, and recombination script.\n'
    ;;
  *)
    printf 'Kept split parts, checksum file, and recombination script.\n'
    ;;
esac
