#!/bin/zsh
# Builds this fork. The project is set to "Sign to Run Locally", so no Apple
# developer account is needed.
#
#   scripts/build-fork.zsh          build, to check that it compiles
#   scripts/build-fork.zsh --run    build, then launch the app
#
# macOS lists every Tunotch.app it finds in Launchpad and Spotlight, next to
# the installed one, and unregistering a copy that still exists does not take
# it off the list. So the built app is deleted again unless --run keeps it;
# that copy stays listed until the next build without --run.
#
# An ad-hoc signature changes on every build, so macOS asks again for the
# Automation permission after each rebuild. To avoid that, open
# Tunotch.xcodeproj in Xcode and pick your own team under Signing & Capabilities.
set -eu
cd "${0:A:h:h}"

xcodebuild \
  -project Tunotch.xcodeproj \
  -scheme Tunotch \
  -configuration Debug \
  -derivedDataPath build \
  build

if [[ "${1:-}" == "--run" ]]; then
  print -- "Built build/Build/Products/Debug/Tunotch.app"
  open build/Build/Products/Debug/Tunotch.app
else
  rm -rf build/Build/Products/Debug/Tunotch.app
  print -- "Build succeeded. The app was removed again; use --run to keep and launch it."
fi
