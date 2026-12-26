#!/bin/zsh
# Builds this fork and packs it into build/updates/ for a GitHub release:
# Tunotch.dmg and appcast.xml, the signed update feed installed copies read.
# Upload BOTH files to a release tagged v<version> and mark it as the latest,
# otherwise the in-app updater finds nothing. Usage: package-release.zsh [notes.md]
# The app is signed ad hoc and not notarized, so people who download
# it have to allow it once under System Settings > Privacy & Security.
set -eu
notes=${1:+${1:A}}
cd "${0:A:h:h}"

xcodebuild \
  -quiet \
  -project Tunotch.xcodeproj \
  -scheme Tunotch \
  -configuration Release \
  -derivedDataPath build/release \
  DEPLOYMENT_POSTPROCESSING=YES \
  STRIP_INSTALLED_PRODUCT=YES \
  COPY_PHASE_STRIP=NO \
  SWIFT_SERIALIZE_DEBUGGING_OPTIONS=NO \
  OTHER_SWIFT_FLAGS="\$(inherited) -file-prefix-map $PWD=." \
  OTHER_CFLAGS="\$(inherited) -ffile-prefix-map=$PWD=." \
  build

app=build/release/Build/Products/Release/Tunotch.app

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

ditto "$app" "$stage/Tunotch.app"
cp LICENSE "$stage/LICENSE.txt"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname "Tunotch" -srcfolder "$stage" -format UDZO build/Tunotch.dmg

# Updates are trusted by this signature alone, as the app has no Apple signing
# identity. The private key is in the login keychain under account "tunotch".
bin=build/release/SourcePackages/artifacts/sparkle/Sparkle/bin
info="$app/Contents/Info.plist"
version=$($buddy -c "Print :CFBundleShortVersionString" "$info")
if [[ "$("$bin/generate_keys" --account tunotch -p)" != "$($buddy -c "Print :SUPublicEDKey" "$info")" ]]; then
  print -u2 "The signing key in the keychain does not match SUPublicEDKey in the app."
  exit 1
fi
rm -rf build/updates
mkdir build/updates
cp build/Tunotch.dmg build/updates/
[[ -z "$notes" ]] || cp "$notes" build/updates/Tunotch.md
"$bin/generate_appcast" --account tunotch --embed-release-notes --maximum-deltas 0 \
  --download-url-prefix "https://github.com/Waynting/Tunotch/releases/download/v$version/" \
  build/updates
grep -q "sparkle:edSignature" build/updates/appcast.xml
# The app is inside the disk image now. Left here it would be listed in
# Launchpad and Spotlight as one more Tunotch.
rm -rf build/release/Build/Products/Release/Tunotch.app
print -- "Packed Tunotch $version into build/updates"
