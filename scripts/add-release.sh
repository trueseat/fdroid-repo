#!/usr/bin/env bash
# Add a release APK to this F-Droid repo and regenerate the signed index.
#
# Usage:
#   scripts/add-release.sh <version>            # vpnsmgr-rs (legacy form)
#   scripts/add-release.sh vpnsmgr <version>    e.g. add-release.sh vpnsmgr 0.1.3
#   scripts/add-release.sh rustyhome <version>  e.g. add-release.sh rustyhome 0.2.0
#   scripts/add-release.sh softether <version>  e.g. add-release.sh softether 5.2.5192 (official SoftEtherVPN/SoftEtherVPN arm64 APK, tag has no v prefix)
#   scripts/add-release.sh opencast <version>   e.g. add-release.sh opencast 1.2.2
#   scripts/add-release.sh oldbuddy <version>   e.g. add-release.sh oldbuddy 2.9.1.1 (put the APK in repo/ first: the source repo is private)
#   scripts/add-release.sh openipcam <version>  e.g. add-release.sh openipcam 0.1.2 (put the signed APK in repo/ first)
#
# Requirements: gh (authenticated; the source repos are private, so in CI
# this needs a token with read access stored as a secret, e.g.
# VPNSMGR_RELEASE_TOKEN), fdroidserver (override binary with $FDROID),
# a JDK, apksigner.
# Signing: locally uses ~/keys/fdroid-repo.jks + password file; in CI
# uses FDROID_KEYSTORE_BASE64 / FDROID_KEYSTORE_PASSWORD / FDROID_KEY_ALIAS.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "$#" -eq 1 ]; then
  APP="vpnsmgr"
  VERSION="$1"
elif [ "$#" -eq 2 ]; then
  APP="$1"
  VERSION="$2"
else
  echo "usage: add-release.sh [vpnsmgr|rustyhome|rustyfeed|softether|opencast|oldbuddy|openipcam] <version>" >&2
  exit 2
fi

case "$APP" in
  vpnsmgr)
    APK="vpnsmgr-${VERSION}-android.apk"
    SOURCE_REPO="trueopenseat/vpnsmgr-rs"
    ;;
  rustyhome)
    APK="rustyhome-${VERSION}-arm64-v8a.apk"
    SOURCE_REPO="trueseat/rustyhome"
    ;;
  rustyfeed)
    APK="rustyfeed-${VERSION}.apk"
    SOURCE_REPO="trueseat/rustyfeed"
    ;;
  softether)
    APK="softether-vpnclient-android-${VERSION}-arm64-v8a.apk"
    SOURCE_REPO="SoftEtherVPN/SoftEtherVPN"
    TAG="${VERSION}"
    ;;
  opencast)
    APK="opencast-receiver-${VERSION}.apk"
    SOURCE_REPO="trueseat/openchromecast"
    ;;
  oldbuddy)
    APK="old-buddy-${VERSION}-arm64-v8a.apk"
    SOURCE_REPO="trueseat/old-buddy"
    ;;
  openipcam)
    APK="open-ipcam-${VERSION}.apk"
    SOURCE_REPO="trueseat/open-ipcam"
    ;;
  *)
    echo "unknown app: $APP (expected vpnsmgr, rustyhome, rustyfeed, softether, opencast, oldbuddy or openipcam)" >&2
    exit 2
    ;;
esac

if [ ! -f "repo/${APK}" ]; then
  gh release download "${TAG:-v${VERSION}}" --repo "$SOURCE_REPO" \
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

"${FDROID:-fdroid}" update

# On a fresh checkout fdroid deletes localized icons that its own index still names; put those back.
git ls-files --deleted -z -- 'repo/*/icon_*.png' | xargs -0 -r git checkout --
echo "Index regenerated. Commit repo/ and push; GitHub Pages serves it."
