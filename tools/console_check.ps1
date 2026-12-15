# يشغل البرنامج من ملف التشغيل كما يفعل المستخدم، ويسجل هل تظهر نافذة أوامر على الشاشة
param([string]$Bat, [string]$Out, [string]$Launch = "")
Add-Type @"
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class ConWin {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  public static string Snap() {
    var res = new List<string>();
    EnumWindows((h, l) => {
      if (IsWindowVisible(h)) {
        var c = new StringBuilder(256); GetClassName(h, c, 256);
        var t = new StringBuilder(256); GetWindowText(h, t, 256);
        string cls = c.ToString(), title = t.ToString();
        if (cls == "ConsoleWindowClass" || cls == "CASCADIA_HOSTING_WINDOW_CLASS" || title.Contains("XQ55") || title.Contains("powershell"))
          res.Add(cls + " '" + title + "'" + (IsIconic(h) ? " minimized" : " ON SCREEN"));
      }
      return true;
    }, IntPtr.Zero);
    return string.Join(" | ", res);
  }
}
"@
$before = @(Get-Process powershell -ErrorAction SilentlyContinue | ForEach-Object Id)
$lines = @()
$sw = [Diagnostics.Stopwatch]::StartNew()
if ($Launch) { Start-Process -FilePath $Launch } else { Start-Process -FilePath $Bat }
foreach ($ms in 500, 1000, 2000, 3000, 5000, 8000, 12000, 20000, 30000, 40000) {
  while ($sw.ElapsedMilliseconds -lt $ms) { Start-Sleep -Milliseconds 50 }
  $lines += ("{0,6} ms: {1}" -f $ms, [ConWin]::Snap())
  if ($ms -in 3000, 20000) {
    try {
      Add-Type -AssemblyName System.Windows.Forms, System.Drawing
      $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
      $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
      $g = [System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $g.Dispose()
      $bmp.Save(($Out -replace '\.txt$', "-$ms.png"), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    } catch { $lines += "shot failed: $_" }
  }
}
$lines += (Get-Process powershell, conhost, OpenConsole, WindowsTerminal -ErrorAction SilentlyContinue | ForEach-Object { "proc $($_.ProcessName) $($_.Id) '$($_.MainWindowTitle)'" })
Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.Id -and $_.Id -ne $PID } | Stop-Process -Force -ErrorAction SilentlyContinue
Get-Process adb -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$lines | Set-Content $Out
$lines
