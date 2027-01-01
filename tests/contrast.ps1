# On Windows: the names a screen reader gets in the real window, then high contrast turned on while the program is open.
param([Parameter(Mandatory = $true)][string]$Package)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
# the names as MSAA gives them, where the .NET windows publish their names for screen readers
Add-Type -ReferencedAssemblies Accessibility -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class XQAcc {
  delegate bool EP(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EP e, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("oleacc.dll")] static extern int AccessibleObjectFromWindow(IntPtr h, uint id, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out Accessibility.IAccessible a);
  public static List<string[]> Read(IntPtr top) {
    var r = new List<string[]>();
    EnumChildWindows(top, (h, l) => {
      if (!IsWindowVisible(h)) return true;
      var c = new StringBuilder(200); GetClassNameW(h, c, 200);
      Guid g = new Guid("618736E0-3C3D-11CF-810C-00AA00389B71"); Accessibility.IAccessible a;
      if (AccessibleObjectFromWindow(h, 0xFFFFFFFC, ref g, out a) != 0 || a == null) { r.Add(new[] { c.ToString(), "?", "", "0" }); return true; }
      string n = ""; try { n = a.get_accName(0) ?? ""; } catch (Exception e) { n = "ERR " + e.Message; }
      int st = 0; try { st = Convert.ToInt32(a.get_accState(0)); } catch (Exception) { st = -1; }
      r.Add(new[] { c.ToString(), Convert.ToString(a.get_accRole(0)), n, ((st & 0x100000) != 0) ? "1" : "0" });
      return true;
    }, IntPtr.Zero);
    return r;
  }
}
'@
Add-Type -Namespace XQ -Name Sys -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] public struct HC { public int cbSize; public int dwFlags; public string scheme; }
[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool SystemParametersInfoW(uint a, uint b, ref HC c, uint d);
[DllImport("user32.dll")] public static extern int GetSysColor(int i);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
public static bool Set(bool on) { HC h = new HC(); h.cbSize = Marshal.SizeOf(typeof(HC)); h.dwFlags = on ? 3 : 2; h.scheme = "High Contrast Black"; return SystemParametersInfoW(0x43, (uint)h.cbSize, ref h, 2); }
'@
# another window of the test machine can lie over the program
Add-Type -Namespace XQ -Name Front -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint f); [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int c, uint f); public static void Up(IntPtr h) { SetWindowPos(h, (IntPtr)(-1), 0, 0, 0, 0, 3); SetWindowPos(h, (IntPtr)(-2), 0, 0, 0, 0, 3); SetForegroundWindow(h); }'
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
$list = @()
for ($i = 0; $i -lt 20 -and $list.Count -lt 20; $i++) { if ($i) { Start-Sleep 1; $win = Get-Window }; $list = [XQAcc]::Read([IntPtr]$win.Current.NativeWindowHandle) }
foreach ($x in $list) { "ACC $($x[0] -replace '\.app\..*$', '') role=$($x[1]) focus=$($x[3]) name=$(($x[2] -replace '\s+', ' '))" }
foreach ($n in 'الجهاز', 'التطبيقات المعروضة', 'بحث', 'أمر للجهاز بعد adb shell', 'السجل', 'قائمة التطبيقات', 'بحث:', 'XQ55 ADB Manager') {
  if (-not @($list | Where-Object { $_[2] -ceq $n }).Count) { throw "A screen reader does not find the name: $n" }
}
'PASS  the fields, lists and drawn texts have names'
# role 10 is an empty container, which never takes the focus
$no = @($list | Where-Object { $_[3] -eq '1' -and $_[1] -ne '10' -and -not $_[2] })
if ($no.Count) { throw ('Without a name: ' + (($no | ForEach-Object { "$($_[0]) role $($_[1])" }) -join ' | ')) }
'PASS  nothing that takes the focus is without a name'
try {
  if (-not [XQ.Sys]::Set($true)) { throw 'Windows did not turn high contrast on' }
  [void](Find-Name 'إعادة التشغيل' 30); 'PASS  the program asks to restart'
  # another program of the test machine can hold the focus: bring the question to the front, and only then read its focused button
  Start-Sleep 1; $dlg = [System.Windows.Automation.TreeWalker]::ControlViewWalker.GetParent((Find-Name 'إعادة التشغيل' 5))
  for ($n = 1; $n -le 5 -and $A::FocusedElement.Current.ProcessId -ne $first; $n++) { "the focus is in another program: $($A::FocusedElement.Current.Name)"; [XQ.Front]::Up([IntPtr]$dlg.Current.NativeWindowHandle); Start-Sleep -Milliseconds 500 }
  $fo = $A::FocusedElement.Current.Name
  if ($fo -cne 'لاحقا') { throw "The question does not start on the safe button: $fo" }; 'PASS  the question starts on the safe button'
  [XQ.Front]::Up([IntPtr]$dlg.Current.NativeWindowHandle); Start-Sleep -Milliseconds 500
  # The colors change while the question opens, so a click can miss: click again as long as the question is there
  for ($n = 1; $n -le 5; $n++) {
    try { $b = (Find-Name 'إعادة التشغيل' 5).Current.BoundingRectangle } catch { break }
    "click $n at $([int]$b.X),$([int]$b.Y) size $([int]$b.Width)x$([int]$b.Height)"
    [void][XQ.Sys]::SetCursorPos([int]($b.X + $b.Width / 2), [int]($b.Y + $b.Height / 2)); Start-Sleep -Milliseconds 500
    [XQ.Sys]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80; [XQ.Sys]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    for ($i = 0; $i -lt 16 -and (Get-Process -Id $first -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    if (-not (Get-Process -Id $first -ErrorAction SilentlyContinue)) { break }
  }
  $win = Get-Window; Start-Sleep 8
  if ($win.Current.ProcessId -eq $first) { throw 'the program did not restart' }; 'PASS  the program restarts'
  [XQ.Front]::Up([IntPtr]$win.Current.NativeWindowHandle); Start-Sleep 1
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
