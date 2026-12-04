#!/usr/bin/env bash
#
# install.sh — installs bing-wallpaper for the current Linux user.
#
#   * Installs the updater and uninstaller under ~/.bing-wallpaper/bin
#   * Creates the short command ~/.local/bin/bing-wallpaper
#   * Installs a systemd user service + timer that run it at login, just
#     after midnight, and every 10 minutes (it no-ops once it has already
#     succeeded that day, so this is cheap)
#   * Runs it once immediately so you see a result right away
#
# No root/sudo needed. Built for Fedora (GNOME or KDE Plasma), and also
# works with Cinnamon, MATE and Xfce.
#
# Usage:
#   ./install.sh                  # uses default market (en-GB)
#   BING_MARKET=en-US ./install.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="$HOME/.bing-wallpaper/bin"
INSTALL_PATH="$INSTALL_DIR/bing-wallpaper-linux"
COMMAND_DIR="$HOME/.local/bin"
SHORT_COMMAND_PATH="$COMMAND_DIR/bing-wallpaper"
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
LEGACY_WALLPAPER_DIR="$(get_pictures_dir)/Bing Wallpaper"
MARKET_FILE="$WALLPAPER_DIR/.market"

if grep -qi microsoft /proc/version 2>/dev/null; then
  echo "This looks like WSL. Install the Windows version from PowerShell instead:"
  echo "  cd windows"
  echo "  powershell -ExecutionPolicy Bypass -File .\\install.ps1"
  exit 1
fi

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Run this as your normal user, not with sudo. It installs only for you."
  exit 1
fi

MISSING=()
for dependency in curl python3 systemctl; do
  if ! command -v "$dependency" >/dev/null 2>&1; then
    MISSING+=("$dependency")
  fi
done

if (( ${#MISSING[@]} > 0 )); then
  echo "Missing required commands: ${MISSING[*]}"
  echo "On Fedora, install them with:"
  echo "  sudo dnf install curl python3"
  exit 1
fi

if ! systemctl --user show-environment >/dev/null 2>&1; then
  echo "Could not talk to your systemd user session (systemctl --user)."
  echo "Run this installer from a terminal inside your desktop session."
  exit 1
fi

echo "==> Installing bing-wallpaper for Linux"

if [[ -d "$LEGACY_WALLPAPER_DIR" && ! -e "$WALLPAPER_DIR" ]]; then
  echo "==> Moving $LEGACY_WALLPAPER_DIR to $WALLPAPER_DIR"
  mv "$LEGACY_WALLPAPER_DIR" "$WALLPAPER_DIR"
  rm -f "$WALLPAPER_DIR/.session" "$WALLPAPER_DIR"/bing-*-info.txt
fi

mkdir -p "$INSTALL_DIR" "$COMMAND_DIR" "$SYSTEMD_USER_DIR" "$WALLPAPER_DIR"

if [[ -n "${BING_MARKET:-}" ]]; then
  echo "    Market: $BING_MARKET"
  echo "$BING_MARKET" > "$MARKET_FILE"
elif [[ -f "$MARKET_FILE" ]]; then
  echo "    Market: $(tr -d '[:space:]' < "$MARKET_FILE") (saved)"
else
  echo "    Market: en-GB (override with BING_MARKET=xx-XX ./install.sh)"
fi

echo "==> Copying script to $INSTALL_PATH"
install -m 0755 "$SCRIPT_DIR/scripts/bing-wallpaper-linux" "$INSTALL_PATH"
install -m 0755 "$SCRIPT_DIR/uninstall.sh" "$INSTALL_DIR/uninstall.sh"
ln -sfn "$INSTALL_PATH" "$SHORT_COMMAND_PATH"

INTERVAL="$("$INSTALL_PATH" interval effective | tail -n 1)"

echo "==> Writing systemd user units to $SYSTEMD_USER_DIR"
sed -e "s|__INSTALL_PATH__|$INSTALL_PATH|" \
  "$SCRIPT_DIR/systemd/$SERVICE_NAME.template" > "$SYSTEMD_USER_DIR/$SERVICE_NAME"
sed -e "s|__INTERVAL__|$INTERVAL|" \
  "$SCRIPT_DIR/systemd/$TIMER_NAME.template" > "$SYSTEMD_USER_DIR/$TIMER_NAME"

echo "==> Enabling the timer"
systemctl --user daemon-reload
systemctl --user enable "$SERVICE_NAME" >/dev/null 2>&1 || true
systemctl --user enable "$TIMER_NAME"
systemctl --user restart "$TIMER_NAME"
rm -f -- "$COMMAND_DIR/bing-wallpaper-linux"

echo "==> Running once now so you see a result immediately..."
"$INSTALL_PATH" run || {
  echo
  echo "Note: the first run reported an error above (often just a missing"
  echo "network connection). The systemd timer will keep retrying"
  echo "automatically. Check later with: bing-wallpaper logs"
}

echo
echo "==> Done."
echo "    Wallpaper images and info:  $WALLPAPER_DIR"
echo "    Internal script:            $INSTALL_PATH"
echo "    Command:                    $SHORT_COMMAND_PATH"
echo "    systemd units:              $SYSTEMD_USER_DIR/$SERVICE_NAME"
echo "                                $SYSTEMD_USER_DIR/$TIMER_NAME"
echo "    Check interval:             $INTERVAL seconds"
echo "    Logs:                       bing-wallpaper logs"
echo

case ":$PATH:" in
  *":$COMMAND_DIR:"*) ;;
  *)
    echo "    Note: $COMMAND_DIR is not on your PATH in this terminal."
    echo "    Open a new terminal, or add this to ~/.bashrc:"
    echo "      export PATH=\"\$HOME/.local/bin:\$PATH\""
    echo
    ;;
esac

echo "    To uninstall, run: bing-wallpaper uninstall"
