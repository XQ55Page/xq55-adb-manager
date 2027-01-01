# Runs the program's own functions against a real Android emulator (CI only, PowerShell 7 on Linux).
# The functions are taken unchanged from app/XQ55_ADB_Manager.ps1; only the Windows UI parts are replaced by stubs.
param([string]$Root = (Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference = 'Continue'
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') {
  if ($Ok) { $script:Pass++; Write-Host "PASS  $Name" } else { $script:Fail++; Write-Host "FAIL  $Name  $Info" }
}

# ---------- take functions and data from the program ----------
$src = Get-Content "$Root/app/XQ55_ADB_Manager.ps1" -Raw
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tk, [ref]$er)
$fn = @('Test-PackageName', 'Invoke-Helper', 'Init-Helper', 'Get-BackupDir', 'Test-PcBackup', 'Save-Backup', 'Move-NewBackup', 'Restore-FromPc',
  'Get-XqRule', 'Get-SafetyRank', 'Get-AppExplain', 'Get-Safety', 'Add-AppRow', 'Add-PcOnlyRows', 'Load-Apps', 'Get-SelectedPackages',
  'Get-HistoryFile', 'Add-OpHistory', 'Get-LastOperation', 'Undo-LastOperation', 'Invoke-OnSelected', 'Get-AppPermissions',
  'Get-PkgSet', 'Get-ComponentPkgs', 'Get-ScanFindings', 'Compare-Version', 'Test-Installed',
  'ConvertTo-DevicePath', 'Format-Size', 'Get-RemoteDir', 'Get-InstalledApkItems', 'Invoke-PullItems', 'Test-WritablePlace', 'Get-FileIconName', 'Get-OemHint', 'Write-Fail',
  'Invoke-Adb', 'Get-AdbKind', 'New-StoppedResult', 'Stop-Op', 'Set-Progress', 'Update-OpBar', 'Show-Hung', 'Complete-Op', 'Remove-Partial',
  'Select-Splits', 'Copy-ZipEntry', 'Expand-Bundle', 'Remove-BundleTemp', 'Get-BundleError', 'Install-Files', 'Install-Dropped', 'Test-SameDevice', 'Test-LinkLost', 'Show-Lost',
  'Get-ProcessOwner', 'ConvertTo-Running', 'Read-Running', 'Set-Running', 'Format-Ram')
$vars = @('TypeSystem', 'TypeUser', 'StEnabled', 'StDisabled', 'StRemoved', 'Protected', 'BkDevice', 'BkPc', 'BkBoth',
  'CommunitySafe', 'SafeWarn', 'SafeNo', 'SafeXq', 'XqApproved', 'SafetyMap', 'SafetyDesc', 'SafetyWhy', 'safetyFile', 'XqStrict', 'SpyPkg', 'SpyCert', 'spyFile',
  'KnownStores', 'PermAr', 'WatchPerms', 'ScanLevelText', 'PermNames', 'FilePlaces', 'AppsPlace', 'FileKindText', 'ActDisable', 'ActEnable', 'ActUninstall', 'ActRestore', 'ActForceStop', 'ActClear',
  'OpBar', 'OpCancel', 'OpCancelAt', 'OpAborted', 'OpHung', 'OpLost', 'LinkError', 'OpGrace', 'Closing', 'InstallRx', 'AbiRx')
