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
# The four displays, then a loose printed top, a short one and a dress.
for scene in "0 0" "1 0" "2 0" "3 0" "0 13" "0 19" "0 14"; do
  read -r display top <<< "$scene"
  name=$display-$top
  adb shell am force-stop $P
  adb shell am start -n $P/.MainActivity --ei display $display --ei top $top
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
    adb exec-out screencap -p > shots/$name-a.png
    sleep 1
    adb exec-out screencap -p > shots/$name-b.png
    if python3 .github/check_shots.py $display $top; then ok=1; break; fi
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
