#!/bin/bash
# Installs the APK on the emulator, opens each display and fails on a crash or an empty picture.
set -ex
P=com.example.natupydemo
adb install NatuPy-Demo.apk
adb logcat -c
mkdir -p shots
pip install --quiet --break-system-packages pillow
for display in 0 1 2; do
  adb shell am force-stop $P
  adb shell am start -n $P/.MainActivity --ei display $display
  sleep 15
  adb exec-out screencap -p > shots/$display-a.png
  adb shell input swipe 300 600 800 600 300
  sleep 3
  adb exec-out screencap -p > shots/$display-b.png
  adb shell pidof $P
  python3 .github/check_shots.py $display
done
adb logcat -d > shots/logcat.txt
! grep -E "FATAL EXCEPTION|shader:" shots/logcat.txt
