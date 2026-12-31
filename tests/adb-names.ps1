# Checks that the real adb client, as the program runs it, handles Arabic file and folder names:
# reading a folder listing, pulling a file into a folder with an Arabic name, and uploading a file with an Arabic name.
# No device is needed: a small stand-in for the adb server answers on port 5037 and records what adb sends to it.
# On Windows it runs adb.exe from the package with Windows PowerShell 5.1; on Linux it runs the adb on PATH (for development).
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [string]$AdbPath = '', [string]$Out = '')
$ErrorActionPreference = 'Continue'
$script:Pass = 0; $script:Fail = 0; $script:Lines = New-Object System.Collections.Generic.List[string]
function Say([string]$t) { $script:Lines.Add($t); Write-Host $t }
function Check([string]$Name, [bool]$Ok, [string]$Info = '') {
  if ($Ok) { $script:Pass++; Say "PASS  $Name" } else { $script:Fail++; Say "FAIL  $Name  $Info" }
}
$OnWindows = ($env:OS -eq 'Windows_NT')
if (-not $AdbPath) { if ($OnWindows) { $AdbPath = "$Root\app\platform-tools\adb.exe" } else { $AdbPath = 'adb' } }

Add-Type -TypeDefinition @"
using System; using System.Collections.Generic; using System.IO; using System.Net; using System.Net.Sockets;
using System.Text; using System.Text.RegularExpressions; using System.Threading;
public class FakeAdbServer {
  public Dictionary<string, byte[]> Files = new Dictionary<string, byte[]>();
  public HashSet<string> Dirs = new HashSet<string>();
  public string Serial = "XQ55DEMO0001";
  public int Version = 41;
  List<string> log = new List<string>();
  List<TcpListener> listeners = new List<TcpListener>();

  public void Start(int port) {
    foreach (IPAddress a in new IPAddress[] { IPAddress.Loopback, IPAddress.IPv6Loopback }) {
      try {
        TcpListener l = new TcpListener(a, port); l.Start(); listeners.Add(l);
        TcpListener cap = l;
        Thread t = new Thread(delegate() { AcceptLoop(cap); }); t.IsBackground = true; t.Start();
      } catch (Exception) { }
    }
    if (listeners.Count == 0) throw new Exception("cannot listen on port " + port);
  }
  public void Stop() { foreach (TcpListener l in listeners) { try { l.Stop(); } catch (Exception) { } } }
  public string[] GetLog() { lock (log) { return log.ToArray(); } }
  void Log(string s) { lock (log) { log.Add(s); } }
  public static string Norm(string p) { while (p.Length > 1 && p.EndsWith("/")) p = p.Substring(0, p.Length - 1); return p; }
  public void AddFile(string path, byte[] data) { Files[Norm(path)] = data; }
  public byte[] GetFile(string path) { byte[] d; return Files.TryGetValue(Norm(path), out d) ? d : null; }

