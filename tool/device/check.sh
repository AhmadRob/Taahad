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
adb logcat -d | grep -E "CHECK|FATAL|AndroidRuntime|flutter :|E/flutter|Could not schedule|taahad" | tail -200 > $O/log.txt
exit 0
