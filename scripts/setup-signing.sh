#!/bin/bash
# One-time setup: create a local self-signed code-signing certificate and point
# config/signing.env at it, so macOS keeps DeskBar's Accessibility and Screen
# Recording permissions across rebuilds.
#
# Why: an ad-hoc signature changes on every build, so macOS (TCC) sees a new app
# each time. A persistent certificate keeps the app's identity stable.
#
# Usage (run once, after a successful build):
#   bash scripts/setup-signing.sh
set -euo pipefail

CERT_NAME="WinDock Local Signing"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG="$REPO_ROOT/config/signing.env"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
OPENSSL=/usr/bin/openssl   # Apple's LibreSSL: its .p12 files import cleanly into the keychain
BUNDLE="$REPO_ROOT/.build/release/DeskBar.app"

cd "$REPO_ROOT"

find_identity() {
  security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null \
    | awk -v name="\"$CERT_NAME\"" 'index($0, name) { print $2; exit }'
}

if [[ ! -x ".build/release/DeskBar" ]]; then
  echo "ERROR: build DeskBar first: bash scripts/build-catalina.sh" >&2
  exit 1
fi

IDENTITY="$(find_identity)"
if [[ -n "$IDENTITY" ]]; then
  echo "Certificate \"$CERT_NAME\" already exists ($IDENTITY)."
else
  echo "Creating certificate \"$CERT_NAME\" in your login keychain..."
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT

  cat > "$TMP_DIR/cert.cnf" <<EOF
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = $CERT_NAME
[ ext ]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

  "$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$TMP_DIR/cert.cnf" \
    -keyout "$TMP_DIR/key.pem" -out "$TMP_DIR/cert.pem" 2>/dev/null
  "$OPENSSL" pkcs12 -export -name "$CERT_NAME" \
    -inkey "$TMP_DIR/key.pem" -in "$TMP_DIR/cert.pem" \
    -out "$TMP_DIR/identity.p12" -passout pass:windock

  # -T lets codesign use the key without asking every time.
  security import "$TMP_DIR/identity.p12" -k "$KEYCHAIN" -P windock -T /usr/bin/codesign >/dev/null

  IDENTITY="$(find_identity)"
  if [[ -z "$IDENTITY" ]]; then
    echo "ERROR: the certificate was imported but codesign cannot see it." >&2
    exit 1
  fi
  echo "Created certificate $IDENTITY."
fi

# Point the config at the certificate. The designated requirement is left empty
# for this first package and filled in from the signed bundle afterwards.
sed -i '' -e "s|^DESKBAR_SIGN_IDENTITY=.*|DESKBAR_SIGN_IDENTITY=$IDENTITY|" \
          -e "s|^DESKBAR_SIGN_DESIGNATED_REQUIREMENT=.*|DESKBAR_SIGN_DESIGNATED_REQUIREMENT=|" "$CONFIG"

echo "Signing the app (macOS may ask to allow codesign to use the key: click 'Always Allow')..."
bash scripts/package.sh >/dev/null

REQUIREMENT="$(codesign -d -r- "$BUNDLE" 2>/dev/null | grep '^designated => ' || true)"
if [[ -z "$REQUIREMENT" ]]; then
  echo "ERROR: could not read the designated requirement from $BUNDLE" >&2
  exit 1
fi
sed -i '' -e "s|^DESKBAR_SIGN_DESIGNATED_REQUIREMENT=.*|DESKBAR_SIGN_DESIGNATED_REQUIREMENT=$REQUIREMENT|" "$CONFIG"

bash scripts/package.sh >/dev/null
echo
echo "Done. DeskBar is now signed with \"$CERT_NAME\"."
echo "Give DeskBar Accessibility permission one last time; it will now survive rebuilds."
