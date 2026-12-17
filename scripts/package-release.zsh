#!/bin/zsh
# Builds this fork and packs it into build/Notchly-Spotify.dmg for a GitHub
# release. The app is signed ad hoc and not notarized, so people who download
# it have to allow it once under System Settings > Privacy & Security.
set -eu
cd "${0:A:h:h}"

xcodebuild \
  -quiet \
  -project Notchly.xcodeproj \
  -scheme Notchly \
  -configuration Release \
  -derivedDataPath build/release \
  DEPLOYMENT_POSTPROCESSING=YES \
  STRIP_INSTALLED_PRODUCT=YES \
  COPY_PHASE_STRIP=NO \
  SWIFT_SERIALIZE_DEBUGGING_OPTIONS=NO \
  OTHER_SWIFT_FLAGS="\$(inherited) -file-prefix-map $PWD=." \
  OTHER_CFLAGS="\$(inherited) -ffile-prefix-map=$PWD=." \
  build

app=build/release/Build/Products/Release/Notchly.app

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# With the hardened runtime, an ad-hoc signed app may not load its own ad-hoc
# signed frameworks and crashes at launch. Debug builds are exempt; for this
# build the app needs an extra entitlement. It also must not be debuggable.
entitlements="$stage/entitlements.plist"
codesign -d --entitlements - --xml "$app" > "$entitlements" 2>/dev/null
buddy=/usr/libexec/PlistBuddy
$buddy -c "Delete :com.apple.security.get-task-allow" "$entitlements" 2>/dev/null || true
$buddy -c "Add :com.apple.security.cs.disable-library-validation bool true" "$entitlements"
codesign --force --sign - --options runtime --entitlements "$entitlements" "$app"
rm "$entitlements"
codesign --verify --deep --strict "$app"
if grep -rqF "$HOME" "$app"; then
  print -u2 "The build contains paths from your home folder:"
  grep -rlF "$HOME" "$app" >&2
  exit 1
fi

ditto "$app" "$stage/Notchly.app"
cp LICENSE "$stage/LICENSE.txt"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname "Notchly Spotify" -srcfolder "$stage" -format UDZO build/Notchly-Spotify.dmg
print -- "Packed build/Notchly-Spotify.dmg"
