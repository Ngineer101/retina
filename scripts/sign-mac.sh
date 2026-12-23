#!/bin/bash
# Signs dist/Retina.app with a Developer ID, has Apple notarize it, and makes dist/Retina.dmg the
# same way, so that it opens on any Mac. Run by the Release workflow with the secrets that
# scripts/setup-signing.sh saves.
set -euo pipefail
cd "$(dirname "$0")/.."
for name in MACOS_CERTIFICATE MACOS_CERTIFICATE_PASSWORD APPLE_API_KEY APPLE_API_KEY_ID APPLE_API_ISSUER; do
  [ -n "${!name:-}" ] || { echo "The secret $name isn't set. Run scripts/setup-signing.sh." >&2; exit 1; }
done

t="$(mktemp -d)"
chain="$t/signing.keychain-db"
chainpass="$(uuidgen)"
trap 'security delete-keychain "$chain" 2>/dev/null || true; rm -rf "$t"' EXIT
umask 077
printf '%s' "$MACOS_CERTIFICATE" | base64 -D >"$t/cert.p12"
printf '%s\n' "$APPLE_API_KEY" >"$t/api.p8"

security create-keychain -p "$chainpass" "$chain"
security set-keychain-settings -lut 3600 "$chain"
security unlock-keychain -p "$chainpass" "$chain"
security import "$t/cert.p12" -P "$MACOS_CERTIFICATE_PASSWORD" -k "$chain" -T /usr/bin/codesign >/dev/null
# Apple's certificate that issued ours; Macs with Xcode usually have it already.
if curl -fsS --max-time 30 https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer -o "$t/ca.cer"; then
  security import "$t/ca.cer" -k "$chain" >/dev/null 2>&1 || true
fi
security set-key-partition-list -S apple-tool:,apple: -s -k "$chainpass" "$chain" >/dev/null
old=()
while IFS= read -r line; do old+=("$(printf '%s' "$line" | sed 's/^ *"//; s/"$//')"); done < <(security list-keychains -d user)
security list-keychains -d user -s "$chain" "${old[@]}"
id="$(security find-identity -v -p codesigning "$chain" | awk '/Developer ID Application/ { print $2; exit }')"
[ -n "$id" ] || { echo "The certificate isn't a valid Developer ID Application certificate:" >&2; security find-identity -p codesigning "$chain" >&2; exit 1; }

# Apple checks the upload and says what is wrong if it refuses it.
notarize() {
  local said sub status
  said="$(xcrun notarytool submit "$1" --key "$t/api.p8" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER" --wait --timeout 25m --output-format json)" || { echo "$said" >&2; return 1; }
  status="$(printf '%s' "$said" | plutil -extract status raw -o - -)"
  sub="$(printf '%s' "$said" | plutil -extract id raw -o - -)"
  echo "Notarizing $(basename "$1"): $status"
  [ "$status" = Accepted ] && return 0
  xcrun notarytool log "$sub" --key "$t/api.p8" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER" >&2 || true
  return 1
}

codesign --force --options runtime --timestamp --sign "$id" dist/Retina.app
codesign --verify --deep --strict dist/Retina.app
ditto -c -k --keepParent dist/Retina.app "$t/Retina.zip"
notarize "$t/Retina.zip"
xcrun stapler staple dist/Retina.app

./scripts/make-dmg.sh
codesign --force --timestamp --sign "$id" dist/Retina.dmg
notarize dist/Retina.dmg
xcrun stapler staple dist/Retina.dmg

# The same questions a stranger's Mac will ask.
spctl --assess --type execute --verbose=2 dist/Retina.app
spctl --assess --type open --context context:primary-signature --verbose=2 dist/Retina.dmg
echo "Signed and notarized."
