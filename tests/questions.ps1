# Without a device: every question names its action on the button, deleting is marked as dangerous,
# the Windows 11 corner and button sizes stay, and the icon holds all its sizes.
param([string]$Root = (Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference = 'Stop'
$pass = 0; $fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') { if ($Ok) { $script:pass++; "PASS  $Name" } else { $script:fail++; "FAIL  $Name  $Info" } }
$src = [IO.File]::ReadAllText("$Root/app/XQ55_ADB_Manager.ps1", (New-Object Text.UTF8Encoding($true)))
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tk, [ref]$er)
$C = [System.Management.Automation.Language.CommandAst]
$asks = @($ast.FindAll({ param($n) $n -is $C -and $n.GetCommandName() -eq 'Ask-YesNo' }, $true))
Check 'the questions are found' ($asks.Count -ge 13) "$($asks.Count)"
$bare = @($asks | Where-Object { $_.CommandElements.Count -lt 3 -or $_.CommandElements[2] -is [System.Management.Automation.Language.CommandParameterAst] })
Check 'every question names its action' ($bare.Count -eq 0) (($bare | ForEach-Object { $_.Extent.StartLineNumber }) -join ', ')
$yn = @($asks | Where-Object { $_.Extent.Text -match "'(نعم|لا)'" })
Check 'no button says only yes or no' ($yn.Count -eq 0) "$($yn.Count)"
$del = @($asks | Where-Object { $_.Extent.Text -match '\$Title' })
Check 'deleting and clearing data are marked as dangerous' ($del.Count -eq 1 -and $del[0].Extent.Text -match '-Danger:' -and $del[0].Extent.Text -match "'حذف', 'مسح البيانات'") ''
$unlock = @($asks | Where-Object { $_.Extent.Text -match 'فتح القفل' })
Check 'unlocking the dangerous apps is marked as dangerous' ($unlock.Count -eq 1 -and $unlock[0].Extent.Text -match '-Danger') ''
$fns = @{}; foreach ($f in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $fns[$f.Name] = $f.Extent.Text }
Check 'the question starts on the safe button and has no default' ($fns['Show-Ask'] -match '\$bNo\.Focus\(\)' -and $fns['Show-Ask'] -notmatch '\$f\.AcceptButton') ''
Check 'the risk window starts on cancel' ($fns['Confirm-Risky'] -match '\$f\.AcceptButton = \$bCancel' -and $fns['Confirm-Risky'] -match '\$bCancel\.Focus\(\)') ''
Check 'dangerous apps still need the agreement box' ($fns['Confirm-Risky'] -match '\$bGo\.Enabled = \$false') ''
Check 'the names of file types have no brackets, which Windows turns around in Arabic' ($src -notmatch "Filter = '[^'|]*\(") ''
$drawn = @([regex]::Matches($src, '(?m)^\s*\$(\w+)\.Add_Paint\(') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique | Where-Object { $_ -ne 'b' })
$still = @($drawn | Where-Object { -not $src.Contains("`$$_.Add_Resize({ `$this.Invalidate() })") })
# the status icon never changes its size
Check 'what the program draws is drawn again when its size changes' ($drawn.Count -ge 4 -and $still.Count -le 1) ($still -join ', ')
Check 'the hints close at once, without fading over the next button' ($src.Contains('$Tip.UseFading = $false') -and $src.Contains('$Tip.UseAnimation = $false')) ''
Check 'permissions change from the keyboard too' ($fns['Show-Permissions'] -match "KeyCode -eq 'Space'") ''
Check 'one press of Space changes a permission once' ($fns['Show-Permissions'] -match 'Add_KeyUp') ''
. ([scriptblock]::Create($fns['Get-ShortReply']))
$long = Get-ShortReply ((1..60 | ForEach-Object { "line $_ " + ('x' * 300) }) -join "`r`n")
Check 'a long adb reply is shortened' (($long -split "`n").Count -eq 5 -and $long.Length -lt 800 -and (Get-ShortReply 'connected') -eq 'connected') "$($long.Length)"
Check 'corners are 4' ($src -match '\$script:RadiusCard = S 4; \$script:RadiusControl = S 4') ''
$b = [IO.File]::ReadAllBytes("$Root/app/assets/xq55-adb.ico"); $sizes = @(); $bad = @()
for ($i = 0; $i -lt [BitConverter]::ToUInt16($b, 4); $i++) {
  $o = 6 + 16 * $i; $z = [int]$b[$o]; if ($z -eq 0) { $z = 256 }; $sizes += $z
  $at = [BitConverter]::ToUInt32($b, $o + 12); $png = ($b[$at] -eq 0x89)
  if ($png -ne ($z -eq 256) -or $at + [BitConverter]::ToUInt32($b, $o + 8) -gt $b.Length) { $bad += $z }
}
Check 'the icon holds all its sizes' (($sizes -join ' ') -eq '16 20 24 30 32 36 40 48 64 128 256') ($sizes -join ' ')
Check 'only the size 256 is a PNG' ($bad.Count -eq 0) ($bad -join ' ')
"RESULT pass=$pass fail=$fail"
exit $fail
