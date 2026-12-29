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

# Tanya /info melalui RTSP, sama seperti iPhone sebelum mula mirroring.
info() {
  timeout 60 python3 - <<'P'
import plistlib, socket, time
def ask():
    with socket.create_connection(('127.0.0.1', 17000), 5) as s:
        s.settimeout(5)
        s.sendall(b'GET /info RTSP/1.0\r\nCSeq: 1\r\nUser-Agent: AirPlay/800.1\r\n\r\n')
        data = b''
        while b'\r\n\r\n' not in data:
            part = s.recv(4096)
            if not part: raise OSError('sambungan ditutup')
            data += part
        head, body = data.split(b'\r\n\r\n', 1)
        lines = head.decode().split('\r\n')
        assert ' 200 ' in lines[0], lines[0]
        size = next(int(l.split(':')[1]) for l in lines if l.lower().startswith('content-length'))
        while len(body) < size: body += s.recv(4096)
        return plistlib.loads(body)
for attempt in range(15):
    try: info = ask(); break
    except OSError as e: error = e; time.sleep(2)
else: raise SystemExit(f'tiada jawapan: {error}')
print({k: v for k, v in info.items() if not isinstance(v, bytes)})
assert info['name'] == 'SkrinShare', info['name']
assert info['displays'], 'tiada paparan untuk mirroring'
P
}
shot() { timeout 20 adb exec-out screencap -p > "out/$1.png"; }
# Tekan elemen mengikut teksnya
tap() {
  timeout 40 adb shell uiautomator dump /sdcard/ui.xml > /dev/null
  timeout 10 adb exec-out cat /sdcard/ui.xml > out/ui.xml
  read -r X Y < <(python3 - "$1" <<'P'
import re, sys, xml.etree.ElementTree as E
for n in E.parse('out/ui.xml').iter('node'):
    if n.get('text') == sys.argv[1]:
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds'))); print((a + c) // 2, (b + d) // 2); break
else: sys.exit(f'teks {sys.argv[1]!r} tiada pada skrin')
P
  )
  timeout 10 adb shell input tap "$X" "$Y"; sleep 2
}

info
for _ in $(seq 15); do
  timeout 20 adb logcat -d -s NsdServiceManager > out/mdns.txt
  grep -q '_airplay._tcp registered: SkrinShare' out/mdns.txt && break; sleep 2
done
grep 'registered: ' out/mdns.txt
shot utama
tap Tetapan; shot tetapan
for _ in 1 2 3 4 5 6; do timeout 10 adb shell input swipe 500 1600 500 400 200; done; sleep 1
shot tetapan-bawah
timeout 10 adb shell cmd uimode night yes; sleep 2
tap Skrin; shot gelap
tap Henti; shot henti
tap Mula; info
if grep -E "FATAL EXCEPTION|Fatal signal" <(timeout 20 adb logcat -d); then echo "App crash"; exit 1; fi
echo LULUS
