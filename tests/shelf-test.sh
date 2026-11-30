#!/bin/bash
# Tests for `hoip-agent shelf`: what is on the Hoip panel, read from Hoip's
# shelf.json without asking Hoip.
# Run: bash tests/shelf-test.sh
set -u
cd "$(dirname "$0")/.."
CMD="$PWD/bin/hoip-agent"
export TZ=UTC HOIP_SHELF_FILE
ROOT="$(mktemp -d)"
HOIP_SHELF_FILE="$ROOT/Hoip/shelf.json"
mkdir -p "$ROOT/Hoip/Clippings" "$ROOT/work"
failures=0
passes=0

check() { # check <name> <condition...>
  local name=$1
  shift
  if "$@"; then
    passes=$((passes + 1))
  else
    failures=$((failures + 1))
    echo "FAIL: $name"
  fi
}

lacks() { ! grep -qF "$1" <<<"$2"; }

for f in "work/old shot.png" work/report.pdf "work/new shot.PNG" work/.env work/api-secret.txt; do
  printf 'x' >"$ROOT/$f"
done
printf '# 買い物\n' >"$ROOT/Hoip/Clippings/買い物.md"

# shelf.json keeps the oldest first; the dock lists the newest first
cat >"$HOIP_SHELF_FILE" <<JSON
{
  "version" : 1,
  "items" : [
    { "path" : "$ROOT/work/old shot.png", "addedAt" : 1796000000, "origin" : "watched", "locked" : true },
    { "path" : "$ROOT/work/report.pdf", "addedAt" : 1796000100.5, "origin" : "opened" },
    { "path" : "$ROOT/Hoip/Clippings/買い物.md", "addedAt" : 1796000200, "origin" : "manual" },
    { "path" : "$ROOT/work/gone.png", "addedAt" : 1796000300, "origin" : "manual" },
    { "path" : "$ROOT/work/.env", "addedAt" : 1796000400, "origin" : "watched" },
    { "path" : "$ROOT/work/api-secret.txt", "addedAt" : 1796000500, "origin" : "manual" },
    { "path" : "$ROOT/work/new shot.PNG", "addedAt" : 1796000600, "origin" : "manual", "toPhone" : true }
  ]
}
JSON

# --- list
out=$("$CMD" shelf list 2>"$ROOT/err")
check "list succeeds" [ $? -eq 0 ]
check "list is in the dock's order, newest first" \
  [ "$(cut -f6 <<<"$out" | sed "s|$ROOT/||")" = "$(printf '%s\n' "work/new shot.PNG" work/gone.png "Hoip/Clippings/買い物.md" work/report.pdf "work/old shot.png")" ]
check "a line has kind, time, origin, lock, whether it is there, and the path" \
  grep -qxF "$(printf 'image\t2026-11-30T00:53:20Z\twatched\tlocked\there\t%s' "$ROOT/work/old shot.png")" <<<"$out"
check "a picture is an image whatever the case of its extension" \
  grep -qF "$(printf 'image\t2026-11-30T01:03:20Z\tmanual\t-\there\t')" <<<"$out"
check "a note in Clippings is a note" grep -qF "$(printf 'note\t')" <<<"$out"
check "anything else is a file" grep -qF "$(printf 'file\t2026-11-30T00:55:00Z\topened\t-\there\t')" <<<"$out"
check "a file no longer there is marked missing" grep -qF "$(printf '\tmissing\t%s' "$ROOT/work/gone.png")" <<<"$out"
check "a name that may hold secrets is left out" lacks ".env" "$out"
check "a secret-looking name is left out too" lacks "api-secret" "$out"
check "what was left out is said, without the names" \
  [ "$(cat "$ROOT/err")" = "hoip-agent: 2 left out (names that may hold secrets)" ]

json=$("$CMD" shelf list --json 2>/dev/null)
check "--json is valid JSON" plutil -convert json -o /dev/null - <<<"$json"
printf '%s' "$json" >"$ROOT/list.json"
check "--json keeps the order" \
  [ "$(plutil -extract 0.name raw -o - "$ROOT/list.json")" = "new shot.PNG" ]
