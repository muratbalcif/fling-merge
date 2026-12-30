#!/bin/sh
# The bot that plays the game by itself and records it. Debug builds only.
#   tools/phone_bot.sh build          debug APK with the bot (never for Google Play)
#   tools/phone_bot.sh install        install it; then on the phone: Settings > Bot: play and record
#   tools/phone_bot.sh log            the bot's last messages from the phone
#   tools/phone_bot.sh clip <n> [n…]  record clips on this Mac instead -> build/clips/<n>.mp4
# Clip numbers go through the modes, themes and levels (bot/phone_bot.gd plan_for).
set -eu
cd "$(dirname "$0")/.."
APK=build/android/FlingMerge-phonebot.apk
ADB=${ADB:-$(command -v adb || echo "$HOME/Library/Android/sdk/platform-tools/adb")}
case "${1:-}" in
build)
	sh plugins/phonebot/android/build_plugin.sh
	mkdir -p build/android
	BACKUP=$(mktemp); cp export_presets.cfg "$BACKUP"
	trap 'cp "$BACKUP" export_presets.cfg; rm -f "$BACKUP"' EXIT
	sed -i '' 's/^exclude_filter="bot\/\*, /exclude_filter="/; s/^gradle_build\/export_format=1/gradle_build\/export_format=0/; s/^package\/unique_name="com.mzgstudio.flingmerge"/package\/unique_name="com.mzgstudio.flingmerge.bot"/; s/^package\/name="Fling Merge"/package\/name="Fling Merge Bot"/' export_presets.cfg  # with res://bot, as APK, installed next to the store version
	godot --headless --path . --export-debug "Android" "$APK"
	ls -la "$APK"
	;;
install) "$ADB" install -r "$APK" ;;
log) "$ADB" logcat -d -s godot | grep '\[BOT\]' | tail -n 20 ;;
clip)
	shift
	[ $# -gt 0 ] || { echo "which clip number?"; exit 1; }
	[ ! -e override.cfg ] || { echo "override.cfg exists; move it away first"; exit 1; }
	mkdir -p build/clips
	trap 'rm -f override.cfg' EXIT
	printf '[display]\nwindow/size/window_width_override=1080\nwindow/size/window_height_override=1920\n' > override.cfg
	for n in "$@"; do
		case "$n" in *[!0-9]*|'') echo "not a clip number: $n"; exit 1 ;; esac
		godot --path . --fixed-fps 60 --quit-after 3600 --write-movie "build/clips/$n.avi" -- "--bot-clip=$n"
		ffmpeg -v error -y -i "build/clips/$n.avi" -c:v libx264 -crf 20 -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "build/clips/$n.mp4"
		rm -f "build/clips/$n.avi"
		echo "build/clips/$n.mp4"
	done
	;;
*) sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