  void AcceptLoop(TcpListener l) {
    while (true) {
      TcpClient c;
      try { c = l.AcceptTcpClient(); } catch (Exception) { return; }
      TcpClient cc = c;
      Thread t = new Thread(delegate() {
        try { Serve(cc.GetStream()); } catch (Exception e) { Log("error " + e.Message); }
        finally { try { cc.Close(); } catch (Exception) { } }
      });
      t.IsBackground = true; t.Start();
    }
  }
  static byte[] ReadN(Stream s, int n) {
    byte[] b = new byte[n]; int o = 0;
    while (o < n) { int r = s.Read(b, o, n - o); if (r <= 0) return null; o += r; }
    return b;
  }
  static void W(Stream s, byte[] b) { s.Write(b, 0, b.Length); }
  static void WA(Stream s, string a) { W(s, Encoding.ASCII.GetBytes(a)); }
  static void W32(Stream s, uint v) { W(s, new byte[] { (byte)v, (byte)(v >> 8), (byte)(v >> 16), (byte)(v >> 24) }); }
  static uint R32(byte[] b, int o) { return (uint)(b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)); }
  static void WLen(Stream s, byte[] p) { WA(s, p.Length.ToString("x4")); W(s, p); }
  static void Fail(Stream s, string m) { WA(s, "FAIL"); WLen(s, Encoding.UTF8.GetBytes(m)); }

  void Serve(Stream s) {
    while (true) {
      byte[] h = ReadN(s, 4); if (h == null) return;
      int n = Convert.ToInt32(Encoding.ASCII.GetString(h), 16);
      byte[] p = ReadN(s, n); if (p == null) return;
      string req = Encoding.UTF8.GetString(p);
      Log("req " + req);
      // one-off queries end with the server closing the connection, which adb waits for
      if (req == "host:version") { WA(s, "OKAY"); WLen(s, Encoding.ASCII.GetBytes(Version.ToString("x4"))); return; }
      if (req.EndsWith("features")) { WA(s, "OKAY"); WLen(s, new byte[0]); return; }
      if (req.StartsWith("host:devices")) { WA(s, "OKAY"); WLen(s, Encoding.ASCII.GetBytes(Serial + "\tdevice\n")); return; }
      if (req.StartsWith("host:tport:")) { WA(s, "OKAY"); W(s, new byte[] { 1, 0, 0, 0, 0, 0, 0, 0 }); continue; }
      if (req.StartsWith("host:transport")) { WA(s, "OKAY"); continue; }
      if (req.EndsWith("get-state")) { WA(s, "OKAY"); WLen(s, Encoding.ASCII.GetBytes("device")); return; }
      if (req == "host:kill") { WA(s, "OKAY"); return; }
      if (req == "sync:") { WA(s, "OKAY"); Sync(s); return; }
      if (req.StartsWith("shell:")) { WA(s, "OKAY"); W(s, Encoding.UTF8.GetBytes(Shell(req.Substring(6)))); return; }
      Fail(s, "not supported by the test server: " + req); return;
    }
  }

  // Only the listing command of the file browser: ls -la '<folder>' 2>&1, then a last line XQEND
  string Shell(string cmd) {
    if (cmd == "sleep 30") { Thread.Sleep(30000); return ""; }
    if (cmd == "pm path --user 0 com.demo.app") return "package:/data/app/demo/base.apk\n";
    Match m = Regex.Match(cmd, "^ls -la '(.*)' 2>&1; echo; echo XQEND$");
    if (!m.Success) return "";
    string dir = Norm(m.Groups[1].Value.Replace("'\\''", "'"));
    if (!Dirs.Contains(dir)) return "ls: " + dir + ": No such file or directory\n\nXQEND\n";
    StringBuilder sb = new StringBuilder();
    sb.Append("total 8\ndrwxrws--- 2 u0_a1 media_rw 4096 2026-12-15 10:00 .\ndrwxrws--- 3 u0_a1 media_rw 4096 2026-12-15 10:00 ..\n");
    foreach (KeyValuePair<string, byte[]> f in Files) {
      int i = f.Key.LastIndexOf('/');
      if (f.Key.Substring(0, i) == dir) sb.Append("-rw-rw---- 1 u0_a1 media_rw " + f.Value.Length + " 2026-12-15 10:00 " + f.Key.Substring(i + 1) + "\n");
    }
    return sb.ToString() + "\nXQEND\n";
  }

  void Sync(Stream s) {
    while (true) {
      byte[] h = ReadN(s, 8); if (h == null) return;
      string id = Encoding.ASCII.GetString(h, 0, 4); int len = (int)R32(h, 4);
      if (id == "QUIT") { Log("sync QUIT"); return; }
      byte[] p = ReadN(s, len); if (p == null) return;
      string path = Encoding.UTF8.GetString(p);
      Log("sync " + id + " " + path);
      string k = Norm(path);
      if (id == "STAT") {
        uint mode = 0, size = 0, mt = 0;
        if (Files.ContainsKey(k)) { mode = 0x81B0; size = (uint)Files[k].Length; mt = 1765792800; }
        else if (Dirs.Contains(k)) { mode = 0x41F8; size = 4096; mt = 1765792800; }
        WA(s, "STAT"); W32(s, mode); W32(s, size); W32(s, mt);
      } else if (id == "RECV") {
        if (!Files.ContainsKey(k)) { WA(s, "FAIL"); byte[] m = Encoding.UTF8.GetBytes("No such file or directory"); W32(s, (uint)m.Length); W(s, m); continue; }
        byte[] d = Files[k];
        for (int o = 0; o < d.Length; o += 65536) {
          int c = Math.Min(65536, d.Length - o);
          WA(s, "DATA"); W32(s, (uint)c); s.Write(d, o, c);
        }
        WA(s, "DONE"); W32(s, 0);
      } else if (id == "SEND") {
        string dest = path.Substring(0, path.LastIndexOf(','));
        MemoryStream ms = new MemoryStream();
        while (true) {
          byte[] dh = ReadN(s, 8); if (dh == null) return;
          string did = Encoding.ASCII.GetString(dh, 0, 4); int dl = (int)R32(dh, 4);
          if (did == "DONE") break;
          if (did != "DATA") { Log("sync bad chunk " + did); return; }
          byte[] chunk = ReadN(s, dl); if (chunk == null) return;
          ms.Write(chunk, 0, chunk.Length);
        }
        Files[Norm(dest)] = ms.ToArray();
        Log("sync stored " + dest);
        WA(s, "OKAY"); W32(s, 0);
      } else {
        Log("sync not supported " + id);
        WA(s, "FAIL"); byte[] m = Encoding.UTF8.GetBytes("not supported by the test server"); W32(s, (uint)m.Length); W(s, m);
        return;
      }
    }
  }
}
"@

