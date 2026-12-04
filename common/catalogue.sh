# Shared catalogue logic for the macOS and Linux updaters.
# Platform scripts provide wallpaper getters/setters and scheduler helpers.
CATALOGUE_DIR="$WALLPAPER_DIR/saved"
CATALOGUE_NOTES="$CATALOGUE_DIR/.info"
CATALOGUE_STATE="$WALLPAPER_DIR/.wallpaper-catalogue-v1"

catalogue_error() { printf '%s\n' "$*" >&2; return 1; }

catalogue_valid_id() {
  [[ ${#1} -eq 64 ]] || return 1
  case "$1" in *[!0123456789abcdef]*) return 1 ;; esac
}

catalogue_load() {
  CAT_MODE=daily CAT_ID=- CAT_PERIOD=daily CAT_ORDER=sequential CAT_EPOCH=0 CAT_DAY=-
  [[ -f "$CATALOGUE_STATE" ]] || return 0
  if ! IFS=' ' read -r CAT_MODE CAT_ID CAT_PERIOD CAT_ORDER CAT_EPOCH CAT_DAY < "$CATALOGUE_STATE"; then
    catalogue_error 'Cannot read catalogue mode. Run bing-wallpaper daily to reset it.'; return 1
  fi
  case "$CAT_MODE" in daily|fixed|rotate) ;; *) catalogue_error 'Invalid catalogue mode. Run bing-wallpaper daily.'; return 1 ;; esac
  if [[ "$CAT_MODE" != daily ]] && ! catalogue_valid_id "$CAT_ID"; then
    catalogue_error 'Invalid selected wallpaper. Run bing-wallpaper daily.'; return 1
  fi
  case "$CAT_ORDER" in sequential|shuffle) ;; *) catalogue_error 'Invalid rotation order. Run bing-wallpaper daily.'; return 1 ;; esac
  case "$CAT_EPOCH" in ''|*[!0-9]*) catalogue_error 'Invalid rotation timestamp. Run bing-wallpaper daily.'; return 1 ;; esac
  if [[ "$CAT_PERIOD" != daily ]]; then
    case "$CAT_PERIOD" in ''|*[!0-9]*) catalogue_error 'Invalid rotation period. Run bing-wallpaper daily.'; return 1 ;; esac
    if (( CAT_PERIOD < 60 || CAT_PERIOD > 31536000 )); then catalogue_error 'Invalid rotation period. Run bing-wallpaper daily.'; return 1; fi
  fi
}

catalogue_write_state() {
  # A reader sees either the previous complete state or the new complete state.
  local tmp_state="$CATALOGUE_STATE.$$.tmp"
  printf '%s %s %s %s %s %s\n' "$CAT_MODE" "$CAT_ID" "$CAT_PERIOD" "$CAT_ORDER" "$CAT_EPOCH" "$CAT_DAY" > "$tmp_state" || return 1
  mv -f -- "$tmp_state" "$CATALOGUE_STATE"
}

catalogue_effective_interval() {
  local seconds
  seconds="$(get_interval_seconds)"
  catalogue_load || return 1
  # Check once per minute during timed rotation, independently of daily checks.
  if [[ "$CAT_MODE" == rotate && "$CAT_PERIOD" != daily ]]; then seconds=60; fi
  printf '%s\n' "$seconds"
}

catalogue_ids() {
  [[ -d "$CATALOGUE_DIR" ]] || return 0
  # Avoid platform-specific null-glob behaviour. File names are content hashes.
  find "$CATALOGUE_DIR" ! -path "$CATALOGUE_DIR" -prune -type f -name '*.jpg' -print | LC_ALL=C sort | while IFS= read -r image_file; do
    local image_id="${image_file##*/}"
    image_id="${image_id%.jpg}"
    if catalogue_valid_id "$image_id"; then printf '%s\n' "$image_id"; fi
  done
}

