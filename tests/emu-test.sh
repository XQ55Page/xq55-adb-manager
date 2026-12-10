#!/bin/bash
# Tests the helper on a running emulator. Always exits 0; results go to build/test-api<API>.txt
API="$1"
OUT="build/test-api$API.txt"
mkdir -p build
H="CLASSPATH=/data/local/tmp/xq55-helper.jar app_process /system/bin xq55.Helper"

run() {
  echo "== API $API"
  echo "sdk: $(adb shell getprop ro.build.version.sdk) release: $(adb shell getprop ro.build.version.release) type: $(adb shell getprop ro.build.type)"
  echo "shell id: $(adb shell id)"
  adb push build/xq55-helper.jar /data/local/tmp/xq55-helper.jar

  echo "== version"
  adb shell "$H version" 2>&1

  echo "== list"
  adb shell "$H list" > build/list.txt 2>&1
  echo "lines: $(wc -l < build/list.txt)"
  grep -c '^P' build/list.txt | sed 's/^/packages: /'
  head -5 build/list.txt
  tail -1 build/list.txt

  echo "== icons"
  adb shell "$H icons 40 /data/local/tmp/xq55icons" 2>&1 | tail -3
  echo "png files: $(adb shell 'ls /data/local/tmp/xq55icons | wc -l')"

  PKG=""
  for c in com.android.egg com.android.dreams.basic com.android.dreams.phototable com.android.wallpaper.livepicker com.android.calendar com.android.deskclock com.google.android.deskclock com.android.printspooler; do
    if grep -q "^P	$c	.*	1	1	" build/list.txt; then PKG="$c"; break; fi
  done
  echo "== test package: $PKG"
  if [ -n "$PKG" ]; then
    echo "-- pm uninstall -k --user 0"
    adb shell pm uninstall -k --user 0 "$PKG" 2>&1
    echo "installed after pm: $(adb shell pm list packages --user 0 "$PKG" | grep -c "package:$PKG$")"
    adb shell cmd package install-existing --user 0 "$PKG" 2>&1

    echo "-- helper uninstall"
    adb shell "$H uninstall $PKG" 2>&1
    echo "installed after helper: $(adb shell pm list packages --user 0 "$PKG" | grep -c "package:$PKG$")"

    echo "-- cmd install-existing"
    adb shell cmd package install-existing --user 0 "$PKG" 2>&1
    echo "installed after restore: $(adb shell pm list packages --user 0 "$PKG" | grep -c "package:$PKG$")"

    echo "-- helper uninstall again then helper reinstall"
    adb shell "$H uninstall $PKG" 2>&1
    adb shell "$H reinstall $PKG" 2>&1
    echo "installed after helper reinstall: $(adb shell pm list packages --user 0 "$PKG" | grep -c "package:$PKG$")"

    echo "-- disable / enable"
    adb shell pm disable-user --user 0 "$PKG" 2>&1
    adb shell pm enable --user 0 "$PKG" 2>&1
  fi
}

run 2>&1 | tee "$OUT"
exit 0
