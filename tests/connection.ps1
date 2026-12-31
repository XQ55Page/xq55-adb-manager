# Checks, without a device, what happens when the connection is lost in the middle of an operation, when two devices
# are connected, when another device takes the place of the chosen one, and that no serial number reaches the log.
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [string]$Source = "$Root/app/XQ55_ADB_Manager.ps1")
$ErrorActionPreference = 'Continue'
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') {
  if ($Ok) { $script:Pass++; Write-Host "PASS  $Name" } else { $script:Fail++; Write-Host "FAIL  $Name  $Info" }
}
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput((Get-Content $Source -Raw), [ref]$tk, [ref]$er)
$fn = @('Test-PackageName', 'Add-AppRow', 'Load-Apps', 'Add-PcOnlyRows', 'Get-SelectedPackages', 'Invoke-OnSelected', 'Undo-LastOperation', 'Get-HistoryFile', 'Add-OpHistory',
  'Get-LastOperation', 'Complete-Op', 'Test-Installed', 'Write-Fail', 'Get-OemHint', 'Invoke-Adb', 'Get-AdbKind', 'New-StoppedResult', 'Refresh-Devices', 'Get-UsbDiagnosis',
  'Get-RemoteDir', 'ConvertTo-DevicePath', 'Get-InstalledApkItems', 'Test-SameDevice', 'Test-LinkLost', 'Show-Lost', 'Invoke-Helper')
$vars = @('TypeSystem', 'TypeUser', 'StEnabled', 'StDisabled', 'StRemoved', 'BkDevice', 'BkPc', 'BkBoth', 'Protected', 'SafeNo', 'ActDisable', 'ActEnable', 'ActUninstall', 'ActRestore', 'ActClear', 'AppsPlace', 'AdbIfGuid', 'LinkError')
$code = foreach ($st in $ast.EndBlock.Statements) {
  if ($st -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $fn -contains $st.Name) { $st.Extent.Text }
  elseif ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $vars -contains $st.Left.Extent.Text.TrimStart('$')) { $st.Extent.Text }
}
. ([scriptblock]::Create(($code -join "`n").Replace('[System.Windows.Forms.Application]::DoEvents()', '(Invoke-Tick)')))

# ---------- stand-ins for the Windows parts ----------
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('xq55-link-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $tmp | Out-Null
$HistoryDir = "$tmp/history"
$script:Log = @(); $script:Info = @(); $script:Tick = $null
function Invoke-Tick { if ($script:Tick) { & $script:Tick } }
function Write-Log([string]$T) { $script:Log += $T }
function Add-LogLine([string]$T) { $script:Log += $T }
function Show-Info([string]$T, [string]$I) { $script:Info += $T }
function Ask-YesNo { return $true }
function Confirm-Risky { return $true }
function Set-Busy([bool]$B, [string]$T = '') { if ($B) { $script:OpCancel = $false; $script:OpAborted = $false; $script:OpHung = $false; $script:OpLost = $false }; $script:Busy = $B }
function Set-Progress { }; function Update-OpBar { }; function Apply-Filter { }; function Render-Grid { }; function Load-Icons { }; function Show-Hung { }
function Test-DeviceReady { return $true }; function Get-Safety { return '' }; function Get-BackupDir { return "$tmp/none" }; function Test-PcBackup { return $false }
function Save-Backup { return $true }; function Get-IfGuids { return @() }
$Table = New-Object System.Data.DataTable
[void]$Table.Columns.Add('Sel', [bool])
foreach ($c in 'Label', 'Package', 'Type', 'Safety', 'State', 'Backup') { [void]$Table.Columns.Add($c, [string]) }
$Table.PrimaryKey = @($Table.Columns['Package'])
$script:HelperReady = $true; $script:HelperRemote = '/x.jar'; $script:Closing = $false; $script:Busy = $false; $script:DangerUnlocked = $false; $script:Sdk = 36; $script:Maker = ''; $script:OpGrace = 10

# ---------- a small stand-in for adb with its state in files ----------
$S = "$tmp/state"; New-Item -ItemType Directory $S | Out-Null
@'
#!/bin/bash
S="$(dirname "$0")/state"
echo "$*" >> "$S/calls"
ser=""; if [ "$1" = "-s" ]; then ser="$2"; shift 2; fi
gone() { echo "adb: device '$ser' not found" >&2; exit 1; }
if [ "$1" = "devices" ]; then cat "$S/devices"; exit 0; fi
[ -f "$S/unplugged" ] && gone
if [ "$1" = "get-state" ]; then echo device; exit 0; fi
c="$*"
case "$c" in
  *ro.serialno*) cat "$S/serialno"; echo; [[ "$c" == *XQEND* ]] && echo XQEND ;;
  *"xq55.Helper list"*) for p in com.a com.b com.c; do i=1; [ -f "$S/removed-$p" ] && i=0; printf 'P\t%s\t%s\t1\t%s\t1\n' $p $p $i; done; printf 'END\t3\n' ;;
  *"xq55.Helper uninstall"*) p="${c##*uninstall }"; p="${p%\"}"; touch "$S/removed-$p"
     if [ -f "$S/drop-on-$p" ]; then touch "$S/unplugged"; exit 255; fi
     if [ -f "$S/blip-on-$p" ]; then exit 255; fi
     printf 'OK\t%s\n' "$p" ;;
  *"pm uninstall"*) p="${c##* }"; if [ -f "$S/removed-$p" ]; then echo "Failure [not installed for 0]"; exit 1; fi; touch "$S/removed-$p"; echo Success ;;
  *install-existing*) p="${c##* }"; rm -f "$S/removed-$p"; echo installed ;;
  *"pm list packages --user 0 "*) p="${c##* }"; [ -f "$S/removed-$p" ] || echo "package:$p" ;;
  *"pm enable"*|*"pm disable-user"*) echo "Package new state: x" ;;
