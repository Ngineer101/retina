#!/bin/bash
# Checks on a real Mac that the installed app opens, replaces itself with a newer build, and opens
# again. Uses dist/Retina.app, a throwaway repository and a throwaway library.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
t="$(mktemp -d)"
export RETINA_UPDATE_HOME="$t/state" RETINA_HOME="$t/library"
shots="$root/dist/shots"
mkdir -p "$t/state" "$t/Apps" "$shots"
real="$(cat dist/Retina.app/Contents/Resources/build)"
fail() { echo "FAILED: $1" >&2; ls -la "$t/state" >&2; cat "$t/state/trouble" >&2 2>/dev/null || true; pkill -f "$t/Apps" || true; exit 1; }
renumber() { echo "$1" >dist/Retina.app/Contents/Resources/build; codesign --force --options runtime --sign - dist/Retina.app 2>/dev/null; }
installed() { cat "$t/Apps/Retina.app/Contents/Resources/build"; }
running() { pgrep -f "$t/Apps/Retina.app/Contents/MacOS/Retina" | head -1; }

git init -q --bare "$t/repo.git"
echo "$t/repo.git" >"$t/state/source"
renumber 1
./scripts/publish-mac.sh "$t/repo.git" >/dev/null 2>&1
./scripts/update.sh install "$t/Apps"
[ "$(installed)" = 1 ] || fail "the first install"

open_app() { open -n --env RETINA_RELEASES="file://$t/web" --env RETINA_UPDATE_HOME="$RETINA_UPDATE_HOME" --env RETINA_HOME="$RETINA_HOME" "$t/Apps/Retina.app"; }
open_app
sleep 8
first="$(running)"
[ -n "$first" ] || fail "the app didn't stay open"
screencapture -x "$shots/home.png" || true
kill "$first"
sleep 1

# An iPhone photo: HEIC, held upright, so its pixels are stored sideways with a note to turn them.
sips -s format jpeg docs/screenshot.png --out "$t/flat.jpg" >/dev/null
{
  printf '\xff\xd8\xff\xe1\x00\x22Exif\x00\x00MM\x00\x2a\x00\x00\x00\x08\x00\x01\x01\x12\x00\x03\x00\x00\x00\x01\x00\x06\x00\x00\x00\x00\x00\x00'
  tail -c +3 "$t/flat.jpg"
} >"$t/turned.jpg"
sips -s format heic "$t/turned.jpg" --out "$t/photo.heic" >/dev/null
[ "$(head -c 8 "$t/photo.heic" | tail -c 4)" = ftyp ] || fail "making a HEIC photo to test with"
RETINA_HOME="$t/photos" RETINA_RELEASES="file://$t/web" "$t/Apps/Retina.app/Contents/MacOS/Retina" "$t/photo.heic" &
photo=$!
sleep 8
screencapture -x "$shots/heic.png" || true
kill "$photo" || fail "the app didn't stay open with a HEIC photo"
sleep 1
python3 - "$t/photos" <<'P' || fail "opening a HEIC photo the right way up"
import json, pathlib, sys
docs = []
for f in pathlib.Path(sys.argv[1]).rglob("*"):
    try: d = json.loads(f.read_bytes())
    except (OSError, ValueError): continue
    if isinstance(d, dict) and d.get("layers"): docs.append((d["w"], d["h"]))
print("HEIC designs:", docs)
sys.exit(not docs or not all(w < h for w, h in docs))
P

renumber 2
./scripts/publish-mac.sh "$t/repo.git" >/dev/null 2>&1
open_app
for _ in $(seq 40); do
  if [ "$(installed 2>/dev/null)" = 2 ] && [ -n "$(running)" ]; then break; fi
  sleep 1
done
[ "$(installed)" = 2 ] || fail "the app didn't replace itself"
codesign --verify --deep --strict "$t/Apps/Retina.app" || fail "the updated app's signature"
sleep 5
[ -n "$(running)" ] || fail "the updated app didn't open again"
screencapture -x "$shots/updated.png" || true
kill "$(running)"
sleep 1

# A downloaded copy, which has no git access, updates from the releases instead.
rm "$t/state/source"
mkdir "$t/web"
renumber 3
./scripts/publish-mac.sh "$t/repo.git" >/dev/null 2>&1
cp dist/Retina.tar.gz dist/Retina.app/Contents/Resources/build "$t/web/"
export RETINA_RELEASES="file://$t/web"
"$t/Apps/Retina.app/Contents/Resources/update.sh" check
[ "$(cat "$t/state/ready" 2>/dev/null)" = 3 ] || fail "getting an update from the releases"
[ "$(cat "$t/state/came" 2>/dev/null)" = ready ] || fail "saying that an update is ready, for Settings"
open_app
for _ in $(seq 20); do
  if [ "$(installed 2>/dev/null)" = 3 ]; then break; fi
  sleep 1
done
[ "$(installed)" = 3 ] || fail "installing an update from the releases"
sleep 3
pkill -f "$t/Apps/Retina.app/Contents/MacOS/Retina" || fail "opening after an update from the releases"
renumber "$real"
rm -rf "$t"
echo "The app installs, opens, and updates itself."
