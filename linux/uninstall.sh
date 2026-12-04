#!/usr/bin/env bash
#
# uninstall.sh — removes bing-wallpaper for the current Linux user.
#
# Always removes: the systemd user units and the installed commands.
# Asks before removing: the downloaded wallpaper images, since those are
# user content you may want to keep. Your current desktop wallpaper setting
# is left as it is.
#
set -euo pipefail

if [[ $# -gt 1 || ( $# -eq 1 && "${1:-}" != --keep-wallpapers ) ]]; then
  echo "Usage: uninstall.sh [--keep-wallpapers]" >&2
  exit 2
fi

APP_DIR="$HOME/.bing-wallpaper"
INSTALL_DIR="$APP_DIR/bin"
INSTALL_PATH="$HOME/.local/bin/bing-wallpaper-linux"
SHORT_COMMAND_PATH="$HOME/.local/bin/bing-wallpaper"
SYSTEMD_USER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
SERVICE_NAME="bing-wallpaper.service"
TIMER_NAME="bing-wallpaper.timer"

get_pictures_dir() {
  local dir=""
  if command -v xdg-user-dir >/dev/null 2>&1; then
    dir="$(xdg-user-dir PICTURES 2>/dev/null || true)"
  fi
  if [[ -z "$dir" || "$dir" == "$HOME" ]]; then
    dir="$HOME/Pictures"
  fi
  echo "$dir"
}

WALLPAPER_DIR="$(get_pictures_dir)/Bing-Wallpaper"

echo "==> Stopping and disabling systemd units"
systemctl --user disable --now "$TIMER_NAME" >/dev/null 2>&1 || true
systemctl --user disable "$SERVICE_NAME" >/dev/null 2>&1 || true
systemctl --user stop "$SERVICE_NAME" >/dev/null 2>&1 || true

for unit in "$SERVICE_NAME" "$TIMER_NAME"; do
  if [[ -f "$SYSTEMD_USER_DIR/$unit" ]]; then
    echo "==> Removing $SYSTEMD_USER_DIR/$unit"
    rm -f "$SYSTEMD_USER_DIR/$unit"
  fi
done

systemctl --user daemon-reload >/dev/null 2>&1 || true
systemctl --user reset-failed "$SERVICE_NAME" "$TIMER_NAME" >/dev/null 2>&1 || true

for path in "$INSTALL_PATH" "$SHORT_COMMAND_PATH" "$INSTALL_DIR/bing-wallpaper-linux" "$INSTALL_DIR/uninstall.sh"; do
  if [[ -e "$path" || -L "$path" ]]; then
    echo "==> Removing $path"
    rm -f "$path"
  fi
done

rmdir -- "$INSTALL_DIR" "$APP_DIR" 2>/dev/null || true

if [[ ! -d "$WALLPAPER_DIR" && -d "$(get_pictures_dir)/Bing Wallpaper" ]]; then
  WALLPAPER_DIR="$(get_pictures_dir)/Bing Wallpaper"
fi

if [[ -d "$WALLPAPER_DIR" ]]; then
  REPLY=""
  if [[ $# -eq 0 && -t 0 ]]; then
    read -r -p "Also delete downloaded wallpapers in '$WALLPAPER_DIR'? [y/N] " REPLY || REPLY=""
  fi
  if [[ "$REPLY" == "y" || "$REPLY" == "Y" ]]; then
    rm -rf "$WALLPAPER_DIR"
    echo "==> Removed $WALLPAPER_DIR"
    echo "    Your desktop may show a blank background until you pick a new wallpaper."
  else
    echo "==> Left $WALLPAPER_DIR in place"
  fi
fi

echo
echo "==> Uninstalled."
