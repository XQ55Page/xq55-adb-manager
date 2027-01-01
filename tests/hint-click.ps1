# On Windows: the hint of one button can lie over the next button. A quick click there must still reach the button.
# The button and the hint are made by the functions of the program itself.
param([string]$App = (Join-Path $PSScriptRoot '..\app\XQ55_ADB_Manager.ps1'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace XQ -Name H -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct PT { public int X; public int Y; }
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
[DllImport("user32.dll")] static extern IntPtr WindowFromPoint(PT p);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder s, int n);
public static string At(int x, int y) { PT p; p.X = x; p.Y = y; System.Text.StringBuilder s = new System.Text.StringBuilder(200); GetClassNameW(WindowFromPoint(p), s, 200); return s.ToString(); }
'@
[void][XQ.H]::SetProcessDPIAware()
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $App).Path, [ref]$null, [ref]$null)
# the real lines that make the hint, up to the function that gives it to the buttons
$src = [IO.File]::ReadAllText((Resolve-Path $App).Path, [Text.Encoding]::UTF8)
$i = $src.IndexOf('$Tip = New-Object System.Windows.Forms.ToolTip'); $j = $src.IndexOf('# أيقونات خطية', $i); if ($i -lt 0 -or $j -lt 0) { throw 'the hint was not found' }
foreach ($n in 'Get-TextFlags', 'Get-WrappedLines', 'Get-LineHeight', 'Measure-Text', 'Draw-Text') { $d = $ast.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n }, $true); . ([scriptblock]::Create($d.Extent.Text)) }
function S([double]$n) { return [int]$n }; $Scale = 1.0; $Dpi = 1.0; $Rtl = $true; $UiRtl = 'Yes'; $TF = [System.Windows.Forms.TextFormatFlags]
$ArabicRx = [regex]'[\u0600-\u06FF]'; $UiFont = New-Object System.Drawing.Font('Segoe UI', 10); $CaptionFont = $UiFont; $TipFont = $UiFont
$Theme = New-Object psobject; foreach ($k in 'BgElevated', 'BgSurface', 'BgTip') { $Theme | Add-Member $k ([System.Drawing.Color]::White) }; foreach ($k in 'Border', 'TextOnSurface', 'TextOnElevated', 'TextOnElevatedSubtle') { $Theme | Add-Member $k ([System.Drawing.Color]::Black) }
. ([scriptblock]::Create($src.Substring($i, $j - $i)))
$f = New-Object System.Windows.Forms.Form; $f.Text = 'hint'; $f.ClientSize = '500,300'; $f.StartPosition = 'Manual'; $f.Location = '200,150'; $f.TopMost = $true
$a = New-Object System.Windows.Forms.Button; $a.Text = 'A'; $a.SetBounds(100, 40, 300, 40)
$b = New-Object System.Windows.Forms.Button; $b.Text = 'B'; $b.SetBounds(20, 82, 460, 90); $script:Hits = 0; $b.Add_Click({ $script:Hits++ })
$f.Controls.AddRange(@($a, $b)); Set-Tip $a ('يقرأ التطبيقات التي تعمل الآن في جهازك ويعرضها في الجدول من الأكثر استعمالا للرام إلى الأقل. ' * 2)
$f.Show(); $f.Activate()
function Pump([int]$Ms) { $w = [Diagnostics.Stopwatch]::StartNew(); while ($w.ElapsedMilliseconds -lt $Ms) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 10 } }
function To($C, [int]$X, [int]$Y) { $p = $C.PointToScreen((New-Object System.Drawing.Point($X, $Y))); [void][XQ.H]::SetCursorPos($p.X, $p.Y); [XQ.H]::mouse_event(1, 0, 0, 0, [UIntPtr]::Zero); return $p }
$fail = 0; $seen = 0
# hints open only in the active window
[void](To $f 5 290); Pump 300; [XQ.H]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [XQ.H]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Pump 500
foreach ($wait in 30, 100, 180, 250, 400, 600) {
  [void](To $a 150 10); Pump 300; [void](To $a 150 20); Pump 1500
  # where the hint is drawn over B
  $over = $null; foreach ($y in 10, 20, 30, 40, 50) { foreach ($x in 40, 130, 230, 330, 420) { $q = $b.PointToScreen((New-Object System.Drawing.Point($x, $y))); if (-not $over -and [XQ.H]::At($q.X, $q.Y) -like 'tooltips_class32*' -or (-not $over -and [XQ.H]::At($q.X, $q.Y) -like '*tooltips*')) { $over = @($x, $y) } } }
  if ($over) { $seen++ } else { $over = @(230, 30) }
  $n = $script:Hits; $p = To $b $over[0] $over[1]; Pump $wait
  $c = [XQ.H]::At($p.X, $p.Y); [XQ.H]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Pump 60; [XQ.H]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Pump 400
  if ($script:Hits -eq $n + 1) { "PASS  a click $wait ms after moving reaches the button, under the pointer: $c" } else { $fail++; "FAIL  a click $wait ms after moving is lost, under the pointer: $c" }
  [void](To $f 5 290); Pump 700
}
if ($seen -lt 6) { $fail++; "FAIL  the hint was over the button only $seen times of 6, so this says nothing" } else { 'PASS  the hint was over the button every time' }
$f.Close(); "failed: $fail"
if ($fail) { exit 1 }
exit 0
