#!/bin/zsh
#
# install.sh — installs bing-wallpaper-macos for the current user.
#
#   * Installs the updater and uninstaller under ~/.bing-wallpaper/bin
#   * Installs a LaunchAgent that runs it at login, at midnight, and
#     every 10 minutes thereafter (it no-ops once it has already
#     succeeded that day, so this is cheap)
#   * Runs it once immediately so you see a result right away
#
# Usage:
#   ./install.sh                  # uses default market (en-GB)
#   BING_MARKET=en-US ./install.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$HOME/.bing-wallpaper"
INSTALL_DIR="$APP_DIR/bin"
LOG_DIR="$APP_DIR/logs"
INSTALL_PATH="$INSTALL_DIR/bing-wallpaper-macos"
COMMAND_DIR="$HOME/.local/bin"
SHORT_COMMAND_PATH="$COMMAND_DIR/bing-wallpaper"
LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
PLIST_LABEL="com.bing-wallpaper-macos.agent"
PLIST_PATH="$LAUNCH_AGENTS_DIR/$PLIST_LABEL.plist"
MARKET="${BING_MARKET:-en-GB}"

echo "==> Installing bing-wallpaper for macOS"
echo "    Market: $MARKET (override with BING_MARKET=xx-XX ./install.sh)"

mkdir -p "$INSTALL_DIR" "$LOG_DIR" "$COMMAND_DIR" "$LAUNCH_AGENTS_DIR"

echo "==> Copying script to $INSTALL_PATH"
install -m 0755 "$SCRIPT_DIR/scripts/bing-wallpaper-macos" "$INSTALL_PATH"
install -m 0755 "$SCRIPT_DIR/uninstall.sh" "$INSTALL_DIR/uninstall.sh"
ln -sfn "$INSTALL_PATH" "$SHORT_COMMAND_PATH"

echo "==> Writing LaunchAgent to $PLIST_PATH"
# Substitute the real install path and chosen market into the plist
# template. The market is passed via EnvironmentVariables so the
# script itself never needs to be edited per-install.
sed -e "s|__INSTALL_PATH__|$INSTALL_PATH|" \
    -e "s|__BING_MARKET__|$MARKET|" \
    -e "s|__LOG_DIR__|$LOG_DIR|" \
	"$SCRIPT_DIR/LaunchAgents/$PLIST_LABEL.plist.template" > "$PLIST_PATH"

/usr/bin/plutil -lint "$PLIST_PATH" >/dev/null
INTERVAL="$("$INSTALL_PATH" interval effective | tail -n 1)"
plutil -replace StartInterval -integer "$INTERVAL" "$PLIST_PATH"

echo "==> Loading LaunchAgent"
# Unload first in case this is a re-install.
launchctl bootout "gui/$(id -u)/$PLIST_LABEL" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$PLIST_PATH"
rm -f -- "$COMMAND_DIR/bing-wallpaper-macos"

echo "==> Running once now so you see a result immediately..."
"$INSTALL_PATH" || {
	echo
	echo "Note: the first run reported an error above (often just a"
	echo "missing network connection). The LaunchAgent will keep"
	echo "retrying automatically — see 'Troubleshooting' in the README."
}

echo
echo "==> Done."
echo "    Wallpaper images and info:  $HOME/Pictures/Bing Wallpaper"
echo "    Internal script:        $INSTALL_PATH"
echo "    LaunchAgent:                $PLIST_PATH"
echo "    Logs:                      $LOG_DIR"
echo "    Command:                   $SHORT_COMMAND_PATH"
echo
case ":$PATH:" in
    *":$COMMAND_DIR:"*) ;;
    *)
        echo "    To use the short command, add this line to ~/.zshrc and open a new terminal:"
        echo '      export PATH="$HOME/.local/bin:$PATH"'
        echo
        ;;
esac
echo "    To uninstall, run: bing-wallpaper uninstall"
