#!/bin/bash
# Builds a small split app and packs it the ways app stores do: XAPK with a data file, APKS with bundletool folders, and APKM.
# Usage: build-testsplit.sh <android.jar> <build-tools folder> <new output folder>
set -e
JAR="$1"; BT="$2"; P=com.xq55.testsplit; W=$(mktemp -d)
mkdir -p "$3"; OUT=$(cd "$3" && pwd)
keytool -genkeypair -keystore "$W/k.jks" -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 3650 -dname CN=XQ55Test >/dev/null 2>&1
make_apk() { # name, manifest attributes, application attributes, abi
  mkdir -p "$W/$1"
  echo "<manifest xmlns:android=\"http://schemas.android.com/apk/res/android\" package=\"$P\" $2><uses-sdk android:minSdkVersion=\"26\" android:targetSdkVersion=\"34\" /><application android:hasCode=\"false\" $3/></manifest>" > "$W/$1/AndroidManifest.xml"
  "$BT/aapt2" link -o "$W/$1/u.apk" -I "$JAR" --manifest "$W/$1/AndroidManifest.xml" --version-code 1 --version-name 1.0
  if [ -n "$4" ]; then mkdir -p "$W/$1/lib/$4"; echo test > "$W/$1/lib/$4/libxq55.so"; (cd "$W/$1" && zip -q u.apk "lib/$4/libxq55.so"); fi
  "$BT/zipalign" -f 4 "$W/$1/u.apk" "$W/$1/a.apk"
  "$BT/apksigner" sign --ks "$W/k.jks" --ks-pass pass:android --out "$W/$1.apk" "$W/$1/a.apk"
}
make_apk base "" "android:label=\"XQ55 Split\"" ""
make_apk split_config.x86_64 "split=\"config.x86_64\"" "" x86_64
make_apk split_config.arm64_v8a "split=\"config.arm64_v8a\"" "" arm64-v8a
# XAPK: the main file has the package name, and a data file is included
X="$W/xapk"; mkdir -p "$X/Android/obb/$P"
cp "$W/base.apk" "$X/$P.apk"; cp "$W/split_config.x86_64.apk" "$X/config.x86_64.apk"; cp "$W/split_config.arm64_v8a.apk" "$X/config.arm64_v8a.apk"
echo data > "$X/Android/obb/$P/main.1.$P.obb"; echo "{\"package_name\":\"$P\"}" > "$X/manifest.json"
# APKS as bundletool writes it
B="$W/apks"; mkdir -p "$B/splits" "$B/standalones"
cp "$W/base.apk" "$B/splits/base-master.apk"; cp "$W/base.apk" "$B/splits/base-master_2.apk"
cp "$W/split_config.x86_64.apk" "$B/splits/base-x86_64.apk"; cp "$W/split_config.x86_64.apk" "$B/splits/base-x86_64_2.apk"
cp "$W/split_config.arm64_v8a.apk" "$B/splits/base-arm64_v8a.apk"
cp "$W/base.apk" "$B/standalones/standalone-x86_64.apk"; echo x > "$B/toc.pb"
M="$W/apkm"; mkdir -p "$M"; cp "$W/base.apk" "$W/split_config.x86_64.apk" "$W/split_config.arm64_v8a.apk" "$M/"; echo '{}' > "$M/info.json"
(cd "$X" && zip -qr "$OUT/test.xapk" .); (cd "$B" && zip -qr "$OUT/test.apks" .); (cd "$M" && zip -qr "$OUT/test.apkm" .)
echo 'not a zip file' > "$OUT/broken.apkm"
ls -la "$OUT"
