#!/bin/bash
# Installs the APK on the emulator, opens each display and fails on a crash or an empty picture.
set -e
P=com.example.natupydemo
pip install --quiet --break-system-packages pillow
mkdir -p shots
adb install NatuPy-Demo.apk
adb shell settings put global hide_error_dialogs 1
sleep 30 # let the phone finish starting
adb logcat -c
for display in 0 1 2 3; do
  adb shell am force-stop $P
  adb shell am start -n $P/.MainActivity --ei display $display
  ok=
  for try in $(seq 1 12); do # the emulator draws in software and can take long to start
    sleep 6
    # The phone's own launcher may hang on this slow machine; its alert would hide the picture.
    focus=$(adb shell dumpsys window | grep mCurrentFocus || true)
    if [[ "$focus" == *"Not Responding: "* ]]; then
      echo "CHECK alert: $focus"
      if [[ "$focus" == *"$P"* ]]; then exit 1; fi
      adb shell am force-stop com.google.android.apps.nexuslauncher
      sleep 3
    fi
    adb exec-out screencap -p > shots/$display-a.png
    sleep 1
    adb exec-out screencap -p > shots/$display-b.png
    if python3 .github/check_shots.py $display; then ok=1; break; fi
  done
  if [ -z "$ok" ]; then
    adb shell dumpsys window | grep -E "mCurrentFocus|mFocusedApp" || true
adb logcat -d | grep -E "AndroidRuntime: |GLThread|shader:|F DEBUG|Fatal signal|has died|ANR in|lowmemorykiller" | head -70
    exit 1
  fi
  adb shell pidof $P
done
adb logcat -d > shots/logcat.txt
! grep -E "FATAL EXCEPTION|shader:" shots/logcat.txt
