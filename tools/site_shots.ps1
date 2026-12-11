# صور شرح للموقع: نافذة خصائص الملف المضغوط مع خيار إلغاء الحظر، ومجلد البرنامج بعد فك الضغط
param([string]$Zip, [string]$Folder, [string]$Out)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class W {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool r);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out RECT r, int s);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public static IntPtr Find(string part) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => { if (!IsWindowVisible(h)) return true; var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
      if (sb.ToString().Contains(part)) { found = h; return false; } return true; }, IntPtr.Zero);
    return found;
  }
}
'@
function Shot([IntPtr]$h, [string]$path) {
  [W]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Milliseconds 800
  $r = New-Object W+RECT
  if ([W]::DwmGetWindowAttribute($h, 9, [ref]$r, 16) -ne 0) { [W]::GetWindowRect($h, [ref]$r) | Out-Null }
  $w = $r.R - $r.L; $hh = $r.B - $r.T
  $bmp = New-Object System.Drawing.Bitmap($w, $hh)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($r.L, $r.T, 0, 0, (New-Object System.Drawing.Size($w, $hh)))
  $g.Dispose(); $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  "$path $w x $hh"
}
try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { }
# ملف منزل من الإنترنت: علامة المنطقة 3 تجعل ويندوز يعرض خيار إلغاء الحظر
$zipFull = (Resolve-Path $Zip).Path
Set-Content -Path $zipFull -Stream Zone.Identifier -Value "[ZoneTransfer]`r`nZoneId=3"
$sh = New-Object -ComObject Shell.Application
$item = $sh.Namespace((Split-Path $zipFull)).ParseName((Split-Path $zipFull -Leaf))
$item.InvokeVerb('properties')
$h = [IntPtr]::Zero
for ($i = 0; $i -lt 30 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $h = [W]::Find('Properties') }
if ($h -ne [IntPtr]::Zero) { Shot $h (Join-Path $Out 'site_unblock.png'); [W]::PostMessage($h, 0x10, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; Start-Sleep 2 } else { 'properties window not found' }
# مجلد البرنامج بعد فك الضغط
Start-Process explorer.exe (Resolve-Path $Folder).Path
$leaf = Split-Path $Folder -Leaf
$h2 = [IntPtr]::Zero
for ($i = 0; $i -lt 30 -and $h2 -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $h2 = [W]::Find($leaf) }
if ($h2 -ne [IntPtr]::Zero) { [W]::MoveWindow($h2, 40, 40, 900, 520, $true) | Out-Null; Start-Sleep 5; Shot $h2 (Join-Path $Out 'site_folder.png') } else { 'folder window not found' }
