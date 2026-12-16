#!/usr/bin/env bash
# Publishes a GitHub release of the version in scripts/Info.plist (tag v<version>):
# tests, builds and signs, notarizes and staples the app, then uploads a zip with release-notes/v<version>.md.
#   scripts/release.sh
# NOTARY_PROFILE names the notarytool keychain profile (default cfm-notary).
# Run it from a clean main that is pushed: the tag goes on the commit GitHub has.
set -euo pipefail

cd "$(dirname "$0")/.."
profile="${NOTARY_PROFILE:-cfm-notary}"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' scripts/Info.plist)
tag="v$version"
notes="release-notes/$tag.md"

[[ -f $notes ]] || { echo "Write $notes first." >&2; exit 1; }
[[ -z "$(git status --porcelain)" ]] || { echo "Commit your changes first." >&2; exit 1; }
[[ "$(git rev-parse HEAD)" == "$(git rev-parse '@{upstream}')" ]] || { echo "Push main first." >&2; exit 1; }
if gh release view "$tag" >/dev/null 2>&1; then
  echo "$tag is already released. Raise CFBundleShortVersionString in scripts/Info.plist." >&2
  exit 1
fi

scripts/bundle.sh
app="build.noindex/Keepaway.app"
zip="build.noindex/Keepaway-$version.zip"

ditto -c -k --keepParent "$app" "$zip"
result=$(xcrun notarytool submit "$zip" --keychain-profile "$profile" --wait --timeout 30m --output-format json)
# notarytool exits 0 for a rejected submission too, so check the status.
if [[ "$(plutil -extract status raw -o - - <<<"$result")" != Accepted ]]; then
  echo "$result" >&2
  xcrun notarytool log "$(plutil -extract id raw -o - - <<<"$result")" --keychain-profile "$profile" >&2 || true
  exit 1
fi
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"
rm "$zip"
ditto -c -k --keepParent "$app" "$zip"

gh release create "$tag" "$zip" --target "$(git rev-parse HEAD)" --title "Keepaway $version" --notes-file "$notes"
rm -rf "$app"  # one app icon: the build copy does not stay
echo "Released $tag"