# ---------- the program's own functions ----------
$src = Get-Content "$Root/app/XQ55_ADB_Manager.ps1" -Raw -Encoding UTF8
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tk, [ref]$er)
$fn = @('Invoke-Adb', 'ConvertTo-DevicePath', 'Get-RemoteDir', 'Invoke-PullItems', 'Get-AdbKind', 'New-StoppedResult', 'Stop-Op', 'Set-Progress', 'Update-OpBar', 'Remove-Partial',
  'Get-BackupDir', 'Test-PcBackup', 'Save-Backup', 'Move-NewBackup')
$parts = @($ast.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $fn -contains $_.Name } | ForEach-Object { $_.Extent.Text })
Check 'program functions found' ($parts.Count -eq $fn.Count) "found $($parts.Count) of $($fn.Count)"
$code = $parts -join "`n"
if ($OnWindows) { Add-Type -AssemblyName System.Windows.Forms } else { $code = $code.Replace('[System.Windows.Forms.Application]::DoEvents()', '$null') }
. ([scriptblock]::Create($code))
$script:OpBar = $null; $script:Busy = $false; $script:OpCancel = $false; $script:OpAborted = $false; $script:OpHung = $false; $script:OpGrace = 10
$script:Log = New-Object System.Collections.Generic.List[string]
function Write-Log([string]$Text) { $script:Log.Add($Text); Say "      log: $Text" }

# ---------- the stand-in server ----------
$script:Adb = $AdbPath
$script:Serial = 'XQ55DEMO0001'
$env:ADB_SERVER_SOCKET = $null
& $script:Adb kill-server 2>&1 | Out-Null
$vline = (& $script:Adb version 2>&1 | Select-Object -First 1) -join ''
Say "      $vline"
$srv = New-Object FakeAdbServer
if ($vline -match 'version \d+\.\d+\.(\d+)') { $srv.Version = [int]$Matches[1] }
$Dir = '/sdcard/XQ55 Test'
$Name = 'نغمة 1.mp3'
$Body = [Text.Encoding]::ASCII.GetBytes("XQ55`n")
[void]$srv.Dirs.Add($Dir)
$srv.AddFile("$Dir/$Name", $Body)
$srv.Start(5037)

$Local = Join-Path ([IO.Path]::GetTempPath()) 'xq55 اختبار الأسماء'
Remove-Item -LiteralPath $Local -Recurse -Force -ErrorAction SilentlyContinue
$Pull = Join-Path $Local 'سحب'
New-Item -ItemType Directory -Path $Pull -Force | Out-Null

