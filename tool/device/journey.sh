#!/usr/bin/env bash
# Runs integration_test/journey_test.dart on the emulator and takes a
# picture whenever the test asks for one.
O=device-out; mkdir -p $O; P=com.ahmadrob.taahad
adb shell settings put global hide_error_dialogs 1
adb shell settings put secure show_ime_with_hard_keyboard 0
( while true; do adb shell pm grant $P android.permission.POST_NOTIFICATIONS; adb shell appops set $P SCHEDULE_EXACT_ALARM allow; sleep 2; done >/dev/null 2>&1 ) &
G=$!
flutter test --reporter expanded integration_test/journey_test.dart -d emulator-5554 2>&1 | tee $O/journey.txt | while read -r line; do
  case "$line" in
    # With the notifications pulled down.
    *"SHOT 40d-notice"*) adb shell cmd statusbar expand-notifications < /dev/null; sleep 1.2; adb exec-out screencap -p < /dev/null > "$O/j-40d-notice.png"; adb shell cmd statusbar collapse < /dev/null;;
    # Android's own window over the app: a picture, then back.
    *"SHOT 41c-pin"*) adb exec-out screencap -p < /dev/null > "$O/j-41c-pin.png"; adb shell input keyevent BACK < /dev/null;;
    *"SHOT "*) n=${line##*SHOT }; adb exec-out screencap -p < /dev/null > "$O/j-${n//[^a-zA-Z0-9-]/}.png";;
  esac
done
kill $G 2>/dev/null
adb logcat -d | grep -E "FATAL|lowmemory|has died|AndroidRuntime|tombstone" | tail -30 > $O/log.txt
grep -E "JOURNEY (RESULT|LIST)" $O/journey.txt
exit 0
