# On Windows, without a device: every line of the log is read in its own direction, the last one too.
param([string]$App = (Join-Path $PSScriptRoot '..\app\XQ55_ADB_Manager.ps1'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $App).Path, [ref]$null, [ref]$null)
foreach ($n in 'Add-LogLine', 'Show-LogText', 'Show-LogEnd', 'Write-Log') {
  $d = $ast.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n }, $true)
  if (-not $d) { throw "function not found: $n" }; . ([scriptblock]::Create($d.Extent.Text))
}
$Rtl = $true; $ArabicRx = [regex]'[\u0600-\u06FF]'
$script:LogPending = New-Object System.Collections.Generic.List[string]; $script:LogParas = New-Object System.Collections.Generic.List[string]
$f = New-Object System.Windows.Forms.Form; $f.ClientSize = '1200,400'; $f.StartPosition = 'Manual'; $f.Location = '0,0'
$logBox = New-Object System.Windows.Forms.RichTextBox; $logBox.Dock = 'Fill'; $logBox.WordWrap = $false; $logBox.Font = New-Object System.Drawing.Font('Segoe UI', 10); $f.Controls.Add($logBox); $f.Show()
$fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') { if ($Ok) { "PASS  $Name" } else { $script:fail++; "FAIL  $Name  $Info" } }
# A: the first letter is on the right of the last one, so the line is read from the right
function Get-Directions {
  $r = ''; $at = 0
  foreach ($l in $logBox.Lines) { if ($l) { if ($logBox.GetPositionFromCharIndex($at).X -gt $logBox.GetPositionFromCharIndex($at + $l.Length - 1).X) { $r += 'A' } else { $r += 'E' } } else { $r += '-' }; $at += $l.Length + 1 }
  return $r
}
Write-Log 'adb version'; Check 'one English line' ((Get-Directions) -ceq 'E') (Get-Directions)
Write-Log 'جرب منفذ USB آخر في جهازك'; Check 'Arabic after English is read from the right at once' ((Get-Directions) -ceq 'EA') (Get-Directions)
Write-Log 'تم تحميل 5 تطبيق'; Check 'Arabic after Arabic' ((Get-Directions) -ceq 'EAA') (Get-Directions)
Add-LogLine 'Exception at line one'; Check 'English after Arabic is read from the left at once' ((Get-Directions) -ceq 'EAAE') (Get-Directions)
Write-Log 'انتهى الحذف من USB الآن'; Check 'the lines before stay as they were' ((Get-Directions) -ceq 'EAAEA') (Get-Directions)
Check 'no empty line at the end' ($logBox.Lines.Count -eq 5) "$($logBox.Lines.Count)"
$f.Close(); "failed: $fail"
if ($fail) { exit 1 }
exit 0