try {
  # listing: adb output decoded as UTF-8
  $ls = Get-RemoteDir "$Dir/"
  Say ('      listing: ' + (($ls.Items | ForEach-Object { "$($_.Kind):$($_.Name):$($_.Size)" }) -join ' / ') + " err=$($ls.Error)")
  Check 'Arabic name read from the listing' (@($ls.Items | Where-Object { $_.Name -eq $Name -and $_.Kind -eq 'file' -and $_.Size -eq 5 }).Count -eq 1)

  # pull: Arabic name in the device path and in the computer folder
  $res = Invoke-PullItems @($ls.Items | Where-Object { $_.Name -eq $Name }) $Pull
  $got = Join-Path $Pull $Name
  Check 'pull reports success' ($res[0] -eq 1 -and $res[1] -eq 0) "ok=$($res[0]) fail=$($res[1])"
  Check 'device received the Arabic path unchanged' (@($srv.GetLog() | Where-Object { $_ -ceq "sync RECV $Dir/$Name" }).Count -eq 1)
  Check 'pulled file has its Arabic name in an Arabic folder' (Test-Path -LiteralPath $got) ((Get-ChildItem -LiteralPath $Pull | ForEach-Object Name) -join ', ')
  $same = (Test-Path -LiteralPath $got) -and ([Convert]::ToBase64String([IO.File]::ReadAllBytes($got)) -eq [Convert]::ToBase64String($Body))
  Check 'pulled file content unchanged' $same

  # upload: the same command as the upload button
  $up = Join-Path $Local 'رفع تجربة.txt'
  [IO.File]::WriteAllBytes($up, [Text.Encoding]::UTF8.GetBytes('up'))
  $script:FbPath = "$Dir/"
  $pr = Invoke-Adb ("push `"$up`" `"" + ($script:FbPath -replace '"', '\"') + "`"")
  Check 'upload reports success' ($pr.Code -eq 0) $pr.Text
  $stored = $srv.GetFile("$Dir/رفع تجربة.txt")
  Check 'device received the uploaded file under its Arabic name' ($null -ne $stored -and [Text.Encoding]::UTF8.GetString($stored) -eq 'up')

  # a second backup replaces the first; if a file of the first is open, the first stays whole and the backup reports a failure
  $BackupRoot = Join-Path $Local 'نسخ'; $script:DeviceKey = ''
  $demo = [pscustomobject]@{ Package = 'com.demo.app'; Label = 'تجربة' }; $bd = Get-BackupDir 'com.demo.app'; $apk = Join-Path $bd 'base.apk'
  $srv.AddFile('/data/app/demo/base.apk', [Text.Encoding]::ASCII.GetBytes('one'))
  Check 'first backup saved' ((Save-Backup $demo) -eq $true -and [IO.File]::ReadAllText($apk) -eq 'one')
  $srv.AddFile('/data/app/demo/base.apk', [Text.Encoding]::ASCII.GetBytes('second'))
  Check 'second backup replaces the first' ((Save-Backup $demo) -eq $true -and [IO.File]::ReadAllText($apk) -eq 'second')
  if ($OnWindows) {
    $srv.AddFile('/data/app/demo/base.apk', [Text.Encoding]::ASCII.GetBytes('third copy'))
    $lock = [IO.File]::Open($apk, 'Open', 'Read', 'Read')
    $res = Save-Backup $demo; $kept = [IO.File]::ReadAllText($apk); $lock.Dispose()
    Check 'an open file in the backup folder is reported as a failure' ($res -eq $false) "$res"
    Check 'the earlier backup stays whole' ($kept -eq 'second' -and (Test-Path -LiteralPath (Join-Path $bd 'label.txt')))
    Check 'the backup works again after the file is closed' ((Save-Backup $demo) -eq $true -and [IO.File]::ReadAllText($apk) -eq 'third copy')
  }
  Check 'no extra backup folders are left' (@(Get-ChildItem -LiteralPath (Get-BackupDir '')).Count -eq 1) ((Get-ChildItem -LiteralPath (Get-BackupDir '') | ForEach-Object Name) -join ', ')

  # a device that does not answer, and the stop button
  $script:Busy = $true; $sw = [System.Diagnostics.Stopwatch]::StartNew()
  $r = Invoke-Adb 'shell sleep 30' -Limit 2
  Check 'a stuck command ends at its time limit' ($r.Killed -and $script:OpHung -and $sw.Elapsed.TotalSeconds -lt 10) "s=$($sw.Elapsed.TotalSeconds) $($r.Text)"
  $script:OpAborted = $false; $script:OpHung = $false; $sw.Restart()
  Stop-Op
  $r = Invoke-Adb 'shell pm uninstall x'
  Check 'a change that was asked for before the stop is not cut' (-not $r.Killed -and -not $script:OpAborted) $r.Text
  $r = Invoke-Adb 'shell sleep 30'
  Check 'nothing new is sent after the stop' ($r.Code -eq -1 -and -not $r.Killed -and $script:OpAborted -and $sw.Elapsed.TotalSeconds -lt 10)
  $script:Busy = $false; $script:OpCancel = $false; $script:OpAborted = $false
} finally {
  Say '      server log:'
  foreach ($l in $srv.GetLog()) { Say "        $l" }
  & $script:Adb kill-server 2>&1 | Out-Null
  $srv.Stop()
  Remove-Item -LiteralPath $Local -Recurse -Force -ErrorAction SilentlyContinue
}
Say "RESULT pass=$($script:Pass) fail=$($script:Fail)"
if ($Out) { [IO.File]::WriteAllLines($Out, $script:Lines.ToArray(), (New-Object System.Text.UTF8Encoding($true))) }
if ($script:Fail -gt 0) { exit 1 }