catalogue_resolve() {
  # Accept unique prefixes, so terminal users do not have to type 64 characters.
  local prefix="${1:-}" matches image_id count=0 found=''
  case "$prefix" in ''|*[!0123456789abcdef]*) catalogue_error 'Supply a wallpaper ID from bing-wallpaper catalogue.'; return 1 ;; esac
  matches="$(catalogue_ids)"
  while IFS= read -r image_id; do
    [[ -n "$image_id" && "$image_id" == "$prefix"* ]] || continue
    found="$image_id"; count=$((count + 1))
  done <<< "$matches"
  case "$count" in
    1) printf '%s\n' "$found" ;;
    0) catalogue_error "Saved wallpaper not found: $prefix" ;;
    *) catalogue_error "Ambiguous ID: $prefix. Enter a longer prefix." ;;
  esac
}

catalogue_title() {
  local note="$CATALOGUE_NOTES/$1.txt"
  if [[ -f "$note" ]]; then awk '/^Title:$/ {getline; print; exit}' "$note"; else printf 'Unknown title\n'; fi
}

catalogue_show_info() {
  local note="$CATALOGUE_NOTES/$1.txt"
  if [[ -f "$note" ]]; then cat "$note"; else catalogue_error 'No saved metadata for this wallpaper.'; fi
}

catalogue_current_id() {
  local current_image image_id
  current_image="$(catalogue_get_current)"
  [[ "$current_image" == "$CATALOGUE_DIR/"*.jpg ]] || return 1
  image_id="${current_image##*/}"; image_id="${image_id%.jpg}"
  catalogue_valid_id "$image_id" && [[ "$current_image" == "$CATALOGUE_DIR/$image_id.jpg" && -f "$current_image" ]] || return 1
  printf '%s\n' "$image_id"
}

