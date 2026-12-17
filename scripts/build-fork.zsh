#!/bin/zsh
# Builds this fork. The project is set to "Sign to Run Locally", so no Apple
# developer account is needed.
#
#   scripts/build-fork.zsh          build into ./build
#   scripts/build-fork.zsh --run    build, then launch the app
#
# An ad-hoc signature changes on every build, so macOS asks again for the
# Automation and Keychain permissions after each rebuild. To avoid that, open
# Notchly.xcodeproj in Xcode and pick your own team under Signing & Capabilities.
set -eu
cd "${0:A:h:h}"

xcodebuild \
  -project Notchly.xcodeproj \
  -scheme Notchly \
  -configuration Debug \
  -derivedDataPath build \
  build

app="build/Build/Products/Debug/Tunotch.app"
print -- "Built $app"

if [[ "${1:-}" == "--run" ]]; then
  open "$app"
fi