check "--json has the lock as a boolean" \
  [ "$(plutil -extract 4.locked raw -o - "$ROOT/list.json")" = true ]
check "--json says whether the file is there" \
  [ "$(plutil -extract 1.exists raw -o - "$ROOT/list.json")" = false ]
check "--json has the kind, origin and time" \
  [ "$(plutil -extract 3.kind raw -o - "$ROOT/list.json") $(plutil -extract 3.origin raw -o - "$ROOT/list.json") $(plutil -extract 3.addedAt raw -o - "$ROOT/list.json")" = "file opened 2026-11-30T00:55:00Z" ]

# --- latest
check "latest is the top of the dock" \
  [ "$("$CMD" shelf latest)" = "$ROOT/work/new shot.PNG" ]
cat >"$ROOT/shelf2.json" <<JSON
{ "version" : 1, "items" : [
  { "path" : "$ROOT/work/old shot.png", "addedAt" : 1796000000, "origin" : "watched" },
  { "path" : "$ROOT/Hoip/Clippings/買い物.md", "addedAt" : 1796000200, "origin" : "manual" },
  { "path" : "$ROOT/work/gone.png", "addedAt" : 1796000300, "origin" : "manual" },
  { "path" : "$ROOT/work/report.pdf", "addedAt" : 1796000100, "origin" : "opened" } ] }
JSON
check "latest follows the dock's order even after a file was moved" \
  [ "$(HOIP_SHELF_FILE="$ROOT/shelf2.json" "$CMD" shelf latest)" = "$ROOT/work/report.pdf" ]
check "latest --image is the first image on the dock that is still there" \
  [ "$(HOIP_SHELF_FILE="$ROOT/shelf2.json" "$CMD" shelf latest --image)" = "$ROOT/work/old shot.png" ]

# --- what is refused
printf '{ "version" : 1, "items" : [] }' >"$ROOT/empty.json"
HOIP_SHELF_FILE="$ROOT/empty.json" "$CMD" shelf latest >/dev/null 2>&1
check "latest on an empty panel fails" [ $? -ne 0 ]
check "list on an empty panel prints nothing" [ -z "$(HOIP_SHELF_FILE="$ROOT/empty.json" "$CMD" shelf list)" ]
check "list --json on an empty panel is []" [ "$(HOIP_SHELF_FILE="$ROOT/empty.json" "$CMD" shelf list --json)" = "[]" ]
printf '{ "version" : 1, "items" : [ { "path" : "%s", "addedAt" : 1, "origin" : "manual" } ] }' "$ROOT/work/report.pdf" >"$ROOT/noimage.json"
HOIP_SHELF_FILE="$ROOT/noimage.json" "$CMD" shelf latest --image >/dev/null 2>&1
check "latest --image with no image fails" [ $? -ne 0 ]
printf '{ "version" : 2, "items" : [] }' >"$ROOT/newer.json"
err=$(HOIP_SHELF_FILE="$ROOT/newer.json" "$CMD" shelf list 2>&1 >/dev/null)
check "a shelf from a newer Hoip is not read" [ $? -ne 0 ]
check "and it says so" grep -q 'newer Hoip' <<<"$err"
err=$(HOIP_SHELF_FILE="$ROOT/none.json" "$CMD" shelf list 2>&1 >/dev/null)
check "without a shelf file it fails" [ $? -ne 0 ]
check "and says Hoip has no panel here" grep -q 'no Hoip panel' <<<"$err"
printf 'not json' >"$ROOT/broken.json"
HOIP_SHELF_FILE="$ROOT/broken.json" "$CMD" shelf list >/dev/null 2>&1
check "a broken shelf file fails" [ $? -ne 0 ]
"$CMD" shelf write >/dev/null 2>&1
check "there is nothing to write with" [ $? -ne 0 ]
before=$(shasum "$HOIP_SHELF_FILE")
"$CMD" shelf list >/dev/null 2>&1
"$CMD" shelf latest >/dev/null 2>&1
check "reading never changes the shelf file" [ "$(shasum "$HOIP_SHELF_FILE")" = "$before" ]

rm -rf "$ROOT"
echo "$passes passed, $failures failed"
[ $failures -eq 0 ]
