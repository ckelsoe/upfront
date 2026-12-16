#!/usr/bin/env bash
# Tests, builds and signs "Keepaway.app" in build.noindex/.
#   scripts/bundle.sh            leave the app in build.noindex/ for checks
#   scripts/bundle.sh --install  replace the copy in /Applications, start it, delete the build .app (one app icon)
# CODESIGN_IDENTITY picks the signing identity. The default is the Developer ID on this Mac: a stable
# signature keeps the Accessibility permission across rebuilds. Ad hoc signing ("-") loses it each time.
set -euo pipefail

cd "$(dirname "$0")/.."
# xcode-select points to the Command Line Tools; swift test needs Xcode's testing frameworks.
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

install=0
for arg in "$@"; do
  case "$arg" in
    --install) install=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 64 ;;
  esac
done

swift test
swift build -c release
bin="$(swift build -c release --show-bin-path)/Keepaway"

out=build.noindex
app="$out/Keepaway.app"
mkdir -p "$out"
touch "$out/.metadata_never_index"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Keepaway"
cp scripts/Info.plist "$app/Contents/Info.plist"
# App icon: rebuild with scripts/make-icons after changing design/icon.svg.
cp scripts/icons/Assets.car scripts/icons/AppIcon.icns "$app/Contents/Resources/"
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD 2>/dev/null || echo 1)" "$app/Contents/Info.plist"

default_identity=$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)
identity="${CODESIGN_IDENTITY:-${default_identity:--}}"
if [[ $identity == "-" ]]; then
  codesign --force --sign - "$app"
else
  codesign --force --options runtime --timestamp --sign "$identity" "$app"
fi
codesign --verify --strict "$app"

if [[ $install == 1 ]]; then
  pkill -x Keepaway || true
  rm -rf "/Applications/Keepaway.app"
  ditto "$app" "/Applications/Keepaway.app"
  rm -rf "$app"
  open "/Applications/Keepaway.app"
  echo "Installed and started /Applications/Keepaway.app"
else
  echo "Built $app"
fi
