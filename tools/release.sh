#!/bin/bash
# Release exports. Real AdMob app IDs are read from the gitignored
# config/monetization.production.cfg and written into project.godot only while exporting
# (a backup is restored on exit, so they never reach git).
#   tools/release.sh ios       -> Xcode archive + upload to App Store Connect
#   tools/release.sh android   -> signed AAB (needs the keystore env vars below)
set -euo pipefail
cd "$(dirname "$0")/.."
PROD=config/monetization.production.cfg
[ -f "$PROD" ] || { echo "missing $PROD"; exit 1; }
id() { grep "^$1=" "$PROD" | cut -d'"' -f2; }
IOS_APP=$(id ios_app_id); AND_APP=$(id android_app_id)
[[ "$IOS_APP" == ca-app-pub-*~* && "$AND_APP" == ca-app-pub-*~* ]] || { echo "app ids missing in $PROD"; exit 1; }
git diff --quiet project.godot || { echo "project.godot has uncommitted changes; commit them first"; exit 1; }
ROOT=$PWD; trap 'git -C "$ROOT" checkout -q project.godot' EXIT  # also drops anything Godot re-saved during export
python3 - "$IOS_APP" "$AND_APP" <<'PY'
import sys
p = "project.godot"; s = open(p).read()
if "[admob]\n" not in s:  # Godot drops the section when it has no saved values
    s += "\n[admob]\n"
s = s.replace("[admob]\n", '[admob]\n\ngeneral/ios/app_id="%s"\ngeneral/android/app_id="%s"\n' % (sys.argv[1], sys.argv[2]), 1)
open(p, "w").write(s)
PY

case "${1:-}" in
ios)
	OUT=build/ios_release
	rm -rf "$OUT" && mkdir -p "$OUT"
	godot --headless --path . --export-release "iOS" "$OUT/FlingMerge.ipa" || true  # its own ipa step may fail; the Xcode project is what we need
	grep -q "$IOS_APP" "$OUT/FlingMerge/FlingMerge-Info.plist" || { echo "real AdMob app id not in Info.plist"; exit 1; }
	cd "$OUT"
	xcodebuild -project FlingMerge.xcodeproj -scheme FlingMerge -configuration Release \
		-destination 'generic/platform=iOS' -archivePath FlingMerge.xcarchive \
		-allowProvisioningUpdates DEVELOPMENT_TEAM=4GJ9A7QFDT CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" archive
	cat > ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>${DEST:-upload}</string>
<key>teamID</key><string>4GJ9A7QFDT</string>
<key>signingStyle</key><string>automatic</string>
</dict></plist>
PLIST
	xcodebuild -exportArchive -archivePath FlingMerge.xcarchive -exportOptionsPlist ExportOptions.plist \
		-exportPath export -allowProvisioningUpdates
	;;
android)
	: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?set GODOT_ANDROID_KEYSTORE_RELEASE_PATH (your .jks)}"
	: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?set GODOT_ANDROID_KEYSTORE_RELEASE_USER (key alias)}"
	: "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?set GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD}"
	if [ ! -f android/.build_version ]; then  # Gradle build template, same as Editor > Install Android Build Template
		V=$(godot --version | cut -d. -f1-4)
		mkdir -p android/build
		unzip -q -o "$HOME/Library/Application Support/Godot/export_templates/$V/android_source.zip" -d android/build
		printf '%s' "$V" > android/.build_version
		touch android/build/.gdignore
	fi
	mkdir -p build/android
	godot --headless --path . --export-release "Android" build/android/FlingMerge.aab
	ls -la build/android/FlingMerge.aab
	;;
*) echo "usage: tools/release.sh ios|android"; exit 1 ;;
esac
