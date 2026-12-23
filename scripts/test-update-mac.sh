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
