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
function Press($e) {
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
$n = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' }).Count
if ($n -ne 1) { throw "running copies: $n" }; 'PASS  one copy is running'
