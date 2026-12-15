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

  echo "== scan"
  adb shell "$H scan" > build/scan.txt 2>&1
  echo "scan lines: $(grep -c '^A' build/scan.txt)"
  grep '^A' build/scan.txt | awk -F'\t' '$4=="0"' | head -5
  grep -E '^A	(com.android.egg|com.android.settings)	' build/scan.txt
  tail -1 build/scan.txt
  echo "== security probes"
  adb shell "echo @@XQ@@; settings get secure enabled_accessibility_services 2>/dev/null; echo @@XQ@@; settings get secure enabled_notification_listeners 2>/dev/null; echo @@XQ@@; settings get secure enabled_input_methods 2>/dev/null; echo @@XQ@@; settings get secure always_on_vpn_app 2>/dev/null; echo @@XQ@@; cmd role get-role-holders --user 0 android.app.role.SMS 2>/dev/null; echo @@XQ@@; cmd appops query-op --user 0 GET_USAGE_STATS allow 2>/dev/null; echo @@XQ@@; cmd appops query-op --user 0 SYSTEM_ALERT_WINDOW allow 2>/dev/null; echo @@XQ@@; cmd appops query-op --user 0 REQUEST_INSTALL_PACKAGES allow 2>/dev/null; echo @@XQ@@; dumpsys device_policy 2>/dev/null | head -40"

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

  echo "== program functions on the device"
  if [ -f build/testspy.apk ]; then
    NO_COLOR=1 pwsh -NoProfile -NonInteractive -File tests/ps-integration.ps1 2>&1 | sed 's/\x1b\[[0-9;]*m//g'
  else
    echo "test app missing"
  fi
}

run 2>&1 | tee "$OUT"
exit 0
