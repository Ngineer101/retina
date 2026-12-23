#!/bin/bash
# Installs the latest Retina.app on this Mac, once. From then on it updates itself.
# No Blood or Xcode needed: it downloads the build that GitHub made from the main branch.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname)" = Darwin ] || { echo "Retina is a Mac app, so this has to run on a Mac." >&2; exit 1; }
if pgrep -x Retina >/dev/null; then echo "Quit Retina first, then run this again." >&2; exit 1; fi

# Updates come from where this copy of the code came from, with the same git access.
home="${RETINA_UPDATE_HOME:-$HOME/Library/Application Support/app.retina.editor}"
mkdir -p "$home"
chmod 700 "$home"
git remote get-url origin >"$home/source"

to=/Applications
[ -w "$to" ] || { to="$HOME/Applications"; mkdir -p "$to"; }
./scripts/update.sh install "$to"
open "$to/Retina.app"
