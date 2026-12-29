#!/bin/bash
# Pasang APK dalam emulator dan semak app sedia menerima Screen Mirroring.
set -euo pipefail
APK=$1; PKG=my.skrinshare
PATH=$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH
mkdir -p out
trap 'timeout 20 adb logcat -d > out/logcat.txt || true; timeout 20 adb emu kill || true' EXIT
export ANDROID_AVD_HOME=$PWD/out/avd
mkdir -p "$ANDROID_AVD_HOME"

echo no | avdmanager create avd -f -n uji -k "system-images;android-35;google_apis;x86_64" -d pixel_6 > /dev/null
emulator -avd uji -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect > out/emulator.txt 2>&1 &
EMU=$!
for _ in $(seq 120); do
  kill -0 $EMU 2>/dev/null || { cat out/emulator.txt; exit 1; }
  [ "$(timeout 5 adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
  sleep 2
done
[ "$(timeout 5 adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ]
echo "Emulator sedia"

timeout 120 adb install -g "$APK"
timeout 60 adb shell am start -W -n $PKG/io.github.jqssun.airplay.MainActivity
adb forward tcp:17000 tcp:7000
for _ in $(seq 30); do
  curl -sf -m 3 http://127.0.0.1:17000/info -o out/info.plist && break
  sleep 2
done
python3 - <<'P'
import plistlib
info = plistlib.load(open('out/info.plist', 'rb'))
print({k: v for k, v in info.items() if not isinstance(v, bytes)})
assert info['name'] == 'SkrinShare', info['name']
assert info['displays'], 'tiada paparan untuk mirroring'
P
sleep 3
adb exec-out screencap -p > out/utama.png
adb shell dumpsys servicediscovery > out/mdns.txt || true
grep -m1 -E 'SkrinShare.*_airplay|_airplay.*SkrinShare' out/mdns.txt

# Tetapan: buka tab, skrol ke bawah
SIZE=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); W=${SIZE%x*}; H=${SIZE#*x}
adb shell input tap $((W * 5 / 6)) $((H * 95 / 100)); sleep 2
adb exec-out screencap -p > out/tetapan.png
for _ in 1 2 3 4 5; do adb shell input swipe $((W / 2)) $((H * 3 / 4)) $((W / 2)) $((H / 5)) 200; done; sleep 1
adb exec-out screencap -p > out/tetapan-bawah.png

# Mod gelap
adb shell cmd uimode night yes; sleep 1
adb shell input tap $((W / 6)) $((H * 95 / 100)); sleep 2
adb exec-out screencap -p > out/gelap.png
curl -sf -m 5 http://127.0.0.1:17000/info > /dev/null
if adb logcat -d | grep -E "FATAL EXCEPTION|Fatal signal"; then echo "App crash"; exit 1; fi
echo LULUS
