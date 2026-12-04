#!/usr/bin/env bash
# Integration test of the native CLI using a simulated desktop and clock.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "$0")/.." && pwd)"
PLATFORM="$(uname -s)"
case "$PLATFORM" in
  Darwin) SHELL_BIN=/bin/zsh; WALL_NAME='Bing Wallpaper' ;;
  Linux) SHELL_BIN=bash; WALL_NAME=Bing-Wallpaper
    for dependency in flock sha256sum python3; do
      command -v "$dependency" >/dev/null || { echo "Missing Linux test dependency: $dependency" >&2; exit 1; }
    done ;;
  *) echo "Unsupported test platform: $PLATFORM" >&2; exit 1 ;;
esac
printf 'Testing %s CLI with simulated desktop (no real wallpaper changes).\n' "$PLATFORM"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config" BING_WALLPAPER_DESKTOP=gnome TZ=UTC
export MOCK_CURRENT="$TMP/current" MOCK_OPEN="$TMP/open" MOCK_CLOCK="$TMP/clock" MOCK_FAIL="$TMP/fail"
WALL="$HOME/Pictures/$WALL_NAME"
mkdir -p "$WALL" "$TMP/bin"
export PATH="$TMP/bin:$PATH"
export REAL_DATE="/bin/date" TEST_PLATFORM="$PLATFORM"
printf '1796380800\n' > "$MOCK_CLOCK"
cat > "$TMP/bin/date" <<'MOCK'
#!/bin/bash
case "$*" in
  +%s) cat "$MOCK_CLOCK" ;;
  +%F|+%Y%m%d)
    if [[ "$TEST_PLATFORM" == Darwin ]]; then
      "$REAL_DATE" -r "$(cat "$MOCK_CLOCK")" "$1"
    else
      "$REAL_DATE" -d "@$(cat "$MOCK_CLOCK")" "$1"
    fi ;;
  *) exec "$REAL_DATE" "$@" ;;
esac
MOCK
cat > "$TMP/bin/gsettings" <<'MOCK'
#!/bin/bash
case "$1" in
  list-keys) printf 'picture-uri-dark\n' ;;
  get) cat "$MOCK_CURRENT" ;;
  set) if [[ -f "$MOCK_FAIL" ]]; then exit 1; fi; if [[ "$3" == picture-uri ]]; then printf '%s\n' "$4" > "$MOCK_CURRENT"; fi ;;
esac
MOCK
cat > "$TMP/bin/xdg-user-dir" <<'MOCK'
#!/bin/bash
printf '%s/Pictures\n' "$HOME"
MOCK
cat > "$TMP/bin/xdg-open" <<'MOCK'
#!/bin/bash
printf '%s\n' "$1" > "$MOCK_OPEN"
MOCK
cat > "$TMP/bin/systemctl" <<'MOCK'
#!/bin/bash
exit 1
MOCK
cat > "$TMP/bin/sleep" <<'MOCK'
#!/bin/bash
exit 0
MOCK
cat > "$TMP/bin/curl" <<'MOCK'
#!/bin/bash
printf 'Unexpected network request: %s\n' "$*" >&2
exit 1
MOCK
if [[ "$PLATFORM" == Darwin ]]; then
  # Keep the real zsh lock, parser and catalogue code. Only redirect calls to
  # desktop services in a disposable copy; never invoke AppleScript or launchd.
  mkdir -p "$TMP/checkout/macos/scripts" "$TMP/checkout/common"
  cp "$ROOT/common/catalogue.sh" "$TMP/checkout/common/catalogue.sh"
  CLI="$TMP/checkout/macos/scripts/bing-wallpaper-macos"
  sed -e 's|/usr/bin/osascript|osascript|g' \
      -e 's|/usr/bin/open|open|g' \
      -e 's|/bin/date|date|g' \
      -e 's|/usr/local/bin/desktoppr|/dev/null/nonexistent|g' \
      -e 's|/opt/homebrew/bin/desktoppr|/dev/null/nonexistent|g' \
      "$ROOT/macos/scripts/bing-wallpaper-macos" > "$CLI"
  # Ensure no real desktoppr is discovered via PATH. Setters are simulated
  # with the AppleScript mock, including failure and multi-desktop reads.
  cat > "$TMP/bin/desktoppr" <<'MOCK'
