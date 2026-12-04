#!/usr/bin/env bash
#
# uninstall.sh — removes bing-wallpaper for the current Linux user.
#
# Always removes: the systemd user units and the installed commands.
# Preserves all wallpapers and settings; the current desktop is left unchanged.
#
set -euo pipefail
case "${1:-}" in
  -h|--help|help) printf 'Usage:\n  bing-wallpaper uninstall\n\nRemove the command and scheduler; keep wallpapers and settings.\n'; exit 0 ;;
  '') ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
esac

INSTALL_DIR="$HOME/.bing-wallpaper/bin"
INSTALL_PATH="$INSTALL_DIR/bing-wallpaper-linux"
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

for path in "$INSTALL_PATH" "$SHORT_COMMAND_PATH" "$HOME/.local/bin/bing-wallpaper-catalogue.sh"; do
  if [[ -e "$path" || -L "$path" ]]; then
    echo "==> Removing $path"
    rm -f "$path"
  fi
done

if [[ ! -d "$WALLPAPER_DIR" && -d "$(get_pictures_dir)/Bing Wallpaper" ]]; then
  WALLPAPER_DIR="$(get_pictures_dir)/Bing Wallpaper"
fi

if [[ -d "$WALLPAPER_DIR" ]]; then
  echo "==> Kept wallpapers and settings in $WALLPAPER_DIR"
fi

echo
echo "==> Uninstalled."

# Remove only known program files. Keep the Git checkout and all user data.
rm -f "$HOME/.local/bin/bing-wallpaper-linux" \
      "$HOME/.local/bin/bing-wallpaper-uninstall" \
      "$INSTALL_DIR/bing-wallpaper" "$INSTALL_DIR/bing-wallpaper-catalogue.sh" \
      "$INSTALL_DIR/bing-wallpaper-uninstall"
rmdir "$INSTALL_DIR" 2>/dev/null || true
