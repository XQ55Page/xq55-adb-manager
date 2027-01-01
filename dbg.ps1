param($Fd)
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop } catch { "resolution: $_" }
try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { }
$env:XQ55_WA = '1920x1032'
$p = "$Fd\XQ55_ADB_Manager.ps1"; $src = [IO.File]::ReadAllText($p)
$end = "  Set-Content (`$env:XQ55_PREVIEW -replace '\.png`$', '_done.txt') 'done'; `$form.Close(); return`n"
$mk = $src.IndexOf("Show-Ask 'لم تحدد أي تطبيق. ضع"); $nl = $src.IndexOf("`n", $mk) + 1
$src = $src.Insert($nl, $end)
$src = $src.Replace('$own = [System.Windows.Forms.Form]::ActiveForm', "`$own = [System.Windows.Forms.Form]::ActiveForm; Add-Content 'C:\dbg.txt' (`"active=`$own visible=`$(`$form.Visible) top=`$(`$form.TopMost)`")")
$src = $src.Replace("      if (`$px.ToArgb() -ne", "      Add-Content 'C:\dbg.txt' (`"dialog top=`$(`$this.TopMost) owner=`$(`$this.Owner) bounds=`$(`$this.Bounds) vis=`$(`$this.Visible) px=`$px`")`n      if (`$px.ToArgb() -ne")
$v = [ordered]@{
  V0 = $src
  V1 = $src.Replace('; $f.ShowInTaskbar = $false', '')
  V2 = $src.Replace('Set-TitleBar $this; $this.Activate(); [void]$bNo', 'Set-TitleBar $this; [void]$bNo')
  V3 = $src.Replace('    $viewMenu.Show($btnView, (New', '    throw 1; $viewMenu.Show($btnView, (New')
}
foreach ($k in $v.Keys) {
  [IO.File]::WriteAllText($p, $v[$k], (New-Object Text.UTF8Encoding($true))); Set-Content C:\dbg.txt ''
  $env:XQ55_PREVIEW = "$env:TEMP\$k.png"
  Start-Process (Join-Path (Split-Path $Fd) 'XQ55 ADB Manager.bat')
  for ($i = 0; $i -lt 120 -and -not (Test-Path "$env:TEMP\${k}_done.txt"); $i++) { Start-Sleep 1 }
  "=== $k after $i s changed=$($v[$k] -ne $src)"; Get-Content "$env:TEMP\${k}_layout.txt", C:\dbg.txt -Encoding UTF8 -ErrorAction SilentlyContinue
  Start-Sleep 4
  if ($k -eq 'V0') { foreach ($n in '_ask', '_size') { $t = [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:TEMP\$k$n.png")); for ($q = 0; $q -lt $t.Length; $q += 4000) { "SHOT$n " + $t.Substring($q, [math]::Min(4000, $t.Length - $q)) } } }
}
