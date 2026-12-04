#!/usr/bin/env bash
# Remove the native macOS or Linux installation; preserve user data.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "$0")" && pwd)"
case "${1:-}" in
  -h|--help|help) printf 'Usage:\n  ./uninstall.sh\n\nRemove bing-wallpaper on macOS or Linux, keeping wallpapers and settings.\nWindows: run windows/uninstall.ps1 from PowerShell.\n'; exit 0 ;;
  '') ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
esac
case "$(uname -s)" in
  Darwin) exec "$ROOT/macos/uninstall.sh" ;;
  Linux)
    if grep -qi microsoft /proc/version 2>/dev/null; then
      printf 'Use the Windows uninstaller from PowerShell instead of WSL.\n' >&2; exit 1
    fi
    exec "$ROOT/linux/uninstall.sh" ;;
  *) printf 'Use windows/uninstall.ps1 from PowerShell on Windows.\n' >&2; exit 1 ;;
esac
