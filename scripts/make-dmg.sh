#!/bin/bash
# Puts dist/Retina.app in dist/Retina.dmg, beside a shortcut to Applications to drag it onto.
set -euo pipefail
cd "$(dirname "$0")/.."
box="$(mktemp -d)"
trap 'rm -rf "$box"' EXIT
cp -R dist/Retina.app "$box/"
ln -s /Applications "$box/Applications"
rm -f dist/Retina.dmg
# The disk service is sometimes busy for a moment.
for try in 1 2 3 4; do
  if hdiutil create -quiet -volname Retina -srcfolder "$box" -format UDZO -ov dist/Retina.dmg; then exit 0; fi
  [ "$try" = 4 ] || sleep 5
done
echo "Couldn't make the disk image." >&2
exit 1