catalogue_save() {
  local current_image image_name image_date image_id digest source_note tmp_image tmp_note
  current_image="$(catalogue_get_current)"
  if [[ -z "$current_image" ]]; then catalogue_error 'Could not determine the current desktop wallpaper.'; return 1; fi
  if image_id="$(catalogue_current_id)"; then
    printf 'Already saved: %s\n' "$image_id"; return 0
  fi
  image_name="${current_image##*/}"
  image_date="${image_name#bing-}"; image_date="${image_date%-UHD.jpg}"; image_date="${image_date%.jpg}"
  case "$image_date" in ''|*[!0-9]*) catalogue_error 'The current wallpaper is not a managed Bing image.'; return 1 ;; esac
  if [[ ${#image_date} -ne 8 || "$current_image" != "$WALLPAPER_DIR/$image_name" || ! -f "$current_image" || ( "$image_name" != "bing-$image_date.jpg" && "$image_name" != "bing-$image_date-UHD.jpg" ) ]]; then
    catalogue_error 'The current wallpaper is not a managed Bing image.'; return 1
  fi
  mkdir -p "$CATALOGUE_NOTES"
  # Stage the copy before hashing, and publish the image only after its note.
  tmp_image="$CATALOGUE_DIR/.save.$$.jpg"
  cp -- "$current_image" "$tmp_image"
  digest="$(catalogue_hash "$tmp_image")"; image_id="${digest%% *}"
  if ! catalogue_valid_id "$image_id"; then rm -f -- "$tmp_image"; catalogue_error 'Could not hash the wallpaper.'; return 1; fi
  if [[ -f "$CATALOGUE_DIR/$image_id.jpg" ]]; then
    rm -f -- "$tmp_image"; printf 'Already saved: %s\n' "$image_id"; return 0
  fi
  source_note="$WALLPAPER_DIR/bing-$image_date-info.txt"
  tmp_note="$CATALOGUE_NOTES/$image_id.$$.tmp"
  if [[ -f "$source_note" ]] && grep -Fxq "Image file: $current_image" "$source_note"; then
    # Pass the path via the environment to preserve literal backslashes.
    SAVED_IMAGE="$CATALOGUE_DIR/$image_id.jpg" awk '/^Image file: / {print "Image file: " ENVIRON["SAVED_IMAGE"]; next} {print}' "$source_note" > "$tmp_note"
  else
    printf 'Saved Bing wallpaper\n\nDate: %s\nImage file: %s\n\nTitle:\nUnavailable\n\nOriginal metadata unavailable.\n' "$image_date" "$CATALOGUE_DIR/$image_id.jpg" > "$tmp_note"
  fi
  mv -f -- "$tmp_note" "$CATALOGUE_NOTES/$image_id.txt"
  mv -f -- "$tmp_image" "$CATALOGUE_DIR/$image_id.jpg"
  printf 'Saved: %s\n%s\n' "$image_id" "$(catalogue_title "$image_id")"
}

catalogue_list() {
  local image_id marker ids
  catalogue_load || return 1
  ids="$(catalogue_ids)"
  if [[ -z "$ids" ]]; then printf 'No saved wallpapers. Run bing-wallpaper save.\n'; return 0; fi
  while IFS= read -r image_id; do
    marker=' '
    [[ "$image_id" != "$CAT_ID" ]] || marker='*'
    printf '%s %s  %s\n' "$marker" "${image_id:0:12}" "$(catalogue_title "$image_id")"
  done <<< "$ids"
  printf '\n* = managed selection. Use the displayed ID with use, info, open or remove.\n'
}

catalogue_remove() {
  local image_id actual_id
  image_id="$(catalogue_resolve "$1")" || return 1
  catalogue_load || return 1
  actual_id="$(catalogue_current_id || true)"
  if [[ "$image_id" == "$CAT_ID" || "$image_id" == "$actual_id" ]]; then
    catalogue_error 'Cannot remove the selected/current wallpaper. Choose another one or run bing-wallpaper daily first.'; return 1
  fi
  rm -- "$CATALOGUE_DIR/$image_id.jpg"
  rm -f -- "$CATALOGUE_NOTES/$image_id.txt"
  printf 'Removed: %s\n' "$image_id"
}

catalogue_choose_next() {
  local ids image_id first='' following='' seen=0 choices='' count=0 chosen
  ids="$(catalogue_ids)"
  if [[ -z "$ids" ]]; then catalogue_error 'No saved wallpapers. Run bing-wallpaper save first.'; return 1; fi
  while IFS= read -r image_id; do
    [[ -n "$first" ]] || first="$image_id"
    if [[ "$CAT_ORDER" == shuffle && "$image_id" != "$CAT_ID" ]]; then
      choices="${choices}${image_id}"$'\n'; count=$((count + 1))
    fi
    if [[ "$seen" == 1 && -z "$following" ]]; then following="$image_id"; fi
    [[ "$image_id" != "$CAT_ID" ]] || seen=1
  done <<< "$ids"
  if [[ "$CAT_ORDER" == shuffle && "$count" -gt 0 ]]; then
    chosen=$(( RANDOM % count + 1 ))
    printf '%s' "$choices" | sed -n "${chosen}p"
  else
    printf '%s\n' "${following:-$first}"
  fi
}

catalogue_apply() {
  local image_id="$1" image_file="$CATALOGUE_DIR/$1.jpg"
  if [[ ! -f "$image_file" ]]; then catalogue_error 'Selected wallpaper is missing. Choose another one or run bing-wallpaper daily.'; return 1; fi
  catalogue_prepare_desktop
  if ! catalogue_wallpaper_is_set "$image_file"; then
    if ! set_wallpaper "$image_file"; then catalogue_error 'Could not set the saved wallpaper; selection was not changed.'; return 1; fi
  fi
  CAT_ID="$image_id"
  CAT_EPOCH="$(date +%s)"; CAT_DAY="$(date +%F)"
  catalogue_write_state || return 1
  printf 'Selected: %s  %s\n' "${image_id:0:12}" "$(catalogue_title "$image_id")"
}

catalogue_parse_period() {
  local raw="$1" amount multiplier
  case "$raw" in
    daily) printf 'daily\n'; return 0 ;;
    *m) amount="${raw%m}"; multiplier=60 ;;
    *h) amount="${raw%h}"; multiplier=3600 ;;
    *) catalogue_error 'Use daily, a positive number of minutes (15m), or hours (2h).'; return 1 ;;
  esac
  case "$amount" in ''|*[!0-9]*|0*) catalogue_error 'Enter a positive whole number without leading zeros.'; return 1 ;; esac
  if [[ ${#amount} -gt 6 ]] || (( amount * multiplier > 31536000 )); then catalogue_error 'Rotation period must be no more than 365 days.'; return 1; fi
  printf '%s\n' "$((amount * multiplier))"
}

catalogue_rotate() {
  local raw="${1:-daily}" order_arg="${2:-}" target old_effective
  catalogue_load || return 1
  old_effective="$(catalogue_effective_interval)" || return 1
  if [[ "$raw" == shuffle || "$raw" == sequential ]]; then
    [[ -z "$order_arg" ]] || { catalogue_error 'Use rotate INTERVAL [--shuffle|--sequential].'; return 1; }
    CAT_ORDER="$raw"
    [[ "$CAT_MODE" == rotate ]] || CAT_PERIOD=daily
  else
    CAT_PERIOD="$(catalogue_parse_period "$raw")" || return 1
    case "$order_arg" in ''|--sequential) CAT_ORDER=sequential ;; --shuffle) CAT_ORDER=shuffle ;; *) catalogue_error 'Unknown rotation order. Use --shuffle or --sequential.'; return 1 ;; esac
  fi
  CAT_MODE=rotate
  # Keep the currently selected saved wallpaper when changing the interval.
  if [[ "$CAT_ID" != '-' && -f "$CATALOGUE_DIR/$CAT_ID.jpg" ]]; then target="$CAT_ID"; else target="$(catalogue_choose_next)" || return 1; fi
  catalogue_apply "$target" || return 1
  catalogue_refresh_scheduler "$old_effective"
  catalogue_report
}

