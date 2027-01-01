# On Windows: the size keys in the real window. The content grows, the window does not, and the choice is saved.
param([Parameter(Mandatory = $true)][string]$Package)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, WindowsBase, System.Windows.Forms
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
# the options button shows how far the content has moved; the list starts below the count line under it
$below = 235
for ($i = 0; $i -lt 30; $i++) {
  $o = Get-Btn
  if ($o.Bottom + $below -lt $wr.Bottom - 20) { break }
  [void][XQ.Win]::SetCursorPos([int]($wr.Right - 20), [int]($wr.Top + 200)); [XQ.Win]::mouse_event(0x800, 0, 0, -120, [UIntPtr]::Zero); Start-Sleep -Milliseconds 300
}
$x = [int]($wr.Left + $wr.Width / 2); $y = [int]($o.Bottom + $below)
$el = $A::FromPoint((New-Object System.Windows.Point($x, $y)))
"list: $($el.Current.ControlType.ProgrammaticName) $($el.Current.BoundingRectangle) window $wr options $o"
# the search box takes the focus first, so the list receives it with the click
[void][XQ.Win]::SetCursorPos($x, [int]($o.Top - 42)); Start-Sleep -Milliseconds 200
[XQ.Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [XQ.Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 600
"list focus before: $($A::FocusedElement.Current.ControlType.ProgrammaticName) $($A::FocusedElement.Current.Name)"
$o = Get-Btn
Check 'part of the list is visible' ($el.Current.BoundingRectangle.Bottom -gt $wr.Bottom - 12)
[void][XQ.Win]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 300
[XQ.Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 300
$d = Get-Btn
[XQ.Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 500
$u = Get-Btn
"list focus after: $($A::FocusedElement.Current.ControlType.ProgrammaticName) $($A::FocusedElement.Current.Name)"
Check 'a click does not move the window content' ($d.Top -eq $o.Top -and $u.Top -eq $o.Top) "$($o.Top) $($d.Top) $($u.Top)"
for ($i = 0; $i -lt 30; $i++) { Press '{TAB}' 1; $k = Get-Btn; if ($k.Top -ne $u.Top) { break } }
Check 'the Tab key brings the next part into view' ($k.Top -lt $u.Top) "$($u.Top) $($k.Top)"
Add-Type -AssemblyName System.Drawing
$bm = New-Object System.Drawing.Bitmap([int]$wr.Width, [int]$wr.Height); $gr = [System.Drawing.Graphics]::FromImage($bm); $gr.CopyFromScreen([int]$wr.Left, [int]$wr.Top, 0, 0, $bm.Size)
$sm = New-Object System.Drawing.Bitmap($bm, 480, [int](480 * $wr.Height / $wr.Width)); $ms = New-Object IO.MemoryStream; $sm.Save($ms, [System.Drawing.Imaging.ImageFormat]::Jpeg)
"SHOTB64 $([Convert]::ToBase64String($ms.ToArray()))"
if ($fail) { exit 1 }
