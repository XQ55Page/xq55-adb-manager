# Checks the parts that protect the computer: the ADB download from Google, the USB fix that runs as administrator,
# the taskbar properties of the window, the icon file, and the full paths of the Windows tools.
# On Windows everything runs. Elsewhere only the parts that need no Windows run, with a stand-in for the signature check.
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [string]$Package = '', [string]$Out = '')
$ErrorActionPreference = 'Continue'
$Win = [Environment]::OSVersion.Platform -eq 'Win32NT'
$script:Pass = 0; $script:Fail = 0; $script:Lines = @()
function Say([string]$T) { $script:Lines += $T; Write-Host $T }
function Check([string]$Name, [bool]$Ok, [string]$Info = '') {
  if ($Ok) { $script:Pass++; Say "PASS  $Name" } else { $script:Fail++; Say "FAIL  $Name  $Info" }
}
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$src = [IO.File]::ReadAllText("$Root/app/XQ55_ADB_Manager.ps1", (New-Object Text.UTF8Encoding($true)))
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tk, [ref]$er)
$fn = 'Copy-Limited', 'Get-ToolsZip', 'Test-GoogleSigned', 'Expand-Tools', 'Remove-ToolsLeft', 'Get-AdbGuidFixArgs', 'New-TaskbarTypes', 'Set-TaskbarId', 'Set-WindowAppProps'
$vars = 'ToolsUrl', 'ToolsFiles', 'ToolsMaxZip', 'ToolsMaxFile', 'UsbIdRx', 'AdbGuidFixCode', 'TaskbarId', 'PsExe', 'ConExe', 'AppName'
$code = foreach ($st in $ast.EndBlock.Statements) {
  if ($st -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $fn -contains $st.Name) { $st.Extent.Text }
  elseif ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $vars -contains $st.Left.Extent.Text.TrimStart('$') -and ($Win -or $st.Left.Extent.Text -notmatch 'Exe$')) { $st.Extent.Text }
}
. ([scriptblock]::Create(($code -join "`n").Replace('[System.Windows.Forms.Application]::DoEvents()', '')))
$script:Closing = $false; $script:OpCancel = $false
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('xq55-safety-' + [guid]::NewGuid().ToString('N')); [void][IO.Directory]::CreateDirectory($tmp)

# ---------- ADB download ----------
$real = Get-Item Function:Test-GoogleSigned
if (-not $Win) { function Test-GoogleSigned([string]$Path) { return ([IO.File]::ReadAllText($Path) -match '^signed') } }
function New-Zip([string]$Name, $Files) {
  $p = Join-Path $tmp $Name; $z = [IO.Compression.ZipFile]::Open($p, 'Create')
  foreach ($k in $Files.Keys) {
    $s = $z.CreateEntry($k).Open(); $b = $Files[$k]
    if ($b -is [string]) { $b = [Text.Encoding]::UTF8.GetBytes($b) }
    $s.Write($b, 0, $b.Length); $s.Dispose()
  }
  $z.Dispose(); return $p
}
function New-Case([string]$Name) {
  $d = Join-Path $tmp $Name
  [void][IO.Directory]::CreateDirectory("$d/work"); [void][IO.Directory]::CreateDirectory("$d/pt")
  foreach ($f in 'adb.exe', 'AdbWinApi.dll') { [IO.File]::WriteAllText("$d/pt/$f", "old $f") }
  return $d
}
function Test-Kept([string]$D) { return ([IO.File]::ReadAllText("$D/pt/adb.exe") -eq 'old adb.exe' -and [IO.File]::ReadAllText("$D/pt/AdbWinApi.dll") -eq 'old AdbWinApi.dll' -and @(Get-ChildItem "$D/pt").Count -eq 2) }
function Get-ExpandError([string]$Zip, [string]$D) { try { Expand-Tools $Zip "$D/work" "$D/pt"; return '' } catch { return $_.Exception.Message } }

$good = [ordered]@{}
if ($Win) {
  $dl = Join-Path $tmp 'google.zip'; $e = ''
  try { Get-ToolsZip $ToolsUrl $dl $ToolsMaxZip } catch { $e = $_.Exception.Message }
  Check 'the file downloads from Google' (-not $e -and (Test-Path $dl)) $e
  $z = [IO.Compression.ZipFile]::OpenRead($dl)
  foreach ($f in $ToolsFiles) { $ms = New-Object IO.MemoryStream; $s = $z.GetEntry("platform-tools/$f").Open(); $s.CopyTo($ms); $s.Dispose(); $good["platform-tools/$f"] = $ms.ToArray() }
  $z.Dispose()
  $e = ''; try { Get-ToolsZip $ToolsUrl (Join-Path $tmp 'small.zip') 1000 } catch { $e = $_.Exception.Message }
  Check 'a download over the size limit stops' ([bool]$e)
} else { foreach ($f in $ToolsFiles) { $good["platform-tools/$f"] = "signed $f" }; $dl = New-Zip 'google.zip' $good }

