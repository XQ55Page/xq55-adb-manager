# Checks, without a device, how the running apps and their memory are read from the text the device sends.
param([string]$Root = (Split-Path $PSScriptRoot -Parent))
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') { if ($Ok) { $script:Pass++; Write-Host "PASS  $Name" } else { $script:Fail++; Write-Host "FAIL  $Name  $Info" } }
$ast = [System.Management.Automation.Language.Parser]::ParseInput((Get-Content "$Root/app/XQ55_ADB_Manager.ps1" -Raw), [ref]$null, [ref]$null)
foreach ($st in $ast.EndBlock.Statements) { if ($st -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $st.Name -in 'Get-ProcessOwner', 'ConvertTo-Running', 'Read-Running', 'Format-Ram', 'Reset-Running', 'Show-Running') { . ([scriptblock]::Create($st.Extent.Text)) } }
$mem = @'
time,1000,2000
proc,native,surfaceflinger,300,50000,0,e
proc,fore,com.shop,101,200000,1000,a
proc,cached,com.shop:push,102,30000,N/A,e
proc,cached,com.chat,103,40000,0,a
proc,vis,com.google.android.gms.persistent,104,90000,0,e
proc,fore,com.chat,900,70000,0,a
'@
$act = @'
  *APP* UID 10101 ProcessRecord{a1 101:com.shop/u0a101}
    user #0 uid=10101 gids={}
    packageList={com.shop}
  *APP* UID 10101 ProcessRecord{a2 102:com.shop:push/u0a101}
    packageList={com.shop}
  *APP* UID 10103 ProcessRecord{a3 103:com.chat/u0a103}
    packageList={com.chat}
  *PERS* UID 10104 ProcessRecord{a4 104:com.google.android.gms.persistent/u0a104}
    packageList={com.google.android.gsf, com.google.android.gms}
  *APP* UID 1010103 ProcessRecord{a5 900:com.chat/u10a103}
    packageList={com.chat}
  *APP* UID 10105 ProcessRecord{a6 0:com.gone/u0a105}
    packageList={com.gone}
'@
$ps = "  PID   RSS NAME`n  101 260000 com.shop`n  102 80000 com.shop:push`n  103 90000 com.chat"
$r = ConvertTo-Running "$mem`n==XQ==`n$act`n==XQ==`n$ps`n==XQ==`n"
Check 'the processes of one app are added together' ($r['com.shop'].Kb -eq 230000 -and -not $r['com.shop'].Idle)
Check 'an app that is only cached is idle' ($r['com.chat'].Idle)
Check 'the copy in a second profile is not counted' ($r['com.chat'].Kb -eq 40000)
Check 'a shared process belongs to the app that carries its name' ($r.ContainsKey('com.google.android.gms') -and -not $r.ContainsKey('com.google.android.gsf'))
Check 'nothing else is listed' ($r.Count -eq 3) (($r.Keys) -join ',')
$r = ConvertTo-Running "error`n==XQ==`n$act`n==XQ==`n$ps`n==XQ==`n"
Check 'the process list is used when the device gives no measure' ($r['com.shop'].Kb -eq 340000 -and $r['com.chat'].Kb -eq 90000)
Check 'cut off text gives nothing' ((ConvertTo-Running "$mem`n==XQ==`n$act").Count -eq 0)
Check 'carriage returns change nothing' ((ConvertTo-Running ("$mem`n==XQ==`n$act`n==XQ==`n$ps`n==XQ==`n" -replace "`r?`n", "`r`n")).Count -eq 3)
Check 'the memory text' ((Format-Ram 230000 $false) -eq ([char]0x200E + '225 MB') -and (Format-Ram 0 $false) -eq '' -and (Format-Ram 40000 $true) -match '39 MB')
$full = "$mem`n==XQ==`n$act`n==XQ==`n$ps`n==XQ==`n"
[void](ConvertTo-Running $full)
Check 'a full measure is not marked as rough' (-not $script:RunRough)
$r = ConvertTo-Running "$mem`n*** SERVICE 'meminfo' DUMP TIMEOUT (60000ms) EXPIRED ***`n==XQ==`n$act`n==XQ==`n$ps`n==XQ==`n"
Check 'a measure cut by the time limit is replaced and marked as rough' ($r['com.shop'].Kb -eq 340000 -and $script:RunRough)
Check 'a process list cut by the time limit gives nothing' ((ConvertTo-Running "$mem`n==XQ==`n$act`n*** SERVICE 'activity' DUMP TIMEOUT (60000ms) EXPIRED ***`n==XQ==`n$ps`n==XQ==`n").Count -eq 0)
# The window parts are replaced by small stand-ins
$script:Asked = @(); $script:Reply = { param($c) $full }
function Invoke-Adb([string]$c) { $script:Asked += $c; return @{ Out = (& $script:Reply $c) } }
Check 'the time limit of the device is raised' ((Read-Running).Count -eq 3 -and $script:Asked.Count -eq 1 -and $script:Asked[0] -match 'dumpsys -t 60 meminfo')
$script:Asked = @(); $script:Reply = { param($c) if ($c -match '-t 60') { "Can't find service: -t`n==XQ==`n`n==XQ==`n`n==XQ==`n" } else { $full } }
Check 'an old Android without that option is read without it' ((Read-Running).Count -eq 3 -and $script:Asked.Count -eq 2)
$RunFilter = 9; $Table = New-Object System.Data.DataTable; [void]$Table.Rows.Add()
$cbFilter = [pscustomobject]@{ SelectedIndex = 9 }
function Test-DeviceReady { $true }; function Test-SameDevice { $script:Same }; function Set-Busy { }; function Write-Log { }; function Show-Hung { }
function Apply-Filter { $script:Drawn++ }; function Set-Running($m) { $script:RunRead = $true }
$script:Same = $false; Show-Running
Check 'a device lost before the reading leaves no old list on the screen' ($cbFilter.SelectedIndex -eq 0 -and -not $script:RunRead)
$script:Same = $true; $cbFilter.SelectedIndex = 9; $script:Reply = { param($c) '' }; Show-Running
Check 'a reading that failed leaves no old list on the screen' ($cbFilter.SelectedIndex -eq 0 -and -not $script:RunRead)
$script:Reply = { param($c) $full }; $script:Drawn = 0; $cbFilter.SelectedIndex = 9; Show-Running
Check 'a complete reading is drawn' ($script:RunRead -and $script:Drawn -eq 1 -and $cbFilter.SelectedIndex -eq 9)
Write-Host "RESULT pass=$($script:Pass) fail=$($script:Fail)"
if ($script:Fail) { exit 1 }
