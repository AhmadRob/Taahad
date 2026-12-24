#!/usr/bin/env bash
# Runs integration_test/journey_test.dart on the emulator and takes a
# picture whenever the test asks for one.
O=device-out; mkdir -p $O; P=com.ahmadrob.taahad
adb shell settings put global hide_error_dialogs 1
adb shell settings put secure show_ime_with_hard_keyboard 0
( while true; do adb shell pm grant $P android.permission.POST_NOTIFICATIONS; adb shell appops set $P SCHEDULE_EXACT_ALARM allow; sleep 2; done >/dev/null 2>&1 ) &
G=$!
adb logcat -c
( adb logcat -v raw -s flutter | while read -r line; do case "$line" in SHOT*) n=${line#SHOT }; adb exec-out screencap -p < /dev/null > "$O/j-${n//[^a-zA-Z0-9-]/}.png";; esac; done ) &
S=$!
flutter test integration_test/journey_test.dart -d emulator-5554 > $O/journey.txt 2>&1; code=$?
kill $G $S 2>/dev/null
grep -E "JOURNEY (RESULT|LIST|PROBLEM)" $O/journey.txt | head -60
tail -5 $O/journey.txt
echo "$code" > $O/journey-exit.txt
exit 0
