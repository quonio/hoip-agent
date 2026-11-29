#!/bin/bash
# Hands finished files to the Hoip panel (macOS), without bringing Hoip to
# the front. Without Hoip, prints the files' full paths instead.
#
# Usage: handoff.sh <file>...
#   HOIP_HANDOFF=0     do not hand anything over; only print the paths
#   HOIP_BUNDLE_ID     the app to hand to (default io.quon.hoip)
#   HOIP_ICLOUD_DRIVE  iCloud Drive's folder (default
#                      ~/Library/Mobile Documents/com~apple~CloudDocs)
#
# Always exits 0: handing over is a convenience and must never fail the work.
set -u

BUNDLE_ID="${HOIP_BUNDLE_ID:-io.quon.hoip}"
ICLOUD_DRIVE="${HOIP_ICLOUD_DRIVE:-$HOME/Library/Mobile Documents/com~apple~CloudDocs}"
MAX_FILES=10
# Hoip copies no file bigger than this to iCloud Drive
ICLOUD_SIZE_LIMIT=200000000

if [ "$#" -eq 0 ]; then
  echo "hoip-handoff: no files to hand over"
  exit 0
fi

absolute_path() {
  local dir
  dir="$(cd "$(dirname "$1")" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "$dir" "$(basename "$1")"
}

# Why a file is not handed over, or nothing when it may be
reason_to_skip() {
  local path="$1" name
  name="$(basename "$path")"
  case "$path" in
    */.git/* | */node_modules/*) echo "inside a repository or dependencies"; return ;;
  esac
  case "$name" in
    .env | .env.* | *.pem | *.key | *.p12 | *.p8 | id_rsa* | id_ed25519* | *credential* | *secret* | *.keychain | *.keychain-db)
      echo "may hold secrets"; return ;;
  esac
  if [ -d "$path" ]; then
    case "$name" in
      *.app) ;;
      *) echo "a folder"; return ;;
    esac
  fi
}

handed=()
for arg in "$@"; do
  if [ ! -e "$arg" ]; then
    echo "Not handed over (not found): $arg"
    continue
  fi
  path="$(absolute_path "$arg")" || { echo "Not handed over (location unknown): $arg"; continue; }
  reason="$(reason_to_skip "$path")"
  if [ -n "$reason" ]; then
    echo "Not handed over (${reason}): ${path}"
    continue
  fi
  handed+=("$path")
done

if [ "${#handed[@]}" -eq 0 ]; then
  exit 0
fi

over=()
if [ "${#handed[@]}" -gt "$MAX_FILES" ]; then
  over=("${handed[@]:$MAX_FILES}")
  handed=("${handed[@]:0:$MAX_FILES}")
fi

print_paths() {
  local path
  for path in "$@"; do
    echo "$path"
  done
}

# How many of the files Hoip also copies to iCloud Drive for iPhone ("Also
# on iPhone" on, iCloud Drive there): plain files, not hidden, 200 MB at most
icloud_count() {
  [ "$(defaults read "$BUNDLE_ID" iCloudCopyEnabled 2>/dev/null)" = "1" ] || { echo 0; return; }
  [ -d "$ICLOUD_DRIVE" ] || { echo 0; return; }
  local path count=0 size
  for path in "$@"; do
    [ -f "$path" ] || continue
    case "$(basename "$path")" in .*) continue ;; esac
    size="$(stat -f %z "$path" 2>/dev/null)" || continue
    [ "$size" -le "$ICLOUD_SIZE_LIMIT" ] || continue
    count=$((count + 1))
  done
  echo "$count"
}

if [ "${HOIP_HANDOFF:-1}" = "0" ]; then
  echo "Not handed to Hoip (HOIP_HANDOFF=0). The paths:"
  print_paths "${handed[@]}" "${over[@]+"${over[@]}"}"
  exit 0
fi

if open -g -b "$BUNDLE_ID" "${handed[@]}" 2>/dev/null; then
  echo "Handed ${#handed[@]} file(s) to the Hoip panel:"
  print_paths "${handed[@]}"
  on_phone="$(icloud_count "${handed[@]}")"
  if [ "$on_phone" -gt 0 ]; then
    echo "Also opens in the Files app on iPhone (iCloud Drive › Hoip): ${on_phone}"
  fi
else
  # Inside a sandbox (Claude Code's, Codex's workspace-write) `open` is
  # stopped, and so is the process list: pgrep says it cannot get one
  pgrep -x Hoip >/dev/null 2>&1
  case $? in
    0) echo "Hoip is running but could not be reached (a sandbox seems to have stopped it). Run outside the sandbox to hand the files over. The paths:" ;;
    1|127) echo "Hoip was not found. The paths:" ;;
    *) echo "Could not hand over from inside the sandbox (from inside it, whether Hoip is running cannot be seen either). Run outside the sandbox to hand the files over. The paths:" ;;
  esac
  print_paths "${handed[@]}"
fi

if [ "${#over[@]}" -gt 0 ]; then
  echo "Over ${MAX_FILES} files; not handed over. The paths:"
  print_paths "${over[@]}"
fi
exit 0
