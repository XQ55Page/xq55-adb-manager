# Checks, without a device, that data cut off by a lost connection is never shown as complete,
# that opening a list replaces the selection, and that existing files are not replaced without asking.
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [string]$Source = "$Root/app/XQ55_ADB_Manager.ps1")
$ErrorActionPreference = 'Continue'
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') {
  if ($Ok) { $script:Pass++; Write-Host "PASS  $Name" } else { $script:Fail++; Write-Host "FAIL  $Name  $Info" }
}
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput((Get-Content $Source -Raw), [ref]$tk, [ref]$er)
Check 'the program has no syntax errors' ($er.Count -eq 0)
$fn = @('Add-AppRow', 'Load-Apps', 'Add-PcOnlyRows', 'Get-ScanFindings', 'Start-SuspiciousScan', 'Get-PkgSet', 'Get-ComponentPkgs', 'Get-AppPermissions', 'Load-List', 'Get-PcConflicts', 'Confirm-Overwrite')
$vars = @('TypeSystem', 'TypeUser', 'StEnabled', 'StDisabled', 'StRemoved', 'BkDevice', 'BkPc', 'BkBoth', 'KnownStores', 'PermAr', 'WatchPerms', 'PermNames')
$code = foreach ($st in $ast.EndBlock.Statements) {
  if ($st -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $fn -contains $st.Name) { $st.Extent.Text }
  elseif ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and $vars -contains $st.Left.Extent.Text.TrimStart('$')) { $st.Extent.Text }
}
. ([scriptblock]::Create(($code -join "`n").Replace('$dlg.ShowDialog($form)', "'OK'").Replace('New-Object System.Windows.Forms.OpenFileDialog', '[pscustomobject]@{ Filter = ''''; FileName = $script:ListFile }')))

$script:Log = @(); $script:Info = @(); $script:Shown = $null; $script:Answer = $false; $script:Asked = 0
function Write-Log([string]$T) { $script:Log += $T }
function Show-Info([string]$T, [string]$I) { $script:Info += $T }
function Ask-YesNo([string]$T) { $script:Asked++; return $script:Answer }
function Set-Busy($B, $T) { if ($B) { $script:OpAborted = $false }; $script:Busy = $B }
function Test-DeviceReady { return $true }
function Get-Safety { return '' }
function Apply-Filter { }; function Load-Icons { }; function Show-Hung { }
function Show-ScanResult($R) { $script:Shown = @($R) }
$SpyPkg = New-Object 'System.Collections.Generic.Dictionary[string,string]'; $SpyCert = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('xq55-partial-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path "$tmp/com.b" -Force | Out-Null; Set-Content "$tmp/com.b/base.apk" 'x'
function Get-BackupDir([string]$P) { if ($P) { return (Join-Path $tmp $P) }; return $tmp }
function Test-PcBackup([string]$P) { return (Test-Path (Join-Path $tmp "$P/base.apk")) }
$Table = New-Object System.Data.DataTable
[void]$Table.Columns.Add('Sel', [bool])
foreach ($c in 'Label', 'Package', 'Type', 'Safety', 'State', 'Backup') { [void]$Table.Columns.Add($c, [string]) }
$Table.PrimaryKey = @($Table.Columns['Package'])
$cbFilter = [pscustomobject]@{ SelectedIndex = 0 }; $tbSearch = [pscustomobject]@{ Text = '' }
function New-Reply([string]$Out, [int]$Code = 0) { $e = ''; if ($Code) { $e = 'error: device offline' }; return [pscustomobject]@{ Code = $Code; Out = $Out; Err = $e; Text = "$Out $e"; Killed = $false } }
$script:HelperReady = $true; $script:Closing = $false; $script:OpHung = $false; $script:OpCancel = $false; $script:OpAborted = $false
function Invoke-Helper([string]$C) { return $script:H }
function Invoke-Adb([string]$A) { return $script:A }
$P1 = "P`tcom.a`tA`t0`t1`t1`n"; $P2 = "P`tcom.b`tB`t0`t1`t1`n"; $s = "===XQ===`n"

$script:H = New-Reply ($P1 + $P2 + "END`t2`n"); $script:A = New-Reply '' 1; Load-Apps
Check 'a complete list is shown' ($Table.Rows.Count -eq 2 -and $Table.Rows.Find('com.b')['State'] -eq $StEnabled)
$script:H = New-Reply $P1 1; $script:A = New-Reply '' 1; Load-Apps
Check 'a cut off list is not shown' ($Table.Rows.Count -eq 0) "rows=$($Table.Rows.Count)"
$all = "package:com.a`npackage:com.b`n"
$script:A = New-Reply ($s + $s + $all + $s + $all + $s); Load-Apps
Check 'the second way is used after a cut off list' ($Table.Rows.Count -eq 2 -and $Table.Rows.Find('com.b')['State'] -eq $StEnabled)
$script:H = New-Reply '' 1; $script:A = New-Reply ($s + $s + $all + $s + "package:com.a`n") 1; Load-Apps
Check 'the second way cut off is not shown' ($Table.Rows.Count -eq 0) "rows=$($Table.Rows.Count)"

$app = "A`tcom.a`tA`t0`t0`tcom.android.vending`t1`t`t`t0`n"; $q = "@@XQ@@`n"
$script:H = New-Reply ($app + "END`t1`n"); $script:A = New-Reply ($q * 10); $script:Shown = $null; Start-SuspiciousScan
Check 'a complete check shows its result' ($null -ne $script:Shown -and $script:Info.Count -eq 0) ($script:Log -join ' / ')
$script:H = New-Reply $app 1; $script:Shown = $null; $script:Info = @(); Start-SuspiciousScan
Check 'a check cut off in the app data has no result' ($null -eq $script:Shown -and $script:Info.Count -eq 1)
$script:H = New-Reply ($app + "END`t1`n"); $script:A = New-Reply ($q * 3) 1; $script:Shown = $null; $script:Info = @(); Start-SuspiciousScan
Check 'a check cut off in the settings has no result' ($null -eq $script:Shown -and $script:Info.Count -eq 1)
$err = ''; try { [void](Get-AppPermissions 'com.a') } catch { $err = "$_" }
Check 'unreadable permissions are an error, not an empty list' ($err -ne '')

$script:H = New-Reply ($P1 + $P2 + "END`t2`n"); $script:A = New-Reply '' 1; Load-Apps
$Table.Rows.Find('com.a')['Sel'] = $true
$script:ListFile = "$tmp/list.txt"; Set-Content $script:ListFile 'com.b'; Load-List
Check 'opening a list replaces the selection' ($Table.Rows.Find('com.b')['Sel'] -eq $true -and $Table.Rows.Find('com.a')['Sel'] -ne $true)

$c = @(Get-PcConflicts @('com.b', 'new[1].txt') $tmp)
Check 'only existing names are found' ($c.Count -eq 1 -and $c[0] -eq 'com.b')
Check 'nothing to replace asks nothing' ((Confirm-Overwrite (Get-PcConflicts @('new') $tmp)) -and $script:Asked -eq 0)
Check 'replacing needs a yes' (-not (Confirm-Overwrite $c) -and $script:Asked -eq 1)
$script:Answer = $true
Check 'a yes continues' ((Confirm-Overwrite $c) -eq $true)
Remove-Item -LiteralPath $tmp -Recurse -Force
Write-Host "RESULT pass=$($script:Pass) fail=$($script:Fail)"
exit $script:Fail
