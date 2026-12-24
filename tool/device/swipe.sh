#!/usr/bin/env bash
P=com.ahmadrob.taahad
O=device-out; mkdir -p $O
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n $P/.MainActivity
for i in $(seq 1 160); do adb logcat -d | grep -q "BENCH done" && break; sleep 5; done
adb logcat -d | grep -E "BENCH|FATAL" > $O/log.txt
