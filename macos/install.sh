#!/bin/zsh
#
# install.sh — installs bing-wallpaper-macos for the current user.
#
#   * Copies the script to ~/.bing-wallpaper/bin/bing-wallpaper-macos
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
case "${1:-}" in
  -h|--help|help) printf 'Usage:\n  ./install.sh\n\nInstall or update bing-wallpaper for the current user.\nSet BING_MARKET to choose a market.\n'; exit 0 ;;
  '') ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="$HOME/.bing-wallpaper/bin"
COMMAND_DIR="$HOME/.local/bin"
INSTALL_PATH="$INSTALL_DIR/bing-wallpaper-macos"
LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
PLIST_LABEL="com.bing-wallpaper-macos.agent"
PLIST_PATH="$LAUNCH_AGENTS_DIR/$PLIST_LABEL.plist"
MARKET="${BING_MARKET:-en-GB}"

echo "==> Installing bing-wallpaper for macOS"
echo "    Market: $MARKET (override with BING_MARKET=xx-XX ./install.sh)"

mkdir -p "$INSTALL_DIR" "$COMMAND_DIR"
mkdir -p "$LAUNCH_AGENTS_DIR"

echo "==> Copying script to $INSTALL_PATH"
cp "$SCRIPT_DIR/scripts/bing-wallpaper-macos" "$INSTALL_PATH"
chmod +x "$INSTALL_PATH"
cp "$SCRIPT_DIR/../common/catalogue.sh" "$INSTALL_DIR/bing-wallpaper-catalogue.sh"
install -m 0755 "$SCRIPT_DIR/uninstall.sh" "$INSTALL_DIR/bing-wallpaper-uninstall"

echo "==> Writing LaunchAgent to $PLIST_PATH"
# Substitute the real install path and chosen market into the plist
# template. The market is passed via EnvironmentVariables so the
# script itself never needs to be edited per-install.
sed -e "s|__INSTALL_PATH__|$INSTALL_PATH|" \
    -e "s|__BING_MARKET__|$MARKET|" \
	"$SCRIPT_DIR/LaunchAgents/$PLIST_LABEL.plist.template" > "$PLIST_PATH"

/usr/bin/plutil -lint "$PLIST_PATH" >/dev/null
SAVED_INTERVAL="$("$INSTALL_PATH" interval effective)"
plutil -replace StartInterval -integer "$SAVED_INTERVAL" "$PLIST_PATH"

echo "==> Loading LaunchAgent"
# Unload first in case this is a re-install.
launchctl bootout "gui/$(id -u)/$PLIST_LABEL" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$PLIST_PATH"

echo "==> Running once now so you see a result immediately..."
"$INSTALL_PATH" || {
	echo
	echo "Note: the first run reported an error above (often just a"
	echo "missing network connection). The LaunchAgent will keep"
	echo "retrying automatically — see 'Troubleshooting' in the README."
}

echo
echo "==> Done."
echo "    Wallpaper images and logs:  $HOME/Pictures/Bing Wallpaper"
echo "    Internal script:        $INSTALL_PATH"
echo "    LaunchAgent:                $PLIST_PATH"
echo "    stdout log:                 /tmp/bing-wallpaper.out.log"
echo "    stderr log:                 /tmp/bing-wallpaper.err.log"
echo
echo "    To uninstall, run: bing-wallpaper uninstall"

# Create short convenience command.
SHORT_COMMAND_PATH="$COMMAND_DIR/bing-wallpaper"
# Keep only a small launcher on PATH; the executable and helpers live together.
# A direct symlink to the updater would resolve helper paths in ~/.local/bin.
cat > "$INSTALL_DIR/bing-wallpaper" <<'LAUNCHER'
#!/bin/sh
exec "$HOME/.bing-wallpaper/bin/bing-wallpaper-macos" "$@"
LAUNCHER
chmod 0755 "$INSTALL_DIR/bing-wallpaper"
ln -sfn "$INSTALL_DIR/bing-wallpaper" "$SHORT_COMMAND_PATH"
# The scheduler now uses the hidden installation; clean up old program files.
rm -f "$COMMAND_DIR/bing-wallpaper-macos" \
      "$COMMAND_DIR/bing-wallpaper-catalogue.sh" "$COMMAND_DIR/bing-wallpaper-uninstall"

echo "    Command:             $SHORT_COMMAND_PATH"

case ":$PATH:" in
  *":$COMMAND_DIR:"*) ;;
  *) printf '\n%s\n' 'To use bing-wallpaper in this terminal, run:' '  export PATH="$HOME/.local/bin:$PATH"' 'Add that line to ~/.zshrc to make it permanent.' ;;
esac
