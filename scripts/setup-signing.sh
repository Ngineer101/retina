#!/bin/bash
# Sets up Apple signing for releases, once, on your Mac. It makes a private key here, walks you
# through the two Apple pages, checks that everything works, and saves it as GitHub secrets.
# Run it again to pick up where you left off. The files stay in ~/.retina-signing.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname)" = Darwin ] || { echo "Run this on your Mac." >&2; exit 1; }
say() { printf '\n\033[1m%s\033[0m\n' "$1"; }
die() { printf '\n%s\n' "$1" >&2; exit 1; }
# Turns a dragged-in or typed path into a plain one.
path() { local p="$1"; p="${p#"${p%%[![:space:]]*}"}"; p="${p%"${p##*[![:space:]]}"}"; p="${p#[\'\"]}"; p="${p%[\'\"]}"; p="${p//\\ / }"; printf '%s' "${p/#\~/$HOME}"; }

xcrun --find notarytool >/dev/null 2>&1 || die "This needs Xcode or its command line tools. Run: xcode-select --install"
command -v gh >/dev/null || die "This needs GitHub's command line tool. Run: brew install gh && gh auth login"
gh auth status >/dev/null 2>&1 || die "Sign in to GitHub first. Run: gh auth login"
repo="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
umask 077
d="$HOME/.retina-signing"
mkdir -p "$d"
# The system's own openssl makes files that the Mac keychain can read; newer ones don't.
ssl=/usr/bin/openssl

if [ ! -s "$d/cert.pem" ]; then
  say "1 of 2: a Developer ID certificate"
  [ -s "$d/key.pem" ] || $ssl genrsa -out "$d/key.pem" 2048 2>/dev/null
  $ssl req -new -key "$d/key.pem" -subj "/CN=Retina Developer ID" -out "$d/Retina.certSigningRequest"
  cat <<T
Your browser and a Finder window will open. On Apple's page:
  - Choose "Developer ID Application", then Continue. Only the Account Holder can.
  - If it asks, choose the G2 Sub-CA.
  - Upload Retina.certSigningRequest from the Finder window, then download the certificate.
T
  read -r -p "Press Return to open them. "
  open -R "$d/Retina.certSigningRequest"
  open "https://developer.apple.com/account/resources/certificates/add"
  read -r -p "Drag the downloaded .cer file here and press Return: " got
  got="$(path "$got")"
  [ -f "$got" ] || die "There's no file at $got. Run this again to carry on."
  $ssl x509 -inform DER -in "$got" -out "$d/new.pem" 2>/dev/null || die "That isn't a certificate."
  [[ "$($ssl x509 -in "$d/new.pem" -noout -subject)" = *"Developer ID Application"* ]] || die "That isn't a Developer ID Application certificate. Apple has several kinds; choose that one."
  [ "$($ssl x509 -in "$d/new.pem" -noout -modulus)" = "$($ssl rsa -in "$d/key.pem" -noout -modulus)" ] || die "That certificate was made from a different request. Upload the file from the Finder window."
  mv "$d/new.pem" "$d/cert.pem"
fi
echo "Certificate: ready."

if [ ! -s "$d/api.p8" ] || [ ! -s "$d/api-ids" ]; then
  say "2 of 2: a key so releases can ask Apple to check the app"
  cat <<T
On the page that opens, under Team Keys:
  - Create a key with the "Developer" role. The name doesn't matter.
  - Download it. Apple lets you do that only once.
  - Keep the page open: it shows the Key ID and the Issuer ID.
T
  read -r -p "Press Return to open it. "
  open "https://appstoreconnect.apple.com/access/integrations/api"
  read -r -p "Drag the downloaded .p8 file here and press Return: " got
  got="$(path "$got")"
  grep -q "BEGIN PRIVATE KEY" "$got" 2>/dev/null || die "That isn't an App Store Connect key. Run this again to carry on."
  read -r -p "Key ID: " keyid
  read -r -p "Issuer ID: " issuer
  keyid="$(path "$keyid")"
  issuer="$(path "$issuer")"
  echo "Checking with Apple..."
  xcrun notarytool history --key "$got" --key-id "$keyid" --issuer "$issuer" >/dev/null || die "Apple didn't accept that key. Check the two IDs, and that any new agreements are accepted at developer.apple.com."
  cp "$got" "$d/api.p8"
  printf '%s\n%s\n' "$keyid" "$issuer" >"$d/api-ids"
fi
echo "Apple key: ready."

say "Saving to $repo"
pass="$($ssl rand -hex 24)"
export pass
$ssl pkcs12 -export -inkey "$d/key.pem" -in "$d/cert.pem" -out "$d/cert.p12" -passout env:pass
# Try it the way a release will, in a keychain of its own.
try="$d/try.keychain-db"
security delete-keychain "$try" 2>/dev/null || true
security create-keychain -p "$pass" "$try"
security import "$d/cert.p12" -P "$pass" -k "$try" -T /usr/bin/codesign >/dev/null || { security delete-keychain "$try"; die "The certificate and its key couldn't be loaded together."; }
found="$(security find-identity -p codesigning "$try")"
security delete-keychain "$try"
[[ "$found" = *"Developer ID Application"* ]] || die "The certificate loaded without its key."
base64 -i "$d/cert.p12" | gh secret set MACOS_CERTIFICATE --repo "$repo"
printf '%s' "$pass" | gh secret set MACOS_CERTIFICATE_PASSWORD --repo "$repo"
gh secret set APPLE_API_KEY --repo "$repo" <"$d/api.p8"
sed -n 1p "$d/api-ids" | tr -d '\n' | gh secret set APPLE_API_KEY_ID --repo "$repo"
sed -n 2p "$d/api-ids" | tr -d '\n' | gh secret set APPLE_API_ISSUER --repo "$repo"
rm -f "$d/cert.p12"
gh workflow run release.yml --repo "$repo" --ref main
say "Done. A signed release is being made now."
echo "Watch it at https://github.com/$repo/actions"
echo "Keep a private backup of $d: it holds your signing key."
