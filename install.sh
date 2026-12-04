#!/usr/bin/env bash
# Install the native macOS or Linux version from a complete checkout.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "$0")" && pwd)"
case "${1:-}" in
  -h|--help|help) printf 'Usage:\n  ./install.sh\n\nInstall or update bing-wallpaper on macOS or Linux.\nWindows: run windows/install.ps1 from PowerShell.\n'; exit 0 ;;
  '') ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
esac
case "$(uname -s)" in
  Darwin) exec "$ROOT/macos/install.sh" ;;
  Linux)
    if grep -qi microsoft /proc/version 2>/dev/null; then
      printf 'Use the Windows installer from PowerShell instead of WSL.\n' >&2; exit 1
    fi
    exec "$ROOT/linux/install.sh" ;;
  *) printf 'Use windows/install.ps1 from PowerShell on Windows.\n' >&2; exit 1 ;;
esac
