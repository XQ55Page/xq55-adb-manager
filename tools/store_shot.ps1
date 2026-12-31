# للصور فقط: يعدل نسخة الاختبار حتى تتسع النافذة لأكثر من الشاشة، وتُلتقط أجزاء ثم تُجمع. لا يمس البرنامج المنشور
param([string]$File)
$enc = New-Object System.Text.UTF8Encoding($true)
$s = [IO.File]::ReadAllText($File)
$i = $s.IndexOf('function Save-Shot(', [StringComparison]::Ordinal); $j = $s.IndexOf("`nfunction ", $i + 10, [StringComparison]::Ordinal)
$fn = @'
function Save-Shot($frm, [string]$Path) {
  if ($Path -notmatch '_(clean|wifi)\.png$') { return }
  $frm.TopMost = $true; $frm.Activate()
  $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $w = $frm.Width; $h = $frm.Height; $tw = $scr.Width - 20; $th = $scr.Height - 80
  $bmp = New-Object System.Drawing.Bitmap($w, $h); $g = [System.Drawing.Graphics]::FromImage($bmp)
  $xs = @(0); if ($w -gt $tw) { $xs += ($w - $tw) }
  $ys = @(0); if ($h -gt $th) { $ys += ($h - $th) }
  [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(($scr.Width - 1), ($scr.Height - 1))
  foreach ($y in $ys) { foreach ($x in $xs) {
    $frm.Location = New-Object System.Drawing.Point((-$x), (-$y)); $frm.Refresh()
    for ($k = 0; $k -lt 12; $k++) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
    $sz = New-Object System.Drawing.Size([math]::Min($tw, $w - $x), [math]::Min($th, $h - $y))
    $g.CopyFromScreen((New-Object System.Drawing.Point(0, 0)), (New-Object System.Drawing.Point($x, $y)), $sz)
  } }
  $g.Dispose(); $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}
'@
$s = $s.Substring(0, $i) + $fn + $s.Substring($j)
$k = $s.IndexOf('$form.Size = New-Object', [StringComparison]::Ordinal)
$s = $s.Insert($k, "`$form.MaximumSize = New-Object System.Drawing.Size(4000, 3000)`n")
[IO.File]::WriteAllText($File, $s, $enc)
$t = $null; $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($File, [ref]$t, [ref]$e)
"$([IO.Path]::GetFileName($File)) at $i $j $k, syntax errors: $($e.Count) $($e | Select-Object -First 3)"
