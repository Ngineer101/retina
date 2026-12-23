#!/bin/bash
# Publishes dist/Retina.app as the build that installed copies update to. Run by the Release workflow.
#   publish-mac.sh [REMOTE]
set -euo pipefail
cd "$(dirname "$0")/.."
remote="${1:-origin}"
app=dist/Retina.app
[ -s "$app/Contents/Resources/build" ] || { echo "Build it with RETINA_BUILD set to its number." >&2; exit 1; }
pack="$(mktemp -d)"
# Mac tar would otherwise add files that break the signature.
COPYFILE_DISABLE=1 tar -czf "$pack/Retina.tar.gz" -C dist Retina.app
blob="$(git hash-object -w "$pack/Retina.tar.gz")"
build="$(git hash-object -w "$app/Contents/Resources/build")"
tree="$(printf '100644 blob %s\tRetina.tar.gz\n100644 blob %s\tbuild\n' "$blob" "$build" | git mktree)"
# One commit with no parent, so old builds don't pile up in the repository.
commit="$(git -c user.name=Retina -c user.email=retina@localhost commit-tree "$tree" -m "Retina build $(cat "$app/Contents/Resources/build") from $(git rev-parse HEAD)")"
git push --force "$remote" "$commit:refs/retina/mac"
rm -rf "$pack"