catalogue_next() {
  local target
  catalogue_load || return 1
  [[ "$CAT_MODE" == rotate ]] || { catalogue_error 'Start rotation first: bing-wallpaper rotate daily'; return 1; }
  target="$(catalogue_choose_next)" || return 1
  catalogue_apply "$target"
}

catalogue_run() {
  local due=0 target now
  catalogue_load || return 1
  if [[ "$CAT_MODE" == rotate ]]; then
    if [[ "$CAT_PERIOD" == daily ]]; then
      [[ "$CAT_DAY" == "$(date +%F)" ]] || due=1
    else
      now="$(date +%s)"
      if (( now < CAT_EPOCH || now - CAT_EPOCH >= CAT_PERIOD )); then due=1; fi
    fi
    [[ -f "$CATALOGUE_DIR/$CAT_ID.jpg" ]] || due=1
    if [[ "$due" == 1 ]]; then catalogue_next; return $?; fi
  fi
  target="$CATALOGUE_DIR/$CAT_ID.jpg"
  if [[ ! -f "$target" ]]; then catalogue_error 'Selected wallpaper is missing. Choose another one or run bing-wallpaper daily.'; return 1; fi
  catalogue_prepare_desktop
  if ! catalogue_wallpaper_is_set "$target"; then set_wallpaper "$target"; fi
  # Reapplying a wallpaper must not restart its rotation timer.
}

catalogue_report() {
  local next_epoch
  catalogue_load || return 1
  case "$CAT_MODE" in
    daily) printf 'Mode: Bing daily\n' ;;
    fixed) printf 'Mode: fixed saved wallpaper\nSelected: %s  %s\n' "${CAT_ID:0:12}" "$(catalogue_title "$CAT_ID")" ;;
    rotate)
      printf 'Mode: catalogue rotation (%s)\nSelected: %s  %s\n' "$CAT_ORDER" "${CAT_ID:0:12}" "$(catalogue_title "$CAT_ID")"
      if [[ "$CAT_PERIOD" == daily ]]; then
        printf 'Rotation: daily (next local day)\n'
      else
        next_epoch=$((CAT_EPOCH + CAT_PERIOD))
        printf 'Rotation: every %s min\nNext rotation due: %s (next scheduler check)\n' "$((CAT_PERIOD / 60))" "$(catalogue_format_epoch "$next_epoch")"
      fi ;;
  esac
}

