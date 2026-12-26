#!/usr/bin/env bash
# How long each touch holds the app up. Nothing else runs meanwhile.
P=com.ahmadrob.taahad
O=device-out; mkdir -p $O
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell pm grant $P android.permission.POST_NOTIFICATIONS
adb shell settings put global hide_error_dialogs 1
sleep 20
adb logcat -c
( adb logcat -s flutter:V > $O/flutter.txt 2>&1 ) &
adb shell am start -n $P/.MainActivity
n=0
for i in $(seq 1 400); do
  grep -q "CHECK lag end" $O/flutter.txt && break
  if [ $((i % 25)) = 0 ]; then n=$((n+1)); adb exec-out screencap -p > $O/lag-$n.png; fi
  sleep 1
done
exit 0
