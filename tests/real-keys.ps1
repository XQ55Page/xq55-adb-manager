# On Windows: the published package is driven with real keys and clicks, from a folder with an Arabic name and a space.
# A small stand-in for adb.exe plays the phone: it keeps its state in files and writes every command it gets.
param([Parameter(Mandatory = $true)][string]$Zip, [Parameter(Mandatory = $true)][string]$OldZip, [Parameter(Mandatory = $true)][string]$Out, [string]$Source = '')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, WindowsBase, System.Windows.Forms, System.Drawing
Add-Type -Namespace XQ -Name K -UsingNamespace System.Text, System.Collections.Generic -MemberDefinition @'
public delegate bool EP(IntPtr h, IntPtr l);
[DllImport("user32.dll")] static extern bool EnumWindows(EP e, IntPtr l);
[DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EP e, IntPtr l);
[DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, StringBuilder l);
[DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int c, uint f);
public static void Raise(IntPtr h) { SetWindowPos(h, (IntPtr)(-1), 0, 0, 0, 0, 3); SetWindowPos(h, (IntPtr)(-2), 0, 0, 0, 0, 3); SetForegroundWindow(h); }
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
[DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
public static string Class(IntPtr h) { StringBuilder s = new StringBuilder(200); GetClassNameW(h, s, 200); return s.ToString(); }
public static List<IntPtr> Windows(int pid) { List<IntPtr> r = new List<IntPtr>(); EnumWindows(delegate(IntPtr h, IntPtr l) { uint p; GetWindowThreadProcessId(h, out p); string c = Class(h); if (p == pid && IsWindowVisible(h) && (c == "#32770" || c.StartsWith("WindowsForms10.Window"))) r.Add(h); return true; }, IntPtr.Zero); return r; }
public static string Text(IntPtr h) { int n = (int)SendMessageW(h, 0x0E, IntPtr.Zero, IntPtr.Zero); StringBuilder s = new StringBuilder(n + 2); SendMessageW(h, 0x0D, (IntPtr)(n + 1), s); return s.ToString(); }
public static string RichText(IntPtr top) { string best = ""; EnumChildWindows(top, delegate(IntPtr h, IntPtr l) { if (Class(h).ToUpperInvariant().Contains("RICHEDIT")) { string t = Text(h); if (t.Length > best.Length) best = t; } return true; }, IntPtr.Zero); return best; }
[StructLayout(LayoutKind.Sequential)] public struct PT { public int X; public int Y; }
[DllImport("user32.dll")] static extern IntPtr WindowFromPoint(PT p);
public static string Under = ""; public static Action Seen;
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L; public int T; public int R; public int B; }
[DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] static extern int GetWindowLongW(IntPtr h, int i);
[DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] static extern bool RedrawWindow(IntPtr h, IntPtr r, IntPtr g, uint f);
public static void Place(IntPtr h, int w, int c) { ShowWindow(h, 9); SetWindowPos(h, IntPtr.Zero, 0, 0, w, c, 0x14); }
public static void Point(int x, int y) { SetCursorPos(x, y); }
public static void Redraw(IntPtr h) { RedrawWindow(h, IntPtr.Zero, IntPtr.Zero, 0x185); }
public static string[] Edits(IntPtr top) { List<string> r = new List<string>(); EnumChildWindows(top, delegate(IntPtr h, IntPtr l) { if (IsWindowVisible(h) && Class(h).StartsWith("WindowsForms10.EDIT")) r.Add(Text(h)); return true; }, IntPtr.Zero); return r.ToArray(); }
public static void Close(IntPtr h) { PostMessageW(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
public static void Click(int x, int y) { SetCursorPos(x, y); System.Threading.Thread.Sleep(250); PT p; p.X = x; p.Y = y; IntPtr u = WindowFromPoint(p); Under = Class(u); if (Under.Contains("tooltips")) { RECT r; GetWindowRect(u, out r); Under += " at " + r.L + "," + r.T + " to " + r.R + "," + r.B + " pointer " + x + "," + y + " style " + GetWindowLongW(u, -20).ToString("X") + " hit " + SendMessageW(u, 0x84, IntPtr.Zero, (IntPtr)((y << 16) | x)) + " text [" + Text(u) + "]"; if (Seen != null) Seen(); } mouse_event(2, 0, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(4, 0, 0, 0, UIntPtr.Zero); }
public static void Down(byte k) { keybd_event(k, 0, 0, UIntPtr.Zero); }
public static void Up(byte k) { keybd_event(k, 0, 2, UIntPtr.Zero); }
'@
[void][XQ.K]::SetProcessDPIAware()
$A = [System.Windows.Automation.AutomationElement]; $Tree = [System.Windows.Automation.TreeScope]
New-Item -ItemType Directory -Force $Out | Out-Null; $Out = (Resolve-Path $Out).Path
$fail = 0; $script:Missed = @()
function Check([string]$Name, [bool]$Ok, [string]$Info = '') { if ($Ok) { "PASS  $Name" } else { $script:fail++; "FAIL  $Name  $Info"; Shot "fail-$($script:fail)" } }
function Shot([string]$Name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $g = [System.Drawing.Graphics]::FromImage($m); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $m.Save((Join-Path $Out "$Name.jpg"), [System.Drawing.Imaging.ImageFormat]::Jpeg); $g.Dispose(); $m.Dispose()
}
function Wait-For([scriptblock]$Test, [int]$Seconds = 30) { for ($i = 0; $i -lt $Seconds * 5; $i++) { $v = & $Test; if ($v) { return $v }; Start-Sleep -Milliseconds 200 }; return $null }

$script:HintShots = 0; [XQ.K]::Seen = [Action]{ $script:HintShots++; Shot "hint-$($script:HintShots)" }

# ---------- the stand-in for adb ----------
$fake = Join-Path $env:TEMP 'xqfake'; if (Test-Path $fake) { Remove-Item $fake -Recurse -Force }; New-Item -ItemType Directory $fake | Out-Null
$env:XQFAKE = $fake; $exe = Join-Path $env:TEMP 'xqfake-adb.exe'; if (Test-Path $exe) { Remove-Item $exe -Force }
Add-Type -OutputType ConsoleApplication -OutputAssembly $exe -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Text.RegularExpressions; using System.Threading;
public static class FakeAdb {
  static string S = Environment.GetEnvironmentVariable("XQFAKE");
  static string[] User = { "com.xq55demo.one", "com.xq55demo.two", "com.xq55demo.three" }, Sys = { "air.com.playtika.slotomania", "com.facebook.system" };
  static bool Has(string f) { return File.Exists(Path.Combine(S, f)); }
  static void Put(string f) { File.WriteAllText(Path.Combine(S, f), "1"); }
  static void Del(string f) { File.Delete(Path.Combine(S, f)); }
  static void P(string s) { Console.Out.Write(s + "\n"); }
  static void Pkgs(bool sys, bool all) { if (!sys) foreach (string p in User) if (all || !Has("removed-" + p)) P("package:" + p); foreach (string p in Sys) if (all || !Has("removed-" + p)) P("package:" + p); }
  static int One(string c) {
    Match m; string last = c.Substring(c.LastIndexOf(' ') + 1);
    if (c.StartsWith("echo ")) P(c.Substring(5));
    else if (c.StartsWith("getprop ")) { switch (last) { case "ro.product.manufacturer": P("XQ55"); break; case "ro.product.model": P("XQ55 Demo"); break; case "ro.build.version.release": P("16"); break; case "ro.build.version.sdk": P("36"); break; case "ro.serialno": P("XQ55DEMO0001"); break; default: P(""); break; } }
    else if (c == "pm list packages -s -u --user 0") Pkgs(true, true);
    else if (c == "pm list packages -d --user 0") { }
    else if (c == "pm list packages -u --user 0") Pkgs(false, true);
    else if (c == "pm list packages --user 0") Pkgs(false, false);
    else if (c.StartsWith("pm list packages --user 0 ")) { if (!Has("removed-" + last)) P("package:" + last); }
    else if (c.StartsWith("pm path ")) P("package:/data/app/" + last + "/base.apk");
    else if (c.StartsWith("pm uninstall ")) { Put("removed-" + last); P("Success"); }
    else if (c.StartsWith("pm clear ")) P("Success");
    else if (c.StartsWith("pm enable ") || c.StartsWith("pm disable-user ")) P("Package " + last + " new state: enabled");
    else if (c.StartsWith("cmd package install-existing ")) { if (Array.IndexOf(Sys, last) >= 0) Del("removed-" + last); P("Package " + last + " not found"); }
    else if (c.StartsWith("dumpsys package ")) {
      P("Packages:"); P("    User 0: ceDataInode=1 installed=true"); P("      runtime permissions:");
      foreach (string n in new[] { "CAMERA", "RECORD_AUDIO" }) P("        android.permission." + n + ": granted=" + (Has("granted-" + n) ? "true" : "false") + ", flags=[ ]");
    }
    else if ((m = Regex.Match(c, @"^pm (grant|revoke) .*\.(\w+)$")).Success) {
      if (m.Groups[2].Value == "RECORD_AUDIO") { Console.Error.Write("\nException occurred while executing 'grant':\njava.lang.SecurityException: FIRST LINE of the refusal\n"); for (int i = 1; i <= 60; i++) Console.Error.Write("\tat com.android.server.demo.Stack.line" + i + "(Demo.java:" + i + ")\n"); return 255; }
      if (m.Groups[1].Value == "grant") Put("granted-" + m.Groups[2].Value); else Del("granted-" + m.Groups[2].Value);
    }
    return 0;
  }
  public static int Main(string[] a) {
    Console.OutputEncoding = new UTF8Encoding(false);
    string all = string.Join(" ", a);
    for (int i = 0; i < 50; i++) { try { File.AppendAllText(Path.Combine(S, "calls.txt"), all + "\n"); break; } catch (IOException) { Thread.Sleep(20); } }
    int at = 0; if (a.Length > 2 && a[0] == "-s") at = 2;
    string v = at < a.Length ? a[at] : "";
    if (v == "version") { P("Android Debug Bridge version 1.0.41"); return 0; }
    if (v == "devices") { P("List of devices attached"); P("XQ55DEMO0001           device product:demo model:XQ55_Demo device:demo transport_id:1"); return 0; }
    if (v == "get-state") { P("device"); return 0; }
    if (v == "push") { Console.Error.Write("adb: error: no helper on the stand-in\n"); return 1; }
    if (v == "pull") { File.WriteAllText(Path.Combine(a[at + 2], "base.apk"), "demo " + a[at + 1]); P("1 file pulled"); return 0; }
    if (v == "install") { foreach (string p in User) if (all.Contains(p)) Del("removed-" + p); P("Success"); return 0; }
    if (v != "shell") return 0;
    int r = 0; foreach (string c in string.Join(" ", a, at + 1, a.Length - at - 1).Split(';')) if (c.Trim() != "") r = One(c.Trim());
    return r;
  }
}
'@
function Calls([string]$Like) { $f = Join-Path $fake 'calls.txt'; if (-not (Test-Path $f)) { return 0 }; return @([IO.File]::ReadAllLines($f) | Where-Object { $_ -like $Like }).Count }

# ---------- the package, in a folder with an Arabic name and a space ----------
$root = Join-Path $env:SystemDrive 'برامج XQ55 للتجربة'; if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
function Open-Package([string]$File) {
  $to = Join-Path $root ([IO.Path]::GetFileNameWithoutExtension($File)); New-Item -ItemType Directory -Force $to | Out-Null
  Expand-Archive -LiteralPath $File -DestinationPath $to
  $bat = @(Get-ChildItem -LiteralPath $to -Recurse -Filter 'XQ55 ADB Manager.bat')[0].DirectoryName
  return $bat
}
$old = Open-Package $OldZip; $new = Open-Package $Zip
if ($Source) { Copy-Item $Source (Join-Path $new 'files\XQ55_ADB_Manager.ps1') -Force; 'the program file is the one from the source' }
# the real adb of the package must start on this Windows
$real = & (Join-Path $new 'files\platform-tools\adb.exe') version | Select-Object -First 1
Check 'the real adb.exe of the package starts' ($real -like 'Android Debug Bridge*') $real
foreach ($d in $old, $new) {
  # Windows can hold a file that ran a moment ago
  $done = Wait-For { try { Copy-Item $exe (Join-Path $d 'files\platform-tools\adb.exe') -Force; $true } catch { $false } } 20
  if (-not $done) { throw 'the stand-in was not put in place' }
}

$data = Join-Path $env:APPDATA 'XQ55 ADB Manager'; if (Test-Path $data) { Remove-Item $data -Recurse -Force }; New-Item -ItemType Directory $data | Out-Null
Set-Content (Join-Path $data 'no-shortcut.txt') 'declined'
$backups = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'XQ55 ADB Manager\backups'; if (Test-Path $backups) { Remove-Item $backups -Recurse -Force }
Remove-Item env:XQ55_PREVIEW, env:XQ55_SCALE, env:XQ55_WA, env:XQ55_LANG -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { 'the other windows stay open' }

function Find-In([IntPtr]$H, [string]$Name) { return $A::FromHandle($H).FindFirst($Tree::Subtree, (New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $Name))) }
function To-Front([IntPtr]$H) {
  for ($i = 0; $i -lt 10 -and [XQ.K]::GetForegroundWindow() -ne $H; $i++) { [XQ.K]::Raise($H); Start-Sleep -Milliseconds 200; if ([XQ.K]::GetForegroundWindow() -ne $H) { try { $A::FromHandle($H).SetFocus() } catch { Start-Sleep -Milliseconds 200 } } }
}
function Click-El($E) { $r = $E.Current.BoundingRectangle; [XQ.K]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 500 }
function Click-Main([string]$Name) { To-Front $script:Win; $e = Find-In $script:Win $Name; if (-not $e) { throw "No button: $Name" }; Click-El $e }
# a window of the test machine can open at the very moment of a click and take it: then click once more, and say so
function Open-Dialog([string]$Button) {
  $t = (Get-Date).ToString('HH:mm:ss.fff'); Click-Main $Button; $under = [XQ.K]::Under; $q = Get-Dialog 5
  if (-not $q) {
    $p = 0; $fg = [XQ.K]::GetForegroundWindow(); $script:Missed += "click on $Button at $t was not taken, under the pointer: $under, in front: $([XQ.K]::Class($fg)), the program: $($fg -eq $script:Win)"
    Shot "missed-$($script:Missed.Count)"; Click-Main $Button; $q = Get-Dialog 5
  }
  return $q
}
function Move-Away { [XQ.K]::Point(1020, 760) }
function Key([byte]$K) { [XQ.K]::Down($K); Start-Sleep -Milliseconds 60; [XQ.K]::Up($K); Start-Sleep -Milliseconds 600 }
function Get-Dialog([int]$Seconds = 10) { return (Wait-For { foreach ($w in [XQ.K]::Windows($script:ProcId)) { if ($w -ne $script:Win) { return $w } } } $Seconds) }
function Log { return [XQ.K]::RichText($script:Win) }
function Start-Program([string]$Folder) {
  Start-Process (Join-Path $Folder 'XQ55 ADB Manager.bat')
  $script:Win = Wait-For { foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' })) { foreach ($w in [XQ.K]::Windows([int]$p.ProcessId)) { if (Find-In $w 'الخيارات') { $script:ProcId = [int]$p.ProcessId; return $w } } } } 90
  if (-not $script:Win) { Shot 'no-window'; throw 'the window did not open' }
  Start-Sleep 6; To-Front $script:Win
}
function Stop-Program { [XQ.K]::Close($script:Win); $gone = Wait-For { -not (Get-Process -Id $script:ProcId -ErrorAction SilentlyContinue) } 20; if (-not $gone) { Shot 'not-closed'; throw 'the program did not close' } }
function Load-List { Click-Main 'عرض تطبيقات الجهاز'; $ok = Wait-For { (Log) -match 'تم تحميل 5 تطبيق' } 40; if (-not $ok) { Shot 'no-list'; Log; throw 'the list was not read' }; Start-Sleep 1 }
function Select-App([string]$Pkg) {
  Click-Main 'إلغاء التحديد'
  # keys go to the window in front, which can change for a moment on the test machine: the text is read back
  for ($i = 1; $i -le 4; $i++) {
    To-Front $script:Win
    [System.Windows.Forms.SendKeys]::SendWait('^f'); Start-Sleep -Milliseconds 300; [System.Windows.Forms.SendKeys]::SendWait('^a'); [System.Windows.Forms.SendKeys]::SendWait($Pkg); Start-Sleep 1
    $v = [XQ.K]::Edits($script:Win); if (@($v) -ccontains $Pkg) { break }
    $script:Missed += "click on the search: typed $Pkg, found $($v -join ' | '), in front: $([XQ.K]::Class([XQ.K]::GetForegroundWindow()))"
  }
  Click-Main 'تحديد المعروض'
}
function Get-Files([string]$Dir) { $h = @{}; if (Test-Path $Dir) { foreach ($f in (Get-ChildItem $Dir -Recurse -File)) { $h[$f.FullName.Substring($Dir.Length)] = (Get-FileHash $f.FullName).Hash } }; return $h }
function Test-SameFiles($X, $Y) { return ($X.Count -gt 0 -and $X.Count -eq $Y.Count -and -not @($X.Keys | Where-Object { $X[$_] -ne $Y[$_] }).Count) }

"Windows: $((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version) $env:PROCESSOR_ARCHITECTURE, PowerShell $($PSVersionTable.PSVersion)"
"package: $new"

function Out-Report {
  foreach ($f in (Get-ChildItem $Out -Filter '*.jpg')) { $t = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName)); for ($i = 0; $i -lt $t.Length; $i += 4000) { "SHOT $($f.BaseName) " + $t.Substring($i, [math]::Min(4000, $t.Length - $i)) } }
  $script:Missed; Get-Content "$env:SystemDrive\xq-windows.txt" -ErrorAction SilentlyContinue
  if ($script:fail) { '---- log'; Log; '---- last commands'; Get-Content (Join-Path $fake 'calls.txt') -Tail 40 }
}
trap { $script:fail++; "FAIL  $($_.Exception.Message)  line $($_.InvocationInfo.ScriptLineNumber)"; Shot "stop"; Out-Report; exit 1 }

# ---------- the version before: a size is chosen, an app is deleted ----------
Start-Program $old
[System.Windows.Forms.SendKeys]::SendWait('^{ADD}')
if (-not (Wait-For { Test-Path (Join-Path $data 'options.json') } 15)) { Shot 'no-size'; throw 'the size key did not reach the program' }
Load-List; Select-App 'com.xq55demo.one'; Click-Main 'حذف'
$q = Get-Dialog; if (-not $q) { throw 'the old version asked nothing' }
$yes = $null; foreach ($n in 'Yes', 'نعم', 'حذف') { if (-not $yes) { $yes = Find-In $q $n } }; if (-not $yes) { Shot 'old-question'; throw 'no yes button in the old version' }
Click-El $yes
$ok = Wait-For { Test-Path (Join-Path $fake 'removed-com.xq55demo.one') } 20; Start-Sleep 3
Check 'the version before deletes the app' ([bool]$ok)
Stop-Program
$opt0 = Get-Content (Join-Path $data 'options.json') -Raw | ConvertFrom-Json; $his0 = Get-Files (Join-Path $data 'history'); $bak0 = Get-Files $backups
"before the upgrade: size $($opt0.Zoom), history files $($his0.Count), backup files $($bak0.Count)"

# ---------- the new version over the same data ----------
Start-Program $new; Load-List; Shot 'main'
$opt1 = Get-Content (Join-Path $data 'options.json') -Raw | ConvertFrom-Json
Check 'upgrade: the options stay' (($opt0 | ConvertTo-Json -Compress) -eq ($opt1 | ConvertTo-Json -Compress) -and $opt1.Zoom -ne 'auto') "$($opt0 | ConvertTo-Json -Compress) $($opt1 | ConvertTo-Json -Compress)"
Check 'upgrade: the operations stay' (Test-SameFiles $his0 (Get-Files (Join-Path $data 'history')))
Check 'upgrade: the backups stay' (Test-SameFiles $bak0 (Get-Files $backups))
Check 'upgrade: the dangerous apps are locked' ([bool](Find-In $Win 'فتح قفل التطبيقات الخطرة'))

# ---------- Enter and Escape in the questions that cannot be undone ----------
function Test-Safe([string]$What, [string]$Button, [string]$App, [string]$Bad, [string]$Through = '') {
  foreach ($k in @(@('Enter', 13), @('Escape', 27), @('a long press on Enter', 13))) {
    if ($App) { Select-App $App }
    $n0 = Calls $Bad; $q = Open-Dialog $Button; if (-not $q) { Check "${What}: the question opens" $false; continue }
    To-Front $q; Start-Sleep -Milliseconds 500
    if ($Through) { $go = Find-In $q $Through; if (-not $go) { Check "${What}: the first warning" $false; continue }; Click-El $go; Start-Sleep 1; $q = Get-Dialog; To-Front $q }
    if ($k[0] -eq 'Enter') { Shot ('question-' + ($What -replace '\W+', '-')) }
    "key $($k[0]) at $((Get-Date).ToString('HH:mm:ss.fff'))"
    if ($k[0] -like 'a long*') { for ($i = 0; $i -lt 30; $i++) { [XQ.K]::Down(13); Start-Sleep -Milliseconds 30 }; [XQ.K]::Up(13); Start-Sleep 1 } else { Key $k[1] }
    Start-Sleep 1; $left = Get-Dialog 1
    # a long press reaches the button of the main window again, so the question can be open again: what matters is that nothing was done
    if ($k[0] -like 'a long*') { Check "${What}: $($k[0]) does nothing" ((Calls $Bad) -eq $n0) "commands: $((Calls $Bad) - $n0)" }
    else { Check "${What}: $($k[0]) closes the question and does nothing" (-not $left -and (Calls $Bad) -eq $n0) "window left: $([bool]$left), commands: $((Calls $Bad) - $n0)" }
    while ($left) { [XQ.K]::Close($left); Start-Sleep 1; $left = Get-Dialog 1 }
  }
}
Test-Safe 'delete' 'حذف' 'com.xq55demo.two' '*pm uninstall*'
Test-Safe 'delete, the first warning' 'حذف' 'air.com.playtika.slotomania' '*pm uninstall*'
Test-Safe 'delete, after the first warning' 'حذف' 'air.com.playtika.slotomania' '*pm uninstall*' 'حذف رغم التحذير'
Test-Safe 'clear data' 'مسح البيانات' 'com.xq55demo.two' '*pm clear*'
Test-Safe 'unlock' 'فتح قفل التطبيقات الخطرة' '' '*never*'
Check 'unlock: still locked after the keys' ([bool](Find-In $Win 'فتح قفل التطبيقات الخطرة'))

# ---------- the space key in the permissions ----------
Select-App 'com.xq55demo.two'; 
$perm = Open-Dialog 'صلاحيات التطبيق'; To-Front $perm; Start-Sleep 1; Shot 'permissions'
for ($i = 0; $i -lt 40; $i++) { [XQ.K]::Down(32); Start-Sleep -Milliseconds 30 }
$held = Calls '*pm grant*'; [XQ.K]::Up(32); Start-Sleep 2
Check 'permissions: a long press on Space acts once' ($held -eq 0 -and (Calls '*pm grant*') -eq 1 -and (Calls '*pm revoke*') -eq 0) "while held $held, grant $(Calls '*pm grant*'), revoke $(Calls '*pm revoke*')"
Key 40; Key 32; Start-Sleep 1
$msg = Wait-For { foreach ($w in [XQ.K]::Windows($script:ProcId)) { if ($w -ne $script:Win -and $w -ne $perm) { return $w } } } 10
Check 'permissions: a refusal shows a message' ([bool]$msg)
if ($msg) {
  Shot 'refusal'; $e = $A::FromHandle($msg); $h = $e.Current.BoundingRectangle.Height
  $t = (@($e.FindAll($Tree::Subtree, [System.Windows.Automation.Condition]::TrueCondition)) | ForEach-Object { $_.Current.Name }) -join "`n"
  Check 'permissions: the message is short' ($t.Contains('FIRST LINE') -and -not $t.Contains('line60') -and $h -lt 500) "height $h"
  To-Front $msg; Key 27
}
Check 'permissions: the whole reply is in the log' ((Log).Contains('line60'))
if (Get-Dialog 1) { To-Front $perm; Key 27 }
Check 'permissions: Escape closes the window' (-not (Get-Dialog 1))

# ---------- the names of the file types in the windows of Windows ----------
foreach ($d in @('حفظ المحدد في ملف', 'save'), @('فتح قائمة محفوظة', 'open')) {
  $q = Open-Dialog $d[0]; Start-Sleep 3; Shot "file-$($d[1])"
  Check "the window to $($d[1]) a list opens" ($q -and [XQ.K]::Class($q) -eq '#32770'); To-Front $q; Key 27; Start-Sleep 1
  while (($w = Get-Dialog 1)) { [XQ.K]::Close($w); Start-Sleep 1 }
}

# ---------- delete with a click, then undo ----------
Select-App 'com.xq55demo.three'; $q = Open-Dialog 'حذف'; To-Front $q; Shot 'delete-three'; Click-El (Find-In $q 'حذف')
$ok = Wait-For { Test-Path (Join-Path $fake 'removed-com.xq55demo.three') } 20; Start-Sleep 4
Check 'delete: the button deletes, after a backup' ($ok -and (Test-Path (Join-Path $backups 'XQ55DEMO0001\com.xq55demo.three\base.apk')))
foreach ($app in 'com.xq55demo.three', 'com.xq55demo.one') {
  $q = Open-Dialog 'التراجع عن آخر عملية'; To-Front $q; Click-El (Find-In $q 'تراجع')
  $ok = Wait-For { -not (Test-Path (Join-Path $fake "removed-$app")) } 20; Start-Sleep 4
  Check "undo: $app is back" ([bool]$ok)
}
Check 'no hint of a button takes a click' ($HintShots -eq 0) "$HintShots times"
# ---------- the window is made narrower and wider: nothing of the old drawing stays ----------
To-Front $Win; [System.Windows.Forms.SendKeys]::SendWait('^0'); Start-Sleep 2; for ($i = 0; $i -lt 3; $i++) { [System.Windows.Forms.SendKeys]::SendWait('^{SUBTRACT}'); Start-Sleep 1 }
function Get-Shot { $r = $A::FromHandle($Win).Current.BoundingRectangle; $m = New-Object System.Drawing.Bitmap([int]$r.Width, [int]$r.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $g = [System.Drawing.Graphics]::FromImage($m); $g.CopyFromScreen([int]$r.X, [int]$r.Y, 0, 0, $m.Size); $g.Dispose(); return $m }
[XQ.K]::Place($Win, 1016, 700); Start-Sleep 1; $sizes = @()
foreach ($w in @(860, 640), @(1010, 700), @(900, 660), @(1000, 690)) {
  [void][XQ.K]::Place($Win, $w[0], $w[1]); [void](Move-Away); Start-Sleep 1
  $m1 = Get-Shot; [XQ.K]::Redraw($Win); Start-Sleep 1; $m2 = Get-Shot; $sizes += "$($m1.Width)x$($m1.Height)"
  $bad = 0; $at = ''; $x0 = 9999; $x1 = 0
  if ($m1.Size -eq $m2.Size) { for ($y = 2; $y -lt $m1.Height - 2; $y += 2) { for ($x = 2; $x -lt $m1.Width - 2; $x += 2) { if ($m1.GetPixel($x, $y) -ne $m2.GetPixel($x, $y)) { $bad++; $x0 = [math]::Min($x0, $x); $x1 = [math]::Max($x1, $x); if (-not $at) { $at = "$x,$y" } } } } } else { $bad = -1 }
  # a single thin line is the blinking caret of the log
  if ($bad -gt 0 -and $bad -le 10 -and $x1 - $x0 -le 2) { $bad = 0 }
  Check "the window at $($m1.Width)x$($m1.Height) is drawn whole" ($bad -eq 0) "$bad points differ, the first at $at"
  if ($bad) { $m1.Save((Join-Path $Out "size-$($w[0])-a.jpg"), [System.Drawing.Imaging.ImageFormat]::Jpeg); $m2.Save((Join-Path $Out "size-$($w[0])-b.jpg"), [System.Drawing.Imaging.ImageFormat]::Jpeg) }
}
Check 'the window really changed its size' (@($sizes | Sort-Object -Unique).Count -ge 3) ($sizes -join ' ')
Check 'undo: nothing else was touched' (-not @(Get-ChildItem $fake -Filter 'removed-*').Count)
Shot 'end'; [IO.File]::WriteAllText((Join-Path $Out 'log.txt'), (Log)); Copy-Item (Join-Path $fake 'calls.txt') $Out
Out-Report
Stop-Program
"failed: $fail"
if ($fail) { exit 1 }
exit 0