$parts = New-Object System.Collections.Generic.List[string]
foreach ($st in $ast.EndBlock.Statements) {
  if ($st -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $fn -contains $st.Name) { $parts.Add($st.Extent.Text); continue }
  if ($st -is [System.Management.Automation.Language.AssignmentStatementAst]) {
    $left = $st.Left.Extent.Text -replace '^\$(script:)?', ''
    if ($vars -contains $left) { $parts.Add($st.Extent.Text) }
    continue
  }
  if ($st -is [System.Management.Automation.Language.IfStatementAst] -and ($st.Extent.Text -match '^if \(Test-Path \$(safetyFile|spyFile)\)')) { $parts.Add($st.Extent.Text) }
}
$code = ($parts -join "`n").Replace("'assets\", "'assets/").Replace('$PSScriptRoot', "'$Root/app'").Replace('[System.Windows.Forms.Application]::DoEvents()', '(Invoke-Tick)')
$missing = @($fn | Where-Object { $code -notmatch "function $([regex]::Escape($_))\b" })
Check 'all tested functions found in the program' ($missing.Count -eq 0) ($missing -join ', ')
. ([scriptblock]::Create($code))

# ---------- stand-ins for the Windows parts ----------
$script:Log = New-Object System.Collections.Generic.List[string]
function Write-Log([string]$Text) { $script:Log.Add($Text); Write-Host "      log: $Text" }
# stands for the window messages handled while a command runs; a test can press the stop button from it
$script:Tick = $null
function Invoke-Tick { if ($script:Tick) { & $script:Tick } }
function Set-Busy([bool]$Busy, [string]$Title = '') {
  if ($Busy) { $script:OpCancel = $false; $script:OpAborted = $false; $script:OpHung = $false; $script:OpLost = $false; $script:OpTitle = $Title }
  $script:Busy = $Busy
}
function Apply-Filter { }
function Render-Grid { }
function Load-Icons { }
function Update-Count { }
function Show-Info([string]$Text, [string]$Icon = '') { Write-Host "      info: $Text" }
function Ask-YesNo([string]$Text) { return $true }
function Confirm-Risky($Pkgs, [string]$Title, [string]$Shot) { return $true }
function Test-DeviceReady { return $true }
$Table = New-Object System.Data.DataTable
foreach ($c in 'Label', 'Package', 'Type', 'Safety', 'State', 'Backup') { [void]$Table.Columns.Add($c, [string]) }
[void]$Table.Columns.Add('Ram', [int64]); $Table.Columns['Ram'].DefaultValue = [int64]0; [void]$Table.Columns.Add('Idle', [bool]); $Table.Columns['Idle'].DefaultValue = $false
[void]$Table.Columns.Add('Sel', [bool]); $Table.Columns['Sel'].SetOrdinal(0)
$Table.PrimaryKey = @($Table.Columns['Package'])
$BackupRoot = '/tmp/xq55-test/backups'; $HistoryDir = '/tmp/xq55-test/history'
Remove-Item /tmp/xq55-test -Recurse -Force -ErrorAction SilentlyContinue
$script:Adb = 'adb'
$script:Serial = ((adb devices | Select-String '^(\S+)\s+device$' | Select-Object -First 1).Matches[0].Groups[1].Value)
$script:SerialState = 'device'
$script:DeviceKey = ((adb shell getprop ro.serialno) -join '').Trim() -replace '[^A-Za-z0-9._-]', '_'
$script:Sdk = [int](adb shell getprop ro.build.version.sdk).Trim()
$script:HelperLocal = "$Root/build/xq55-helper.jar"; $script:HelperRemote = '/data/local/tmp/xq55-helper.jar'
$script:DangerUnlocked = $false
Write-Host "device $($script:Serial) sdk $($script:Sdk)"

function Select-Only([string[]]$Pkgs) {
  foreach ($r in $Table.Rows) { $r['Sel'] = ($Pkgs -contains [string]$r['Package']) }
}
function Row([string]$Pkg) { return $Table.Rows.Find($Pkg) }
function Installed([string]$Pkg) { return [bool]((adb shell pm list packages --user 0 $Pkg) -match "^package:$([regex]::Escape($Pkg))$") }
function Enabled([string]$Pkg) { return -not [bool]((adb shell pm list packages -d --user 0 $Pkg) -match "^package:$([regex]::Escape($Pkg))$") }

# ---------- version compare ----------
Check 'Compare-Version 1.31 > 1.30' ((Compare-Version '1.31' '1.30') -gt 0)
Check 'Compare-Version 1.4 < 1.31' ((Compare-Version '1.4' '1.31') -lt 0)
Check 'Compare-Version 2.0 = 2.0' ((Compare-Version '2.0' '2.0') -eq 0)

# ---------- spy-like test app ----------
$T = 'com.xq55.testspy'
adb install -r -g "$Root/build/testspy.apk" | Write-Host
# Android 13+ blocks accessibility for sideloaded apps unless restricted settings are allowed
adb shell appops set $T ACCESS_RESTRICTED_SETTINGS allow | Out-Null
adb shell settings put secure enabled_accessibility_services "$T/$T.Acc" | Out-Null
adb shell settings put secure accessibility_enabled 1 | Out-Null
adb shell cmd notification allow_listener "$T/$T.Nls" | Out-Null
adb shell appops set --user 0 $T GET_USAGE_STATS allow | Out-Null

Write-Host ('      probe accessibility: ' + (adb shell settings get secure enabled_accessibility_services))
Write-Host ('      probe listeners: ' + (adb shell settings get secure enabled_notification_listeners))
Write-Host ('      probe usage: ' + ((adb shell cmd appops query-op --user 0 GET_USAGE_STATS allow) -join ' / '))
Write-Host ('      probe usage get: ' + ((adb shell appops get $T GET_USAGE_STATS) -join ' / '))

# ---------- helper and app list ----------
Init-Helper
Check 'helper starts on the device' $script:HelperReady
Load-Apps
Check 'app list loaded' ($Table.Rows.Count -gt 100) "rows=$($Table.Rows.Count)"
$r = Row $T
Check 'test app listed as user app with its label' ($r -and $r['Type'] -eq $TypeUser -and $r['Label'] -eq 'System Service') "$($r.ItemArray -join '|')"
$r = Row 'com.android.settings'
Check 'Settings listed as system app' ($r -and $r['Type'] -eq $TypeSystem)
Check 'safety: android is danger' ((Get-Safety 'android') -eq $SafeNo)
Check 'safety: community safe com.android.egg is caution' ((Get-Safety 'com.android.egg') -eq $SafeWarn -and $CommunitySafe.Contains('com.android.egg'))
Check 'safety: com.google.android.tag is caution' ((Get-Safety 'com.google.android.tag') -eq $SafeWarn)
# manufacturer error messages
$script:Maker = 'Xiaomi'
Check 'oem: xiaomi security settings hint' ((Get-OemHint 'java.lang.SecurityException: grantRuntimePermission: Neither user 2000 nor current process has android.permission.GRANT_RUNTIME_PERMISSIONS') -match 'إعدادات الأمان')
Check 'oem: xiaomi install via usb hint' ((Get-OemHint 'Failure [INSTALL_FAILED_USER_RESTRICTED: Install canceled by user]') -match 'التثبيت عبر USB')
$script:Maker = 'OPPO'
Check 'oem: oppo permission monitoring hint' ((Get-OemHint 'java.lang.SecurityException: Permission denial') -match 'مراقبة الأذونات')
$script:Maker = 'Google'
Check 'oem: protected package explained on any maker' ((Get-OemHint 'java.lang.SecurityException: Cannot disable a protected package: com.x') -match 'تحمي')
Check 'oem: no hint for a normal failure' ((Get-OemHint 'Failure [DELETE_FAILED_INTERNAL_ERROR]') -eq '')
$script:Maker = ''
Check 'safety: grilservice is danger' ((Get-Safety 'com.google.android.grilservice') -eq $SafeNo)
Check 'XQ55 approved list loaded' ($XqApproved.Count -eq 94) "n=$($XqApproved.Count)"
Check 'safety: YouTube is XQ55 approved' ((Get-Safety 'com.google.android.youtube') -eq $SafeXq)
Check 'safety: unlisted Samsung voice is XQ55 approved' ((Get-Safety 'com.samsung.SMT.lang_fr_fr_f00') -eq $SafeXq)
Check 'safety: approved list never beats danger' ((Get-Safety 'android') -eq $SafeNo)
$ex = Get-AppExplain 'com.google.android.tag' 'Tags' $SafeWarn
Check 'explanation shows the XQ55 review line' ($ex -match 'مراجعة XQ55')

# ---------- suspicious apps check ----------
# Android may clear the setting for a test service it does not bind, so it is set again right before the scan
adb shell settings put secure enabled_accessibility_services "$T/$T.Acc" | Out-Null
Write-Host ('      accessibility before scan: ' + (adb shell settings get secure enabled_accessibility_services))
Write-Host ('      usage before scan: ' + ((adb shell cmd appops query-op --user 0 GET_USAGE_STATS allow) -join ' / '))
$res = @(Get-ScanFindings)
Write-Host "      findings: $($res.Count)"
foreach ($x in $res) { Write-Host ("      [{0}] {1} {2} :: {3}" -f $x.Level, $x.Label, $x.Package, ($x.Why -replace "`r`n", ' | ')) }
$spy = @($res | Where-Object { $_.Package -eq $T })
Check 'scan flags the test app as high' ($spy.Count -eq 1 -and $spy[0].Level -eq 3)
Check 'scan sees accessibility service' ($spy.Count -eq 1 -and $spy[0].Why -match 'إمكانية الوصول')
Check 'scan sees notification access' ($spy.Count -eq 1 -and $spy[0].Why -match 'إشعاراتك')
Check 'scan sees hidden app' ($spy.Count -eq 1 -and $spy[0].Why -match 'مخفي')
Check 'scan sees monitoring permissions' ($spy.Count -eq 1 -and $spy[0].Why -match 'صلاحيات مراقبة')
Check 'scan sees usage access' ($spy.Count -eq 1 -and $spy[0].Why -match 'التطبيقات التي تستخدمها')
$sysHigh = @($res | Where-Object { $_.Package -ne $T -and $_.Level -ge 2 })
Check 'no false alarms on a clean system' ($sysHigh.Count -eq 0) (($sysHigh | ForEach-Object { $_.Package }) -join ', ')
# a package from the known stalkerware list, matched by name
$known = @($SpyPkg.Keys)[0]
Check 'known stalkerware list loaded' ($SpyPkg.Count -gt 500 -and $SpyCert.Count -gt 400) "pkgs=$($SpyPkg.Count) certs=$($SpyCert.Count)"

# ---------- permissions ----------
$perms = Get-AppPermissions $T
$mic = @($perms | Where-Object { $_.Perm -eq 'android.permission.RECORD_AUDIO' })
Check 'permissions read: microphone granted' ($mic.Count -eq 1 -and $mic[0].Granted) "count=$($perms.Count)"
Check 'permission names in Arabic' ($mic.Count -eq 1 -and $mic[0].Name -eq 'الميكروفون')
Write-Host ('      revoke: ' + ((adb shell pm revoke --user 0 $T android.permission.RECORD_AUDIO 2>&1) -join ' / '))
Write-Host ('      dumpsys after revoke: ' + (((adb shell dumpsys package $T) | Select-String 'RECORD_AUDIO') -join ' / '))
# the permission service can take a moment to record the change on some Android versions
# on API 34 dumpsys leaves the line out for a while after a revoke; the time it took is written in the report
$clock = [Diagnostics.Stopwatch]::StartNew()
while ($clock.Elapsed.TotalSeconds -lt 60) {
  $perms2 = Get-AppPermissions $T
  $mic = @($perms2 | Where-Object { $_.Perm -eq 'android.permission.RECORD_AUDIO' })
  if ($mic.Count -eq 1 -and -not $mic[0].Granted) { break }
  Start-Sleep -Milliseconds 500
}
Write-Host "      seen after $([math]::Round($clock.Elapsed.TotalSeconds, 1)) s, entries now: $(((adb shell dumpsys package $T) | Select-String 'RECORD_AUDIO') -join ' / ')"
Check 'permission revoke is seen' ($mic.Count -eq 1 -and -not $mic[0].Granted)
adb shell pm grant --user 0 $T android.permission.RECORD_AUDIO | Out-Null

# ---------- delete a user app, backup, undo ----------
adb shell settings put secure enabled_accessibility_services '""' | Out-Null
Load-Apps
Select-Only @($T)
Invoke-OnSelected -Title 'حذف' -Action $ActUninstall -BlockProtected
Check 'user app deleted' (-not (Installed $T))
Check 'backup APK saved on the PC' (Test-PcBackup $T)
Check 'user app data kept on the device' ([bool]((adb shell pm list packages -u --user 0 $T) -match "package:$T"))
Load-Apps
Check 'backup column shows the PC copy only' ((Row $T)['Backup'] -eq $BkPc) "$((Row $T)['Backup'])"
$op = Get-LastOperation
Check 'operation recorded for undo' ($op -and @($op.Items).Count -eq 1 -and $op.Items[0][3] -eq $T)
Write-Host ('      install-existing on user app: ' + ((adb shell cmd package install-existing --user 0 $T 2>&1) -join ' / '))
adb shell pm uninstall -k --user 0 $T | Out-Null
Undo-LastOperation
Check 'undo brings the user app back' (Installed $T)
Check 'undo marked as done' ($null -eq (Get-LastOperation))

# ---------- system app: disable, enable, delete, restore ----------
$S = 'com.android.egg'
if (-not (Installed $S)) { adb shell cmd package install-existing --user 0 $S | Out-Null }
Load-Apps
Select-Only @($S)
Invoke-OnSelected -Title 'تعطيل' -Action $ActDisable -BlockProtected
Check 'system app disabled' (-not (Enabled $S))
Check 'table shows disabled' ((Row $S)['State'] -eq $StDisabled)
Select-Only @($S)
Invoke-OnSelected -Title 'تفعيل' -Action $ActEnable
Check 'system app enabled again' (Enabled $S)
Select-Only @($S)
Invoke-OnSelected -Title 'حذف' -Action $ActUninstall -BlockProtected
Check 'system app deleted for the user' (-not (Installed $S))
Check 'table shows removed with device copy' ((Row $S)['State'] -eq $StRemoved -and (Row $S)['Backup'] -eq $BkDevice)
Select-Only @($S)
Invoke-OnSelected -Title 'استعادة' -Action $ActRestore
Check 'system app restored' (Installed $S)

Select-Only @($S)
Invoke-OnSelected -Title 'حذف' -Action $ActUninstall -BlockProtected
Select-Only @($S)
Invoke-OnSelected -Title 'تفعيل' -Action $ActEnable
Check 'enable on a removed app restores it' (Installed $S)

# ---------- danger lock and protected packages ----------
Select-Only @('com.android.systemui')
$before = Installed 'com.android.systemui'
Invoke-OnSelected -Title 'حذف' -Action $ActUninstall -BlockProtected
Check 'protected package never deleted' ($before -and (Installed 'com.android.systemui'))
$dz = @($Table.Rows | Where-Object { $_['Safety'] -eq $SafeNo -and $Protected -notcontains $_['Package'] -and $_['State'] -eq $StEnabled } | Select-Object -First 1)
if ($dz.Count) {
  $dp = [string]$dz[0]['Package']
  Select-Only @($dp)
  Invoke-OnSelected -Title 'تعطيل' -Action $ActDisable -BlockProtected
  Check "locked danger app not disabled ($dp)" (Enabled $dp)
}

# ---------- clear data, force stop ----------
Select-Only @($T)
Invoke-OnSelected -Title 'إيقاف إجباري' -Action $ActForceStop
Check 'force stop logged as success' (@($script:Log | Where-Object { $_ -match 'أُوقف' }).Count -gt 0)
Select-Only @($T)
Invoke-OnSelected -Title 'مسح البيانات' -Action $ActClear -BlockProtected
Check 'clear data succeeded' (@($script:Log | Where-Object { $_ -match 'مُسحت بياناته' }).Count -gt 0)

# ---------- invalid package name is refused ----------
[void]$Table.Rows.Add($true, 'bad', 'bad;reboot', $TypeUser, '', $StEnabled, '')
Select-Only @('bad;reboot')
Invoke-OnSelected -Title 'تعطيل' -Action $ActDisable -BlockProtected
Check 'unsafe package name refused' (@($script:Log | Where-Object { $_ -match 'اسم حزمة غير صالح' }).Count -gt 0)

# ---------- device files ----------
$D = '/sdcard/XQ55 Test/'
adb shell ("rm -rf " + (ConvertTo-DevicePath $D) + "; mkdir -p " + (ConvertTo-DevicePath $D)) | Out-Null
adb shell ("echo XQ55 > " + (ConvertTo-DevicePath ($D + 'نغمة 1.mp3'))) | Out-Null
adb shell ("echo quote > " + (ConvertTo-DevicePath ($D + "it's.txt"))) | Out-Null
adb shell ("mkdir -p " + (ConvertTo-DevicePath ($D + 'Sub Folder')) + "; echo in > " + (ConvertTo-DevicePath ($D + 'Sub Folder/a.txt'))) | Out-Null
$ls = Get-RemoteDir $D
Write-Host ('      listing: ' + (($ls.Items | ForEach-Object { "$($_.Kind):$($_.Name):$($_.Size)" }) -join ' / '))
Check 'folder with a space listed' ($ls.Error -eq '' -and $ls.Items.Count -eq 3) "err=$($ls.Error) n=$($ls.Items.Count)"
Check 'Arabic file name read correctly' (@($ls.Items | Where-Object { $_.Name -eq 'نغمة 1.mp3' -and $_.Kind -eq 'file' -and $_.Size -eq 5 }).Count -eq 1)
Check 'file name with a quote read correctly' (@($ls.Items | Where-Object { $_.Name -eq "it's.txt" }).Count -eq 1)
Check 'folders listed first' ($ls.Items[0].Kind -eq 'dir' -and $ls.Items[0].Name -eq 'Sub Folder')
Check 'ringtone gets music icon' ((Get-FileIconName ($ls.Items | Where-Object { $_.Name -eq 'نغمة 1.mp3' })) -eq 'music')
$fonts = Get-RemoteDir '/system/fonts'
Check 'system fonts listed' (@($fonts.Items | Where-Object { $_.Name -match '\.(ttf|otf|ttc)$' }).Count -gt 10) "n=$($fonts.Items.Count) err=$($fonts.Error)"
$aud = Get-RemoteDir '/system/media/audio/'
Write-Host ('      system audio: ' + (($aud.Items | ForEach-Object { $_.Name }) -join ', ') + ' ' + $aud.Error)
$sd = Get-RemoteDir '/sdcard/'
Check 'internal storage listed' (@($sd.Items | Where-Object { $_.Name -eq 'Download' }).Count -eq 1) "err=$($sd.Error)"
$dt = Get-RemoteDir '/data/'
Check 'protected folder gives a clear message' ($dt.Items.Count -eq 0 -and $dt.Error -match 'صلاحية') "err=$($dt.Error)"
$nf = Get-RemoteDir ($D + "it's.txt")
Check 'a file is not opened as a folder' ($nf.Error -eq 'notdir')
$apps = Get-InstalledApkItems
Check 'installed apps listed with APK paths' (@($apps.Items | Where-Object { $_.Package -eq $T -and $_.Kind -eq 'app' -and $_.Path -match 'base\.apk$' }).Count -eq 1)
Check 'system apps marked as system' (@($apps.Items | Where-Object { $_.Package -eq 'com.android.settings' -and $_.Kind -eq 'sysapp' }).Count -eq 1)
Check 'writable place rules' ((Test-WritablePlace '/sdcard/Download/') -and -not (Test-WritablePlace '/system/fonts/'))
$P = '/tmp/xq55-test/pull'; New-Item -ItemType Directory -Path $P -Force | Out-Null
$pick = @($ls.Items | Where-Object { $_.Name -eq 'نغمة 1.mp3' -or $_.Name -eq 'Sub Folder' -or $_.Name -eq "it's.txt" })
$pick += @($fonts.Items | Where-Object { $_.Name -match '\.ttf$' } | Select-Object -First 1)
$pick += @($apps.Items | Where-Object { $_.Package -eq $T })
$res = Invoke-PullItems $pick $P
Write-Host ('      pulled: ' + ((Get-ChildItem -Recurse $P | ForEach-Object { $_.FullName.Substring($P.Length) }) -join ', '))
Check 'pull reports all succeeded' ($res[0] -eq 5 -and $res[1] -eq 0) "ok=$($res[0]) fail=$($res[1])"
Check 'Arabic file pulled' (Test-Path "$P/نغمة 1.mp3")
Check 'file with quote pulled' (Test-Path "$P/it's.txt")
Check 'folder pulled with its content' (Test-Path "$P/Sub Folder/a.txt")
Check 'font pulled' (@(Get-ChildItem $P -Filter '*.ttf').Count -eq 1)
Check 'app pulled as APK' (Test-Path "$P/$T.apk")
$up = "$P/رفع تجربة.txt"; Set-Content -Path $up -Value 'up'
$pr = Invoke-Adb ("push `"$up`" `"" + ($D -replace '"', '\"') + "`"")
Check 'upload to internal storage' ($pr.Code -eq 0 -and @((Get-RemoteDir $D).Items | Where-Object { $_.Name -eq 'رفع تجربة.txt' }).Count -eq 1) $pr.Text
adb shell ("rm -rf " + (ConvertTo-DevicePath $D)) | Out-Null

# ---------- stop button and time limit ----------
$sw = [System.Diagnostics.Stopwatch]::StartNew()
Set-Busy $true 'test'
$r = Invoke-Adb 'shell sleep 30' -Limit 2
Check 'a stuck command ends at its time limit' ($r.Code -eq -1 -and $r.Killed -and $script:OpHung -and $sw.Elapsed.TotalSeconds -lt 10) "s=$($sw.Elapsed.TotalSeconds)"
$r = Invoke-Adb 'shell echo next'
Check 'nothing is sent after a stuck command' ($r.Code -eq -1 -and -not $r.Killed -and $r.Out -eq '')
Set-Busy $false
$r = Invoke-Adb 'shell echo next'
Check 'the next operation works again' ($r.Out.Trim() -eq 'next') $r.Text
$sw.Restart()
Set-Busy $true 'test'; $script:Tick = { if ($sw.Elapsed.TotalSeconds -gt 1) { Stop-Op } }
$r = Invoke-Adb 'shell "echo part; sleep 30"' -Raw
$script:Tick = $null; Set-Busy $false
Check 'stop ends a running command and keeps its output' ($r.Killed -and $r.Out.Trim() -eq 'part' -and -not $script:OpHung -and $sw.Elapsed.TotalSeconds -lt 10) $r.Text

Load-Apps
$two = @($T, 'com.android.egg')
if (-not (Row 'com.android.egg')) { $two = @($T, 'com.android.dreams.basic') }
Select-Only $two
$order = @(Get-SelectedPackages | ForEach-Object { $_.Package })
Check 'two apps selected for the stop test' ($order.Count -eq 2) ($order -join ', ')
$script:Log.Clear()
Invoke-OnSelected 'تعطيل' { param($p) $x = & $ActDisable $p; Stop-Op; $x }
Check 'stop finishes the current app and leaves the rest' (-not (Enabled $order[0]) -and (Enabled $order[1])) ($order -join ', ')
Check 'stop is written in the log with its counts' (@($script:Log | Where-Object { $_ -match 'توقف «تعطيل» بطلبك: نجح 1، فشل 0، لم يُنفذ أو لم يكتمل 1' }).Count -eq 1)
Undo-LastOperation
Check 'an operation that was stopped can be undone' (Enabled $order[0])

# stop is pressed while the backup before the uninstall is running
Remove-Item (Get-BackupDir $T) -Recurse -Force -ErrorAction SilentlyContinue
Select-Only @($T)
$script:Tick = { if ($script:Busy -and -not $script:OpCancel -and $script:OpTitle -eq 'حذف') { Stop-Op } }
Invoke-OnSelected 'حذف' $ActUninstall
$script:Tick = $null
Check 'stop during the backup keeps the app installed' (Installed $T)
Check 'stop during the backup leaves no partial copy' (-not (Test-Path (Get-BackupDir $T)) -and -not (Test-Path ((Get-BackupDir $T) + '.new')))

# ---------- app bundles ----------
$abi = @('arm64-v8a', 'armeabi-v7a', 'armeabi')
$s1 = (Select-Splits @('com.x.apk', 'config.arm64_v8a.apk', 'config.armeabi_v7a.apk', 'config.x86_64.apk', 'config.ar.apk', 'config.xxhdpi.apk') $abi).Files -join ','
Check 'bundle: parts for the best processor only' ($s1 -eq 'com.x.apk,config.arm64_v8a.apk,config.ar.apk,config.xxhdpi.apk') $s1
Check 'bundle: 32-bit parts on a 32-bit device' (((Select-Splits @('base.apk', 'split_config.arm64_v8a.apk', 'split_config.armeabi_v7a.apk') @('armeabi-v7a')).Files -join ',') -eq 'base.apk,split_config.armeabi_v7a.apk')
Check 'bundle: another processor is refused' ((Select-Splits @('base.apk', 'split_config.x86.apk') $abi).Error -eq 'abi')
$s2 = (Select-Splits @('splits/base-ar.apk', 'splits/base-master.apk', 'splits/base-master_2.apk', 'splits/base-x86_64.apk', 'splits/base-x86_64_2.apk', 'standalones/standalone-x86_64.apk') @('x86_64')).Files -join ','
Check 'bundle: newest variant from bundletool folders' ($s2 -eq 'splits/base-ar.apk,splits/base-master_2.apk,splits/base-x86_64_2.apk') $s2
$TS = 'com.xq55.testsplit'; $BD = Join-Path $PWD 'build/testsplit'
function Temp-Left { return @(Get-ChildItem ([IO.Path]::GetTempPath()) -Directory | Where-Object { $_.Name -cmatch '^XQ55-[0-9a-f]{32}$' }).Count }
foreach ($k in 'xapk', 'apks', 'apkm') {
  adb shell pm uninstall $TS | Out-Null
  $script:Log.Clear(); Install-Dropped @("$BD/test.$k", "$BD/readme.txt")
  $paths = (adb shell pm path $TS) -join ' '
  Check "$k installed with the parts for this device" ((Installed $TS) -and $paths -match 'x86_64' -and $paths -notmatch 'arm64_v8a') "$paths $($script:Log -join ' / ')"
}
adb shell pm uninstall $TS | Out-Null
$script:Log.Clear(); Install-Files @("$BD/test.xapk")
$obb = (adb shell "cat /sdcard/Android/obb/$TS/main.1.$TS.obb") -join ''
# the Android 11 emulator refuses to create the data folder over ADB; the program must then say so and not count a success
$denied = @($script:Log | Where-Object { $_ -match 'لم يكتمل نقل ملف بياناته.*Permission denied' }).Count -eq 1 -and @($script:Log | Where-Object { $_ -match 'نجح 0، فشل 1' }).Count -eq 1
if ($script:Sdk -eq 30 -and $denied) { Check 'xapk data file refused by Android 11 and reported' (Installed $TS) }
else { Check 'xapk data file copied to the device' ($obb -eq 'data') $obb }
adb shell pm uninstall $TS | Out-Null
$script:Log.Clear(); Install-Files @("$BD/broken.apkm", "$BD/test.apkm")
Check 'a damaged bundle is explained and the next one installed' ((Installed $TS) -and @($script:Log | Where-Object { $_ -match 'تالف أو مشفر' }).Count -eq 1) ($script:Log -join ' / ')
adb shell pm uninstall $TS | Out-Null
$script:Tick = { if ($script:Busy -and -not $script:OpCancel -and $script:OpTitle -eq 'تثبيت APK') { Stop-Op } }
Install-Files @("$BD/test.xapk")
$script:Tick = $null
Check 'stop before installing leaves the app out' (-not (Installed $TS))
Check 'no temporary files are left' ((Temp-Left) -eq 0) "left=$(Temp-Left)"

# ---------- lost connection and another device, with the real adb ----------
Load-Apps
$sys = @($Table.Rows | Where-Object { $_['Type'] -eq $TypeSystem -and $_['State'] -eq $StEnabled -and $Protected -notcontains $_['Package'] } | Select-Object -First 1)[0]['Package']
$keepSerial = $script:Serial; $keepKey = $script:DeviceKey
Select-Only @($sys); $script:Serial = 'emulator-5998'; $script:Log.Clear()
Invoke-OnSelected 'تعطيل' $ActDisable
Check 'a device that is gone is explained and nothing is sent' ((Enabled $sys) -and @($script:Log | Where-Object { $_ -match 'انقطع الاتصال بجهازك' }).Count -eq 1) ($script:Log -join ' / ')
$gone = Invoke-Adb 'get-state'
Check 'the real adb message has no serial number' ($gone.Code -ne 0 -and $gone.Text -and $gone.Text -notmatch 'emulator-5998') $gone.Text
Check 'a folder on a device that is gone is an error' ((Get-RemoteDir '/sdcard/').Error -eq $LinkError)
$script:Serial = $keepSerial; $script:DeviceKey = 'ANOTHERDEVICE'; $script:Log.Clear()
Invoke-OnSelected 'تعطيل' $ActDisable
Check 'an app list of another device changes nothing here' ((Enabled $sys) -and @($script:Log | Where-Object { $_ -match 'غير الجهاز الذي' }).Count -eq 1) ($script:Log -join ' / ')
$script:DeviceKey = $keepKey

# ---------- running apps ----------
adb shell am start -a android.settings.SETTINGS | Out-Null; Start-Sleep 4
$clock = [Diagnostics.Stopwatch]::StartNew(); $run = Read-Running; $sec = [int]$clock.Elapsed.TotalSeconds
$top = @($run.GetEnumerator() | Sort-Object { $_.Value.Kb } -Descending | Select-Object -First 12 | ForEach-Object { "$($_.Key)=$([int]($_.Value.Kb / 1024))MB$(if ($_.Value.Idle) { ' idle' })" })
Write-Host "      running: $($run.Count) apps in $sec s: $($top -join ', ')"
Write-Host "      meminfo: $((@(adb shell dumpsys meminfo -c) | Where-Object { $_ -match '^proc,' } | Select-Object -First 3) -join ' / ')"
Check 'running: the open app and the system interface are listed with their memory' ($run.ContainsKey('com.android.settings') -and $run['com.android.settings'].Kb -gt 5000 -and -not $run['com.android.settings'].Idle -and $run.ContainsKey('com.android.systemui') -and $run['com.android.systemui'].Kb -gt 5000) ($top -join ', ')
Check 'running: the memory is measured by app, not from the process list' (-not $script:RunRough -and [bool]((@(adb shell dumpsys meminfo -c) -join "`n") -match '(?m)^proc,[^,]*,.*?,\d+,[1-9]\d*,'))
Load-Apps; Set-Running $run
$live = @($Table.Rows | Where-Object { $_['Ram'] -gt 0 })
Check 'running: the apps are found in the app list' ($live.Count -ge 5 -and $live.Count -ge 0.8 * $run.Count) "$($live.Count) of $($run.Count)"
adb shell input keyevent KEYCODE_HOME | Out-Null; adb shell am force-stop com.android.settings | Out-Null; Start-Sleep 2
$again = Read-Running
Check 'running: a stopped app leaves the list' ($again.Count -gt 3 -and (-not $again.ContainsKey('com.android.settings') -or $again['com.android.settings'].Kb -ne $run['com.android.settings'].Kb))

# ---------- second profile, like Dual Messenger ----------
$made = (adb shell pm create-user --profileOf 0 --managed xq55test 2>&1) -join ' '
if ($made -notmatch 'id (\d+)') { $made = (adb shell pm create-user xq55test 2>&1) -join ' ' }
$U2 = ''; if ($made -match 'id (\d+)') { $U2 = $Matches[1] }
Check 'a second profile was created' ($U2 -ne '') $made
if ($U2) {
  function In2([string]$Pkg) { return [bool]((adb shell pm list packages --user $U2 $Pkg) -match "^package:$([regex]::Escape($Pkg))$") }
  adb shell pm uninstall $T | Out-Null; adb shell pm uninstall $TS | Out-Null
  adb install -r "$Root/build/testspy.apk" | Out-Null
  Check 'plain adb install adds the app to both profiles' ((Installed $T) -and (In2 $T))
  Install-Files @("$Root/build/testspy.apk")
  Check 'updating an app keeps it in both profiles' (@($script:Log | Select-Object -Last 30 | Where-Object { $_ -match 'نجح التثبيت' }).Count -ge 1 -and (Installed $T) -and (In2 $T))
  adb shell pm uninstall $T | Out-Null
  Install-Files @("$Root/build/testspy.apk")
  Check 'APK installed for the current user only' ((Installed $T) -and -not (In2 $T))
  $saved = Save-Backup ([pscustomobject]@{ Package = $T; Label = 'test' })
  adb shell pm uninstall $T | Out-Null
  $back = $saved -and (Restore-FromPc ([pscustomobject]@{ Package = $T }))
  Check 'backup restored for the current user only' ($back -and (Installed $T) -and -not (In2 $T))
  Install-Files @("$BD/test.apks")
  Check 'bundle installed for the current user only' ((Installed $TS) -and -not (In2 $TS))
  $saved = Save-Backup ([pscustomobject]@{ Package = $TS; Label = 'test' })
  adb shell pm uninstall $TS | Out-Null
  $back = $saved -and (Restore-FromPc ([pscustomobject]@{ Package = $TS }))
  Check 'app in parts restored for the current user only' ($back -and (Installed $TS) -and -not (In2 $TS))
  adb shell pm remove-user $U2 | Out-Null
  adb shell pm uninstall $TS | Out-Null
}

# ---------- cleanup ----------
adb shell pm uninstall $T | Out-Null
Write-Host "RESULT pass=$($script:Pass) fail=$($script:Fail)"
