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
# The app's own lines, kept as they come: whatever happens, they are saved.
( adb logcat -s flutter:V > $O/flutter.txt 2>&1 ) &
adb shell am start -n $P/.MainActivity
sleep 1.2; shot opening
sleep 22; shot today
adb shell dumpsys alarm | grep -A6 "$P" | head -80 > $O/alarms.txt
sleep 22
adb shell dumpsys notification --noredact | grep -E "pkg=$P|android.title|android.text|importance" | head -40 > $O/notifications.txt
adb shell cmd statusbar expand-notifications; sleep 3; shot notifications
adb shell cmd statusbar collapse; sleep 1
sleep 17; shot reader-playing
adb shell cmd statusbar expand-notifications; sleep 4; shot player-shade
adb shell dumpsys media_session | grep -A25 -i taahad | head -60 > $O/media.txt
adb shell cmd statusbar collapse; sleep 3.5; shot reader-paused
# Swipe through pages while the app records its frame times.
for i in $(seq 1 60); do grep -q "CHECK swipe-now" $O/flutter.txt && break; sleep 1; done
for i in $(seq 1 14); do adb shell input swipe 250 1100 850 1100 120; sleep 2; done
for i in $(seq 1 6); do adb shell input swipe 850 1100 250 1100 90; sleep 0.3; done
sleep 2; shot reader-after-swipes
adb shell input swipe 250 1100 850 1100 2500 & S=$!; sleep 1.3; shot reader-mid-swipe; wait $S; sleep 2
for i in $(seq 1 220); do grep -q "CHECK raster" $O/flutter.txt && break; sleep 1; done
sleep 3; shot settings
adb shell input swipe 500 1800 500 300 300; sleep 1; adb shell input swipe 500 1800 500 300 300; sleep 2; shot settings-2
adb shell input swipe 500 1800 500 300 300; sleep 2; shot settings-3
adb shell am start -n $P/.WidgetPreviewActivity --ei y 0; sleep 4; shot widgets-1
adb shell am force-stop $P; adb shell am start -n $P/.WidgetPreviewActivity --ei y 760; sleep 4; shot widgets-2
for y in 1300 2050 2800; do adb shell am force-stop $P; adb shell am start -n $P/.WidgetPreviewActivity --ei y $y; sleep 4; shot widgets-ramadan-$y; done
adb shell cmd uimode night yes; adb shell am force-stop $P
adb shell am start -n $P/.WidgetPreviewActivity --ei y 0; sleep 4; shot widgets-1-dark
adb shell am force-stop $P; adb shell am start -n $P/.WidgetPreviewActivity --ei y 760; sleep 4; shot widgets-2-dark
# A test opened from another app, first with the app closed, then open.
adb shell cmd uimode night no; adb shell am force-stop $P
printf '%s' '{"app":"taahad","kind":"test","version":1,"id":"dev1","from":"Omar","at":"2026-12-24T10:00:00","intro":"Opened from a file","good":"g","more":"m","questions":[["nextVerse",78,1,5],["nextVerse",78,6,9]]}' > /tmp/taahad-test.json
# The app reads it through a content provider, as from any other app.
D=/data/data/$P/cache/share_plus
adb shell mkdir -p $D/share_plus; adb push /tmp/taahad-test.json $D/t.json
adb push /tmp/taahad-test.json $D/share_plus/t.json; adb shell chmod -R 777 $D
adb shell restorecon -R $D
U=content://$P.flutter.share_provider/cache/share_plus/t.json
adb shell cmd package query-activities -a android.intent.action.VIEW -d $U -t application/json | grep -E "name=.*taahad" > $O/open-file.txt
open_file() { adb shell am start -a android.intent.action.VIEW -d $1 -t application/json -n $P/.MainActivity >> $O/open-file.txt 2>&1; }
# First only a result (a plain page), then a test (the green cover).
printf '%s' '{"app":"taahad","kind":"test","version":1,"id":"dev2","from":"Omar","at":"2026-12-24T10:00:00","intro":"Opened from a file","reply":{"test":"x","by":"Omar","marks":[[78,1,1],[78,2,0],[78,3,1]]}}' > /tmp/r.json
adb push /tmp/r.json $D/r.json; adb push /tmp/r.json $D/share_plus/r.json; adb shell chmod -R 777 $D
( adb logcat > $O/full.txt 2>&1 ) &
open_file ${U%t.json}r.json; sleep 14; shot open-file-cold
adb shell input keyevent BACK; sleep 1; adb shell input keyevent HOME; sleep 2
open_file $U; sleep 1; shot open-file-warm-1; sleep 5; shot open-file-warm
adb shell dumpsys activity activities | grep -E "Hist.*taahad" >> $O/open-file.txt
adb logcat -d | grep -E "CHECK|FATAL|AndroidRuntime|flutter :|E/flutter|Could not schedule|taahad" | tail -900 > $O/log.txt
tail -c 400000 $O/full.txt > $O/end.txt; rm -f $O/full.txt
exit 0
