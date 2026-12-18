#!/usr/bin/env bash
# Gala Engine recipe: build an unsigned device IPA. Gala's Mac signer applies
# the installed Rice and Rice Widgets profiles to the app and extension.
set -euo pipefail

: "${GALA_BUILD_DIR:?Gala Engine sets this}"
: "${GALA_ARTIFACT_DIR:?Gala Engine sets this}"

xcodebuild -project Rice.xcodeproj -scheme Rice -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$GALA_BUILD_DIR/DerivedData" -packageCachePath "$GALA_BUILD_DIR/SwiftPM" CODE_SIGNING_ALLOWED=NO build

work="$(mktemp -d "$GALA_BUILD_DIR/ipa.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/Payload" "$GALA_ARTIFACT_DIR"
cp -R "$GALA_BUILD_DIR/DerivedData/Build/Products/Release-iphoneos/Rice.app" "$work/Payload/"
(cd "$work" && zip -qry "$GALA_ARTIFACT_DIR/Rice-unsigned.ipa" Payload)
