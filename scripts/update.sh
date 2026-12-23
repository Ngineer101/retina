#!/bin/bash
# Keeps an installed Retina.app current. The app carries a copy of this in its Resources and runs it.
#
#   update.sh check               download a newer build, if there is one, ready to install
#   update.sh apply PID [open]    once process PID has ended, install it; then open the app again
#   update.sh install DIR         first install, into DIR/Retina.app
#
# Builds are published by .github/workflows/release.yml to refs/retina/mac in the app's own
# repository. They are fetched with the git access this Mac already has, so nothing here holds a key.
set -euo pipefail

REF=refs/retina/mac
home="${RETINA_UPDATE_HOME:-$HOME/Library/Application Support/app.retina.editor}"
here="$(cd "$(dirname "$0")" && pwd -P)"
app="${here%/Contents/Resources}"
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"
# Never stop to ask for a password: nobody is watching.
export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/usr/bin/false SSH_ASKPASS=/usr/bin/false
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=15"

number() { case "$1" in ''|*[!0-9]*) return 1 ;; esac; }
trouble() { echo "$1" >"$home/trouble"; echo "$1" >&2; exit 1; }

# Leaves the newest build in $home/staged and its number in $home/ready, if it is newer than $1.
fetch() {
  local have="$1" url sha said work want
  [ -s "$home/source" ] || trouble "Retina doesn't know where its updates are. Run scripts/install-mac.sh again."
  url="$(cat "$home/source")"
  if ! said="$(git ls-remote "$url" "$REF" 2>&1)"; then
    # Being offline is normal and passes by itself.
    case "$said" in *resolve*|*"timed out"*|*unreachable*|*"onnection refused"*|*"onnect to"*|*"network"*) return 0 ;; esac
    trouble "Couldn't get updates: git on this Mac can't open Retina's repository."
  fi
  sha="$(printf '%s\n' "$said" | awk -v r="$REF" '$2 == r { print $1 }')"
  [ -n "$sha" ] || return 0
  if [ "$(cat "$home/seen" 2>/dev/null)" = "$sha $have" ]; then return 0; fi
  if [ -d "$home/staged" ] && [ "$(cat "$home/staged-from" 2>/dev/null)" = "$sha" ] && [ -s "$home/ready" ]; then return 0; fi

  work="$(mktemp -d "$home/work.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$work'" EXIT
  git init -q --bare "$work/git"
  git -C "$work/git" fetch -q --depth 1 --no-tags "$url" "$REF" || return 0
  want="$(git -C "$work/git" show FETCH_HEAD:build)"
  number "$want" || trouble "The published update is damaged."
  if [ "$want" -le "$have" ]; then
    rm -rf "$home/ready" "$home/staged"
    echo "$sha $have" >"$home/seen"
    return 0
  fi
  # A build that couldn't be installed once isn't tried again.
  if [ "$(cat "$home/failed" 2>/dev/null)" = "$want" ]; then return 0; fi
  git -C "$work/git" show FETCH_HEAD:Retina.tar.gz | tar -xzf - -C "$work"
  codesign --verify --deep --strict "$work/Retina.app" || trouble "The published update is damaged."
  [ "$(cat "$work/Retina.app/Contents/Resources/build")" = "$want" ] || trouble "The published update is damaged."
  rm -rf "$home/ready" "$home/staged"
  mv "$work/Retina.app" "$home/staged"
  echo "$sha" >"$home/staged-from"
  echo "$want" >"$home/ready.new"
  mv "$home/ready.new" "$home/ready"
}

# Puts the staged build at $1, keeping what was there if anything goes wrong.
place() {
  local at="$1" dir new old
  dir="$(dirname "$at")"
  new="$dir/.Retina-new-$$.app"
  old="$dir/.Retina-old-$$.app"
  if ! cp -R "$home/staged" "$new" || ! codesign --verify --deep --strict "$new"; then rm -rf "$new"; return 1; fi
  if [ -e "$at" ]; then mv "$at" "$old" || { rm -rf "$new"; return 1; }; fi
  if ! mv "$new" "$at"; then
    if [ -e "$old" ]; then mv "$old" "$at"; fi
    rm -rf "$new"
    return 1
  fi
  rm -rf "$old"
}

main() {
  mkdir -p "$home"
  chmod 700 "$home"
  case "${1:-}" in
    check)
      rm -f "$home/trouble"
      fetch "$(cat "$here/build")"
      ;;
    apply)
      local pid="${2:-}" n=0
      number "$pid" || exit 2
      while kill -0 "$pid" 2>/dev/null; do
        n=$((n + 1))
        [ "$n" -lt 300 ] || exit 1
        sleep 0.1
      done
      if [ -s "$home/ready" ] && [ -d "$home/staged" ]; then
        if place "$app"; then
          echo "updated" >"$home/updated"
        else
          cat "$home/ready" >"$home/failed"
          echo "An update couldn't be installed. Run scripts/install-mac.sh to install it." >"$home/trouble"
        fi
        rm -rf "$home/ready" "$home/staged"
      fi
      if [ "${3:-}" = open ]; then open -n "$app"; fi
      ;;
    install)
      rm -rf "$home/seen" "$home/failed" "$home/trouble" "$home/ready" "$home/staged"
      fetch 0
      [ -s "$home/ready" ] || { echo "No build could be downloaded. Check your connection, and that the Release workflow on GitHub has finished." >&2; exit 1; }
      place "$2/Retina.app" || { echo "Couldn't write to $2." >&2; exit 1; }
      echo "Installed build $(cat "$home/ready") in $2"
      rm -rf "$home/ready" "$home/staged"
      ;;
    *) echo "usage: update.sh check | apply PID [open] | install DIR" >&2; exit 2 ;;
  esac
}
# Read in full before it runs, because `apply` replaces this file.
main "$@"; exit
