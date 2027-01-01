# Switches the language from the Options button in the real program on Windows, there and back, using UI Automation.
param([Parameter(Mandatory = $true)][string]$Package)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
$A = [System.Windows.Automation.AutomationElement]; $Tree = [System.Windows.Automation.TreeScope]
$dir = Join-Path $env:APPDATA 'XQ55 ADB Manager'; New-Item -ItemType Directory -Force $dir | Out-Null
Set-Content (Join-Path $dir 'no-shortcut.txt') 'declined'
Remove-Item (Join-Path $dir 'options.json') -ErrorAction SilentlyContinue
function Find-Name([string]$Name, [int]$Seconds = 60) {
  $c = New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $Name)
  for ($i = 0; $i -lt $Seconds * 2; $i++) {
    foreach ($p in @(Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $PID })) {
      $pc = New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, $p.Id)
      foreach ($w in $A::RootElement.FindAll($Tree::Children, $pc)) { $e = $w.FindFirst($Tree::Subtree, $c); if ($e) { return $e } }
    }
    Start-Sleep -Milliseconds 500
  }
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $g = [System.Drawing.Graphics]::FromImage($m); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $ms = New-Object IO.MemoryStream; $m.Save($ms, [System.Drawing.Imaging.ImageFormat]::Jpeg)
  $t = [Convert]::ToBase64String($ms.ToArray()); for ($k = 0; $k -lt $t.Length; $k += 4000) { 'SHOT ' + $t.Substring($k, [math]::Min(4000, $t.Length - $k)) | Out-Host }
  throw "Not found on screen: $Name"
}
Add-Type -Namespace XQ -Name Mouse -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e); [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[void][XQ.Mouse]::SetProcessDPIAware()
# another window of the test machine can lie over the program
Add-Type -Namespace XQ -Name Front -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint f); [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int c, uint f); public static void Up(IntPtr h) { SetWindowPos(h, (IntPtr)(-1), 0, 0, 0, 0, 3); SetWindowPos(h, (IntPtr)(-2), 0, 0, 0, 0, 3); SetForegroundWindow(h); }'
function To-Front($e) {
  $w = [System.Windows.Automation.TreeWalker]::ControlViewWalker; while ($e -and -not $e.Current.NativeWindowHandle) { $e = $w.GetParent($e) }
  $h = [XQ.Front]::GetAncestor([IntPtr]$e.Current.NativeWindowHandle, 2)
  for ($i = 0; $i -lt 10 -and [XQ.Front]::GetForegroundWindow() -ne $h; $i++) { [XQ.Front]::Up($h); Start-Sleep -Milliseconds 300 }
}
function Press($e) {
  To-Front $e
  $r = $e.Current.BoundingRectangle
  [void][XQ.Mouse]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 300
  [XQ.Mouse]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [XQ.Mouse]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 700
}
function Lang { return (Get-Content (Join-Path $dir 'options.json') -Raw | ConvertFrom-Json).Lang }
# other windows must not cover the program
try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { }
Start-Process (Join-Path $Package 'XQ55 ADB Manager.bat')
# the menu items are not visible to UI Automation, so the language, the first item, is chosen from the keyboard
$o = Find-Name 'الخيارات'; 'PASS  starts in Arabic'
Start-Sleep 8
Press $o; [System.Windows.Forms.SendKeys]::SendWait('{DOWN}{ENTER}')
$o = Find-Name 'Options'; if ((Lang) -ne 'en') { throw 'English was not saved' }; 'PASS  restarts in English'
Start-Sleep 8
Press $o; [System.Windows.Forms.SendKeys]::SendWait('{DOWN}{ENTER}')
[void](Find-Name 'الخيارات'); if ((Lang) -ne 'ar') { throw 'Arabic was not saved' }; 'PASS  restarts in Arabic'
Start-Sleep 5
# a file dragged from another program is dropped on the list and on the log
$src = Join-Path $env:TEMP 'xq55-drag.ps1'; $txt = Join-Path $env:TEMP 'xq55-note.txt'; Set-Content $txt 'x'
@'
param($File)
$trace = "$File.log"; Set-Content $trace 'ready'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$f = New-Object System.Windows.Forms.Form; $f.Text = 'XQDRAG'; $f.TopMost = $true; $f.StartPosition = 'Manual'; $f.Location = '0,0'; $f.Size = '220,160'
$l = New-Object System.Windows.Forms.Label; $l.Text = 'XQDRAGME'; $l.Dock = 'Fill'; $f.Controls.Add($l)
$script:Last = ''
$l.Add_GiveFeedback({ param($s, $e) $t = "$($e.Effect) at $([System.Windows.Forms.Cursor]::Position)"; if ($t -ne $script:Last) { $script:Last = $t; Add-Content $trace $t } })
$l.Add_MouseDown({ Add-Content $trace 'mouse down'; $d = New-Object System.Windows.Forms.DataObject; $d.SetData([System.Windows.Forms.DataFormats]::FileDrop, [string[]]@($File)); Add-Content $trace "result $($l.DoDragDrop($d, 'Copy'))" })
# started hidden, so the first Show is ignored by Windows
$f.Show(); $f.Hide(); $f.Show()
[System.Windows.Forms.Application]::Run($f)
'@ | Set-Content $src
$drag = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$src`" `"$txt`""
$me = Find-Name 'XQDRAGME'; $from = $me.Current.BoundingRectangle
# a hint can be open too, so the window is the one that holds the button
$win = Find-Name 'الخيارات'; while (-not $win.Current.NativeWindowHandle) { $win = [System.Windows.Automation.TreeWalker]::ControlViewWalker.GetParent($win) }
$win = $A::FromHandle([XQ.Front]::GetAncestor([IntPtr]$win.Current.NativeWindowHandle, 2)); $wr = $win.Current.BoundingRectangle
$lr = @($win.FindAll($Tree::Subtree, [System.Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.ClassName -match 'RichEdit' })[0].Current.BoundingRectangle
if ($lr.Width -lt 100) {
  "window $wr"; @($win.FindAll($Tree::Subtree, [System.Windows.Automation.Condition]::TrueCondition)) | Where-Object { $_.Current.ClassName -match 'RichEdit|BUTTON' } | ForEach-Object { "$($_.Current.ClassName) [$($_.Current.Name)] $($_.Current.BoundingRectangle) off $($_.Current.IsOffscreen)" }
  try { [void](Find-Name 'XQ55 shows the screen' 1) } catch { 'screen above' }
  throw 'the log was not found'
}
function Move-To([double]$X, [double]$Y) { [void][XQ.Mouse]::SetCursorPos([int]$X, [int]$Y); [XQ.Mouse]::mouse_event(1, 1, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 250 }
foreach ($t in @('list', ($wr.X + $wr.Width / 2), ($wr.Y + $wr.Height * 0.4)), @('log', ($lr.X + $lr.Width / 2), ($lr.Y + $lr.Height / 2))) {
  Move-To ($from.X + 60) ($from.Y + 60); [XQ.Mouse]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 400
  Move-To ($from.X + 90) ($from.Y + 70); Move-To ($t[1] - 10) ($t[2] - 5); Move-To $t[1] $t[2]
  [XQ.Mouse]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
  Start-Sleep 1; "TRACE $($t[0]) target $($t[1]),$($t[2]): $((Get-Content "$txt.log") -join ' | ')"
  [void](Find-Name 'الملفات التي أفلتها ليست تطبيقات. الصيغ المقبولة: APK وAPKS وXAPK وAPKM.' 15); "PASS  a file dropped on the $($t[0]) reaches the program"
  [System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep 1
}
Stop-Process -Id $drag.Id
$n = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' }).Count
if ($n -ne 1) { throw "running copies: $n" }; 'PASS  one copy is running'