esac
exit 0
'@.Replace("`r", '') | Set-Content "$tmp/adb" -NoNewline
chmod +x "$tmp/adb"
$script:Adb = "$tmp/adb"
function Reset-World {
  Get-ChildItem $S | Remove-Item -Force; Set-Content "$S/serialno" 'KEYONE' -NoNewline; Set-Content "$S/calls" ''
  Remove-Item $HistoryDir -Recurse -Force -ErrorAction SilentlyContinue
  $script:Serial = 'SER1DEMO'; $script:SerialState = 'device'; $script:DeviceKey = 'KEYONE'; $script:Log = @(); $script:Info = @(); $script:Tick = $null; $script:Busy = $false
  Load-Apps
}
function Select-Pkg([string[]]$P) { foreach ($r in $Table.Rows) { $r['Sel'] = ($P -contains [string]$r['Package']) } }
function Calls([string]$Rx) { return @(Get-Content "$S/calls" | Where-Object { $_ -match $Rx }).Count }

# ---------- normal work stays as it was ----------
Reset-World; Select-Pkg 'com.a', 'com.b'; Invoke-OnSelected 'del' $ActUninstall
$op = Get-LastOperation
Check 'a normal delete is done and recorded' ((Test-Path "$S/removed-com.a") -and (Test-Path "$S/removed-com.b") -and $op -and @($op.Items).Count -eq 2) ($script:Log -join ' / ')
Undo-LastOperation
Check 'a normal undo brings both back' (-not (Test-Path "$S/removed-com.a") -and -not (Test-Path "$S/removed-com.b") -and $null -eq (Get-LastOperation))

# ---------- the cable comes out while an app is being deleted ----------
Reset-World; Set-Content "$S/drop-on-com.a" ''; Select-Pkg 'com.a', 'com.b', 'com.c'; Invoke-OnSelected 'del' $ActUninstall
Check 'the operation stops at the lost connection' ((Calls 'com\.b') -eq 0 -and (Calls 'com\.c') -eq 0) "b=$(Calls 'com\.b') c=$(Calls 'com\.c')"
Check 'the user is told about the lost connection once' ($script:Info.Count -eq 1) "messages=$($script:Info.Count)"
$op = Get-LastOperation
Check 'an app deleted as the connection was lost can be undone' ($op -and @($op.Items | Where-Object { $_[3] -eq 'com.a' }).Count -eq 1)
Remove-Item "$S/unplugged"; Undo-LastOperation
Check 'undo after connecting again brings it back' (-not (Test-Path "$S/removed-com.a"))
Reset-World; Set-Content "$S/blip-on-com.a" ''; Select-Pkg 'com.a'; Invoke-OnSelected 'del' $ActUninstall
$op = Get-LastOperation
Check 'an app whose answer was lost for a moment is recorded' ($op -and $op.Items[0][3] -eq 'com.a') ($script:Log -join ' / ')
Check 'the serial number is not in the log' (@($script:Log + $script:Info | Where-Object { $_ -match 'SER1DEMO|KEYONE' }).Count -eq 0)
Reset-World; Set-Content "$S/drop-on-com.a" ''; Select-Pkg 'com.a'; Invoke-OnSelected 'del' $ActUninstall
Check 'the serial number is not in the log after a lost connection' (@($script:Log + $script:Info | Where-Object { $_ -match 'SER1DEMO|KEYONE' }).Count -eq 0) (@($script:Log | Where-Object { $_ -match 'SER1DEMO' })[0])