$d = New-Case 'ok'; $e = Get-ExpandError $dl $d
Check 'files signed by Google are installed' (-not $e -and @(Get-ChildItem "$d/pt").Count -eq 5 -and (Get-Item "$d/pt/adb.exe").Length -gt 11) $e
if ($Win) { $v = & "$d/pt/adb.exe" version | Out-String; Check 'the installed adb runs' ($v -match 'Android Debug Bridge') $v }

$bad = [ordered]@{}; foreach ($k in $good.Keys) { $bad[$k] = $good[$k] }
if ($Win) { $b = [byte[]]$good['platform-tools/adb.exe'].Clone(); $b[200000] = $b[200000] -bxor 1; $bad['platform-tools/adb.exe'] = $b } else { $bad['platform-tools/adb.exe'] = 'changed' }
$d = New-Case 'changed'; $e = Get-ExpandError (New-Zip 'changed.zip' $bad) $d
Check 'a changed adb.exe is refused and the old files stay' ($e -match 'adb\.exe' -and (Test-Kept $d)) $e
$bad['platform-tools/adb.exe'] = $good['platform-tools/adb.exe']; $bad['platform-tools/AdbWinUsbApi.dll'] = 'not signed'
$d = New-Case 'unsigned'; $e = Get-ExpandError (New-Zip 'unsigned.zip' $bad) $d
Check 'an unsigned library is refused and the old files stay' ($e -match 'AdbWinUsbApi\.dll' -and (Test-Kept $d)) $e
if ($Win) {
  Check 'a valid signature of another company is refused' ((Get-AuthenticodeSignature $PsExe).Status -eq 'Valid' -and -not (& $real.ScriptBlock $PsExe))
}
$part = [ordered]@{}; foreach ($k in $good.Keys) { if ($k -notmatch 'NOTICE') { $part[$k] = $good[$k] } }
$d = New-Case 'missing'; $e = Get-ExpandError (New-Zip 'missing.zip' $part) $d
Check 'a file with a missing part is refused and the old files stay' ($e -match 'NOTICE' -and (Test-Kept $d)) $e
$more = [ordered]@{}; foreach ($k in $good.Keys) { $more[$k] = $good[$k] }; $more['../../escape.txt'] = 'x'; $more['platform-tools/fastboot.exe'] = 'x'
$d = New-Case 'extra'; $e = Get-ExpandError (New-Zip 'extra.zip' $more) $d
Check 'nothing else is taken out of the file' (-not $e -and @(Get-ChildItem "$d/pt").Count -eq 5 -and -not @(Get-ChildItem $tmp -Recurse -Filter 'escape.txt').Count -and -not (Test-Path "$d/pt/fastboot.exe")) $e
$keep = $ToolsMaxFile; $ToolsMaxFile = 5
$d = New-Case 'big'; $e = Get-ExpandError $dl $d
Check 'a part over the size limit is refused and the old files stay' ([bool]$e -and (Test-Kept $d)) $e
$ToolsMaxFile = $keep
# a folder in the place of the last file makes the move fail half way
$d = New-Case 'half'; [void][IO.Directory]::CreateDirectory("$d/pt/source.properties")
$e = Get-ExpandError $dl $d
[IO.Directory]::Delete("$d/pt/source.properties", $true)
Check 'a failure half way brings the old files back' ([bool]$e -and (Test-Kept $d)) $e

# folders left by a download that was cut off
$d = Join-Path $tmp 'left'; $n = '0123456789abcdef0123456789abcde'
foreach ($x in "tools-${n}1/new", "tools-${n}1/old", "tools-${n}2/old", 'tools-mine/old') { [void][IO.Directory]::CreateDirectory("$d/$x") }
[IO.File]::WriteAllText("$d/tools-${n}2/old/adb.exe", 'old')
Remove-ToolsLeft $d
Check 'a cut off download is cleaned, but not a folder that holds old files or has another name' (((Get-ChildItem $d | Sort-Object Name | ForEach-Object Name) -join ',') -eq "tools-${n}2,tools-mine")
Check 'the reason of a failed download is shown in the message' ($src -match '\$why = \$_\.Exception\.Message' -and $src -match 'if \(\$why\) \{ \$need =')

