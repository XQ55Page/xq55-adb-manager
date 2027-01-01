# On Windows: the size keys in the real window. The content grows, the window does not, and the choice is saved.
param([Parameter(Mandatory = $true)][string]$Package)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type -Namespace XQ -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, int d, UIntPtr e);'
$A = [System.Windows.Automation.AutomationElement]; $Tree = [System.Windows.Automation.TreeScope]
$dir = Join-Path $env:APPDATA 'XQ55 ADB Manager'; New-Item -ItemType Directory -Force $dir | Out-Null
Set-Content (Join-Path $dir 'no-shortcut.txt') 'declined'; Remove-Item (Join-Path $dir 'options.json'), (Join-Path $dir 'settings.json') -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Start-Process (Join-Path $Package 'XQ55 ADB Manager.bat')
function Get-Btn {
  $c = New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, 'الخيارات')
  for ($i = 0; $i -lt 120; $i++) {
    foreach ($p in @(Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $PID -and $_.MainWindowHandle -ne 0 })) { $e = $A::FromHandle($p.MainWindowHandle).FindFirst($Tree::Subtree, $c); if ($e) { $script:Win = $p.MainWindowHandle; return $e.Current.BoundingRectangle } }
    Start-Sleep -Milliseconds 500
  }
  throw 'the window did not open'
}
function Get-Saved { return [string](Get-Content (Join-Path $dir 'options.json') -Raw | ConvertFrom-Json).Zoom }
$fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Info = '') { if ($Ok) { "PASS  $Name" } else { $script:fail++; "FAIL  $Name  $Info" } }
function Press([string]$Keys, [int]$Times = 1) {
  [void][XQ.Win]::SetForegroundWindow($script:Win); Start-Sleep -Milliseconds 400
  for ($i = 0; $i -lt $Times; $i++) { [System.Windows.Forms.SendKeys]::SendWait($Keys); Start-Sleep -Milliseconds 900 }
}
[void](Get-Btn); Start-Sleep 8
$b0 = Get-Btn; $w0 = $A::FromHandle($Win).Current.BoundingRectangle
Press '^{ADD}' 5
$b1 = Get-Btn; $w1 = $A::FromHandle($Win).Current.BoundingRectangle
Check 'Ctrl and + make the content larger' ($b1.Height -ge $b0.Height * 1.3) "$($b0.Height) to $($b1.Height)"
Check 'the window keeps its size' ($w0.Width -eq $w1.Width -and $w0.Height -eq $w1.Height) "$w0 $w1"
Check 'the choice is saved' ((Get-Saved) -eq '150') (Get-Saved)
Press '^{SUBTRACT}'
Check 'Ctrl and - make it smaller' ((Get-Saved) -eq '140') (Get-Saved)
Stop-Process -Id ($A::FromHandle($Win).Current.ProcessId) -Force; Start-Sleep 2
Start-Process (Join-Path $Package 'XQ55 ADB Manager.bat'); [void](Get-Btn); Start-Sleep 8
$b2 = Get-Btn
Check 'the next start opens with the saved size' ($b2.Height -gt $b0.Height * 1.2) "$($b0.Height) to $($b2.Height)"
Press '^0'
$b3 = Get-Btn
Check 'Ctrl and 0 return to the automatic size' ((Get-Saved) -eq 'auto' -and [math]::Abs($b3.Height - $b0.Height) -le 1) "$(Get-Saved) $($b3.Height)"
# at 200 the window scrolls. A click on a list that is partly visible must not move it, or the click lands on another row
Press '^{ADD}' 10
$wr = $A::FromHandle($Win).Current.BoundingRectangle
function Get-List { return $A::FromHandle($script:Win).FindFirst($Tree::Subtree, (New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, 'قائمة التطبيقات'))) }
function Get-ListRect { $l = Get-List; if ($l) { return $l.Current.BoundingRectangle } }
$g = Get-ListRect
if (-not $g) { Check 'the list is found' $false }
else {
  "list $g window $wr"
  $y = [int][math]::Max($wr.Top + 60, [math]::Min($wr.Bottom - 30, $g.Top + 20)); $x = [int]($wr.Left + $wr.Width / 2)
  Check 'part of the list is visible' ($g.Top -lt $wr.Bottom - 40 -and $g.Bottom -gt $wr.Bottom) "$g $wr"
  [void][XQ.Win]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 300
  [XQ.Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 300
  $d = Get-ListRect
  [XQ.Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 500
  $u = Get-ListRect
  Check 'a click does not move the window content' ($d.Top -eq $g.Top -and $u.Top -eq $g.Top) "$($g.Top) $($d.Top) $($u.Top)"
}
if ($fail) { exit 1 }