#!/bin/bash
if [[ $# -eq 0 ]]; then cat "$MOCK_CURRENT"; else exit 1; fi
MOCK
  cat > "$TMP/bin/osascript" <<'MOCK'
#!/bin/bash
if [[ "${1:-}" == -e ]]; then
  cat "$MOCK_CURRENT"
else
  cat >/dev/null
  [[ ! -f "$MOCK_FAIL" ]] || exit 1
  printf '%s\n' "$BING_WALLPAPER_PATH" > "$MOCK_CURRENT"
fi
MOCK
  cp "$TMP/bin/xdg-open" "$TMP/bin/open"
  cp "$TMP/bin/systemctl" "$TMP/bin/launchctl"
  cp "$TMP/bin/sleep" "$TMP/bin/killall"
  # enable execs the copied CLI directly, so its shebang must be usable.
  chmod +x "$CLI"
else
  CLI="$ROOT/linux/scripts/bing-wallpaper-linux"
fi
chmod +x "$TMP/bin/"*
run() { "$SHELL_BIN" "$CLI" "$@"; }
fail() { if run "$@"; then echo "Unexpected success: $*" >&2; exit 1; fi; }
desktop_path() {
  if [[ "$PLATFORM" == Darwin ]]; then printf '%s\n' "$1"; else printf 'file://%s\n' "$1"; fi
}
current() { desktop_path "$1" > "$MOCK_CURRENT"; }
expect_current() { grep -Fxq "$(desktop_path "$1")" "$MOCK_CURRENT"; }
make_daily() {
  local d="$1" label="$2"
  printf 'image %s\n' "$label" > "$WALL/bing-$d-UHD.jpg"
  cat > "$WALL/bing-$d-info.txt" <<NOTE
Bing wallpaper of the day
Date: $d
Market: en-GB
Image file: $WALL/bing-$d-UHD.jpg
Title:
$label
Copyright:
Photographer $label
Source:
https://example.invalid/$label
NOTE
  current "$WALL/bing-$d-UHD.jpg"
}
run --help | grep 'catalogue open'
for cmd in run status about info save catalogue use rotate next daily market interval enable disable logs uninstall; do
  run "$cmd" --help > "$TMP/help"
  run help "$cmd" > "$TMP/help2"
  cmp "$TMP/help" "$TMP/help2"
  grep -q '^Usage:' "$TMP/help"
  grep -q '^Examples:' "$TMP/help"
done
fail status unexpected
fail uninstall unexpected
fail use
fail catalogue remove
run catalogue | grep 'No saved'
fail rotate 1m
fail rotate 0m
fail catalogue remove ../../anything
make_daily 20261204 Alpha
A="$(run save | awk '/^Saved:/ {print $2}')"
[[ ${#A} -eq 64 ]]
run save | grep 'Already saved'
make_daily 20261205 Beta
B="$(run save | awk '/^Saved:/ {print $2}')"
[[ "$A" != "$B" ]]
run catalogue | grep Alpha
run catalogue | grep Beta
run catalogue info "${A:0:12}" | grep 'Photographer Alpha'
run catalogue info "$A" | grep -F "Image file: $WALL/saved/$A.jpg"
run catalogue path | grep -Fx "$WALL/saved"
run catalogue open; grep -Fxq "$WALL/saved" "$MOCK_OPEN"
run catalogue preview "${A:0:12}"; grep -Fxq "$WALL/saved/$A.jpg" "$MOCK_OPEN"
run use "$A"; expect_current "$WALL/saved/$A.jpg"
run info | grep 'Photographer Alpha'
run status | grep 'Mode: fixed'
fail catalogue remove "$A"
# Simulate daily cleanup: saved copies and notes are outside the daily glob.
rm -f "$WALL"/bing-*.jpg "$WALL"/bing-*-info.txt
run run; expect_current "$WALL/saved/$A.jpg"
current "$WALL/foreign.jpg"; run run; expect_current "$WALL/saved/$A.jpg"
# Failed wallpaper setting must leave the previous selection intact.
touch "$MOCK_FAIL"; fail use "$B"; rm "$MOCK_FAIL"
run status | grep "${A:0:12}"
run rotate 1m; expect_current "$WALL/saved/$A.jpg"
[[ "$(run interval effective)" == 60 ]]
run interval 900
[[ "$(run interval effective)" == 60 ]]
# No premature rotation; exactly one advance after time passes.
printf '1796380859\n' > "$MOCK_CLOCK"
run run; expect_current "$WALL/saved/$A.jpg"
printf '1796380860\n' > "$MOCK_CLOCK"
run run; expect_current "$WALL/saved/$B.jpg"
run run; expect_current "$WALL/saved/$B.jpg"
run next; expect_current "$WALL/saved/$A.jpg"
run rotate shuffle; run next; expect_current "$WALL/saved/$B.jpg"
run disable; printf '1796381000\n' > "$MOCK_CLOCK"
run run; expect_current "$WALL/saved/$B.jpg"
run enable; expect_current "$WALL/saved/$A.jpg"
run rotate daily
[[ "$(run interval effective)" == 900 ]]
run run; expect_current "$WALL/saved/$A.jpg"
printf '1796467200\n' > "$MOCK_CLOCK"
run run; expect_current "$WALL/saved/$B.jpg"
run run; expect_current "$WALL/saved/$B.jpg"
run catalogue remove "$A"
[[ ! -e "$WALL/saved/$A.jpg" && ! -e "$WALL/saved/.info/$A.txt" ]]
run next; expect_current "$WALL/saved/$B.jpg"
fail catalogue remove "$B"
# Restore the cached daily image using the original updater, with no download.
make_daily 20261206 Gamma
current "$WALL/saved/$B.jpg"
printf '{"images":[{"enddate":"20261206","title":"Gamma"}]}\n' > "$WALL/latest.json"
date +%F > "$WALL/.last-success-date"
run daily; expect_current "$WALL/bing-20261206-UHD.jpg"
run info | grep Gamma
run status | grep 'Mode: Bing daily'
run catalogue remove "$B"
run catalogue | grep 'No saved'
# Invalid persisted state can be reset without deleting images.
printf 'broken\n' > "$WALL/.wallpaper-catalogue-v1"
fail run
run daily; expect_current "$WALL/bing-20261206-UHD.jpg"
printf 'Catalogue integration tests passed (%s).\n' "$PLATFORM"