Reset-World; Select-Pkg 'com.a';
Invoke-OnSelected 'off' { param($p) $script:ActTry = 'disable'; $script:OpCancel = $true; $script:OpCancelAt = Get-Date; return $false }
Check 'a refused command is not recorded when the user pressed stop' ($null -eq (Get-LastOperation))

# ---------- another device answers at the same address ----------
Reset-World; Select-Pkg 'com.a'; Set-Content "$S/serialno" 'KEYTWO' -NoNewline; Invoke-OnSelected 'del' $ActUninstall
Check 'nothing is deleted from another device' (-not (Test-Path "$S/removed-com.a"))
Check 'the user is told that the device is another one' ($script:Info.Count -eq 1)
Reset-World; Select-Pkg 'com.a'; Invoke-OnSelected 'del' $ActUninstall; Set-Content "$S/serialno" 'KEYTWO' -NoNewline; Undo-LastOperation
Check 'undo is not sent to another device' ((Test-Path "$S/removed-com.a"))
Reset-World; $script:DeviceKey = ''; Select-Pkg 'com.a'; Invoke-OnSelected 'del' $ActUninstall
Check 'a device without a serial number still works' (Test-Path "$S/removed-com.a")

# ---------- the device list ----------
$cbDevices = [pscustomobject]@{ Items = (New-Object System.Collections.ArrayList); SelectedIndex = -1 }; $lblInfo = [pscustomobject]@{ Text = '' }
Reset-World
Set-Content "$S/devices" @('List of devices attached', 'SER1DEMO               device product:p model:Pixel_11 device:p transport_id:1', 'adb-SER1DEMO-abcdef (2)._adb-tls-connect._tcp device product:p model:Pixel_11 device:p transport_id:2', 'SER2DEMO               unauthorized transport_id:3', '')
Refresh-Devices
Check 'all three connections are listed' ($script:Serials.Count -eq 3) "count=$($script:Serials.Count)"
Check 'a wireless name with a space is kept whole' (@($script:Serials | Where-Object { $_[0] -eq 'adb-SER1DEMO-abcdef (2)._adb-tls-connect._tcp' -and $_[1] -eq 'device' }).Count -eq 1)
$script:Serial = 'adb-SER1DEMO-abcdef (2)._adb-tls-connect._tcp'; Set-Content "$S/calls" ''; $r = Invoke-Adb 'get-state'
Check 'a command reaches a wireless name with a space' ($r.Out.Trim() -eq 'device') $r.Text
# the Wi-Fi window stays open while the list is read; pressing Connect again must not start a second read inside the first
Reset-World; $script:Nested = 0
$script:Tick = { if ($script:Busy -and $script:Nested -eq 0) { $script:Nested++; $before = Calls '^devices'; Refresh-Devices; $script:Inside = (Calls '^devices') - $before } }
$script:Inside = -1; Load-Apps; $script:Tick = $null
Check 'the devices are not read again while the apps are being read' ($script:Inside -eq 0) "inside=$($script:Inside)"

# ---------- files ----------
Reset-World; Set-Content "$S/unplugged" ''
Check 'a folder that could not be read is not shown as empty' ((Get-RemoteDir '/sdcard/').Error -ne '')
Check 'apps that could not be read are not shown as none' ((Get-InstalledApkItems).Error -ne '')

# ---------- USB diagnosis ----------
function Get-Process { return @() }
function Get-CimInstance { return [pscustomobject]@{ Name = ''; PNPClass = ''; PNPDeviceID = 'USB\VID_18D1&PID_4EE7\SER1DEMO'; ConfigManagerErrorCode = 28 } }
$m = (Get-UsbDiagnosis '') -join "`n"
Check 'the USB diagnosis names the device without its serial number' ($m -match 'VID_18D1&PID_4EE7' -and $m -notmatch 'SER1DEMO') $m

Remove-Item $tmp -Recurse -Force
Write-Host "RESULT pass=$($script:Pass) fail=$($script:Fail)"
if ($script:Fail) { exit 1 }
