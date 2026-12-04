#!/bin/zsh

#
# uninstall.sh — removes bing-wallpaper-macos for the current user.
#
# Always removes: the LaunchAgent and the installed script.
# Asks before removing wallpaper images when run directly in a terminal.
#
set -euo pipefail

if [[ $# -gt 1 || ( $# -eq 1 && "${1:-}" != --keep-wallpapers ) ]]; then
  echo "Usage: uninstall.sh [--keep-wallpapers]" >&2
  exit 2
fi

APP_DIR="$HOME/.bing-wallpaper"
INSTALL_DIR="$APP_DIR/bin"
LOG_DIR="$APP_DIR/logs"
INSTALL_PATH="$HOME/.local/bin/bing-wallpaper-macos"
PLIST_LABEL="com.bing-wallpaper-macos.agent"
PLIST_PATH="$HOME/Library/LaunchAgents/$PLIST_LABEL.plist"
WALLPAPER_DIR="$HOME/Pictures/Bing Wallpaper"

echo "==> Unloading LaunchAgent"
launchctl bootout "gui/$(id -u)/$PLIST_LABEL" >/dev/null 2>&1 || true

if [[ -f "$PLIST_PATH" ]]; then
	echo "==> Removing $PLIST_PATH"
	rm -f "$PLIST_PATH"
fi

rm -f -- "$INSTALL_PATH" "$HOME/.local/bin/bing-wallpaper"
rm -f -- "$INSTALL_DIR/bing-wallpaper-macos" "$INSTALL_DIR/uninstall.sh"
rm -f -- "$LOG_DIR/bing-wallpaper.out.log" "$LOG_DIR/bing-wallpaper.err.log"
for old_log in /tmp/bing-wallpaper.out.log /tmp/bing-wallpaper.err.log; do
    if [[ -O "$old_log" ]]; then
        rm -f -- "$old_log"
    fi
done
rmdir -- "$INSTALL_DIR" "$LOG_DIR" "$APP_DIR" 2>/dev/null || true

if [[ -d "$WALLPAPER_DIR" ]]; then
	REPLY=""
	if [[ $# -eq 0 && -t 0 ]]; then
		read "REPLY?Also delete downloaded wallpapers in '$WALLPAPER_DIR'? [y/N] " || REPLY=""
	fi
	if [[ "$REPLY" == "y" || "$REPLY" == "Y" ]]; then
		rm -rf "$WALLPAPER_DIR"
		echo "==> Removed $WALLPAPER_DIR"
	else
		echo "==> Left $WALLPAPER_DIR in place"
	fi
fi

echo
echo "==> Uninstalled."
