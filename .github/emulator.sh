#!/bin/bash
# Installs the APK on the emulator, goes through the three displays and fails on a crash.
set -ex
P=com.example.natupydemo
adb install NatuPy-Demo.apk
adb logcat -c
adb shell am start -W -n $P/.MainActivity
sleep 12
mkdir -p shots
adb exec-out screencap -p > shots/1-buste.png
tap() { # taps the centre of the first element showing this text
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null
  adb pull /sdcard/ui.xml ui.xml >/dev/null
  python3 - "$1" > xy <<'PY'
import re, sys
for n in re.findall(r'<node[^>]*>', open('ui.xml', encoding='utf-8').read()):
    if f'text="{sys.argv[1]}"' in n:
        a = list(map(int, re.findall(r'\d+', re.search(r'bounds="([^"]*)"', n)[1])))
        print((a[0] + a[2]) // 2, (a[1] + a[3]) // 2)
        break
else:
    sys.exit('not found: ' + sys.argv[1])
PY
  adb shell input tap $(cat xy)
  sleep 3
}
tap "Course" || true; tap "Immobile" || true
tap "Buste 3D" || true; tap "Buste 3D, carte des déplacements" || true
tap "Immobile" || true; tap "Course" || true
sleep 3
adb exec-out screencap -p > shots/2-carte.png
adb shell input swipe 300 500 700 500 300
sleep 2
adb exec-out screencap -p > shots/3-tourne.png
tap "Buste 3D, carte des déplacements" || true; tap "Les 19 points" || true
adb exec-out screencap -p > shots/4-points.png
adb shell pidof $P
adb logcat -d > shots/logcat.txt
! grep -E "FATAL EXCEPTION|shader:" shots/logcat.txt
