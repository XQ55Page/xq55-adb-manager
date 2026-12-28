# Switches the language from the Options button in the real program on Windows, there and back, using UI Automation.
param([Parameter(Mandatory = $true)][string]$Package, [string]$V)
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
$pf = Join-Path $Package 'files\XQ55_ADB_Manager.ps1'; $dbg = Join-Path $env:TEMP 'xq55-dbg.txt'
$c = [IO.File]::ReadAllText($pf)
$c = $c.Replace('$onDragEnter = {' + "`n" + '  param($s, $e)', '$onDragEnter = {' + "`n" + '  param($s, $e)' + "`n" + '  Add-Content "$env:TEMP\xq55-dbg.txt" "enter $($s.GetType().Name) busy=[$script:Busy] title=[$script:OpTitle] fmt=$($e.Data.GetFormats() -join ",") present=$($e.Data.GetDataPresent("FileDrop")) allowed=$($e.AllowedEffect)"')
$c = $c.Replace('$c.Add_DragDrop($onDragDrop) }', '$c.Add_DragDrop($onDragDrop); $c.Add_DragOver({ param($s, $e) Add-Content "$env:TEMP\xq55-dbg.txt" "over $($s.GetType().Name) $($e.Effect) busy=[$script:Busy]" }) }' + "`n" + 'Add-Content "$env:TEMP\xq55-dbg.txt" "wired form=$($form.AllowDrop) log=$($logBox.AllowDrop) apt=$([Threading.Thread]::CurrentThread.GetApartmentState())"')
$c = $c.Replace("`r`n", "`n")
$c = $c.Replace('$onDragEnter = {' + "`n" + '  param($s, $e)', '$onDragEnter = {' + "`n" + '  param($s, $e)' + "`n" + '  $o = @("busy=$script:Busy", "e=$($e -eq $null)"); foreach ($q in { "s=" + $s.GetType().Name }, { "args=" + $e.GetType().FullName }, { "allowed=" + $e.AllowedEffect }, { "data=" + $e.Data.GetType().FullName }, { "formats=" + ($e.Data.GetFormats() -join ",") }, { "present=" + $e.Data.GetDataPresent("FileDrop") }, { "get=" + $e.Data.GetData("FileDrop") }) { try { $o += (& $q) } catch { $o += "ERR " + $q.ToString() + $_.Exception.ToString().Substring(0, [math]::Min(400, $_.Exception.ToString().Length)).Replace("`r`n", " ") } }; Add-Content "$env:TEMP\xq55-dbg.txt" ("enter " + ($o -join " ; "))')
if ($V -eq 'shown') { $c = $c.Replace('$onDragEnter = {', '$form.Add_Shown({ $form.AllowDrop = $false; $form.AllowDrop = $true })' + "`n" + '$onDragEnter = {') }
if ($V -eq 'ltr') { $c = $c.Replace('$Rtl = $true', '$Rtl = $false') }
if ($V -eq 'nolog') { $c = $c.Replace('in $form, $logBox) { $c.AllowDrop', 'in @($form)) { $c.AllowDrop') }
[IO.File]::WriteAllText($pf, $c, (New-Object Text.UTF8Encoding($true)))
$st = Join-Path $Package 'files\XQ55_Start.ps1'
if ($V -eq 'nodll') { Move-Item (Join-Path $Package 'files\native') (Join-Path $Package 'files\native-off') }
if ($V -eq 'direct') { Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$st`"" }
elseif ($V -eq 'never') { Set-Content $st "powershell -NoProfile -STA -ExecutionPolicy Bypass -File `"$env:TEMP\xq55-plain2.ps1`"" -Encoding UTF8 ; Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$st`"" }
else { Start-Process (Join-Path $Package 'XQ55 ADB Manager.bat') }
# the menu items are not visible to UI Automation, so the language, the first item, is chosen from the keyboard
$o = Find-Name 'الخيارات'; 'PASS  starts in Arabic'
Start-Sleep 8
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
$l.Add_MouseDown({ Add-Content $trace 'mouse down'; $d = New-Object System.Windows.Forms.DataObject; if ('VVV' -eq 'list') { $k = New-Object System.Collections.Specialized.StringCollection; [void]$k.Add($File); $d.SetFileDropList($k) } else { $d.SetData([System.Windows.Forms.DataFormats]::FileDrop, [string[]]@($File)) }; Add-Content $trace "result $($l.DoDragDrop($d, 'Copy'))" })
# started hidden, so the first Show is ignored by Windows
$f.Show(); $f.Hide(); $f.Show()
[System.Windows.Forms.Application]::Run($f)
'@.Replace('VVV', $V) | Set-Content $src
$drag = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$src`" `"$txt`""
$me = Find-Name 'XQDRAGME'; $from = $me.Current.BoundingRectangle
$owner = Get-Process -Id (Find-Name 'الخيارات').Current.ProcessId
$win = $A::FromHandle($owner.MainWindowHandle); $wr = $win.Current.BoundingRectangle
$isDoc = New-Object System.Windows.Automation.PropertyCondition($A::ControlTypeProperty, [System.Windows.Automation.ControlType]::Document)
$lr = $win.FindFirst($Tree::Subtree, $isDoc).Current.BoundingRectangle
function Move-To([double]$X, [double]$Y) { [void][XQ.Mouse]::SetCursorPos([int]$X, [int]$Y); [XQ.Mouse]::mouse_event(1, 1, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 250 }
Add-Type -Namespace XQ -Name Win -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct P { public int X; public int Y; } [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(P p); [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr h); [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr GetProp(IntPtr h, string n); [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);'
function Chain([double]$X, [double]$Y) {
  $q = New-Object XQ.Win+P; $q.X = [int]$X; $q.Y = [int]$Y; $h = [XQ.Win]::WindowFromPoint($q); $o = @()
  while ($h -ne [IntPtr]::Zero) { $b = New-Object Text.StringBuilder 200; [void][XQ.Win]::GetClassName($h, $b, 200); $z = 0; [void][XQ.Win]::GetWindowThreadProcessId($h, [ref]$z); $o += "$b pid=$z drop=$([XQ.Win]::GetProp($h, 'OleDropTargetInterface'))"; $h = [XQ.Win]::GetParent($h) }
  return $o -join ' < '
}
$tf = Join-Path $env:TEMP 'xq55-plain.ps1'
@'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$f = New-Object System.Windows.Forms.Form; $f.Text = 'XQPLAIN'; $f.TopMost = $true; $f.StartPosition = 'Manual'; $f.Location = '0,300'; $f.Size = '220,160'; $f.AllowDrop = $true
$l = New-Object System.Windows.Forms.Label; $l.Text = 'XQPLAINTARGET'; $l.Dock = 'Fill'; $f.Controls.Add($l)
$f.Add_DragEnter({ param($s, $e) $e.Effect = 'Copy' }); $f.Add_DragDrop({ $l.Text = 'dropped' })
$f.Show(); $f.Hide(); $f.Show()
[System.Windows.Forms.Application]::Run($f)
'@ | Set-Content $tf
$plain = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$tf`""
$pr = (Find-Name 'XQPLAINTARGET').Current.BoundingRectangle
whoami /groups | Select-String "Mandatory"; (Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -in $owner.Id, $drag.Id, $plain.Id } | ForEach-Object { "$($_.ProcessId) $($_.CommandLine)" }); "enabled $($win.Current.IsEnabled)"
"owner pid $($owner.Id) drag pid $($drag.Id)"
"CHAIN list $(Chain ($wr.X + $wr.Width / 2) ($wr.Y + $wr.Height * 0.4))"
"CHAIN log $(Chain ($wr.X + $wr.Width / 2) ($wr.Y + $wr.Height * 0.82))"
"CHAIN plain $(Chain ($pr.X + 80) ($pr.Y + 60))"
foreach ($t in @('plain', ($pr.X + 80), ($pr.Y + 60)), @('list', ($wr.X + $wr.Width / 2), ($wr.Y + $wr.Height * 0.4)), @('log', ($lr.X + $lr.Width / 2), ($lr.Y + $lr.Height / 2))) {
  Move-To ($from.X + 60) ($from.Y + 60); [XQ.Mouse]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 400
  Move-To ($from.X + 90) ($from.Y + 70); Move-To ($t[1] - 10) ($t[2] - 5); Move-To $t[1] $t[2]
  [XQ.Mouse]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
  Start-Sleep 1; "TRACE $($t[0]) target $($t[1]),$($t[2]): $((Get-Content "$txt.log") -join ' | ')"
  "DEBUG $((Get-Content $dbg -ErrorAction SilentlyContinue | Select-Object -Last 12) -join ' | ')"; 
}