catalogue_refresh_scheduler() {
  local new_effective
  new_effective="$(catalogue_effective_interval)" || return 1
  if [[ "$new_effective" != "$1" ]]; then catalogue_reload_scheduler; fi
}

catalogue_usage() {
  cat <<'USAGE'
  bing-wallpaper save                         Save the current Bing wallpaper permanently
  bing-wallpaper catalogue [list]              List saved wallpaper IDs and titles
  bing-wallpaper catalogue open [ID]           Open folder or preview an image
  bing-wallpaper catalogue info ID             Read saved image details
  bing-wallpaper catalogue path                Print saved folder path
  bing-wallpaper catalogue remove ID           Remove a saved image (not the active one)
  bing-wallpaper use ID                        Keep a saved wallpaper selected
  bing-wallpaper rotate [daily|15m|2h] [--shuffle|--sequential]
                                                Start automatic saved wallpaper rotation
  bing-wallpaper rotate shuffle|sequential     Change order, keeping the current interval
  bing-wallpaper next                          Advance immediately in rotation mode
  bing-wallpaper daily                         Return to Bing's daily wallpaper
USAGE
}

catalogue_is_help() { case "${1:-}" in -h|--help|-help|help) return 0 ;; esac; return 1; }

catalogue_dispatch() {
  local old_effective image_id subcommand
  if catalogue_is_help "${2:-}" || catalogue_is_help "${3:-}"; then catalogue_usage; return 0; fi
  case "$1" in
    save) [[ $# -eq 1 ]] || { catalogue_usage; return 2; }; catalogue_save ;;
    catalogue)
      subcommand="${2:-list}"
      case "$subcommand" in
        list|path) [[ $# -le 2 ]] || { catalogue_usage; return 2; } ;;
        info|remove) [[ $# -eq 3 ]] || { catalogue_usage; return 2; } ;;
        open|preview) [[ $# -le 3 ]] || { catalogue_usage; return 2; } ;;
        *) catalogue_usage; return 2 ;;
      esac
      case "$subcommand" in
        list) catalogue_list ;;
        path) mkdir -p "$CATALOGUE_DIR"; printf '%s\n' "$CATALOGUE_DIR" ;;
        open|preview)
          if [[ -n "${3:-}" ]]; then image_id="$(catalogue_resolve "$3")" || return 1; catalogue_open "$CATALOGUE_DIR/$image_id.jpg"
          elif [[ "$subcommand" == open ]]; then mkdir -p "$CATALOGUE_DIR"; catalogue_open "$CATALOGUE_DIR"
          else catalogue_usage; return 2; fi ;;
        info) image_id="$(catalogue_resolve "$3")" || return 1; catalogue_show_info "$image_id" ;;
        remove) catalogue_remove "$3" ;;
      esac ;;
    use)
      [[ $# -eq 2 ]] || { catalogue_usage; return 2; }
      image_id="$(catalogue_resolve "$2")" || return 1
      old_effective="$(catalogue_effective_interval)" || return 1
      CAT_MODE=fixed CAT_PERIOD=daily CAT_ORDER=sequential
      catalogue_apply "$image_id" || return 1
      catalogue_refresh_scheduler "$old_effective" ;;
    rotate) [[ $# -le 3 ]] || { catalogue_usage; return 2; }; catalogue_rotate "${2:-daily}" "${3:-}" ;;
    next) [[ $# -eq 1 ]] || { catalogue_usage; return 2; }; catalogue_next ;;
  esac
}
