#!/usr/bin/env bash
# Tests, builds and signs "Upfront.app" in build.noindex/.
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
bin_dir="$(swift build -c release --show-bin-path)"

out=build.noindex
app="$out/Upfront.app"
mkdir -p "$out"
touch "$out/.metadata_never_index"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp "$bin_dir/Upfront" "$app/Contents/MacOS/Upfront"
cp scripts/Info.plist "$app/Contents/Info.plist"
# App icon: rebuild with scripts/make-icons after changing design/icon.svg.
cp scripts/icons/Assets.car scripts/icons/AppIcon.icns "$app/Contents/Resources/"
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD 2>/dev/null || echo 1)" "$app/Contents/Info.plist"

# Sparkle: ditto keeps the framework's symlinks. The app is not sandboxed, so it needs no XPC services.
fw="$app/Contents/Frameworks/Sparkle.framework"
ditto "$bin_dir/Sparkle.framework" "$fw"
rm -rf "$fw/XPCServices" "$fw/Versions/B/XPCServices"
# The release binary's only rpath is @loader_path (Contents/MacOS), which does not reach Contents/Frameworks.
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/Upfront"

default_identity=$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)
identity="${CODESIGN_IDENTITY:-${default_identity:--}}"
if [[ $identity == "-" ]]; then
  sign=(codesign --force --sign -)
else
  sign=(codesign --force --options runtime --timestamp --sign "$identity")
fi
# Inside out, without --deep: Sparkle's helpers come with ad hoc signatures, and the app needs one identity throughout.
for code in "$fw/Versions/B/Autoupdate" "$fw/Versions/B/Updater.app" "$fw" "$app"; do
  "${sign[@]}" "$code"
done
codesign --verify --deep --strict "$app"

if [[ $install == 1 ]]; then
  pkill -x Upfront || true
  rm -rf "/Applications/Upfront.app"
  ditto "$app" "/Applications/Upfront.app"
  rm -rf "$app"
  open "/Applications/Upfront.app"
  echo "Installed and started /Applications/Upfront.app"
else
  echo "Built $app"
fi
