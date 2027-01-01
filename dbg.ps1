param($Fd)
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop } catch { "resolution: $_" }
try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { }
$env:XQ55_WA = '1920x1032'
$p = "$Fd\XQ55_ADB_Manager.ps1"; $src = [IO.File]::ReadAllText($p)
$mk = $src.IndexOf("Show-Ask 'لم تحدد أي تطبيق. ضع"); $nl = $src.IndexOf("`n", $mk) + 1
$src = $src.Insert($nl, "  Set-Content (`$env:XQ55_PREVIEW -replace '\.png`$', '_done.txt') 'done'; `$form.Close(); return`n")
$type = @"
if (-not ('DZ' -as [type])) { Add-Type -TypeDefinition 'using System; using System.Text; using System.Runtime.InteropServices; public class DZ { [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint c); [DllImport("user32.dll")] static extern IntPtr GetTopWindow(IntPtr h); [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] static extern int GetWindowText(IntPtr h, StringBuilder s, int n); [DllImport("user32.dll")] static extern int GetClassName(IntPtr h, StringBuilder s, int n); public static string All(IntPtr m, IntPtr d) { StringBuilder o = new StringBuilder(); IntPtr h = GetTopWindow(IntPtr.Zero); int z = 0; while (h != IntPtr.Zero && z < 400) { if (IsWindowVisible(h)) { StringBuilder t = new StringBuilder(60), c = new StringBuilder(60); GetWindowText(h, t, 60); GetClassName(h, c, 60); o.Append((h == m ? "MAIN" : h == d ? "DIALOG" : c + "/" + t) + ((GetWindowLong(h, -20) & 8) != 0 ? "^" : "") + (h == GetForegroundWindow() ? "*" : "") + " > "); } h = GetWindow(h, 2); z++; } return o.ToString() + " owner=" + (GetWindow(d, 4) == m); } }' }
      Add-Content 'C:\dbg.txt' ("px=`$(`$px.ToArgb() -eq `$this.BackColor.ToArgb()) z: " + [DZ]::All(`$form.Handle, `$this.Handle))
"@
$src = $src.Replace("      if (`$px.ToArgb() -ne", "      $type`n      if (`$px.ToArgb() -ne")
$real = $src.Replace('{ $frm.TopMost = $true; $frm.Activate() }', '{ if ($frm -eq $form) { $frm.Activate() } }')
"replaced: $($real -ne $src) $($src.Contains('class DZ'))"
foreach ($k in 'T1', 'R1', 'T2', 'R2', 'T3', 'R3') {
  $c = $src; if ($k[0] -eq 'R') { $c = $real }
  [IO.File]::WriteAllText($p, $c, (New-Object Text.UTF8Encoding($true))); Set-Content C:\dbg.txt ''
  $env:XQ55_PREVIEW = "$env:TEMP\$k.png"
  Start-Process (Join-Path (Split-Path $Fd) 'XQ55 ADB Manager.bat')
  for ($i = 0; $i -lt 60 -and -not (Test-Path "$env:TEMP\${k}_done.txt"); $i++) { Start-Sleep 1 }
  Get-Content C:\dbg.txt | Where-Object { $_ } | ForEach-Object { "DBG $k $_" }; Start-Sleep 2
}
