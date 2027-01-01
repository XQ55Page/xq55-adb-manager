# Checks, without a window, which size is used for each choice and screen.
param([string]$Root = (Split-Path $PSScriptRoot -Parent))
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok) { if ($Ok) { $script:Pass++; Write-Host "PASS  $Name" } else { $script:Fail++; Write-Host "FAIL  $Name" } }
$ast = [System.Management.Automation.Language.Parser]::ParseInput((Get-Content "$Root/app/XQ55_ADB_Manager.ps1" -Raw), [ref]$null, [ref]$null)
foreach ($st in $ast.EndBlock.Statements) {
  if (($st -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $st.Name -in 'Get-ScreenClass', 'ConvertTo-ZoomValue', 'Get-Zoom', 'Step-Zoom', 'Get-FitScale', 'SD') -or $st.Extent.Text.StartsWith('$ZoomLevels =')) { . ([scriptblock]::Create($st.Extent.Text)) }
}
Check 'the automatic size follows the screen' ((Get-Zoom 'auto' 1920) -eq 1 -and (Get-Zoom 'auto' 2560) -eq 1.15 -and (Get-Zoom 'auto' 3840) -eq 1.3)
Check 'the automatic size never goes under 100' ((Get-Zoom 'auto' 1280) -eq 1)
Check 'a chosen screen is used on any screen' ((Get-Zoom 'hd' 3840) -eq 0.9 -and (Get-Zoom '4k' 1280) -eq 1.3)
Check 'a chosen percentage is used' ((Get-Zoom 150 1920) -eq 1.5)
Check 'a saved size is read back' ((ConvertTo-ZoomValue ('{"Z":125}' | ConvertFrom-Json).Z) -is [int] -and (ConvertTo-ZoomValue 'qhd') -eq 'qhd')
Check 'a damaged saved size becomes automatic' (@(5, 900, 'x', $null, '' | Where-Object { (ConvertTo-ZoomValue $_) -ne 'auto' }).Count -eq 0)
function Set-Zoom($v) { $script:Got = $v }
$r = foreach ($c in @(1.0, 1), @(1.0, -1), @(1.15, 1), @(1.15, -1), @(1.3, 1), @(2.0, 1), @(0.8, -1)) { $script:Zoom = $c[0]; Step-Zoom $c[1]; $script:Got }
Check 'the keys go to the next ten and stop at 80 and 200' (($r -join ',') -eq '110,90,120,110,140,200,80')
$Dpi = 1.0; function Get-ScreenArea { [pscustomobject]@{ Width = 1366; Height = 728 } }
$Scale = 1.0; Check 'a small window keeps the chosen size when it fits' ((Get-FitScale 640 520) -eq 1)
$Scale = 2.0; $f = Get-FitScale 900 620
Check 'a small window never grows past the screen' ($f -lt 2 -and 900 * $f -le 1346.1 -and 620 * $f -le 680.1)
Write-Host "RESULT pass=$($script:Pass) fail=$($script:Fail)"
if ($script:Fail) { exit 1 }
