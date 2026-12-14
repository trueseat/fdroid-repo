#!/usr/bin/env bash
# Add a vpnsmgr-rs release APK to this F-Droid repo and regenerate the
# signed index.
#
# Usage: scripts/add-release.sh <version>     e.g. scripts/add-release.sh 0.1.3
#
# Requirements: gh (authenticated; the source repo is private, so in CI
# this needs a token with read access to trueopenseat/vpnsmgr-rs stored
# as the VPNSMGR_RELEASE_TOKEN secret), fdroidserver, a JDK, apksigner.
# Signing: locally uses ~/keys/fdroid-repo.jks + password file; in CI
# uses FDROID_KEYSTORE_BASE64 / FDROID_KEYSTORE_PASSWORD / FDROID_KEY_ALIAS.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:?usage: add-release.sh <version>}"
APK="vpnsmgr-${VERSION}-android.apk"

if [ ! -f "repo/${APK}" ]; then
  gh release download "v${VERSION}" --repo trueopenseat/vpnsmgr-rs \
    -p "${APK}" -D repo
fi

# Materialise keystore + password into config for this run only.
cleanup() { git checkout -- config.yml 2>/dev/null || true; rm -f keystore.jks; }
trap cleanup EXIT
if [ -n "${FDROID_KEYSTORE_BASE64:-}" ]; then
  echo "$FDROID_KEYSTORE_BASE64" | base64 -d > keystore.jks
  PW="$FDROID_KEYSTORE_PASSWORD"
else
  cp ~/keys/fdroid-repo.jks keystore.jks
  PW="$(cat ~/keys/fdroid-repo-password.txt)"
fi
printf 'keystorepass: %s\nkeypass: %s\n' "$PW" "$PW" >> config.yml
chmod 600 config.yml keystore.jks

fdroid update
echo "Index regenerated. Commit repo/ and push; GitHub Pages serves it."
