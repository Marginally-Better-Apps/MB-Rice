#!/bin/sh
# Build a device-signed Rice IPA with separate app and widget profiles.
#
# Usage: tools/build_signed.sh Rice.mobileprovision RiceWidgets.mobileprovision SIGNING_IDENTITY_SHA1
#
# The profiles are copied into Xcode's profile folders by UUID. Nothing is
# written into the repository except build/ and artifacts/, both ignored.
set -eu

if [ "$#" -ne 3 ]; then
	echo "usage: $0 Rice.mobileprovision RiceWidgets.mobileprovision SIGNING_IDENTITY_SHA1" >&2
	exit 64
fi

app_profile=$1
widget_profile=$2
identity=$3
root=$(cd "$(dirname "$0")/.." && pwd)
work="$root/build/signed"

python3 "$root/tools/check_widget_profiles.py" "$app_profile" "$widget_profile"

profile_value() {
	security cms -D -i "$1" | plutil -extract "$2" raw -o - -
}

app_uuid=$(profile_value "$app_profile" UUID)
widget_uuid=$(profile_value "$widget_profile" UUID)
team=$(profile_value "$app_profile" TeamIdentifier.0)

for dir in "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles"; do
	mkdir -p "$dir"
	cp "$app_profile" "$dir/$app_uuid.mobileprovision"
	cp "$widget_profile" "$dir/$widget_uuid.mobileprovision"
done

rm -rf "$work"
mkdir -p "$work"
# xcconfig cannot condition on target, so pick each target's profile by name.
cat >"$work/Signing.xcconfig" <<EOF
CODE_SIGN_STYLE = Manual
DEVELOPMENT_TEAM = $team
CODE_SIGN_IDENTITY = $identity
RICE_PROFILE_Rice = $app_uuid
RICE_PROFILE_RiceWidgets = $widget_uuid
PROVISIONING_PROFILE_SPECIFIER = \$(RICE_PROFILE_\$(TARGET_NAME))
EOF

cd "$root"
xcodegen generate
xcodebuild -project Rice.xcodeproj -scheme Rice -configuration Release \
	-sdk iphoneos -destination 'generic/platform=iOS' \
	-derivedDataPath "$work/DerivedData" -xcconfig "$work/Signing.xcconfig" \
	-archivePath "$work/Rice.xcarchive" archive

app="$work/Rice.xcarchive/Products/Applications/Rice.app"
codesign --verify --deep --strict "$app"

mkdir -p "$work/ipa/Payload" artifacts
cp -R "$app" "$work/ipa/Payload/"
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Info.plist")
build=$(plutil -extract CFBundleVersion raw -o - "$app/Info.plist")
ipa="$root/artifacts/Rice-$version-$build-signed.ipa"
rm -f "$ipa"
(cd "$work/ipa" && zip -qry "$ipa" Payload)
echo "$ipa"
