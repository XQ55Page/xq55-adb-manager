A=$1; O=qs-$A.txt; exec > >(tee $O) 2>&1
sh() { echo "\$ $*"; adb shell "$@" 2>&1 | head -${N:-12}; }
adb wait-for-device; adb unroot; sleep 3; adb wait-for-device; sh id
sh getprop ro.build.version.release; sh getprop ro.build.type
Q="cmd package query-services --brief --user 0 -a android.service.quicksettings.action.QS_TILE"
N=40 sh $Q
C=$(adb shell $Q | tr -d '\r ' | grep / | head -1); echo "component $C"
sh pm disable-user --user 0 $C; sh pm disable --user 0 $C; sh pm hide --user 0 $C
echo "still listed: $(adb shell $Q | grep -c -F "$C")"
sh pm enable --user 0 $C
sh settings get secure sysui_qs_tiles
L="cmd overlay lookup --user 0 com.android.systemui com.android.systemui:string/quick_settings_tiles_stock"
sh $L; sh cmd overlay fabricate --target com.android.systemui --name t com.android.systemui:string/quick_settings_tiles_stock 0x03 wifi
adb push qs.jar /data/local/tmp/ >/dev/null
N=40 sh CLASSPATH=/data/local/tmp/qs.jar app_process /system/bin Qs internet,bt
sleep 3; sh $L; N=8 sh "cmd overlay list | grep -A9 systemui | grep -i xq55"; N=30 sh "logcat -d | grep -iE 'idmap|overlay' | grep -iE 'xq55|polic|fail|systemui' | tail -15"
N=30 sh "dumpsys overlay | grep -A14 xq55"
sh "settings put secure sysui_qs_tiles internet,bt"; sleep 2; sh settings get secure sysui_qs_tiles
P=$(adb shell $Q | tr -d '\r ' | grep / | head -1); sh cmd statusbar add-tile $P; sleep 2; sh settings get secure sysui_qs_tiles; sh cmd statusbar remove-tile $P; sleep 2; sh settings get secure sysui_qs_tiles
adb shell cmd statusbar expand-settings; sleep 4; adb exec-out screencap -p > qs-$A.png
exit 0
