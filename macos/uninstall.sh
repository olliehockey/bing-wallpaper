#!/bin/zsh

#
# uninstall.sh — removes bing-wallpaper-macos for the current user.
#
# Always removes: the LaunchAgent and the installed script.
# Preserves all wallpapers and settings.
#
set -euo pipefail
case "${1:-}" in
  -h|--help|help) printf 'Usage:\n  bing-wallpaper uninstall\n\nRemove the command and scheduler; keep wallpapers and settings.\n'; exit 0 ;;
  '') ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
esac

INSTALL_DIR="$HOME/.bing-wallpaper/bin"
INSTALL_PATH="$INSTALL_DIR/bing-wallpaper-macos"
PLIST_LABEL="com.bing-wallpaper-macos.agent"
PLIST_PATH="$HOME/Library/LaunchAgents/$PLIST_LABEL.plist"
WALLPAPER_DIR="$HOME/Pictures/Bing Wallpaper"

echo "==> Unloading LaunchAgent"
launchctl bootout "gui/$(id -u)/$PLIST_LABEL" >/dev/null 2>&1 || true

if [[ -f "$PLIST_PATH" ]]; then
	echo "==> Removing $PLIST_PATH"
	rm -f "$PLIST_PATH"
fi

if [[ -f "$INSTALL_PATH" ]]; then
	echo "==> Removing $INSTALL_PATH"
	rm -f "$INSTALL_PATH"
fi

rm -f /tmp/bing-wallpaper.out.log /tmp/bing-wallpaper.err.log

if [[ -d "$WALLPAPER_DIR" ]]; then
  echo "==> Kept wallpapers and settings in $WALLPAPER_DIR"
fi

echo
echo "==> Uninstalled."

# Remove short convenience command.
rm -f "$HOME/.local/bin/bing-wallpaper" "$HOME/.local/bin/bing-wallpaper-catalogue.sh"

# Remove only known program files. Keep the Git checkout and all user data.
rm -f "$HOME/.local/bin/bing-wallpaper-macos" \
      "$HOME/.local/bin/bing-wallpaper-uninstall" \
      "$INSTALL_DIR/bing-wallpaper" "$INSTALL_DIR/bing-wallpaper-catalogue.sh" \
      "$INSTALL_DIR/bing-wallpaper-uninstall"
rmdir "$INSTALL_DIR" 2>/dev/null || true
