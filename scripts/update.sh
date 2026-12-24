#!/bin/bash
# Keeps an installed Retina.app current. The app carries a copy of this in its Resources and runs it.
#
#   update.sh check               download a newer build, if there is one, ready to install
#   update.sh apply PID [open]    once process PID has ended, install it; then open the app again
#   update.sh install DIR         first install, into DIR/Retina.app
#
# A copy put here by install-mac.sh fetches from the app's repository (refs/retina/mac) with the git
# access this Mac already has. A downloaded copy, which has no such access, uses the public releases.
set -euo pipefail

REF=refs/retina/mac
home="${RETINA_UPDATE_HOME:-$HOME/Library/Application Support/app.retina.editor}"
here="$(cd "$(dirname "$0")" && pwd -P)"
app="${here%/Contents/Resources}"
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"
# Never stop to ask for a password: nobody is watching.
export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/usr/bin/false SSH_ASKPASS=/usr/bin/false
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=15"

# What a check came to, for Settings to show: current, ready, unreachable,
# trouble (said in $home/trouble), stuck (a build that wouldn't install) or failed.
came=failed
work=""

number() { case "$1" in ''|*[!0-9]*) return 1 ;; esac; }
trouble() { came=trouble; echo "$1" >"$home/trouble"; echo "$1" >&2; exit 1; }

# Being offline is normal and passes by itself.
offline() { case "$1" in *resolve*|*"timed out"*|*unreachable*|*"onnection refused"*|*"onnect to"*|*"network"*) return 0 ;; esac; return 1; }

# Whether $1 comes from whoever signed this copy. One signed for a single Mac names no team.
trusted() {
  local team
  codesign --verify --deep --strict "$1" || return 1
  team="$(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p' || true)"
  case "$team" in ''|"not set") return 0 ;; esac
  codesign --verify -R "=anchor apple generic and certificate leaf[subject.OU] = \"$team\"" "$1"
}

# Leaves the newest build in $home/staged and its number in $home/ready, if it is newer than $1.
fetch() {
  local have="$1" from="" web="" mark said want
  if [ -s "$home/source" ]; then
    from="$(cat "$home/source")"
    if ! said="$(git ls-remote "$from" "$REF" 2>&1)"; then
      if offline "$said"; then came=unreachable; return 0; fi
      trouble "Couldn't get updates: git on this Mac can't open Retina's repository."
    fi
    mark="$(printf '%s\n' "$said" | awk -v r="$REF" '$2 == r { print $1 }')"
  else
    web="${RETINA_RELEASES:-$(cat "$here/releases" 2>/dev/null || true)}"
    [ -n "$web" ] || trouble "Retina doesn't know where its updates are. Download it again to fix this."
    # No release yet looks the same as no connection, and neither needs saying.
    came=unreachable
    mark="$(curl -fsSL --max-time 30 "$web/build" 2>/dev/null)" || return 0
    number "$mark" || return 0
  fi
  came=current
  [ -n "$mark" ] || return 0
  if [ "$(cat "$home/seen" 2>/dev/null)" = "$mark $have" ]; then return 0; fi
  if [ -d "$home/staged" ] && [ "$(cat "$home/staged-from" 2>/dev/null)" = "$mark" ] && [ -s "$home/ready" ]; then came=ready; return 0; fi

  came=unreachable
  work="$(mktemp -d "$home/work.XXXXXX")"
  if [ -n "$from" ]; then
    touch "$home/downloading"
    git init -q --bare "$work/git"
    git -C "$work/git" fetch -q --depth 1 --no-tags "$from" "$REF" || return 0
    want="$(git -C "$work/git" show FETCH_HEAD:build)"
  else
    want="$mark"
  fi
  number "$want" || trouble "The published update is damaged."
  if [ "$want" -le "$have" ]; then
    rm -rf "$home/ready" "$home/staged"
    echo "$mark $have" >"$home/seen"
    came=current
    return 0
  fi
  # A build that couldn't be installed once isn't tried again.
  if [ "$(cat "$home/failed" 2>/dev/null)" = "$want" ]; then came=stuck; return 0; fi
  if [ -n "$from" ]; then
    git -C "$work/git" show FETCH_HEAD:Retina.tar.gz >"$work/Retina.tar.gz"
  else
    touch "$home/downloading"
    curl -fsSL --max-time 900 "$web/Retina.tar.gz" -o "$work/Retina.tar.gz" || return 0
  fi
  tar -xzf "$work/Retina.tar.gz" -C "$work" || trouble "The published update is damaged."
  trusted "$work/Retina.app" || trouble "The update wasn't signed by Retina's developer, so it wasn't installed."
  # A release published halfway through a download: the next check gets it whole.
  [ "$(cat "$work/Retina.app/Contents/Resources/build")" = "$want" ] || return 0
  rm -rf "$home/ready" "$home/staged"
  mv "$work/Retina.app" "$home/staged"
  echo "$mark" >"$home/staged-from"
  echo "$want" >"$home/ready.new"
  mv "$home/ready.new" "$home/ready"
  came=ready
}

# One check at a time. Fails when another is under way, which will leave the answer for both.
alone() {
  local n
  for n in 1 2; do
    if ln -sn $$ "$home/checking" 2>/dev/null; then return 0; fi
    case "$(ps -p "$(readlink "$home/checking")" -o args= 2>/dev/null || true)" in *"update.sh check") return 1 ;; esac
    # Left by one that was cut short.
    rm -f "$home/checking"
  done
  return 1
}

# The answer goes in last, so whoever finds another check under way can still wait for it.
finish() {
  rm -rf "$home/downloading" "$home/checking" ${work:+"$work"}
  echo "$came" >"$home/came.new"
  mv "$home/came.new" "$home/came"
}

# Puts the staged build at $1, keeping what was there if anything goes wrong.
place() {
  local at="$1" dir new old
  dir="$(dirname "$at")"
  new="$dir/.Retina-new-$$.app"
  old="$dir/.Retina-old-$$.app"
  if ! cp -R "$home/staged" "$new" || ! trusted "$new"; then rm -rf "$new"; return 1; fi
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
      # Opened straight from the download, where it can't be replaced.
      case "$app" in */AppTranslocation/*|/Volumes/*) exit 0 ;; esac
      alone || exit 0
      trap finish EXIT
      rm -f "$home/trouble" "$home/downloading"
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
          echo "An update couldn't be installed. Download Retina again to get it." >"$home/trouble"
        fi
        rm -rf "$home/ready" "$home/staged"
      fi
      if [ "${3:-}" = open ]; then open -n "$app"; fi
      ;;
    install)
      rm -rf "$home/seen" "$home/failed" "$home/trouble" "$home/ready" "$home/staged"
      trap 'rm -rf "$home/downloading" ${work:+"$work"}' EXIT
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
