# On Windows: the names a screen reader gets in the real window, then high contrast turned on while the program is open.
param([Parameter(Mandatory = $true)][string]$Package)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type -Namespace XQ -Name Sys -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] public struct HC { public int cbSize; public int dwFlags; public string scheme; }
[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool SystemParametersInfoW(uint a, uint b, ref HC c, uint d);
[DllImport("user32.dll")] public static extern int GetSysColor(int i);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
public static bool Set(bool on) { HC h = new HC(); h.cbSize = Marshal.SizeOf(typeof(HC)); h.dwFlags = on ? 3 : 2; h.scheme = "High Contrast Black"; return SystemParametersInfoW(0x43, (uint)h.cbSize, ref h, 2); }
'@
[void][XQ.Sys]::SetProcessDPIAware()
$A = [System.Windows.Automation.AutomationElement]; $Tree = [System.Windows.Automation.TreeScope]; $True_ = [System.Windows.Automation.Condition]::TrueCondition
$dir = Join-Path $env:APPDATA 'XQ55 ADB Manager'; New-Item -ItemType Directory -Force $dir | Out-Null
Set-Content (Join-Path $dir 'no-shortcut.txt') 'declined'; Remove-Item (Join-Path $dir 'options.json') -ErrorAction SilentlyContinue
function Find-Name([string]$Name, [int]$Seconds = 60) {
  $c = New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $Name)
  for ($i = 0; $i -lt $Seconds * 2; $i++) {
    foreach ($p in @(Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $PID })) {
      $pc = New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, $p.Id)
      foreach ($w in $A::RootElement.FindAll($Tree::Children, $pc)) { $e = $w.FindFirst($Tree::Subtree, $c); if ($e) { return $e } }
    }
    Start-Sleep -Milliseconds 500
  }
  throw "Not found on screen: $Name"
}
function Get-Window { return $A::FromHandle((Get-Process -Id (Find-Name 'الخيارات').Current.ProcessId).MainWindowHandle) }
# the previous test leaves its program open
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { }
Start-Process (Join-Path $Package 'XQ55 ADB Manager.bat')
[void](Find-Name 'الخيارات'); Start-Sleep 8
$win = Get-Window; $first = $win.Current.ProcessId
foreach ($n in 'الجهاز', 'التطبيقات المعروضة', 'بحث', 'أمر للجهاز بعد adb shell', 'السجل', 'قائمة التطبيقات', 'بحث:') {
  if (-not $win.FindFirst($Tree::Subtree, (New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $n)))) { throw "A screen reader does not find the name: $n" }
}
'PASS  the fields and lists have names'
$no = @($win.FindAll($Tree::Subtree, $True_) | Where-Object { $_.Current.IsKeyboardFocusable -and -not $_.Current.Name })
if ($no.Count) { throw ('Without a name: ' + (($no | ForEach-Object { "$($_.Current.ControlType.ProgrammaticName) $($_.Current.ClassName) $($_.Current.BoundingRectangle)" }) -join ' | ')) }
'PASS  nothing that takes the focus is without a name'
try {
  if (-not [XQ.Sys]::Set($true)) { throw 'Windows did not turn high contrast on' }
  [void](Find-Name 'تغير وضع التباين في ويندوز. هل تعيد تشغيل البرنامج الآن ليأخذ ألوانه؟' 30); 'PASS  the program asks to restart'
  (Find-Name 'Yes' 10).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
  for ($i = 0; $i -lt 60 -and (Get-Process -Id $first -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
  $win = Get-Window; Start-Sleep 8
  if ($win.Current.ProcessId -eq $first) { throw 'the program did not restart' }; 'PASS  the program restarts'
  $r = $win.Current.BoundingRectangle
  $m = New-Object System.Drawing.Bitmap([int]$r.Width, [int]$r.Height); $g = [System.Drawing.Graphics]::FromImage($m)
  $g.CopyFromScreen([int]$r.X, [int]$r.Y, 0, 0, $m.Size)
  $sys = @(5, 8, 13, 14, 17 | ForEach-Object { $c = [XQ.Sys]::GetSysColor($_); '{0:X2}{1:X2}{2:X2}' -f ($c -band 255), (($c -shr 8) -band 255), (($c -shr 16) -band 255) })
  $seen = @{}; for ($y = 60; $y -lt $m.Height - 20; $y += 7) { for ($x = 20; $x -lt $m.Width - 20; $x += 7) { $c = $m.GetPixel($x, $y); $k = '{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B; $seen[$k]++ } }
  $all = ($seen.Values | Measure-Object -Sum).Sum; "system colors: $($sys -join ' '), window color on $([int](100 * $seen[$sys[0]] / $all)) % of the window"
  $sm = New-Object System.Drawing.Bitmap($m, [int]($m.Width * 0.6), [int]($m.Height * 0.6)); $ms = New-Object IO.MemoryStream; $sm.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
  $t = [Convert]::ToBase64String($ms.ToArray()); for ($k = 0; $k -lt $t.Length; $k += 4000) { 'SHOT ' + $t.Substring($k, [math]::Min(4000, $t.Length - $k)) }
  if ($seen[$sys[0]] -lt 0.7 * $all) { throw 'the window does not use the Windows colors' }; 'PASS  the window uses the Windows colors'
} finally { [void][XQ.Sys]::Set($false) }
exit 0
