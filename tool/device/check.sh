#!/usr/bin/env bash
# Runs on the emulator in CI: notifications, widgets and a few screens.
P=com.ahmadrob.taahad
O=device-out; mkdir -p $O
shot() { adb exec-out screencap -p > "$O/$1.png"; }
adb root; sleep 5; adb wait-for-device
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell pm grant $P android.permission.POST_NOTIFICATIONS
adb shell appops set $P SCHEDULE_EXACT_ALARM allow
adb shell settings put global hide_error_dialogs 1
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS
adb shell am force-stop com.google.android.apps.nexuslauncher
adb logcat -c
adb shell am start -n $P/.MainActivity
sleep 1.2; shot opening
sleep 22; shot today
adb shell dumpsys alarm | grep -A6 "$P" | head -80 > $O/alarms.txt
sleep 22
adb shell dumpsys notification --noredact | grep -E "pkg=$P|android.title|android.text|importance" | head -40 > $O/notifications.txt
adb shell cmd statusbar expand-notifications; sleep 3; shot notifications
adb shell cmd statusbar collapse; sleep 1
sleep 17; shot reader-playing
sleep 8; shot reader-paused
# Swipe through pages while the app records its frame times.
for i in $(seq 1 60); do adb logcat -d | grep -q "CHECK swipe-now" && break; sleep 1; done
for i in $(seq 1 14); do adb shell input swipe 250 1100 850 1100 120; sleep 1; done
for i in $(seq 1 6); do adb shell input swipe 850 1100 250 1100 90; sleep 0.3; done
sleep 2; shot reader-after-swipes
for i in $(seq 1 60); do adb logcat -d | grep -q "CHECK raster" && break; sleep 1; done
sleep 3; shot settings
adb shell input swipe 500 1800 500 300 300; sleep 1; adb shell input swipe 500 1800 500 300 300; sleep 2; shot settings-2
adb shell input swipe 500 1800 500 300 300; sleep 2; shot settings-3
adb shell am start -n $P/.WidgetPreviewActivity --ei y 0; sleep 4; shot widgets-1
adb shell am force-stop $P; adb shell am start -n $P/.WidgetPreviewActivity --ei y 760; sleep 4; shot widgets-2
adb shell cmd uimode night yes; adb shell am force-stop $P
adb shell am start -n $P/.WidgetPreviewActivity --ei y 0; sleep 4; shot widgets-1-dark
adb shell am force-stop $P; adb shell am start -n $P/.WidgetPreviewActivity --ei y 760; sleep 4; shot widgets-2-dark
# A test opened from another app, first with the app closed, then open.
adb shell cmd uimode night no; adb shell am force-stop $P
printf '%s' '{"app":"taahad","kind":"test","version":1,"id":"dev1","from":"Omar","at":"2026-12-24T10:00:00","intro":"Opened from a file","good":"g","more":"m","questions":[["nextVerse",78,1,5],["nextVerse",78,6,9]]}' > /tmp/taahad-test.json
adb push /tmp/taahad-test.json /sdcard/Download/taahad-test.json
adb shell content call --method scan_volume --uri content://media --arg external_primary
sleep 3
ID=$(adb shell "content query --uri content://media/external/file --projection _id --where \"_display_name='taahad-test.json'\"" | grep -oE '_id=[0-9]+' | head -1 | cut -d= -f2)
echo "file id: $ID" > $O/open-file.txt
open_file() { adb shell am start -a android.intent.action.VIEW -d content://media/external/file/$ID -t application/json --grant-read-uri-permission -n $P/.MainActivity >> $O/open-file.txt 2>&1; }
adb shell cmd package query-activities -a android.intent.action.VIEW -d content://media/external/file/$ID -t application/json | grep -E "taahad|name=" >> $O/open-file.txt
open_file; sleep 14; shot open-file-cold
adb shell input keyevent BACK; sleep 1; adb shell input keyevent HOME; sleep 2
open_file; sleep 5; shot open-file-warm
adb shell dumpsys activity activities | grep -E "Hist.*taahad" >> $O/open-file.txt
adb logcat -d | grep -E "CHECK|FATAL|AndroidRuntime|flutter :|E/flutter|Could not schedule|taahad" | tail -200 > $O/log.txt
exit 0