# ---------- USB fix as administrator ----------
$id = 'USB\VID_339B&PID_107D&MI_01\6&DEMO&0&0001'
$wrong = @("USB\VID_339B&PID_107D\x'; calc; '", 'USB\VID_339B&PID_107D\..\..\x y', 'HID\VID_339B&PID_107D\1', 'USB\ROOT_HUB30\1', "USB\VID_339B&PID_107D\1`n", 'USB\VID_339B&PID_107D\1|2', 'USB\VID_339B&PID_107D\$(calc)', 'USB\VID_339B&PID_107D\1"', '')
Check 'only USB device identifiers are accepted' (-not @($wrong | Where-Object { Get-AdbGuidFixArgs @($_) }).Count -and [bool](Get-AdbGuidFixArgs @($id)))
$a = Get-AdbGuidFixArgs (@($id) + $wrong)
Check 'wrong identifiers are dropped and the good one stays' ($a.EndsWith(" '$id'`""))
Check 'the command has no Bypass, no encoded text and no inner quotes' ($a -notmatch 'Bypass|Encoded' -and ($a.Split('"').Count -eq 3))
Check 'the command fits the Windows limit' ($a.Length -lt 8000) $a.Length
Check 'both copies of the identifier rule are the same' ($AdbGuidFixCode.Contains("'" + $UsbIdRx + "'"))
Check 'the elevated part loads modules from the Windows folder only' ($AdbGuidFixCode -match '^& \{ param\(\[string\]\$List\)\s+\$env:PSModulePath = \[Environment\]::SystemDirectory')
if ($Win) {
  $tr = 'HKCU:\Software\XQ55Test\Enum'; $k = "$tr\$id\Device Parameters"; $guid = '{F72FE0D4-CBCB-407d-8814-9ED673D0DD6B}'; $own = '{11111111-2222-3333-4444-555555555555}'
  Remove-Item 'HKCU:\Software\XQ55Test' -Recurse -Force -ErrorAction SilentlyContinue
  [void](New-Item -Path $k -Force); Set-ItemProperty -LiteralPath $k -Name DeviceInterfaceGUIDs -Value ([string[]]@($own)) -Type MultiString
  # the same code and the same way of starting it, on a test key and without restarting a device
  $tc = $AdbGuidFixCode.Replace('HKLM:\SYSTEM\CurrentControlSet\Enum', $tr).Replace('$restart = $true', '$restart = $false')
  foreach ($i in 1, 2) {
    $p = Start-Process -FilePath $PsExe -ArgumentList (Get-AdbGuidFixArgs @($id, 'USB\VID_0000&PID_0000\none') $tc) -Verb RunAs -WindowStyle Hidden -Wait -PassThru
    Check "run $i of the fix reports one repaired device" ($p.ExitCode -eq 1) "exit $($p.ExitCode)"
  }
  $g = @((Get-ItemProperty -LiteralPath $k).DeviceInterfaceGUIDs)
  Check 'the ADB identifier is added once and the old one stays' ($g.Count -eq 2 -and $g -contains $guid -and $g -contains $own) ($g -join ',')
  # the elevated part checks the identifiers again by itself
  $raw = (Get-AdbGuidFixArgs @($id) $tc).Replace("'$id'", "'USB\VID_339B&PID_107D&MI_01\6&DEMO&0&0001 x|HID\1'")
  $p = Start-Process -FilePath $PsExe -ArgumentList $raw -Verb RunAs -WindowStyle Hidden -Wait -PassThru
  Check 'the elevated part refuses a wrong identifier by itself' ($p.ExitCode -eq 0) "exit $($p.ExitCode)"
  Remove-Item 'HKCU:\Software\XQ55Test' -Recurse -Force -ErrorAction SilentlyContinue
}

# ---------- taskbar ----------
if ($Win) {
  Add-Type -AssemblyName System.Windows.Forms
  New-TaskbarTypes
  Check 'the taskbar functions are ready' ([bool]$script:PropStoreType -and (Set-TaskbarId $TaskbarId)) $script:TaskbarError
  $M = [Runtime.InteropServices.Marshal]
  function Read-Prop([IntPtr]$H, [int]$N) {
    $iid = [Guid]'886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99'; $ptr = [IntPtr]::Zero
    [void]$script:Taskbar::SHGetPropertyStoreForWindow($H, [ref]$iid, [ref]$ptr)
    $st = $M::GetTypedObjectForIUnknown($ptr, $script:PropStoreType)
    $key = $M::AllocHGlobal(20); $M::Copy(([Guid]'9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3').ToByteArray(), 0, $key, 16); $M::WriteInt32($key, 16, $N)
    $pv = $M::AllocHGlobal(24); $M::Copy((New-Object byte[] 24), 0, $pv, 24)
    [void]$script:PropStoreType.GetMethod('GetValue').Invoke($st, [object[]]@($key, $pv))
    if ($M::ReadInt16($pv, 0) -eq 31) { return $M::PtrToStringUni($M::ReadIntPtr($pv, 8)) }
    return ''
  }
  $f = New-Object System.Windows.Forms.Form; $h = $f.Handle
  $cmd = '"C:\XQ55 test\XQ55 ADB Manager.bat"'; $ico = 'C:\XQ55 test\files\assets\xq55-adb.ico,0'
  $ok = Set-WindowAppProps $h $cmd $ico
  $got = @(2, 3, 4, 5 | ForEach-Object { Read-Prop $h $_ })
  Check 'the window carries the command, icon, name and identity' ($ok -and $got[0] -ceq $cmd -and $got[1] -ceq $ico -and $got[2] -ceq $AppName -and $got[3] -ceq $TaskbarId) (($got -join ' | ') + ' ' + $script:TaskbarError)
  $ok = Set-WindowAppProps $h -Clear
  $got = @(2, 3, 4, 5 | ForEach-Object { Read-Prop $h $_ } | Where-Object { $_ })
  Check 'the properties are removed before the window closes' ($ok -and $got.Count -eq 0) ($got -join ' | ')
  $f.Dispose()
}
Check 'the window sets the properties when created and removes them when destroyed' ($src -match 'Add_HandleCreated\(\{ \[void\]\(Set-WindowAppProps' -and $src -match 'Add_HandleDestroyed\(\{ if \(\$form\.IsHandleCreated\) \{ \[void\]\(Set-WindowAppProps \$form\.Handle -Clear')

# ---------- icon ----------
$b = [IO.File]::ReadAllBytes("$Root/app/assets/xq55-adb.ico"); $sizes = @(); $wrongFmt = @()
for ($i = 0; $i -lt [BitConverter]::ToUInt16($b, 4); $i++) {
  $w = [int]$b[6 + 16 * $i]; if (-not $w) { $w = 256 }; $sizes += $w
  $png = [BitConverter]::ToUInt32($b, [BitConverter]::ToInt32($b, 18 + 16 * $i)) -eq 0x474E5089
  if ($png -ne ($w -eq 256)) { $wrongFmt += $w }
}
Check 'the icon has every size, PNG only at 256' (-not @(16, 20, 24, 30, 32, 36, 40, 48, 64, 128, 256 | Where-Object { $sizes -notcontains $_ }).Count -and -not $wrongFmt.Count) ($wrongFmt -join ',')

# ---------- full paths ----------
$bat = [IO.File]::ReadAllText("$Root/app/XQ55_ADB_Manager.bat")
$bare = @([regex]::Matches($bat, '(?im)^(?!rem|\s*echo).*?(?<![\\\w])(find|conhost|powershell)(\.exe)?\b(?!\.exe)') | Where-Object { $_.Value -notmatch 'System32\\' })
Check 'the start file calls Windows tools by full path' ($bat -match 'System32\\find\.exe' -and $bat -match 'System32\\conhost\.exe' -and $bat -match 'v1\.0\\powershell\.exe' -and -not $bare.Count)
Check 'the program calls Windows tools by full path' ($src -notmatch '(?i)Start-Process (-FilePath )?["'']?(powershell|conhost|explorer|cmd|pnputil)\b' -and $src -notmatch '(?i)"(powershell|conhost|cmd)(\.exe)? -' -and $src -notmatch '(?im)^\s*(&\s*)?(pnputil|powershell|conhost)(\.exe)?\s')
Check 'nothing runs with Bypass or an encoded command' ($src -notmatch 'ExecutionPolicy Bypass|-EncodedCommand')
if ($Win -and $Package) {
  foreach ($x in @($ToolsFiles | Where-Object { $_ -match '\.(exe|dll)$' })) { Check "the packaged $x is signed by Google" (Test-GoogleSigned "$Package\files\platform-tools\$x") }
}

Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
Say "RESULT: $($script:Pass) passed, $($script:Fail) failed"
if ($Out) { Set-Content $Out $script:Lines -Encoding ascii }
if ($script:Fail) { exit 1 }
