# XQ55 ADB Manager
# الإصدار 1.24
# حقوق النشر 2026 عبدالرحمن العنزي XQ55، موقع XQ55.com. جميع الحقوق محفوظة.
# Copyright (c) 2026 Abdulrahman Alenezi (XQ55), XQ55.com. All rights reserved.
# يمنع نسخ هذا الكود أو تعديله أو إعادة نشره دون إذن كتابي. التفاصيل في الملف LICENSE.txt
# إدارة تطبيقات أندرويد من الكمبيوتر عبر ADB، مع دعم قيود أندرويد 17 وما بعده
# XQ55.com

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$AppVersion = '1.24'
$AppName = 'XQ55 ADB Manager'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ---------- ثوابت ----------
$TypeSystem = 'نظام'
$TypeUser   = 'مستخدم'
$StEnabled  = 'مفعّل'
$StDisabled = 'معطّل'
$StRemoved  = 'محذوف للمستخدم'

# حزم أساسية يمنع البرنامج تعطيلها أو حذفها لأن ذلك قد يعطّل الجهاز
$Protected = @(
  'android','com.android.systemui','com.android.settings','com.android.phone',
  'com.android.shell','com.android.providers.settings','com.android.providers.telephony',
  'com.android.providers.media','com.android.providers.media.module',
  'com.google.android.providers.media.module','com.android.externalstorage',
  'com.android.packageinstaller','com.google.android.packageinstaller',
  'com.android.permissioncontroller','com.google.android.permissioncontroller',
  'com.android.server.telecom','com.android.keychain','com.android.networkstack',
  'com.google.android.networkstack','com.android.bluetooth','com.android.se',
  'com.android.inputdevices','com.android.location.fused','com.miui.securitycenter',
  'com.samsung.android.providers.context','com.sec.android.app.launcher'
)

$LogoPath = Join-Path $PSScriptRoot 'assets\xq55.ico'
$AppIcon = $null
$LogoImage = $null
if (Test-Path $LogoPath) {
  try {
    $AppIcon = New-Object System.Drawing.Icon($LogoPath)
    $png = Join-Path $PSScriptRoot 'assets\xq55-32.png'
    $png256 = Join-Path $PSScriptRoot 'assets\xq55-256.png'
    $ls = [int][math]::Round(32 * $Scale)
    if ($ls -gt 32 -and (Test-Path $png256)) { $png = $png256 }
    if (Test-Path $png) {
      $ms = New-Object IO.MemoryStream(,[IO.File]::ReadAllBytes($png))
      $tmp = [System.Drawing.Image]::FromStream($ms)
      $LogoImage = New-Object System.Drawing.Bitmap($ls, $ls)
      $lg = [System.Drawing.Graphics]::FromImage($LogoImage)
      $lg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $lg.DrawImage($tmp, 0, 0, $ls, $ls); $lg.Dispose()
      $tmp.Dispose(); $ms.Dispose()
    }
  } catch { }
}
# ---------- رموز التصميم: كل الألوان من هنا فقط ----------
function Mix($a, $b, [double]$t) {
  return [System.Drawing.Color]::FromArgb(
    [int]($a.R + ($b.R - $a.R) * $t), [int]($a.G + ($b.G - $a.G) * $t), [int]($a.B + ($b.B - $a.B) * $t))
}
# لون التمييز من إعدادات ويندوز للمستخدم
$Accent = [System.Drawing.Color]::FromArgb(0, 103, 192)
try {
  $av = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name AccentColor -ErrorAction Stop).AccentColor
  $ab = [BitConverter]::GetBytes([int]$av)
  $Accent = [System.Drawing.Color]::FromArgb($ab[0], $ab[1], $ab[2])
} catch { }
$White = [System.Drawing.Color]::White
$Theme = @{
  Surface       = [System.Drawing.Color]::FromArgb(243, 243, 243)
  Card          = $White
  Stroke        = [System.Drawing.Color]::FromArgb(229, 229, 229)
  ControlStroke = [System.Drawing.Color]::FromArgb(209, 209, 209)
  TextPrimary   = [System.Drawing.Color]::Black
  TextSecondary = [System.Drawing.Color]::FromArgb(59, 59, 59)
  TextDisabled  = [System.Drawing.Color]::FromArgb(140, 140, 140)
  Accent        = $Accent
  AccentFill    = (Mix $White $Accent 0.16)
  AccentSelect  = (Mix $White $Accent 0.22)
  ControlFill   = $White
  DisabledFill  = [System.Drawing.Color]::FromArgb(245, 245, 245)
  DangerFill    = [System.Drawing.Color]::FromArgb(253, 231, 233)
  SuccessFill   = [System.Drawing.Color]::FromArgb(223, 246, 221)
  WarningFill   = [System.Drawing.Color]::FromArgb(255, 244, 206)
  SafeFill      = [System.Drawing.Color]::FromArgb(209, 240, 209)
  DangerStrong  = [System.Drawing.Color]::FromArgb(250, 209, 212)
  NeutralFill   = [System.Drawing.Color]::FromArgb(236, 236, 236)
}
# أسماء قديمة مربوطة بالرموز
$ColBack   = $Theme.Surface
$ColWhite  = $Theme.Card
$ColText   = $Theme.TextPrimary
$ColDanger = $Theme.DangerFill
$ColSafe   = $Theme.SuccessFill
# مساعد صغير مبني مسبقا: دقة الشاشة ودمج شريط العنوان، يُحمَّل دون أي ترجمة عند التشغيل
$script:Native = $false
$nativeDll = Join-Path $PSScriptRoot 'native\XQ55.Native.dll'
if (Test-Path $nativeDll) { try { Add-Type -Path $nativeDll; $script:Native = $true } catch { } }
# ---------- دقة الشاشة ----------
# البرنامج يرسم نفسه بدقة الشاشة الحقيقية بدل أن يمدّه ويندوز فيصبح ضبابيا عند تكبير 125% و150% وما فوق
if ($script:Native) { try { [void][XQ55Native]::EnableDpiAwareness() } catch { } }
# نافذة الأوامر التي فتحها ملف التشغيل تُخفى هنا، بدل تشغيل PowerShell مخفيا من البداية
if ($script:Native) { try { [XQ55Native]::HideConsole() } catch { } }
$Scale = 1.0
try { $gd = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Scale = $gd.DpiX / 96.0; $gd.Dispose() } catch { }
if ($env:XQ55_SCALE) { $Scale = [double]$env:XQ55_SCALE }
$Scale = [math]::Max(1.0, [math]::Min(3.0, $Scale))
# كل المقاسات مكتوبة لدقة 100% وتُضرب في معامل الشاشة
function S([double]$v) { return [int][math]::Round($v * $Scale) }

# الخطوط بسلم ثابت: 12 للتسميات الثانوية و14 للنص الأساسي
$Px = [System.Drawing.GraphicsUnit]::Pixel
$UiFont      = New-Object System.Drawing.Font('Segoe UI', (14 * $Scale), [System.Drawing.FontStyle]::Regular, $Px)
$CaptionFont = New-Object System.Drawing.Font('Segoe UI', (12 * $Scale), [System.Drawing.FontStyle]::Regular, $Px)
$StrongFont  = New-Object System.Drawing.Font('Segoe UI Semibold', (14 * $Scale), [System.Drawing.FontStyle]::Regular, $Px)
$MonoFont    = New-Object System.Drawing.Font('Consolas', (13 * $Scale), [System.Drawing.FontStyle]::Regular, $Px)

function Set-TitleBar($frm) {
  if (-not $script:Native) { return }
  $rgb = { param($c) ([int]$c.R * 65536) + ([int]$c.G * 256) + [int]$c.B }
  [void][XQ55Native]::StyleTitleBar($frm.Handle, (& $rgb $Theme.Surface), (& $rgb $Theme.TextPrimary), (& $rgb $Theme.Stroke))
}

$script:Adb = $null
$script:Serial = $null
$script:SerialState = $null
$script:Sdk = 0
$script:Maker = ''
$script:Serials = @()

# ---------- أدوات عامة ----------
function Show-Info([string]$Text, [string]$Icon = 'Information') {
  [void][System.Windows.Forms.MessageBox]::Show($Text, $AppName, 'OK', $Icon, 'Button1', [System.Windows.Forms.MessageBoxOptions]'RightAlign, RtlReading')
}
function Ask-YesNo([string]$Text) {
  $r = [System.Windows.Forms.MessageBox]::Show($Text, $AppName, 'YesNo', 'Question', 'Button2', [System.Windows.Forms.MessageBoxOptions]'RightAlign, RtlReading')
  return ($r -eq 'Yes')
}
function Write-Log([string]$Text) {
  $stamp = (Get-Date).ToString('HH:mm:ss')
  $logBox.AppendText("[$stamp] $Text`r`n")
}
function Safe([scriptblock]$Block) {
  try { & $Block }
  catch {
    Write-Log ('خطأ: ' + $_.Exception.Message + ' ، السطر ' + $_.InvocationInfo.ScriptLineNumber)
    Set-Busy $false
  }
}
function Test-PackageName([string]$Name) { return ($Name -match '^[A-Za-z0-9_.]+$') }

function Find-Adb {
  $local = Join-Path $PSScriptRoot 'platform-tools\adb.exe'
  if (Test-Path $local) { return $local }
  $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

function Install-PlatformTools {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $zip = Join-Path $env:TEMP 'platform-tools-latest-windows.zip'
  Invoke-WebRequest -Uri 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile $zip -UseBasicParsing
  Expand-Archive -Path $zip -DestinationPath $PSScriptRoot -Force
  Remove-Item $zip -Force -ErrorAction SilentlyContinue
}

function Invoke-Adb {
  param([string]$Arguments, [switch]$NoSerial)
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $script:Adb
  if (-not $NoSerial -and $script:Serial) { $Arguments = "-s $($script:Serial) $Arguments" }
  $psi.Arguments = $Arguments
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
  $p = [System.Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync()
  $e = $p.StandardError.ReadToEndAsync()
  while (-not $p.HasExited) {
    [System.Windows.Forms.Application]::DoEvents()
    Start-Sleep -Milliseconds 30
  }
  $p.WaitForExit()
  $out = $o.Result; $err = $e.Result
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $out; Err = $err; Text = ("$out $err").Trim() }
}

# ---------- الأداة المساعدة على الجهاز ----------
$script:HelperLocal  = Join-Path $PSScriptRoot 'helper\xq55-helper.jar'
$script:HelperRemote = '/data/local/tmp/xq55-helper.jar'
$script:HelperReady  = $false
$script:Icons = @{}
$script:IconsFor = $null

function Invoke-Helper([string]$Cmd) {
  return Invoke-Adb "shell `"CLASSPATH=$($script:HelperRemote) app_process /system/bin xq55.Helper $Cmd`""
}

function Init-Helper {
  $script:HelperReady = $false
  if (-not (Test-Path $script:HelperLocal)) { Write-Log 'الأداة المساعدة غير موجودة في مجلد helper بجانب البرنامج.'; return }
  $r = Invoke-Adb "push `"$($script:HelperLocal)`" $($script:HelperRemote)"
  if ($r.Code -ne 0) { Write-Log ('تعذّر نقل الأداة المساعدة إلى الجهاز: ' + $r.Text); return }
  $v = Invoke-Helper 'version'
  if ($v.Out -match 'XQ55HELPER') { $script:HelperReady = $true; Write-Log 'الأداة المساعدة تعمل على الجهاز.' }
  else { Write-Log ('الأداة المساعدة لم تعمل: ' + $v.Text) }
}

function Load-Icons {
  if (-not $script:HelperReady) { return }
  if ($script:IconsFor -eq $script:Serial -and $script:Icons.Count -gt 0) { return }
  Set-Busy $true
  Write-Log 'جارٍ تحميل الأيقونات...'
  $r = Invoke-Helper 'icons 40 /data/local/tmp/xq55icons'
  $dir = Join-Path $env:TEMP ('xq55icons_' + ($script:Serial -replace '[^A-Za-z0-9]', '_'))
  if (Test-Path $dir) { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $p = Invoke-Adb "pull /data/local/tmp/xq55icons `"$dir`""
  foreach ($old in $script:Icons.Values) { try { $old.Dispose() } catch { } }
  $script:Icons = @{}
  foreach ($f in (Get-ChildItem -Path $dir -Recurse -Filter '*.png' -ErrorAction SilentlyContinue)) {
    try {
      $bytes = [IO.File]::ReadAllBytes($f.FullName)
      $ms = New-Object IO.MemoryStream(,$bytes)
      $img = [System.Drawing.Image]::FromStream($ms)
      $script:Icons[$f.BaseName] = New-Object System.Drawing.Bitmap($img)
      $img.Dispose(); $ms.Dispose()
    } catch { }
  }
  $script:IconsFor = $script:Serial
  Write-Log "تم تحميل $($script:Icons.Count) أيقونة."
  Set-Busy $false
  Render-Grid
}

function Set-Busy([bool]$Busy) {
  $devicePanel.Enabled = -not $Busy
  $filterPanel.Enabled = -not $Busy
  $actionsTable.Enabled = -not $Busy
  $shellPanel.Enabled = -not $Busy
  $grid.Enabled = -not $Busy
  if ($Busy) { $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor }
  else { $form.Cursor = [System.Windows.Forms.Cursors]::Default }
}

# ---------- اختصار سطح المكتب بشعار XQ55 ----------
# الاختصار يشغّل PowerShell الموقّع من مايكروسوفت، فلا يحجبه ويندوز كما يحجب ملفات exe غير الموقعة
$SettingsDir = Join-Path $env:APPDATA 'XQ55 ADB Manager'
function Get-ShortcutPath { return (Join-Path ([Environment]::GetFolderPath('Desktop')) 'XQ55 ADB Manager.lnk') }
function Set-Shortcut([string]$Path) {
  $ws = New-Object -ComObject WScript.Shell
  $sc = $ws.CreateShortcut($Path)
  $sc.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $sc.Arguments = "-NoProfile -ExecutionPolicy RemoteSigned -STA -File `"$PSCommandPath`""
  $sc.WorkingDirectory = $PSScriptRoot
  $sc.IconLocation = "$LogoPath,0"
  $sc.WindowStyle = 7
  $sc.Description = 'XQ55 ADB Manager - XQ55.com'
  $sc.Save()
}
function Check-Shortcut {
  try {
    $lnk = Get-ShortcutPath
    if (Test-Path $lnk) {
      # موجود: نجعله يشير إلى هذا الإصدار
      $ws = New-Object -ComObject WScript.Shell
      if ($ws.CreateShortcut($lnk).Arguments -notlike "*$PSCommandPath*") { Set-Shortcut $lnk; Write-Log 'حُدّث اختصار سطح المكتب ليفتح هذا الإصدار.' }
      return
    }
    $flag = Join-Path $SettingsDir 'no-shortcut.txt'
    if (Test-Path $flag) { return }
    if (Ask-YesNo 'هل تريد اختصارا على سطح المكتب يحمل شعار XQ55 لتشغيل البرنامج منه في المرات القادمة؟') {
      Set-Shortcut $lnk
      Write-Log 'أُنشئ اختصار XQ55 ADB Manager على سطح المكتب.'
    } else {
      New-Item -ItemType Directory -Force $SettingsDir | Out-Null
      Set-Content $flag 'declined'
    }
  } catch { Write-Log ('تعذّر إنشاء الاختصار: ' + $_.Exception.Message) }
}

# ---------- الأجهزة ----------
function Refresh-Devices {
  $r = Invoke-Adb 'devices -l' -NoSerial
  $cbDevices.Items.Clear()
  $script:Serials = @()
  foreach ($line in ($r.Out -split "`r?`n")) {
    if ($line -match '^(\S+)\s+(device|unauthorized|offline|recovery|sideload|authorizing)\b(.*)$') {
      $serial = $Matches[1]; $state = $Matches[2]; $rest = $Matches[3]
      $model = ''
      if ($rest -match 'model:(\S+)') { $model = $Matches[1] -replace '_', ' ' }
      $stateAr = switch ($state) {
        'device'       { 'متصل' }
        'unauthorized' { 'بانتظار السماح من الجهاز' }
        'offline'      { 'غير متجاوب' }
        default        { $state }
      }
      [void]$cbDevices.Items.Add("$stateAr   •   $model   •   $serial")
      $script:Serials += ,@($serial, $state)
    }
  }
  if ($cbDevices.Items.Count -eq 0) {
    $script:Serial = $null; $script:SerialState = $null
    $lblInfo.Text = 'لا يوجد جهاز متصل. صِل الجهاز بكيبل USB مع تفعيل تصحيح أخطاء USB، وإن لم تفعّله بعد فاضغط «تفعيل وضع المطوّر» لترى الشرح.'
    Write-Log 'لم يُعثر على أي جهاز.'
  } else {
    $cbDevices.SelectedIndex = 0
  }
}

function Load-DeviceInfo {
  $r = Invoke-Adb 'shell "getprop ro.product.manufacturer; getprop ro.product.model; getprop ro.build.version.release; getprop ro.build.version.sdk"'
  $v = @($r.Out -split "`r?`n")
  if ($v.Count -lt 4) { $lblInfo.Text = 'تعذّرت قراءة معلومات الجهاز.'; return }
  $script:Maker = $v[0].Trim()
  $sdk = 0; [void][int]::TryParse($v[3].Trim(), [ref]$sdk); $script:Sdk = $sdk
  $txt = "الشركة: $($v[0].Trim())   •   الطراز: $($v[1].Trim())   •   إصدار أندرويد: $($v[2].Trim())   •   مستوى SDK: $sdk"
  if ($sdk -ge 37) {
    $txt += "`r`nأندرويد 17 أو أحدث: الحذف يتم عبر الأداة المساعدة، وإن رفضه النظام يُعطَّل التطبيق بدلا منه."
    if ($script:Maker -match 'xiaomi|redmi|poco') {
      $txt += ' تنبيه: في شاومي مع HyperOS قد يُمنع التعطيل أيضا.'
    }
  }
  $lblInfo.Text = $txt
  Write-Log "الجهاز: $($v[1].Trim()) - أندرويد $($v[2].Trim()) - SDK $sdk"
}

function Test-DeviceReady {
  if (-not $script:Serial) { Show-Info 'لا يوجد جهاز محدد.' 'Warning'; return $false }
  if ($script:SerialState -ne 'device') {
    Show-Info 'الجهاز غير جاهز. إن ظهرت في هاتفك نافذة السماح بتصحيح الأخطاء فاضغط سماح، ثم اضغط تحديث الأجهزة.' 'Warning'
    return $false
  }
  return $true
}

# ---------- النسخ الاحتياطية ----------
# تُحفظ في المستندات حتى لا تضيع عند حذف مجلد البرنامج أو الانتقال لإصدار أحدث
$BackupRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'XQ55 ADB Manager\backups'
$BkDevice = 'على الجهاز'
$BkPc     = 'على الكمبيوتر'
$BkBoth   = 'على الجهاز والكمبيوتر'

function Get-BackupDir([string]$Pkg) {
  $dev = 'device'
  if ($script:Serial) { $dev = $script:Serial -replace '[^A-Za-z0-9._-]', '_' }
  $d = Join-Path $BackupRoot $dev
  if ($Pkg) { $d = Join-Path $d $Pkg }
  return $d
}
function Test-PcBackup([string]$Pkg) {
  $d = Get-BackupDir $Pkg
  return ((Test-Path $d) -and @(Get-ChildItem -Path $d -Filter '*.apk' -ErrorAction SilentlyContinue).Count -gt 0)
}
function Save-Backup($p) {
  $r = Invoke-Adb "shell pm path --user 0 $($p.Package)"
  $paths = @(($r.Out -split "`r?`n") | Where-Object { $_ -match '^package:' } | ForEach-Object { $_.Substring(8).Trim() })
  if ($paths.Count -eq 0) { return $false }
  $dest = Get-BackupDir $p.Package
  if (Test-Path $dest) { Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue }
  New-Item -ItemType Directory -Path $dest -Force | Out-Null
  foreach ($ap in $paths) {
    $pr = Invoke-Adb "pull `"$ap`" `"$dest`""
    if ($pr.Code -ne 0) { return $false }
  }
  [IO.File]::WriteAllText((Join-Path $dest 'label.txt'), [string]$p.Label, (New-Object System.Text.UTF8Encoding($false)))
  return $true
}
function Restore-FromPc($p) {
  $d = Get-BackupDir $p.Package
  $apks = @(Get-ChildItem -Path $d -Filter '*.apk' -ErrorAction SilentlyContinue | ForEach-Object { "`"$($_.FullName)`"" })
  if ($apks.Count -eq 0) { return $false }
  if ($apks.Count -eq 1) { $r = Invoke-Adb "install -r $($apks[0])" } else { $r = Invoke-Adb "install-multiple -r $($apks -join ' ')" }
  if ($r.Text -match 'Success') { return $true }
  Write-Log "فشل التثبيت من النسخة الاحتياطية: $($p.Package) ← $($r.Text)"
  return $false
}

# ---------- أمان الحذف ----------
# التصنيف من القائمة المجتمعية Universal Android Debloater Next Generation، ومعها قائمة الحزم الأساسية في البرنامج
$SafeYes  = 'آمن'
$SafeWarn = 'بحذر'
$SafeNo   = 'خطر'
$SafetyMap = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$SafetyDesc = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$SafetyWhy  = New-Object 'System.Collections.Generic.HashSet[string]'
$safetyFile = Join-Path $PSScriptRoot 'assets\safety.tsv'
if (Test-Path $safetyFile) {
  foreach ($ln in [IO.File]::ReadAllLines($safetyFile)) {
    if ($ln.StartsWith('#')) { continue }
    $f = $ln.Split("`t")
    if ($f.Count -ge 2 -and $f[0]) {
      $v = $SafeWarn
      if ($f[1] -eq 'S') { $v = $SafeYes } elseif ($f[1] -eq 'D') { $v = $SafeNo }
      $SafetyMap[$f[0]] = $v
      if ($f.Count -ge 3 -and $f[2] -eq 'r') { [void]$SafetyWhy.Add($f[0]) }
      if ($f.Count -ge 4 -and $f[3]) { $SafetyDesc[$f[0]] = $f[3] }
    }
  }
}
function Get-AppExplain([string]$Pkg, [string]$Label, [string]$Safety) {
  $lines = @()
  if ($Label -and $Label -ne $Pkg) { $lines += "التطبيق: $Label" }
  $lines += "الحزمة: $Pkg"
  if ($Protected -contains $Pkg) { $lines += 'أمان الحذف: خطر. هذه حزمة أساسية للنظام، والبرنامج يمنع حذفها وتعطيلها دائما.' }
  elseif ($Safety -eq $SafeYes) { $lines += 'أمان الحذف: آمن. وصفته القائمة بأن حذفه لا يؤثر على النظام، دون أي تحذير.' }
  elseif ($Safety -eq $SafeNo) { $lines += 'أمان الحذف: خطر. حذفه أو تعطيله قد يُخل بالنظام أو يمنع تشغيل الجهاز، وهو مقفل حتى تفتح القفل.' }
  elseif ($Safety -eq $SafeWarn) {
    if ($SafetyWhy.Contains($Pkg)) { $lines += 'أمان الحذف: بحذر. القائمة تعدّه قابلا للحذف، لكن وصفه يذكر تحذيرا أو اعتمادا عليه أو شكا، فلم يُصنَّف آمنا.' }
    else { $lines += 'أمان الحذف: بحذر. حذفه قد يوقف ميزة تعتمد عليها.' }
  } else { $lines += 'أمان الحذف: غير مصنّف. التطبيق ليس في القائمة المجتمعية.' }
  $d = $null
  if ($SafetyDesc.TryGetValue($Pkg, [ref]$d)) {
    $d = ($d -replace '\(?\s*https?://[^\s)]+\s*\)?', '' -replace '\[([^\]]*)\]', '$1' -replace '\s{2,}', ' ').Trim()
    if ($d) { $lines += 'الوصف من القائمة المجتمعية:'; $lines += $d }
  }
  return ($lines -join "`r`n")
}
function Get-Safety([string]$Pkg) {
  if ($Protected -contains $Pkg) { return $SafeNo }
  $v = $null
  if ($SafetyMap.TryGetValue($Pkg, [ref]$v)) { return $v }
  return ''
}

# ---------- التطبيقات ----------
function Add-AppRow([string]$Pkg, [string]$Label, [bool]$IsSys, [bool]$Installed, [bool]$Enabled, [bool]$OnDevice = $true) {
  if ($IsSys) { $type = $TypeSystem } else { $type = $TypeUser }
  if (-not $Installed) { $st = $StRemoved } elseif (-not $Enabled) { $st = $StDisabled } else { $st = $StEnabled }
  if (-not $Label) { $Label = $Pkg }
  $pc = Test-PcBackup $Pkg
  $bk = ''
  if (-not $Installed -and $OnDevice -and $pc) { $bk = $BkBoth }
  elseif (-not $Installed -and $OnDevice) { $bk = $BkDevice }
  elseif ($pc) { $bk = $BkPc }
  [void]$Table.Rows.Add($false, $Label, $Pkg, $type, (Get-Safety $Pkg), $st, $bk)
}

# تطبيقات حُذفت من الجهاز كليا ولها نسخة على الكمبيوتر
function Add-PcOnlyRows {
  $root = Get-BackupDir ''
  if (-not (Test-Path $root)) { return 0 }
  $n = 0
  foreach ($d in (Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue)) {
    if ($Table.Rows.Find($d.Name)) { continue }
    if (-not (Test-PcBackup $d.Name)) { continue }
    $lf = Join-Path $d.FullName 'label.txt'
    $label = ''
    if (Test-Path $lf) { $label = [IO.File]::ReadAllText($lf) }
    Add-AppRow $d.Name $label $false $false $true $false
    $n++
  }
  return $n
}

function Load-Apps {
  if (-not (Test-DeviceReady)) { return }
  Set-Busy $true
  Write-Log 'جارٍ تحميل قائمة التطبيقات...'
  $Table.BeginLoadData()
  $Table.Rows.Clear()
  $count = 0
  if ($script:HelperReady) {
    $r = Invoke-Helper 'list'
    foreach ($line in ($r.Out -split "`r?`n")) {
      $f = $line.Split("`t")
      if ($f.Count -ge 6 -and $f[0] -eq 'P') {
        Add-AppRow $f[1] $f[2] ($f[3] -eq '1') ($f[4] -eq '1') ($f[5] -eq '1')
        $count++
      }
    }
    if ($count -eq 0) { Write-Log ('الأداة المساعدة لم تُرجع القائمة: ' + $r.Text) }
  }
  if ($count -eq 0) {
    $sep = '===XQ==='
    $cmd = "shell `"pm list packages -s -u --user 0; echo $sep; pm list packages -d --user 0; echo $sep; pm list packages -u --user 0; echo $sep; pm list packages --user 0`""
    $r = Invoke-Adb $cmd
    $parts = @($r.Out -split [regex]::Escape($sep))
    if ($parts.Count -ge 4) {
      $sets = @()
      for ($i = 0; $i -lt 4; $i++) {
        $h = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($line in ($parts[$i] -split "`r?`n")) { if ($line -match '^package:(\S+)') { [void]$h.Add($Matches[1]) } }
        $sets += ,$h
      }
      $union = New-Object 'System.Collections.Generic.SortedSet[string]'
      foreach ($x in $sets[2]) { [void]$union.Add($x) }
      foreach ($x in $sets[3]) { [void]$union.Add($x) }
      foreach ($pkg in $union) {
        Add-AppRow $pkg '' $sets[0].Contains($pkg) $sets[3].Contains($pkg) (-not $sets[1].Contains($pkg))
        $count++
      }
    } else {
      Write-Log ('تعذّرت قراءة القائمة: ' + $r.Text)
    }
  }
  $pcOnly = Add-PcOnlyRows
  $Table.EndLoadData()
  Set-Busy $false
  Apply-Filter
  Write-Log "تم تحميل $count تطبيق."
  if ($pcOnly -gt 0) { Write-Log "تطبيقات محذوفة لها نسخة احتياطية على الكمبيوتر: $pcOnly" }
  Load-Icons
}

function Apply-Filter {
  $parts = @()
  $t = $tbSearch.Text.Trim()
  if ($t) {
    $e = $t.Replace("'", "''")
    $e = [regex]::Replace($e, '[\[\]\*%]', { param($m) '[' + $m.Value + ']' })
    $parts += "(Package LIKE '%$e%' OR Label LIKE '%$e%')"
  }
  switch ($cbFilter.SelectedIndex) {
    1 { $parts += "Type = '$TypeUser'" }
    2 { $parts += "Type = '$TypeSystem'" }
    3 { $parts += "State = '$StEnabled'" }
    4 { $parts += "State = '$StDisabled'" }
    5 { $parts += "State = '$StRemoved'" }
    6 { $parts += "Safety = '$SafeYes' AND State <> '$StRemoved'" }
    7 { $parts += "Safety = '$SafeWarn'" }
    8 { $parts += "Safety = '$SafeNo'" }
  }
  $Table.DefaultView.RowFilter = ($parts -join ' AND ')
  Render-Grid
}

function Render-Grid {
  $script:Rendering = $true
  $grid.SuspendLayout()
  $grid.Rows.Clear()
  foreach ($drv in $Table.DefaultView) {
    $pkg = [string]$drv.Row['Package']
    [void]$grid.Rows.Add(($drv.Row['Sel'] -eq $true), $script:Icons[$pkg], [string]$drv.Row['Label'], $pkg, [string]$drv.Row['Type'], [string]$drv.Row['Safety'], [string]$drv.Row['State'], [string]$drv.Row['Backup'])
  }
  $grid.ResumeLayout()
  $script:Rendering = $false
  Update-Count
}

function Update-Count {
  $sel = 0
  foreach ($drv in $Table.DefaultView) { if ($drv.Row['Sel'] -eq $true) { $sel++ } }
  $lblCount.Text = "المعروض: $($Table.DefaultView.Count)   •   المحدد: $sel"
}

function Get-SelectedPackages {
  $list = New-Object System.Collections.ArrayList
  foreach ($drv in $Table.DefaultView) {
    if ($drv.Row['Sel'] -eq $true) {
      [void]$list.Add([pscustomobject]@{
        Package  = [string]$drv.Row['Package']
        IsSystem = ($drv.Row['Type'] -eq $TypeSystem)
        State    = [string]$drv.Row['State']
        Label    = [string]$drv.Row['Label']
        Backup   = [string]$drv.Row['Backup']
        Safety   = [string]$drv.Row['Safety']
      })
    }
  }
  return $list
}

# ---------- نقطة الاستعادة ----------
# كل حذف أو تعطيل يُسجَّل مع رقم العملية، فيمكن التراجع عن آخر عملية كاملة بضغطة واحدة
$HistoryDir = Join-Path $env:APPDATA 'XQ55 ADB Manager\history'
function Get-HistoryFile {
  $dev = 'device'; if ($script:Serial) { $dev = $script:Serial -replace '[^A-Za-z0-9._-]', '_' }
  return (Join-Path $HistoryDir "$dev.tsv")
}
function Add-History([string]$OpId, [string]$Kind, $p) {
  try {
    New-Item -ItemType Directory -Force $HistoryDir | Out-Null
    $line = "$OpId`t$((Get-Date).ToString('yyyy-MM-dd HH:mm'))`t$Kind`t$($p.Package)`t$(([string]$p.Label) -replace "`t", ' ')"
    [IO.File]::AppendAllText((Get-HistoryFile), $line + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
  } catch { }
}
function Get-LastOperation {
  $f = Get-HistoryFile
  if (-not (Test-Path $f)) { return $null }
  $undone = New-Object 'System.Collections.Generic.HashSet[string]'
  $rows = @()
  foreach ($ln in [IO.File]::ReadAllLines($f)) {
    $x = $ln.Split("`t")
    if ($x[0] -eq '#undone') { [void]$undone.Add($x[1]); continue }
    if ($x.Count -ge 4) { $rows += ,$x }
  }
  for ($i = $rows.Count - 1; $i -ge 0; $i--) {
    $op = $rows[$i][0]
    if (-not $undone.Contains($op)) { return @{ Id = $op; Time = $rows[$i][1]; Items = @($rows | Where-Object { $_[0] -eq $op }) } }
  }
  return $null
}
function Undo-LastOperation {
  if (-not (Test-DeviceReady)) { return }
  $op = Get-LastOperation
  if (-not $op) { Show-Info 'لا توجد عملية حذف أو تعطيل مسجلة لهذا الجهاز للتراجع عنها.'; return }
  $names = (@($op.Items | Select-Object -First 15) | ForEach-Object { if ($_[4]) { $_[4] } else { $_[3] } }) -join "`r`n"
  $msg = "آخر عملية كانت في $($op.Time)، وفيها $($op.Items.Count) تطبيق:`r`n`r`n$names"
  if ($op.Items.Count -gt 15) { $msg += "`r`n... و$($op.Items.Count - 15) غيرها" }
  $msg += "`r`n`r`nسيُعاد المحذوف منها ويُفعَّل المعطّل. هل تتابع؟"
  if (-not (Ask-YesNo $msg)) { return }
  Set-Busy $true
  $ok = 0; $fail = 0
  foreach ($it in $op.Items) {
    $p = [pscustomobject]@{ Package = $it[3]; IsSystem = $true; State = $StRemoved; Label = $it[4] }
    if ($it[2] -eq 'uninstall') { $res = & $ActRestore $p } else { $res = & $ActEnable $p }
    if ($res -eq $true) { $ok++ } else { $fail++ }
    [System.Windows.Forms.Application]::DoEvents()
  }
  [IO.File]::AppendAllText((Get-HistoryFile), "#undone`t$($op.Id)`r`n", (New-Object System.Text.UTF8Encoding($false)))
  Set-Busy $false
  Write-Log "انتهى التراجع عن آخر عملية: نجح $ok، فشل $fail."
  Load-Apps
}

$script:DangerUnlocked = $false
function Invoke-OnSelected {
  param([string]$Title, [scriptblock]$Action, [switch]$BlockProtected, [string]$Warning = '')
  if (-not (Test-DeviceReady)) { return }
  $pkgs = @(Get-SelectedPackages)
  if ($pkgs.Count -eq 0) { Show-Info 'لم تحدد أي تطبيق. ضع علامة بجانب التطبيقات أولا.' 'Warning'; return }
  if ($BlockProtected) {
    $bad = @($pkgs | Where-Object { $Protected -contains $_.Package })
    if ($bad.Count -gt 0) {
      Show-Info ("هذه حزم أساسية للنظام ولن يُنفّذ عليها الإجراء:`r`n" + (($bad | ForEach-Object { $_.Package }) -join "`r`n")) 'Warning'
      $pkgs = @($pkgs | Where-Object { $Protected -notcontains $_.Package })
      if ($pkgs.Count -eq 0) { return }
    }
    if (-not $script:DangerUnlocked) {
      $locked = @($pkgs | Where-Object { $_.Safety -eq $SafeNo })
      if ($locked.Count -gt 0) {
        Show-Info ("هذه التطبيقات مصنفة «خطر» وهي مقفلة، فلن يُنفّذ عليها الإجراء:`r`n`r`n" + ((@($locked | Select-Object -First 15) | ForEach-Object { $_.Package }) -join "`r`n") + "`r`n`r`nلحذفها أو تعطيلها اضغط أولا «فتح قفل التطبيقات الخطرة» أسفل الأزرار.") 'Warning'
        $pkgs = @($pkgs | Where-Object { $_.Safety -ne $SafeNo })
        if ($pkgs.Count -eq 0) { return }
      }
    }
  }
  $msg = "سيُنفّذ «$Title» على $($pkgs.Count) تطبيق:`r`n`r`n" + ((@($pkgs | Select-Object -First 15) | ForEach-Object { $_.Package }) -join "`r`n")
  if ($pkgs.Count -gt 15) { $msg += "`r`n... و$($pkgs.Count - 15) غيرها" }
  if ($Warning) { $msg += "`r`n`r`n$Warning" }
  $msg += "`r`n`r`nهل تتابع؟"
  if (-not (Ask-YesNo $msg)) { return }

  Set-Busy $true
  $ok = 0; $fail = 0
  $opId = (Get-Date).ToString('yyyyMMddHHmmss')
  foreach ($p in $pkgs) {
    $script:ActKind = ''
    if (-not (Test-PackageName $p.Package)) { Write-Log "اسم حزمة غير صالح: $($p.Package)"; $fail++; continue }
    $res = & $Action $p
    if ($res -eq $true) { $ok++; if ($script:ActKind) { Add-History $opId $script:ActKind $p } } else { $fail++ }
    [System.Windows.Forms.Application]::DoEvents()
  }
  Set-Busy $false
  Write-Log "انتهى «$Title»: نجح $ok، فشل $fail."
  Load-Apps
}

# ---------- الإجراءات ----------
$ActDisable = {
  param($p)
  $r = Invoke-Adb "shell pm disable-user --user 0 $($p.Package)"
  $ok = ($r.Text -match 'new state')
  if ($ok) { $script:ActKind = 'disable'; Write-Log "عُطّل: $($p.Package)" } else { Write-Log "فشل التعطيل: $($p.Package) ← $($r.Text)" }
  return $ok
}
$ActEnable = {
  param($p)
  $r = Invoke-Adb "shell pm enable --user 0 $($p.Package)"
  $ok = ($r.Text -match 'new state')
  if ($ok) { Write-Log "فُعّل: $($p.Package)" } else { Write-Log "فشل التفعيل: $($p.Package) ← $($r.Text)" }
  return $ok
}
$ActUninstall = {
  param($p)
  if (-not $p.IsSystem -and $p.State -ne $StRemoved) {
    if (Save-Backup $p) { Write-Log "حُفظت نسخة احتياطية على الكمبيوتر: $($p.Package)" }
    else { Write-Log "تعذّر حفظ نسخة احتياطية، فلم يُحذف: $($p.Package)"; return $false }
  }
  if ($script:HelperReady) {
    $h = Invoke-Helper "uninstall $($p.Package)"
    if ($h.Out -match '(?m)^OK\t') { $script:ActKind = 'uninstall'; Write-Log "حُذف: $($p.Package)"; return $true }
    Write-Log "الأداة المساعدة لم تحذفه: $($p.Package) ← $($h.Text)"
  }
  $r = Invoke-Adb "shell pm uninstall -k --user 0 $($p.Package)"
  if ($r.Text -match 'Success') { $script:ActKind = 'uninstall'; Write-Log "حُذف للمستخدم الحالي: $($p.Package)"; return $true }
  if ($p.IsSystem) {
    $r2 = Invoke-Adb "shell pm disable-user --user 0 $($p.Package)"
    if ($r2.Text -match 'new state') {
      $script:ActKind = 'disable'
      if ($script:Sdk -ge 37) { Write-Log "أندرويد 17 منع الحذف، فعُطّل بدلا منه: $($p.Package)" }
      else { Write-Log "تعذّر الحذف، فعُطّل بدلا منه: $($p.Package)" }
      return $true
    }
    Write-Log "فشل الحذف والتعطيل: $($p.Package) ← $($r.Text) $($r2.Text)"
    return $false
  }
  Write-Log "فشل الحذف: $($p.Package) ← $($r.Text)"
  return $false
}
$ActRestore = {
  param($p)
  $r = Invoke-Adb "shell cmd package install-existing --user 0 $($p.Package)"
  $r2 = Invoke-Adb "shell pm enable --user 0 $($p.Package)"
  $ok = ($r.Text -match 'installed for user') -or ($r2.Text -match 'new state')
  if (-not $ok -and (Test-PcBackup $p.Package)) {
    if (Restore-FromPc $p) { Write-Log "استُعيد من النسخة الاحتياطية على الكمبيوتر: $($p.Package)"; return $true }
  }
  if (-not ($r.Text -match 'installed for user') -and $script:HelperReady -and $p.State -eq $StRemoved) {
    $h = Invoke-Helper "reinstall $($p.Package)"
    if ($h.Out -match '(?m)^OK\t') { $ok = $true } else { Write-Log "فشلت الاستعادة بالأداة المساعدة: $($p.Package) ← $($h.Text)" }
  }
  if ($ok) { Write-Log "استُعيد: $($p.Package)" } else { Write-Log "فشلت الاستعادة: $($p.Package) ← $($r.Text)" }
  return $ok
}
$ActForceStop = {
  param($p)
  $r = Invoke-Adb "shell am force-stop $($p.Package)"
  Write-Log "أُوقف: $($p.Package)"
  return ($r.Code -eq 0)
}
$ActClear = {
  param($p)
  $r = Invoke-Adb "shell pm clear --user 0 $($p.Package)"
  $ok = ($r.Text -match 'Success')
  if ($ok) { Write-Log "مُسحت بياناته: $($p.Package)" } else { Write-Log "فشل مسح البيانات: $($p.Package) ← $($r.Text)" }
  return $ok
}

function Export-Apks {
  if (-not (Test-DeviceReady)) { return }
  $pkgs = @(Get-SelectedPackages)
  if ($pkgs.Count -eq 0) { Show-Info 'لم تحدد أي تطبيق.' 'Warning'; return }
  $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
  $dlg.Description = 'اختر مجلد حفظ ملفات APK'
  if ($dlg.ShowDialog() -ne 'OK') { return }
  Set-Busy $true
  $ok = 0; $fail = 0
  foreach ($p in $pkgs) {
    $r = Invoke-Adb "shell pm path --user 0 $($p.Package)"
    $paths = @(($r.Out -split "`r?`n") | Where-Object { $_ -match '^package:' } | ForEach-Object { $_.Substring(8).Trim() })
    if ($paths.Count -eq 0) { Write-Log "لا يوجد ملف APK: $($p.Package) ← $($r.Text)"; $fail++; continue }
    $dest = Join-Path $dlg.SelectedPath $p.Package
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    $good = $true
    foreach ($ap in $paths) {
      $pr = Invoke-Adb "pull `"$ap`" `"$dest`""
      if ($pr.Code -ne 0) { $good = $false; Write-Log "فشل سحب ${ap}: $($p.Package) ← $($pr.Text)" }
    }
    if ($good) { $ok++; Write-Log "حُفظ في ${dest}: $($p.Package)" } else { $fail++ }
  }
  Set-Busy $false
  Write-Log "انتهى استخراج APK: نجح $ok، فشل $fail."
}

function Install-Apks {
  if (-not (Test-DeviceReady)) { return }
  $dlg = New-Object System.Windows.Forms.OpenFileDialog
  $dlg.Filter = 'APK (*.apk)|*.apk'
  $dlg.Multiselect = $true
  $dlg.Title = 'اختر ملف APK أو أكثر'
  if ($dlg.ShowDialog() -ne 'OK') { return }
  $files = @($dlg.FileNames)
  $split = $false
  if ($files.Count -gt 1) {
    $split = Ask-YesNo 'هل هذه الملفات أجزاء لتطبيق واحد من نوع Split APK؟ اختر نعم لتثبيتها معا كتطبيق واحد، أو لا لتثبيت كل ملف تطبيقا مستقلا.'
  }
  Set-Busy $true
  if ($split) {
    $quoted = ($files | ForEach-Object { "`"$_`"" }) -join ' '
    Write-Log 'جارٍ تثبيت الأجزاء معا...'
    $r = Invoke-Adb "install-multiple -r $quoted"
    Write-Log ('النتيجة: ' + $r.Text)
  } else {
    foreach ($f in $files) {
      Write-Log "جارٍ تثبيت $([IO.Path]::GetFileName($f))..."
      $r = Invoke-Adb "install -r `"$f`""
      Write-Log ('النتيجة: ' + $r.Text)
    }
  }
  Set-Busy $false
  Load-Apps
}

function Save-List {
  $pkgs = @(Get-SelectedPackages)
  if ($pkgs.Count -eq 0) { Show-Info 'لم تحدد أي تطبيق لحفظه في القائمة.' 'Warning'; return }
  $dlg = New-Object System.Windows.Forms.SaveFileDialog
  $dlg.Filter = 'قائمة نصية (*.txt)|*.txt'
  $dlg.FileName = 'XQ55_List.txt'
  if ($dlg.ShowDialog() -ne 'OK') { return }
  [IO.File]::WriteAllLines($dlg.FileName, [string[]]($pkgs | ForEach-Object { $_.Package }), (New-Object System.Text.UTF8Encoding($false)))
  Write-Log "حُفظت قائمة من $($pkgs.Count) تطبيق في $($dlg.FileName)"
}

function Load-List {
  if ($Table.Rows.Count -eq 0) { Show-Info 'حمّل قائمة التطبيقات من الجهاز أولا.' 'Warning'; return }
  $dlg = New-Object System.Windows.Forms.OpenFileDialog
  $dlg.Filter = 'قائمة نصية (*.txt)|*.txt'
  if ($dlg.ShowDialog() -ne 'OK') { return }
  $wanted = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($l in [IO.File]::ReadAllLines($dlg.FileName)) { $x = $l.Trim(); if ($x -and -not $x.StartsWith('#')) { [void]$wanted.Add($x) } }
  $found = 0
  foreach ($row in $Table.Rows) {
    if ($wanted.Contains([string]$row['Package'])) { $row['Sel'] = $true; $found++ }
  }
  $cbFilter.SelectedIndex = 0; $tbSearch.Text = ''
  Apply-Filter
  Write-Log "القائمة فيها $($wanted.Count) حزمة، وُجد منها في الجهاز $found وحُددت."
}

function Set-AllVisible([bool]$Value) {
  foreach ($drv in $Table.DefaultView) { $drv.Row['Sel'] = $Value }
  Render-Grid
}

# ---------- نافذة Wi-Fi ----------
function Show-WifiDialog([string]$PreviewPath = '') {
  $f = New-Object System.Windows.Forms.Form
  $f.Text = 'الاتصال عبر Wi-Fi'
  $f.RightToLeft = 'Yes'; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $ColBack; $f.ForeColor = $ColText
  $f.ClientSize = New-Object System.Drawing.Size((S 560), (S 330))
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'
  $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }

  $info = New-RtlLabel
  $info.Dock = 'None'
  $info.Location = New-Object System.Drawing.Point((S 16), (S 12))
  $info.Text = "في جهازك: الإعدادات ← خيارات المطوّر ← تصحيح الأخطاء اللاسلكي ← إقران الجهاز باستخدام رمز الإقران.`r`nأولا: أدخل عنوان الإقران والرمز الظاهرين ثم اضغط إقران.`r`nثانيا: أدخل عنوان الاتصال الظاهر أعلى شاشة تصحيح الأخطاء اللاسلكي ثم اضغط اتصال.`r`nالجهاز والكمبيوتر يجب أن يكونا على نفس الشبكة."
  $info.Size = New-Object System.Drawing.Size((S 528), ((Measure-Text $info.Text $UiFont (S 528)).Height + (S 4)))
  $f.Controls.Add($info)
  $y0 = $info.Bottom + (S 12)

  $mk = {
    param($y, $label)
    $l = New-RtlLabel $label
    $l.Dock = 'None'
    $l.Location = New-Object System.Drawing.Point((S 356), $y); $l.Size = New-Object System.Drawing.Size((S 188), (S 32))
    $ib = New-InputBox $true
    $ib[0].Dock = 'None'
    $ib[0].Location = New-Object System.Drawing.Point((S 16), $y); $ib[0].Size = New-Object System.Drawing.Size((S 332), (S 32))
    $f.Controls.Add($l); $f.Controls.Add($ib[0])
    return $ib[1]
  }
  $tbPair = & $mk $y0 'عنوان الإقران IP:Port'
  $tbCode = & $mk ($y0 + (S 44)) 'رمز الإقران'
  $tbConn = & $mk ($y0 + (S 88)) 'عنوان الاتصال IP:Port'
  $yb = $y0 + (S 140)
  $f.ClientSize = New-Object System.Drawing.Size((S 560), ($yb + (S 48)))

  $btnPair = New-Btn 'إقران' $Theme.ControlFill; $btnPair.Size = New-Object System.Drawing.Size((S 160), (S 32))
  $btnPair.Location = New-Object System.Drawing.Point((S 384), $yb); $btnPair.BackColor = $ColWhite
  $btnConn = New-Btn 'اتصال' $Theme.ControlFill; $btnConn.Size = New-Object System.Drawing.Size((S 160), (S 32))
  $btnConn.Location = New-Object System.Drawing.Point((S 200), $yb); $btnConn.BackColor = $ColWhite
  $btnClose = New-Btn 'إغلاق' $Theme.ControlFill; $btnClose.Size = New-Object System.Drawing.Size((S 160), (S 32))
  $btnClose.Location = New-Object System.Drawing.Point((S 16), $yb); $btnClose.BackColor = $ColWhite
  $btnClose.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($btnPair, $btnConn, $btnClose))
  $btnPair.Tag.Fill = $Theme.AccentFill
  Set-BtnIcon $btnPair 'link'; Set-BtnIcon $btnConn 'wireless'
  $f.Add_Shown({ Set-TitleBar $this })
  $f.CancelButton = $btnClose

  $btnPair.Add_Click({ Safe {
    $a = $tbPair.Text.Trim(); $c = $tbCode.Text.Trim()
    if ($a -notmatch '^[0-9A-Za-z\.\-:\[\]]+:\d+$' -or $c -notmatch '^\d{4,10}$') { Show-Info 'تحقق من عنوان الإقران ورمز الإقران.' 'Warning'; return }
    $r = Invoke-Adb "pair $a $c" -NoSerial
    Write-Log ('الإقران: ' + $r.Text)
    Show-Info $r.Text
  } })
  $btnConn.Add_Click({ Safe {
    $a = $tbConn.Text.Trim()
    if ($a -notmatch '^[0-9A-Za-z\.\-:\[\]]+:\d+$') { Show-Info 'تحقق من عنوان الاتصال.' 'Warning'; return }
    $r = Invoke-Adb "connect $a" -NoSerial
    Write-Log ('الاتصال: ' + $r.Text)
    Refresh-Devices
    for ($i = 0; $i -lt $script:Serials.Count; $i++) { if ($script:Serials[$i][0] -eq $a) { $cbDevices.SelectedIndex = $i } }
    Show-Info $r.Text
  } })
  if ($PreviewPath) {
    $tbPair.Text = '192.168.1.20:37123'; $tbCode.Text = '482913'; $tbConn.Text = '192.168.1.20:41555'
    $f.StartPosition = 'Manual'; $f.Location = New-Object System.Drawing.Point(40, 40)
    $f.Show(); [void]$btnClose.Focus(); Save-Shot $f $PreviewPath
    # قياس: المسافة بين حبر النص وأعلى المربع وأسفله
    $lines = @()
    foreach ($tbx in @($tbPair, $tbCode, $tbConn)) {
      $pn = $tbx.Parent
      $bmp = New-Object System.Drawing.Bitmap($pn.Width, $pn.Height)
      $pn.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $pn.Width, $pn.Height)))
      $top = -1; $bottom = -1
      for ($yy = 3; $yy -lt $pn.Height - 3; $yy++) {
        for ($xx = 10; $xx -lt $pn.Width - 10; $xx++) { if ($bmp.GetPixel($xx, $yy).R -lt 140) { if ($top -lt 0) { $top = $yy }; $bottom = $yy; break } }
      }
      $lines += "box=$($pn.Height) gapTop=$top gapBottom=$($pn.Height - 1 - $bottom) tbTop=$($tbx.Top) tbH=$($tbx.Height)"
      $bmp.Dispose()
    }
    $lines += "inkCenter=$(Get-InkCenter $tbPair.Font)"
    Set-Content ($PreviewPath -replace '_wifi\.png$', '_metrics.txt') $lines
    $f.Close(); return
  }
  [void]$f.ShowDialog($form)
}

# ---------- صلاحيات التطبيق ----------
$PermNames = @{
  'CAMERA'='الكاميرا'; 'RECORD_AUDIO'='الميكروفون'; 'ACCESS_FINE_LOCATION'='الموقع الدقيق'; 'ACCESS_COARSE_LOCATION'='الموقع التقريبي'
  'ACCESS_BACKGROUND_LOCATION'='الموقع في الخلفية'; 'READ_CONTACTS'='قراءة جهات الاتصال'; 'WRITE_CONTACTS'='تعديل جهات الاتصال'; 'GET_ACCOUNTS'='الحسابات'
  'READ_CALENDAR'='قراءة التقويم'; 'WRITE_CALENDAR'='تعديل التقويم'; 'READ_PHONE_STATE'='حالة الهاتف'; 'READ_PHONE_NUMBERS'='أرقام الهاتف'
  'CALL_PHONE'='إجراء المكالمات'; 'ANSWER_PHONE_CALLS'='الرد على المكالمات'; 'READ_CALL_LOG'='قراءة سجل المكالمات'; 'WRITE_CALL_LOG'='تعديل سجل المكالمات'
  'SEND_SMS'='إرسال الرسائل'; 'RECEIVE_SMS'='استقبال الرسائل'; 'READ_SMS'='قراءة الرسائل'; 'RECEIVE_MMS'='استقبال رسائل الوسائط'
  'READ_EXTERNAL_STORAGE'='قراءة الملفات'; 'WRITE_EXTERNAL_STORAGE'='كتابة الملفات'; 'READ_MEDIA_IMAGES'='الصور'; 'READ_MEDIA_VIDEO'='الفيديو'
  'READ_MEDIA_AUDIO'='الصوتيات'; 'READ_MEDIA_VISUAL_USER_SELECTED'='الصور المختارة'; 'ACCESS_MEDIA_LOCATION'='موقع التصوير في الصور'
  'POST_NOTIFICATIONS'='الإشعارات'; 'BODY_SENSORS'='مستشعرات الجسم'; 'BODY_SENSORS_BACKGROUND'='مستشعرات الجسم في الخلفية'
  'ACTIVITY_RECOGNITION'='النشاط البدني'; 'BLUETOOTH_CONNECT'='الاتصال بأجهزة بلوتوث'; 'BLUETOOTH_SCAN'='البحث عن أجهزة بلوتوث'
  'BLUETOOTH_ADVERTISE'='الظهور لأجهزة بلوتوث'; 'NEARBY_WIFI_DEVICES'='أجهزة Wi-Fi القريبة'; 'UWB_RANGING'='أجهزة UWB القريبة'
}
function Get-AppPermissions([string]$Pkg) {
  $r = Invoke-Adb "shell dumpsys package $Pkg"
  $list = New-Object System.Collections.ArrayList
  $seen = New-Object 'System.Collections.Generic.HashSet[string]'
  $inUser0 = $false; $inRuntime = $false
  foreach ($ln in ($r.Out -split "`r?`n")) {
    if ($ln -match '^\s+User (\d+):') { $inUser0 = ($Matches[1] -eq '0'); $inRuntime = $false; continue }
    if ($ln -match '^\s+runtime permissions:') { $inRuntime = $inUser0; continue }
    if ($inRuntime -and $ln -match '^\s+([\w.]+\.permission\.[\w.]+): granted=(true|false)') {
      if ($seen.Add($Matches[1])) {
        $short = $Matches[1].Substring($Matches[1].LastIndexOf('.') + 1)
        $ar = $PermNames[$short]; if (-not $ar) { $ar = $short }
        [void]$list.Add([pscustomobject]@{ Perm = $Matches[1]; Name = $ar; Granted = ($Matches[2] -eq 'true') })
      }
    } elseif ($inRuntime -and $ln -notmatch '^\s{6,}') { $inRuntime = $false }
  }
  return ,$list
}
function Show-Permissions([string]$Shot) {
  if (-not (Test-DeviceReady)) { return }
  $sel = @(Get-SelectedPackages)
  if ($sel.Count -ne 1) { Show-Info 'ضع علامة التحديد على تطبيق واحد فقط لعرض صلاحياته.' 'Warning'; return }
  $p = $sel[0]
  if ($p.State -eq $StRemoved) { Show-Info 'التطبيق محذوف للمستخدم الحالي، فلا صلاحيات له الآن.' 'Warning'; return }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = "صلاحيات $($p.Label)"
  $f.RightToLeft = 'Yes'; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.Surface; $f.ForeColor = $Theme.TextPrimary
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $f.ClientSize = New-Object System.Drawing.Size((S 640), (S 520))
  $hint = New-RtlLabel 'نقرة على المربع تمنح الصلاحية أو تسحبها فورا. الصلاحيات المعروضة هي التي يطلبها التطبيق ويمكن التحكم فيها.'
  $hint.Dock = 'None'; $hint.Font = $CaptionFont
  $hint.SetBounds((S 16), (S 8), (S 608), (S 48))
  $pg = New-Object System.Windows.Forms.DataGridView
  $pg.SetBounds((S 16), (S 60), (S 608), (S 392))
  $pg.AllowUserToAddRows = $false; $pg.AllowUserToDeleteRows = $false; $pg.AllowUserToResizeRows = $false
  $pg.RowHeadersVisible = $false; $pg.SelectionMode = 'FullRowSelect'; $pg.MultiSelect = $false
  $pg.BackgroundColor = $Theme.Card; $pg.BorderStyle = 'FixedSingle'; $pg.CellBorderStyle = 'SingleHorizontal'; $pg.GridColor = $Theme.Stroke
  $pg.EnableHeadersVisualStyles = $false; $pg.ColumnHeadersDefaultCellStyle.Font = $StrongFont
  $pg.ColumnHeadersDefaultCellStyle.BackColor = $Theme.Card; $pg.ColumnHeadersHeightSizeMode = 'DisableResizing'; $pg.ColumnHeadersHeight = (S 40)
  $pg.RowTemplate.Height = (S 36); $pg.DefaultCellStyle.SelectionBackColor = $Theme.AccentSelect; $pg.DefaultCellStyle.SelectionForeColor = $Theme.TextPrimary
  $pg.ShowCellToolTips = $false
  $c0 = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn; $c0.HeaderText = 'مسموح'; $c0.Width = (S 72); $c0.ReadOnly = $true
  [void]$pg.Columns.Add($c0)
  $i1 = $pg.Columns.Add('Name', 'الصلاحية'); $pg.Columns[$i1].ReadOnly = $true; $pg.Columns[$i1].Width = (S 200)
  $i2 = $pg.Columns.Add('Perm', 'الاسم في النظام'); $pg.Columns[$i2].ReadOnly = $true; $pg.Columns[$i2].AutoSizeMode = 'Fill'
  $pg.Columns[$i2].DefaultCellStyle.Font = $CaptionFont; $pg.Columns[$i2].DefaultCellStyle.Alignment = 'MiddleLeft'
  foreach ($c in $pg.Columns) { $c.Resizable = 'False'; $c.SortMode = 'NotSortable' }
  # اسم الصلاحية في النظام إنجليزي، فيُكتب من اليسار
  $pg.Add_CellPainting({
    param($s2, $e2)
    if ($e2.RowIndex -lt 0 -or $e2.ColumnIndex -ne 2) { return }
    $e2.PaintBackground($e2.CellBounds, $true)
    $r = $e2.CellBounds; $r.Inflate(-(S 10), 0)
    [System.Windows.Forms.TextRenderer]::DrawText($e2.Graphics, [string]$e2.Value, $CaptionFont, $r, $Theme.TextPrimary, [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter, SingleLine, EndEllipsis, NoPrefix, NoPadding')
    $e2.Handled = $true
  })
  $fill = {
    $pg.Rows.Clear()
    foreach ($x in (Get-AppPermissions $p.Package)) { [void]$pg.Rows.Add($x.Granted, $x.Name, $x.Perm) }
    if ($pg.Rows.Count -eq 0) { $hint.Text = 'هذا التطبيق لا يطلب صلاحيات يمكن التحكم فيها.' }
  }
  $pg.Add_CellMouseClick({
    param($s2, $e2)
    if ($e2.RowIndex -lt 0 -or $e2.ColumnIndex -ne 0) { return }
    $perm = [string]$pg.Rows[$e2.RowIndex].Cells[2].Value
    $now = ($pg.Rows[$e2.RowIndex].Cells[0].Value -eq $true)
    if ($now) { $cmd = 'revoke' } else { $cmd = 'grant' }
    $r = Invoke-Adb "shell pm $cmd --user 0 $($p.Package) $perm"
    if ($r.Code -eq 0 -and -not $r.Err.Trim()) {
      $pg.Rows[$e2.RowIndex].Cells[0].Value = -not $now
      if ($now) { Write-Log "سُحبت صلاحية $perm من $($p.Package)" } else { Write-Log "مُنحت صلاحية $perm لـ $($p.Package)" }
    } else { Show-Info ("لم يقبل النظام تغيير هذه الصلاحية:`r`n" + $r.Text) 'Warning' }
  })
  $bClose = New-Btn 'إغلاق' $Theme.ControlFill
  $bClose.SetBounds((S 16), (S 468), (S 160), (S 32)); $bClose.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($hint, $pg, $bClose)); $f.CancelButton = $bClose
  $f.Add_Shown({ Set-TitleBar $this; if ($Shot) { Save-Shot $this $Shot; $this.Close() } })
  & $fill
  [void]$f.ShowDialog($form)
}

# ---------- شرح تفعيل وضع المطوّر ----------
$DevHelpText = @"
أولا: افتح الإعدادات في جهازك، ثم «حول الهاتف».
ثانيا: اضغط على «رقم الإصدار» سبع مرات متتالية حتى تظهر رسالة «أنت الآن مطوّر». في سامسونج تجده في «معلومات البرامج»، وفي شاومي اضغط على «إصدار HyperOS».
ثالثا: ارجع إلى الإعدادات وافتح «خيارات المطوّرين». في Pixel تجدها داخل «النظام»، وفي سامسونج في آخر قائمة الإعدادات، وفي شاومي داخل «إعدادات إضافية».
رابعا: فعّل «تصحيح أخطاء USB». في شاومي فعّل أيضا «تصحيح أخطاء USB، إعدادات الأمان» حتى يعمل الحذف والتعطيل.
خامسا: صِل الجهاز بالكمبيوتر بالكيبل، ووافق في الهاتف على نافذة «السماح بتصحيح أخطاء USB»، واختر «السماح دائما من هذا الكمبيوتر».
سادسا: اضغط «تحديث الأجهزة» في البرنامج. إن لم يظهر جهازك فاضغط «تعريفات USB» لتنزيل التعريف من موقع XQ55.com.
"@

function Show-DevHelp([string]$PreviewPath = '') {
  $f = New-Object System.Windows.Forms.Form
  $f.Text = 'تفعيل وضع المطوّر وتصحيح أخطاء USB'
  $f.RightToLeft = 'Yes'; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.Surface; $f.ForeColor = $Theme.TextPrimary
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'
  $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $txt = New-RtlLabel $DevHelpText.Trim()
  $txt.Dock = 'None'
  $txt.Location = New-Object System.Drawing.Point((S 16), (S 16))
  $txt.Size = New-Object System.Drawing.Size((S 608), ((Measure-Text $txt.Text $UiFont (S 608)).Height + (S 4)))
  $f.Controls.Add($txt)
  $yb = $txt.Bottom + (S 16)
  $bRefresh = New-Btn 'تحديث الأجهزة' $Theme.AccentFill
  $bRefresh.Size = New-Object System.Drawing.Size((S 160), (S 32)); $bRefresh.Location = New-Object System.Drawing.Point((S 464), $yb)
  $bClose = New-Btn 'إغلاق' $Theme.ControlFill
  $bClose.Size = New-Object System.Drawing.Size((S 160), (S 32)); $bClose.Location = New-Object System.Drawing.Point((S 16), $yb)
  $bClose.DialogResult = 'Cancel'
  Set-BtnIcon $bRefresh 'counterclockwise-arrows-button'
  $f.Controls.AddRange(@($bRefresh, $bClose))
  $f.CancelButton = $bClose
  $f.ClientSize = New-Object System.Drawing.Size((S 640), ($yb + (S 48)))
  $f.Add_Shown({ Set-TitleBar $this })
  $bRefresh.Add_Click({ $f.Close(); Safe { Refresh-Devices } })
  if ($PreviewPath) {
    $f.StartPosition = 'Manual'; $f.Location = New-Object System.Drawing.Point(40, 40)
    $f.Show(); Save-Shot $f $PreviewPath; $f.Close(); return
  }
  [void]$f.ShowDialog($form)
}

# ---------- الواجهة ----------
$ArabicRx = New-Object System.Text.RegularExpressions.Regex('[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]')
$TF = [System.Windows.Forms.TextFormatFlags]

# ---------- رسم النصوص ----------
# القاعدة: النص في المنتصف عموديا، العربي من اليمين والإنجليزي من اليسار، ولا تُقسم الكلمة بين سطرين
function Get-TextFlags([string]$Text, [string]$Align) {
  $f = $TF::SingleLine -bor $TF::NoPrefix -bor $TF::VerticalCenter -bor $TF::EndEllipsis
  $ar = $ArabicRx.IsMatch($Text)
  if ($ar) { $f = $f -bor $TF::RightToLeft }
  if ($Align -eq 'Center') { $f = $f -bor $TF::HorizontalCenter }
  elseif ($Align -eq 'Auto' -and -not $ar) { $f = $f -bor $TF::Left }
  else { $f = $f -bor $TF::Right }
  return $f
}
function Get-WrappedLines([string]$Text, $Font, [int]$Width) {
  $lines = New-Object System.Collections.ArrayList
  $big = New-Object System.Drawing.Size(100000, 1000)
  foreach ($para in ($Text -split "`r?`n")) {
    $cur = ''
    $first = $true
    foreach ($w in ($para -split ' ')) {
      if ($first) { $try = $w; $first = $false } else { $try = "$cur $w" }
      $sz = [System.Windows.Forms.TextRenderer]::MeasureText($try, $Font, $big, ($TF::SingleLine -bor $TF::NoPrefix))
      if ($sz.Width -le $Width -or -not $cur.Trim()) { $cur = $try } else { [void]$lines.Add($cur.Trim()); $cur = $w }
    }
    [void]$lines.Add($cur.Trim())
  }
  return ,$lines
}
function Get-LineHeight($Font) { return [int]($Font.Height * 1.3) }
function Measure-Text([string]$Text, $Font, [int]$Width) {
  $lines = Get-WrappedLines $Text $Font $Width
  $big = New-Object System.Drawing.Size(100000, 1000)
  $w = 0
  foreach ($ln in $lines) { $w = [math]::Max($w, [System.Windows.Forms.TextRenderer]::MeasureText($ln, $Font, $big, ($TF::SingleLine -bor $TF::NoPrefix)).Width) }
  return New-Object System.Drawing.Size($w, ($lines.Count * (Get-LineHeight $Font)))
}
function Draw-Text($g, [string]$Text, $Font, $Rect, $Color, [string]$Align = 'Right') {
  $lines = Get-WrappedLines $Text $Font $Rect.Width
  $lh = Get-LineHeight $Font
  $y = $Rect.Y + [int](($Rect.Height - $lines.Count * $lh) / 2)
  foreach ($ln in $lines) {
    $r = New-Object System.Drawing.Rectangle($Rect.X, $y, $Rect.Width, $lh)
    [System.Windows.Forms.TextRenderer]::DrawText($g, $ln, $Font, $r, $Color, (Get-TextFlags $ln $Align))
    $y += $lh
  }
}

# نص عربي محاذى لليمين برسم مباشر، حتى لا تنعكس المحاذاة ولا يُقص الخط
function New-RtlLabel([string]$Text = '', [string]$Align = 'Right') {
  $p = New-Object System.Windows.Forms.Panel
  $p.Text = $Text; $p.Dock = 'Fill'; $p.Tag = $Align
  $p.Margin = New-Object System.Windows.Forms.Padding(4)
  $p.Add_TextChanged({ $this.Invalidate() })
  $p.Add_Resize({ $this.Invalidate() })
  $p.Add_Paint({
    param($s, $e)
    $al = 'Right'; if ($s.Tag -eq 'Center') { $al = 'Center' }
    Draw-Text $e.Graphics ([string]$s.Text) $s.Font $s.ClientRectangle $ColText $al
  })
  return $p
}

# قائمة منسدلة بارتفاع كاف ونص عربي محاذى لليمين
function Set-ComboRtl($cb) {
  $cb.DrawMode = 'OwnerDrawFixed'
  $cb.ItemHeight = (S 26)
  $cb.Add_DrawItem({
    param($s, $e)
    $e.DrawBackground()
    if ($e.Index -lt 0) { return }
    $t = [string]$s.Items[$e.Index]
    $sel = ($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0
    if ($sel -and -not (($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0)) { $c = [System.Drawing.SystemColors]::HighlightText } else { $c = $ColText }
    if (($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0) {
      $e.Graphics.FillRectangle([System.Drawing.Brushes]::White, $e.Bounds); $c = $ColText
    }
    $f = $TF::NoPrefix -bor $TF::RightToLeft -bor $TF::Right -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::EndEllipsis
    $r = New-Object System.Drawing.Rectangle(($e.Bounds.X + (S 6)), $e.Bounds.Y, ($e.Bounds.Width - (S 12)), $e.Bounds.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $t, $s.Font, $r, $c, $f)
  })
}

# مربع نص يحاذي العربي لليمين والإنجليزي لليسار تلقائيا
function Set-AutoDirection($tb) {
  $tb.Add_TextChanged({
    $want = 'No'
    if ($ArabicRx.IsMatch($this.Text)) { $want = 'Yes' }
    if ([string]$this.RightToLeft -ne $want) {
      $pos = $this.Text.Length
      $this.RightToLeft = $want
      $this.SelectionStart = $pos
    }
  })
}

# مسار بزوايا مستديرة
function New-RoundPath([System.Drawing.RectangleF]$r, [float]$rad) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = $rad * 2
  $p.AddArc($r.X, $r.Y, $d, $d, 180, 90)
  $p.AddArc(($r.Right - $d), $r.Y, $d, $d, 270, 90)
  $p.AddArc(($r.Right - $d), ($r.Bottom - $d), $d, $d, 0, 90)
  $p.AddArc($r.X, ($r.Bottom - $d), $d, $d, 90, 90)
  $p.CloseFigure()
  return $p
}
function Draw-Round($g, [int]$W, [int]$H, [float]$Rad, $Fill, $Line, [float]$LineW = 1) {
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $o = $LineW / 2
  $r = New-Object System.Drawing.RectangleF($o, $o, ($W - $LineW), ($H - $LineW))
  $path = New-RoundPath $r $Rad
  if ($Fill) { $br = New-Object System.Drawing.SolidBrush($Fill); $g.FillPath($br, $path); $br.Dispose() }
  if ($Line) { $pen = New-Object System.Drawing.Pen($Line, $LineW); $g.DrawPath($pen, $path); $pen.Dispose() }
  $path.Dispose()
}

$script:KbNav = $false

# قياس موضع الحبر الفعلي للأرقام والحروف داخل مربع النص، لتوسيطه بدقة من الأعلى والأسفل
$script:InkCache = @{}
function Get-InkCenter($Font) {
  $key = "$($Font.Name)|$($Font.Size)"
  if ($script:InkCache.ContainsKey($key)) { return $script:InkCache[$key] }
  $center = $null
  try {
    $tb = New-Object System.Windows.Forms.TextBox
    $tb.BorderStyle = 'None'; $tb.Font = $Font; $tb.Width = 260
    $tb.BackColor = [System.Drawing.Color]::White; $tb.ForeColor = [System.Drawing.Color]::Black
    $tb.Text = '0123456789 192.168'
    $bmp = New-Object System.Drawing.Bitmap($tb.Width, $tb.Height)
    $tb.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $tb.Width, $tb.Height)))
    $top = -1; $bottom = -1
    for ($y = 0; $y -lt $bmp.Height; $y++) {
      for ($x = 0; $x -lt $bmp.Width; $x++) {
        if ($bmp.GetPixel($x, $y).R -lt 140) { if ($top -lt 0) { $top = $y }; $bottom = $y; break }
      }
    }
    if ($top -ge 0) { $center = ($top + $bottom + 1) / 2.0 }
    $bmp.Dispose(); $tb.Dispose()
  } catch { }
  if ($null -eq $center) {
    # بديل من مقاييس الخط: منتصف ارتفاع الأرقام فوق خط القاعدة
    $ff = $Font.FontFamily; $st = $Font.Style
    $px = $Font.SizeInPoints * 96 / 72
    $asc = $px * $ff.GetCellAscent($st) / $ff.GetEmHeight($st)
    $center = $asc - 0.35 * $px
  }
  $script:InkCache[$key] = $center
  return $center
}


function Set-InputPosition($p) {
  if (-not $p -or $p.Controls.Count -eq 0) { return }
  $tb = $p.Controls[0]
  if ($tb.Multiline) { return }
  $y = [int][math]::Round($p.ClientSize.Height / 2.0 - (Get-InkCenter $tb.Font))
  $y = [math]::Max(1, [math]::Min($y, $p.ClientSize.Height - $tb.Height - 1))
  if ($tb.Top -ne $y -or $tb.Left -ne (S 8) -or $tb.Width -ne ($p.ClientSize.Width - (S 16))) {
    $tb.SetBounds((S 8), $y, [math]::Max(10, $p.ClientSize.Width - (S 16)), $tb.Height)
  }
}

# مربع إدخال بارتفاع موحد وزوايا 4 وخط تمييز عند التركيز
function New-InputBox([bool]$Ltr = $true, $Font = $null, [bool]$Multi = $false) {
  $p = New-Object System.Windows.Forms.Panel
  $p.Dock = 'Fill'; $p.BackColor = $Theme.Card; $p.BorderStyle = 'None'
  $p.Margin = New-Object System.Windows.Forms.Padding(4)
  $p.Add_Paint({
    param($s, $e)
    $tb = $s.Controls[0]
    $line = $Theme.ControlStroke
    if ($tb.Focused) { $line = $Theme.Accent }
    if ($s.Parent) { $e.Graphics.Clear($s.Parent.BackColor) }
    Draw-Round $e.Graphics $s.Width $s.Height (S 4) $Theme.ControlFill $line ([math]::Max(1, [int]$Scale))
    if ($tb.Focused) {
      $pen = New-Object System.Drawing.Pen($Theme.Accent, 2)
      $e.Graphics.DrawLine($pen, 4, ($s.Height - 1), ($s.Width - 5), ($s.Height - 1)); $pen.Dispose()
    }
  })
  $p.Add_Resize({ $this.Invalidate() })
  $t = New-Object System.Windows.Forms.TextBox
  $t.BorderStyle = 'None'; $t.BackColor = $Theme.ControlFill; $t.ForeColor = $Theme.TextPrimary
  if ($Font) { $t.Font = $Font }
  $t.Add_Enter({ $this.Parent.Invalidate() })
  $t.Add_Leave({ $this.Parent.Invalidate() })
  if ($Ltr) { $t.RightToLeft = 'No' } else { $t.RightToLeft = 'Yes' }
  $p.Add_Click({ $this.Controls[0].Focus() })
  if ($Multi) {
    $t.Multiline = $true; $t.ScrollBars = 'None'; $t.WordWrap = $true; $t.Dock = 'Fill'
    $p.Padding = New-Object System.Windows.Forms.Padding((S 8), (S 6), (S 8), (S 6))
    $p.Controls.Add($t)
    return ,@($p, $t)
  }
  $t.Anchor = 'Top, Left'
  $p.Controls.Add($t)
  # يُعاد التوسيط عند أي تغيير في المقاس أو الخط، لأن الخط النهائي يصل بعد إضافة المربع إلى النافذة
  $p.Add_Layout({ Set-InputPosition $this })
  $t.Add_FontChanged({ Set-InputPosition $this.Parent })
  return ,@($p, $t)
}

function Save-Shot($frm, [string]$Path) {
  if ($env:XQ55_PREVIEW) { $frm.TopMost = $true; $frm.Activate() }
  $frm.Refresh()
  for ($i = 0; $i -lt 15; $i++) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
  $b = $frm.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  if ($b.Right -gt $scr.Right -or $b.Bottom -gt $scr.Bottom) {
    $frm.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $b.Width, $b.Height)))
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose(); return
  }
  try {
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $g.Dispose()
  } catch {
    $frm.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $b.Width, $b.Height)))
  }
  $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# شرح يظهر عند المرور بالفأرة، محاذى لليمين
$Tip = New-Object System.Windows.Forms.ToolTip
$Tip.OwnerDraw = $true; $Tip.AutoPopDelay = 20000; $Tip.InitialDelay = 400; $Tip.ReshowDelay = 150
$TipFont = $UiFont
$Tip.Add_Popup({
  param($s, $e)
  $t = $s.GetToolTip($e.AssociatedControl)
  $sz = Measure-Text $t $TipFont (S 460)
  $e.ToolTipSize = New-Object System.Drawing.Size(($sz.Width + (S 24)), ($sz.Height + (S 16)))
})
$Tip.Add_Draw({
  param($s, $e)
  $e.Graphics.FillRectangle([System.Drawing.Brushes]::White, $e.Bounds)
  $pen = New-Object System.Drawing.Pen($Theme.ControlStroke)
  $e.Graphics.DrawRectangle($pen, 0, 0, ($e.Bounds.Width - 1), ($e.Bounds.Height - 1)); $pen.Dispose()
  $r = New-Object System.Drawing.Rectangle((S 12), (S 8), ($e.Bounds.Width - (S 24)), ($e.Bounds.Height - (S 16)))
  Draw-Text $e.Graphics $e.ToolTipText $TipFont $r $ColText 'Auto'
})
function Set-Tip($Controls, [string]$Text) { foreach ($c in @($Controls)) { $Tip.SetToolTip($c, $Text) } }

# أيقونات خطية من مجموعة Fluent UI System Icons من مايكروسوفت، بلون يدل على نوع العملية، تُحمَّل مرة واحدة بالمقاس المناسب للشاشة
$script:IconCache = @{}
function Get-UiIcon([string]$Name) {
  if ($script:IconCache.ContainsKey($Name)) { return $script:IconCache[$Name] }
  $img = $null
  $f = Join-Path $PSScriptRoot "assets\icons\$Name.png"
  if (Test-Path $f) {
    try {
      $ms = New-Object IO.MemoryStream(,[IO.File]::ReadAllBytes($f))
      $src = [System.Drawing.Image]::FromStream($ms)
      $n = S 20
      $img = New-Object System.Drawing.Bitmap($n, $n)
      $g = [System.Drawing.Graphics]::FromImage($img)
      $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
      $g.DrawImage($src, 0, 0, $n, $n); $g.Dispose(); $src.Dispose(); $ms.Dispose()
    } catch { $img = $null }
  }
  $script:IconCache[$Name] = $img
  return $img
}
$DimAttr = New-Object System.Drawing.Imaging.ImageAttributes
$dm = New-Object System.Drawing.Imaging.ColorMatrix
$dm.Matrix33 = 0.35
$DimAttr.SetColorMatrix($dm)
function Set-BtnIcon($b, [string]$Name) { $b.Tag.Icon = Get-UiIcon $Name; $b.Invalidate() }

function New-Btn([string]$Text, $Back) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $Text; $b.BackColor = $Back; $b.ForeColor = $Theme.TextPrimary
  $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
  $b.Margin = New-Object System.Windows.Forms.Padding(4)
  $b.Tag = @{ Fill = $Back; Hover = $false; Down = $false; Icon = $null }
  $b.Add_MouseEnter({ $this.Tag.Hover = $true; $this.Invalidate() })
  $b.Add_MouseLeave({ $this.Tag.Hover = $false; $this.Tag.Down = $false; $this.Invalidate() })
  $b.Add_MouseDown({ $script:KbNav = $false; $this.Tag.Down = $true; $this.Invalidate() })
  $b.Add_MouseUp({ $this.Tag.Down = $false; $this.Invalidate() })
  $b.Add_GotFocus({ $script:KbNav = ([System.Windows.Forms.Control]::MouseButtons -eq [System.Windows.Forms.MouseButtons]::None); $this.Invalidate() })
  $b.Add_LostFocus({ $this.Invalidate() })
  $b.Add_EnabledChanged({ $this.Invalidate() })
  $b.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $bg = $Theme.Card
    if ($s.Parent) { $bg = $s.Parent.BackColor }
    $g.Clear($bg)
    $fill = $s.Tag.Fill; $txt = $Theme.TextPrimary; $line = $Theme.ControlStroke; $lw = 1
    if (-not $s.Enabled) { $fill = $Theme.DisabledFill; $txt = $Theme.TextDisabled }
    elseif ($s.Tag.Down) { $fill = Mix $fill ([System.Drawing.Color]::Black) 0.08 }
    elseif ($s.Tag.Hover) { $fill = Mix $fill ([System.Drawing.Color]::Black) 0.04 }
    if ($s.Focused -and $script:KbNav) { $line = $Theme.Accent; $lw = 2 }
    Draw-Round $g $s.Width $s.Height (S 4) $fill $line ($lw * [math]::Max(1, [int]$Scale))
    $f = $TF::HorizontalCenter -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::EndEllipsis -bor $TF::NoPrefix
    if ($ArabicRx.IsMatch($s.Text)) { $f = $f -bor $TF::RightToLeft }
    $ic = $s.Tag.Icon
    $drawn = $false
    if ($ic) {
      # الأيقونة ثابتة على يمين الزر بنفس المسافة في كل الأزرار، والنص في منتصف المساحة الباقية
      $tw = [System.Windows.Forms.TextRenderer]::MeasureText($g, $s.Text, $s.Font, (New-Object System.Drawing.Size(10000, 100)), ($TF::SingleLine -bor $TF::NoPadding)).Width
      $ix = $s.Width - (S 12) - $ic.Width
      $areaL = S 8
      $areaR = $ix - (S 6)
      if ($tw -le ($areaR - $areaL)) {
        $x0 = $areaL + [int]((($areaR - $areaL) - $tw) / 2)
        $iy = [int](($s.Height - $ic.Height) / 2)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $dest = New-Object System.Drawing.Rectangle($ix, $iy, $ic.Width, $ic.Height)
        if ($s.Enabled) { $g.DrawImage($ic, $dest) }
        else { $g.DrawImage($ic, $dest, 0, 0, $ic.Width, $ic.Height, [System.Drawing.GraphicsUnit]::Pixel, $DimAttr) }
        # القياس والرسم بنفس الإعداد بلا حشو داخلي، حتى لا يُقص النص
        $tr = New-Object System.Drawing.Rectangle($x0, 0, ($tw + 2), $s.Height)
        [System.Windows.Forms.TextRenderer]::DrawText($g, $s.Text, $s.Font, $tr, $txt, ($f -bor $TF::NoPadding))
        $drawn = $true
      }
    }
    if (-not $drawn) { [System.Windows.Forms.TextRenderer]::DrawText($g, $s.Text, $s.Font, $s.ClientRectangle, $txt, $f) }
  })
  return $b
}

# بطاقة بزوايا 8 وحد رفيع، داخل غلاف يحدد المسافات من حولها
function New-Card([string]$Dock, [int]$Height, [int]$Top, [int]$Bottom) {
  $wrap = New-Object System.Windows.Forms.Panel
  $wrap.Dock = $Dock
  if ($Height -gt 0) { $wrap.Height = (S $Height) }
  $wrap.BackColor = $Theme.Surface
  $wrap.Padding = New-Object System.Windows.Forms.Padding((S 12), (S $Top), (S 12), (S $Bottom))
  $card = New-Object System.Windows.Forms.Panel
  $card.Dock = 'Fill'; $card.BackColor = $Theme.Surface
  $card.Padding = New-Object System.Windows.Forms.Padding((S 8))
  $card.Add_Paint({ param($s, $e) Draw-Round $e.Graphics $s.Width $s.Height (S 8) $Theme.Card $Theme.Stroke ([math]::Max(1, [int]$Scale)) })
  $card.Add_Resize({ $this.Invalidate() })
  $wrap.Controls.Add($card)
  return ,@($wrap, $card)
}

$form = New-Object System.Windows.Forms.Form
$form.Text = "$AppName $AppVersion   -   XQ55.com"
$form.RightToLeft = 'Yes'; $form.RightToLeftLayout = $false
$form.Font = $UiFont; $form.BackColor = $Theme.Surface; $form.ForeColor = $Theme.TextPrimary
$form.KeyPreview = $true
$wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
# للاختبار فقط: محاكاة مساحة عمل شاشة أخرى، مثل FHD بتكبير 150%
if ($env:XQ55_WA -match '^(\d+)x(\d+)$') { $wa = New-Object System.Drawing.Rectangle(0, 0, [int]$Matches[1], [int]$Matches[2]) }
# المقاس المناسب لشاشة FHD بدقة 100%: 1440 في 900، ويكبر مع معامل الشاشة، ولا يتجاوز 92% من مساحة العمل
$form.Size = New-Object System.Drawing.Size([math]::Min((S 1600), [int]($wa.Width * 0.92)), [math]::Min((S 960), [int]($wa.Height * 0.92)))
$form.MinimumSize = New-Object System.Drawing.Size([math]::Min((S 640), $wa.Width), [math]::Min((S 640), $wa.Height))
# إذا كانت الشاشة أقصر من المقاس المثالي، مثل FHD بتكبير 125% أو 150%، تفتح النافذة مكبّرة لتستفيد من كل المساحة
if ((S 900) -gt [int]($wa.Height * 0.92) -and -not $env:XQ55_PREVIEW) { $form.WindowState = 'Maximized' }
$form.StartPosition = 'CenterScreen'
if ($AppIcon) { $form.Icon = $AppIcon }

# الجدول
$Table = New-Object System.Data.DataTable
[void]$Table.Columns.Add('Sel', [bool])
[void]$Table.Columns.Add('Label', [string])
[void]$Table.Columns.Add('Package', [string])
[void]$Table.Columns.Add('Type', [string])
[void]$Table.Columns.Add('Safety', [string])
[void]$Table.Columns.Add('State', [string])
[void]$Table.Columns.Add('Backup', [string])
$Table.PrimaryKey = @($Table.Columns['Package'])
$Table.DefaultView.Sort = 'Label ASC, Package ASC'

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'
$grid.AutoGenerateColumns = $false
$grid.AllowUserToAddRows = $false; $grid.AllowUserToDeleteRows = $false
$grid.AllowUserToResizeRows = $false
$grid.RowHeadersVisible = $false
$grid.SelectionMode = 'FullRowSelect'; $grid.MultiSelect = $true
$grid.BackgroundColor = $Theme.Card
$grid.DefaultCellStyle.BackColor = $Theme.Card
$grid.DefaultCellStyle.ForeColor = $Theme.TextPrimary
$grid.DefaultCellStyle.SelectionBackColor = $Theme.AccentSelect
$grid.DefaultCellStyle.SelectionForeColor = $Theme.TextPrimary
$grid.EnableHeadersVisualStyles = $false
$grid.ColumnHeadersDefaultCellStyle.Font = $StrongFont
$grid.ColumnHeadersDefaultCellStyle.BackColor = $Theme.Card
$grid.ColumnHeadersDefaultCellStyle.ForeColor = $Theme.TextPrimary
$grid.ColumnHeadersDefaultCellStyle.SelectionBackColor = $Theme.Card
$grid.ColumnHeadersBorderStyle = 'Single'
$grid.CellBorderStyle = 'SingleHorizontal'
$grid.GridColor = $Theme.Stroke
$grid.RowTemplate.Height = (S 44)
$grid.ColumnHeadersHeightSizeMode = 'DisableResizing'
$grid.ColumnHeadersHeight = (S 40)
$grid.BorderStyle = 'None'

# الجدول يُملأ مباشرة دون ربط بيانات، وهذا أضمن في PowerShell
$script:GridError = $null
$script:Rendering = $false
try {
  $colSel = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
  $colSel.Name = 'Sel'; $colSel.HeaderText = 'تحديد'; $colSel.Width = (S 64); $colSel.ReadOnly = $true
  [void]$grid.Columns.Add($colSel)
  $colIcon = New-Object System.Windows.Forms.DataGridViewImageColumn
  $colIcon.Name = 'Icon'; $colIcon.HeaderText = ''; $colIcon.Width = (S 52); $colIcon.ReadOnly = $true
  $colIcon.ImageLayout = [System.Windows.Forms.DataGridViewImageCellLayout]::Zoom
  $colIcon.DefaultCellStyle.NullValue = $null
  $colIcon.DefaultCellStyle.Padding = New-Object System.Windows.Forms.Padding((S 4))
  [void]$grid.Columns.Add($colIcon)
  $ci = $grid.Columns.Add('Label', 'اسم التطبيق')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 248)
  $ci = $grid.Columns.Add('Package', 'اسم الحزمة')
  $grid.Columns[$ci].ReadOnly = $true
  $grid.Columns[$ci].AutoSizeMode = [System.Windows.Forms.DataGridViewAutoSizeColumnMode]::Fill
  $grid.Columns[$ci].DefaultCellStyle.Font = $MonoFont
  $grid.Columns[$ci].MinimumWidth = (S 240)
  $ci = $grid.Columns.Add('Type', 'النوع')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 112)
  $ci = $grid.Columns.Add('Safety', 'أمان الحذف')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 112)
  $grid.Columns[$ci].ToolTipText = 'أخضر آمن: حذفه لا يؤثر على النظام. أصفر بحذر: قد تفقد ميزة. أحمر خطر: حذفه قد يُخل بالنظام أو يمنع تشغيل الجهاز. التصنيف من القائمة المجتمعية Universal Android Debloater.'
  $ci = $grid.Columns.Add('State', 'الحالة')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 150)
  $ci = $grid.Columns.Add('Backup', 'نسخة احتياطية')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 168)
  $grid.Columns[$ci].ToolTipText = 'مكان النسخة التي يمكن استرجاع التطبيق المحذوف منها: نسخة النظام على الجهاز، أو نسخة حفظها البرنامج على الكمبيوتر قبل الحذف.'
} catch { $script:GridError = $_.Exception.Message }

# عرض الأعمدة: الثابتة على أطول كلمة فيها، واسم التطبيق واسم الحزمة فقط قابلان للتغيير
function Get-TextW([string]$Text, $Font) {
  return [System.Windows.Forms.TextRenderer]::MeasureText($Text, $Font, (New-Object System.Drawing.Size(10000, 100)), ($TF::SingleLine -bor $TF::NoPrefix)).Width
}
function Set-FixedColumn([string]$Name, [string[]]$Values) {
  $col = $grid.Columns[$Name]
  $w = Get-TextW $col.HeaderText $StrongFont
  foreach ($v in $Values) { $w = [math]::Max($w, (Get-TextW $v $UiFont)) }
  $w += (S 24)
  $col.MinimumWidth = [math]::Min($w, (S 20)); $col.Width = $w
  $col.Resizable = [System.Windows.Forms.DataGridViewTriState]::False
}
try {
  Set-FixedColumn 'Sel' @()
  $grid.Columns['Icon'].Resizable = [System.Windows.Forms.DataGridViewTriState]::False
  Set-FixedColumn 'Type' @($TypeSystem, $TypeUser)
  Set-FixedColumn 'Safety' @('آمن', 'بحذر', 'خطر')
  Set-FixedColumn 'State' @($StEnabled, $StDisabled, $StRemoved)
  Set-FixedColumn 'Backup' @('على الجهاز', 'على الكمبيوتر', 'على الجهاز والكمبيوتر')
  $grid.Columns['Label'].Resizable = [System.Windows.Forms.DataGridViewTriState]::True
  $grid.Columns['Package'].Resizable = [System.Windows.Forms.DataGridViewTriState]::True
} catch { $script:GridError = $_.Exception.Message }

$grid.Add_CurrentCellDirtyStateChanged({ if ($grid.IsCurrentCellDirty) { $grid.CommitEdit('CurrentCellChange') } })
$grid.Add_CellValueChanged({
  param($s, $e)
  if ($script:Rendering -or $e.RowIndex -lt 0 -or $e.ColumnIndex -ne 0) { return }
  $row = $grid.Rows[$e.RowIndex]
  $dr = $Table.Rows.Find([string]$row.Cells['Package'].Value)
  if ($dr) { $dr['Sel'] = ($row.Cells[0].Value -eq $true) }
  Update-Count
})
# نقرة واحدة على خانة التحديد تضع العلامة أو تزيلها مباشرة
$grid.ShowCellToolTips = $false
$script:TipRow = -2
$grid.Add_CellMouseEnter({
  param($s, $e)
  if ($e.RowIndex -eq $script:TipRow) { return }
  $script:TipRow = $e.RowIndex
  if ($e.RowIndex -lt 0) {
    $t = ''
    if ($e.ColumnIndex -ge 0) { $t = [string]$grid.Columns[$e.ColumnIndex].ToolTipText }
    $Tip.SetToolTip($grid, $t); return
  }
  $row = $grid.Rows[$e.RowIndex]
  $Tip.SetToolTip($grid, (Get-AppExplain ([string]$row.Cells['Package'].Value) ([string]$row.Cells['Label'].Value) ([string]$row.Cells['Safety'].Value)))
})
$grid.Add_MouseLeave({ $script:TipRow = -2; $Tip.SetToolTip($grid, '') })
$grid.Add_CellMouseClick({
  param($s, $e)
  if ($e.RowIndex -lt 0 -or $e.ColumnIndex -ne 0 -or $e.Button -ne [System.Windows.Forms.MouseButtons]::Left) { return }
  $cell = $grid.Rows[$e.RowIndex].Cells[0]
  $cell.Value = -not ($cell.Value -eq $true)
})
$grid.Add_MouseDown({ $script:KbNav = $false })
$grid.Add_KeyDown({
  param($s, $e)
  if ($e.KeyCode -eq 'Space') {
    foreach ($row in @($grid.SelectedRows)) { $row.Cells[0].Value = -not ($row.Cells[0].Value -eq $true) }
    $e.Handled = $true
  }
})
# رسم النص: العربي من اليمين والإنجليزي من اليسار، والرأس بنفس القاعدة
$grid.Add_CellPainting({
  param($s, $e)
  if ($e.ColumnIndex -lt 0) { return }
  $name = $grid.Columns[$e.ColumnIndex].Name
  if ($name -eq 'Sel' -or $name -eq 'Icon') { return }
  $e.Paint($e.CellBounds, ([System.Windows.Forms.DataGridViewPaintParts]::All -bxor [System.Windows.Forms.DataGridViewPaintParts]::ContentForeground))
  if ($e.RowIndex -lt 0) { $t = [string]$e.Value } else { $t = [string]$e.FormattedValue }
  $f = $TF::NoPrefix -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::EndEllipsis
  if ($ArabicRx.IsMatch($t)) { $f = $f -bor $TF::Right -bor $TF::RightToLeft } else { $f = $f -bor $TF::Left }
  $r = New-Object System.Drawing.Rectangle(($e.CellBounds.X + (S 8)), $e.CellBounds.Y, ($e.CellBounds.Width - (S 16)), $e.CellBounds.Height)
  $font = $e.CellStyle.Font
  if (-not $font) { $font = $grid.Font }
  [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $t, $font, $r, $ColText, $f)
  $e.Handled = $true
})
$grid.Add_CellFormatting({
  param($s, $e)
  if ($e.RowIndex -lt 0) { return }
  $col = $grid.Columns[$e.ColumnIndex].Name
  if ($col -eq 'Backup' -and $e.Value) { $e.CellStyle.BackColor = $Theme.AccentFill }
  elseif ($col -eq 'State' -and $e.Value) {
    if ($e.Value -eq $StDisabled) { $e.CellStyle.BackColor = $Theme.WarningFill }
    elseif ($e.Value -eq $StRemoved) { $e.CellStyle.BackColor = $Theme.NeutralFill }
  }
  elseif ($col -eq 'Safety' -or $col -eq 'Label') {
    $sv = [string]$grid.Rows[$e.RowIndex].Cells['Safety'].Value
    if ($sv -eq $SafeYes) { $e.CellStyle.BackColor = $Theme.SafeFill }
    elseif ($sv -eq $SafeNo) { $e.CellStyle.BackColor = $Theme.DangerStrong }
    elseif ($sv -eq $SafeWarn -and $col -eq 'Safety') { $e.CellStyle.BackColor = $Theme.WarningFill }
  }
})

# لوحة الجهاز ولوحة البحث وأزرار الإجراءات: مواضعها تُحسب حسب عرض النافذة
$devicePanel = New-Object System.Windows.Forms.Panel
$devicePanel.Dock = 'Top'; $devicePanel.Height = 92; $devicePanel.BackColor = $Theme.Card
$filterPanel = New-Object System.Windows.Forms.Panel
$filterPanel.Dock = 'Top'; $filterPanel.Height = 40; $filterPanel.BackColor = $Theme.Card
$actionsTable = New-Object System.Windows.Forms.Panel
$actionsTable.Dock = 'Fill'; $actionsTable.BackColor = $Theme.Card

$lblDev = New-RtlLabel 'الجهاز:'
$cbDevices = New-Object System.Windows.Forms.ComboBox
$cbDevices.DropDownStyle = 'DropDownList'; $cbDevices.BackColor = $Theme.ControlFill
Set-ComboRtl $cbDevices
$btnDevices = New-Btn 'تحديث الأجهزة' $ColWhite
$btnWifi    = New-Btn 'الاتصال عبر Wi-Fi' $ColWhite
$btnDevMode = New-Btn 'تفعيل وضع المطوّر' $ColWhite
$btnDrivers = New-Btn 'تعريفات USB' $ColWhite
$btnLoad    = New-Btn 'عرض تطبيقات الجهاز' $Theme.AccentFill
# الترتيب من اليمين: تحديث الأجهزة أولا ثم البقية، وعرض التطبيقات آخرها بجانب الشعار
$topButtons = @($btnDevices, $btnWifi, $btnDevMode, $btnDrivers, $btnLoad)
$lblInfo = New-RtlLabel 'صِل جهازك ثم اضغط تحديث الأجهزة.'
$lblInfo.Font = $CaptionFont
$logoBox = New-Object System.Windows.Forms.PictureBox
$logoBox.SizeMode = 'CenterImage'
if ($LogoImage) { $logoBox.Image = $LogoImage }
foreach ($c in (@($lblDev, $cbDevices, $logoBox, $lblInfo) + $topButtons)) { $c.Dock = 'None'; $devicePanel.Controls.Add($c) }

$lblSearch = New-RtlLabel 'بحث:'
$searchBox = New-InputBox $true
$searchPanel = $searchBox[0]; $tbSearch = $searchBox[1]
Set-AutoDirection $tbSearch
$cbFilter = New-Object System.Windows.Forms.ComboBox
$cbFilter.DropDownStyle = 'DropDownList'; $cbFilter.BackColor = $Theme.ControlFill
Set-ComboRtl $cbFilter
[void]$cbFilter.Items.AddRange(@('كل التطبيقات', 'تطبيقات المستخدم', 'تطبيقات النظام', 'المفعّلة', 'المعطّلة', 'المحذوفة وقابلة للاستعادة', 'قائمة الحذف الآمن', 'بحذر', 'خطر حذفها'))
$cbFilter.SelectedIndex = 0
$btnAll  = New-Btn 'تحديد المعروض' $ColWhite
$btnNone = New-Btn 'إلغاء التحديد' $ColWhite
$lblCount = New-RtlLabel 'المعروض: 0   •   المحدد: 0' 'Center'
$lblCount.Font = $CaptionFont
foreach ($c in @($lblSearch, $searchPanel, $cbFilter, $btnAll, $btnNone, $lblCount)) { $c.Dock = 'None'; $filterPanel.Controls.Add($c) }

$bDisable = New-Btn 'تعطيل' $ColWhite
$bEnable  = New-Btn 'تفعيل' $ColWhite
$bRemove  = New-Btn 'حذف' $Theme.DangerFill
$bRestore = New-Btn 'استعادة المحذوف' $Theme.SuccessFill
$bStop    = New-Btn 'إيقاف إجباري' $ColWhite
$bClear   = New-Btn 'مسح البيانات' $Theme.DangerFill
$bExport  = New-Btn 'استخراج APK' $ColWhite
$bInstall = New-Btn 'تثبيت APK' $ColWhite
$bSave    = New-Btn 'حفظ المحدد في ملف' $ColWhite
$bOpen    = New-Btn 'فتح قائمة محفوظة' $ColWhite
$btns = @($bDisable, $bEnable, $bRemove, $bRestore, $bStop, $bClear, $bExport, $bInstall, $bSave, $bOpen)
foreach ($c in $btns) { $c.Dock = 'None'; $actionsTable.Controls.Add($c) }
$bUnlock = New-Btn 'فتح قفل التطبيقات الخطرة' $ColWhite
$bUndo  = New-Btn 'التراجع عن آخر عملية' $ColWhite
$bPerms = New-Btn 'صلاحيات التطبيق' $ColWhite
$extraBtns = @($bPerms, $bUndo, $bUnlock)
foreach ($c in $extraBtns) { $c.Dock = 'None'; $actionsTable.Controls.Add($c) }

# ---------- تخطيط متجاوب ----------
# كل عنصر في خلية ارتفاعها 40 وحوله 4 من كل جهة، فيبقى ارتفاعه 32، ولا يختفي شيء عند التصغير
$RowH = (S 40)
function Place($c, [int]$x, [int]$y, [int]$w) {
  if ($c -is [System.Windows.Forms.ComboBox]) {
    $c.SetBounds(($x + (S 4)), ($y + [int](($RowH - $c.Height) / 2)), [math]::Max(40, $w - (S 8)), $c.Height)
  } else {
    $c.SetBounds(($x + (S 4)), ($y + (S 4)), [math]::Max(8, $w - (S 8)), ($RowH - (S 8)))
  }
}
# يرتب عناصر بعرض متساو من اليمين لليسار، وعدد الأعمدة حسب المساحة، والصفوف متوازنة
function Place-Grid($ctrls, [int]$y, [int]$W, [int]$MinW, [int]$MaxCols) {
  $n = @($ctrls).Count
  $cols = [math]::Max(1, [math]::Min([math]::Min($MaxCols, $n), [math]::Floor($W / $MinW)))
  $rows = [math]::Ceiling($n / $cols)
  $cols = [math]::Ceiling($n / $rows)
  $cw = $W / $cols
  for ($i = 0; $i -lt $n; $i++) {
    $r = [math]::Floor($i / $cols); $c = $i % $cols
    $x = [int]($W - ($c + 1) * $cw)
    Place $ctrls[$i] $x ($y + $r * $RowH) ([int]$cw)
  }
  return [int]($rows * $RowH)
}
function Layout-Top([int]$W) {
  $y = 0
  $labelW = (S 72); $logoW = (S 48); $comboMin = (S 220); $btnMin = (S 144); $btnMax = (S 176)
  $avail = $W - $labelW - $logoW
  Place $lblDev ($W - $labelW) $y $labelW
  $logoBox.SetBounds((S 4), ($y + (S 4)), ($logoW - (S 8)), ($RowH - (S 8)))
  $n = $topButtons.Count
  if ($avail -ge ($comboMin + $n * $btnMin)) {
    $bw = [math]::Min($btnMax, [math]::Floor(($avail - $comboMin) / $n))
    $comboW = $avail - $n * $bw
    Place $cbDevices ($W - $labelW - $comboW) $y $comboW
    for ($i = 0; $i -lt $n; $i++) { Place $topButtons[$i] ($W - $labelW - $comboW - ($i + 1) * $bw) $y $bw }
    $y += $RowH
  } else {
    Place $cbDevices $logoW $y $avail
    $y += $RowH
    $y += Place-Grid $topButtons $y $W $btnMin $n
  }
  $infoH = [math]::Max((S 32), (Measure-Text $lblInfo.Text $lblInfo.Font ($W - (S 8))).Height + (S 8))
  $lblInfo.SetBounds((S 4), $y, ($W - (S 8)), $infoH)
  $y += $infoH
  $devicePanel.Height = $y

  # البحث والتصفية
  $y = 0
  $filterW = (S 232); $cntW = (S 232); $bW = (S 140); $searchMin = (S 180)
  if ($W -ge ($labelW + $searchMin + $filterW + 2 * $bW + $cntW)) {
    $searchW = $W - $labelW - $filterW - 2 * $bW - $cntW
    $x = $W - $labelW; Place $lblSearch $x $y $labelW
    $x -= $searchW; Place $searchPanel $x $y $searchW
    $x -= $filterW; Place $cbFilter $x $y $filterW
    $x -= $bW; Place $btnAll $x $y $bW
    $x -= $bW; Place $btnNone $x $y $bW
    Place $lblCount 0 $y $cntW
    $y += $RowH
  } else {
    $fw = [math]::Min($filterW, [math]::Max((S 160), [int](($W - $labelW) / 2)))
    $searchW = $W - $labelW - $fw
    Place $lblSearch ($W - $labelW) $y $labelW
    Place $searchPanel ($W - $labelW - $searchW) $y $searchW
    Place $cbFilter 0 $y $fw
    $y += $RowH
    $third = [int]($W / 3)
    Place $btnAll ($W - $third) $y $third
    Place $btnNone ($W - 2 * $third) $y $third
    Place $lblCount 0 $y ($W - 2 * $third)
    $y += $RowH
  }
  $filterPanel.Height = $y
  return ($devicePanel.Height + $filterPanel.Height)
}
$script:InLayout = $false
function Do-Layout {
  if ($script:InLayout -or -not $form.IsHandleCreated -or $form.WindowState -eq 'Minimized') { return }
  $W = $form.ClientSize.Width - (S 24) - (S 16)
  if ($W -lt 200) { return }
  $script:InLayout = $true
  try {
    $form.SuspendLayout()
    # في النوافذ القصيرة تصغر الأسطر قليلا، فيتسع المكان للجدول
    $dense = ($form.ClientSize.Height -lt (S 880))
    if ($dense) { $script:RowH = (S 36) } else { $script:RowH = (S 40) }
    $topH = Layout-Top $W
    $topCard[0].Height = $topH + (S 16) + (S 16)
    # في النافذة العريضة تنتقل الأزرار إلى عمود بجانب الجدول، فيأخذ الجدول كامل الارتفاع المتاح
    $side = ($W -ge (S 1120))
    $aw = $actionsCard[0]; $gw = $gridPanel
    if ($side) {
      $WS = (S 368)
      $aw.Dock = 'Left'; $aw.Width = $WS + (S 16) + (S 16)
      $aw.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 4), (S 4), (S 4))
      $gw.Padding = New-Object System.Windows.Forms.Padding((S 4), (S 4), (S 12), (S 4))
      $actH = Place-Grid $btns 0 $WS (S 176) 2
      $actH += (S 8)
      $actH += Place-Grid @($bPerms, $bUndo) $actH $WS (S 176) 2
      Place $bUnlock 0 $actH $WS
      $actH += $RowH
      $usedH = 0
      # عمود الأزرار يظهر كاملا دائما، فيتنازل الجزء السفلي عن ارتفاعه إذا لزم
      $minGrid = [math]::Max((S 300), $actH + (S 32))
    } else {
      $aw.Dock = 'Bottom'
      $aw.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 4), (S 12), (S 4))
      $gw.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 4), (S 12), (S 4))
      $actH = Place-Grid $btns 0 $W (S 148) 5
      $actH += Place-Grid $extraBtns $actH $W (S 148) 3
      $aw.Height = $actH + (S 16) + (S 8)
      $usedH = $aw.Height
      $minGrid = (S 300)
    }
    # الجدول لا يقل عن 300، فيتنازل الجزء السفلي عن جزء من ارتفاعه في الشاشات القصيرة
    $free = $form.ClientSize.Height - $topCard[0].Height - $usedH - $bottomBox.Height - $mainGrip.Height
    if ($free -lt $minGrid) { $bottomBox.Height = [math]::Max((S 124), $bottomBox.Height - ($minGrid - $free)) }
    # صفوف أقل ارتفاعا في النوافذ القصيرة، ليظهر عدد أكبر من التطبيقات
    $rh = (S 44); if ($dense) { $rh = (S 36) }
    if ($grid.RowTemplate.Height -ne $rh) {
      $grid.RowTemplate.Height = $rh
      foreach ($r in $grid.Rows) { $r.Height = $rh }
    }
    $form.ResumeLayout($true)
  } finally { $script:InLayout = $false }
}

# سطر أوامر ADB
$shellPanel = New-Object System.Windows.Forms.TableLayoutPanel
$shellPanel.Dock = 'Top'; $shellPanel.Height = (S 40); $shellPanel.Padding = New-Object System.Windows.Forms.Padding(0)
$shellPanel.BackColor = $Theme.Card
[void]$shellPanel.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Percent', 100)))
$shellPanel.ColumnCount = 3; $shellPanel.RowCount = 1
[void]$shellPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', ((Get-TextW 'أمر adb shell:' $UiFont) + (S 16)))))
[void]$shellPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
[void]$shellPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', (S 152))))
$lblShell = New-RtlLabel 'أمر adb shell:'
$shellBox = New-InputBox $true $MonoFont $true
$shellInput = $shellBox[0]; $tbShell = $shellBox[1]
$bShell = New-Btn 'تنفيذ' $ColWhite; $bShell.Dock = 'None'; $bShell.Anchor = 'Top, Left, Right'; $bShell.Height = (S 32)
$lblShell.Dock = 'None'; $lblShell.Anchor = 'Top, Left, Right'; $lblShell.Height = (S 32)
$shellPanel.Controls.Add($lblShell, 0, 0)
$shellPanel.Controls.Add($shellInput, 1, 0)
$shellPanel.Controls.Add($bShell, 2, 0)

# السجل
$logPanel = New-Object System.Windows.Forms.Panel
$logPanel.Dock = 'Fill'; $logPanel.Padding = New-Object System.Windows.Forms.Padding((S 4), (S 4), (S 4), 0)
$logPanel.BackColor = $Theme.Card
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Dock = 'Fill'; $logBox.RightToLeft = 'Yes'; $logBox.BorderStyle = 'None'; $logBox.Font = $CaptionFont
$logPanel.Controls.Add($logBox)
$logBox.Multiline = $true; $logBox.ReadOnly = $true; $logBox.ScrollBars = 'Vertical'
$logBox.BackColor = $Theme.Card; $logBox.ForeColor = $Theme.TextSecondary

# ترتيب الإضافة يحدد ترتيب الالتصاق
$gridCard = New-Card 'Fill' 0 4 4
$gridPanel = $gridCard[0]
$gridCard[1].Padding = New-Object System.Windows.Forms.Padding((S 4))
$gridCard[1].Controls.Add($grid)
function New-Grip([string]$Dock) {
  $sp = New-Object System.Windows.Forms.Splitter
  $sp.Dock = $Dock; $sp.Height = (S 8)
  $sp.BackColor = $Theme.Surface
  $sp.Add_Paint({
    param($s, $e)
    $cx = [int]($s.Width / 2); $cy = [int]($s.Height / 2)
    $pen = New-Object System.Drawing.Pen($Theme.ControlStroke, 1)
    $e.Graphics.DrawLine($pen, ($cx - (S 20)), ($cy - 1), ($cx + (S 20)), ($cy - 1))
    $e.Graphics.DrawLine($pen, ($cx - (S 20)), ($cy + 1), ($cx + (S 20)), ($cy + 1))
    $pen.Dispose()
  })
  return $sp
}

# شريط الإصدار الجديد، يظهر فقط عند وجود تحديث
$updBar = New-Object System.Windows.Forms.Panel
$updBar.Dock = 'Top'; $updBar.Height = (S 40); $updBar.BackColor = $Theme.Surface; $updBar.Visible = $false
$updBar.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 8), (S 12), 0)
$updBtn = New-Btn '' $Theme.AccentFill
$updBtn.Dock = 'Fill'
$updBar.Controls.Add($updBtn)
$script:UpdateUrl = 'https://xq55.com/xq55-adb-manager/'

# الجزء السفلي: سطر الأوامر والسجل، ويمكن تغيير ارتفاعهما بالسحب
$bottomCard = New-Card 'Bottom' 200 4 12
$bottomBox = $bottomCard[0]
$shellGrip = New-Grip 'Top'
$shellGrip.BackColor = $Theme.Card
$shellGrip.MinSize = (S 40); $shellGrip.MinExtra = (S 48)
$bottomCard[1].Controls.Add($logPanel)
$bottomCard[1].Controls.Add($shellGrip)
$bottomCard[1].Controls.Add($shellPanel)

$mainGrip = New-Grip 'Bottom'
$mainGrip.MinSize = (S 124); $mainGrip.MinExtra = (S 160)

# البطاقة العلوية: الجهاز والبحث
$topCard = New-Card 'Top' 164 12 4
$topCard[1].Controls.Add($filterPanel)
$topCard[1].Controls.Add($devicePanel)
# بطاقة الأزرار
$actionsCard = New-Card 'Bottom' 104 4 4
$actionsCard[1].Controls.Add($actionsTable)

# منطقة الجدول والأزرار: الأزرار تحت الجدول في النوافذ الضيقة، وبجانبه في النوافذ العريضة
$mainArea = New-Object System.Windows.Forms.Panel
$mainArea.Dock = 'Fill'; $mainArea.BackColor = $Theme.Surface
$mainArea.Controls.Add($gridPanel)
$mainArea.Controls.Add($actionsCard[0])
$form.Controls.Add($mainArea)
$form.Controls.Add($topCard[0])
$form.Controls.Add($updBar)
$form.Controls.Add($mainGrip)
$form.Controls.Add($bottomBox)

# ---------- الأحداث ----------
$cbDevices.Add_SelectedIndexChanged({
  $i = $cbDevices.SelectedIndex
  if ($i -lt 0) { return }
  $script:Serial = $script:Serials[$i][0]
  $script:SerialState = $script:Serials[$i][1]
  $Table.Rows.Clear(); Render-Grid
  if ($script:SerialState -eq 'device') { $script:IconsFor = $null; Safe { Load-DeviceInfo; Init-Helper; Load-Apps } }
  elseif ($script:SerialState -eq 'unauthorized') {
    $lblInfo.Text = 'وافق على نافذة السماح بتصحيح الأخطاء في هاتفك، ثم اضغط تحديث الأجهزة.'
  } else { $lblInfo.Text = "حالة الجهاز: $($script:SerialState)" }
})
$btnDevices.Add_Click({ Safe { Refresh-Devices } })
foreach ($pair in @(
  @($btnDevices, 'counterclockwise-arrows-button'), @($btnWifi, 'wireless'), @($btnDevMode, 'hammer-and-wrench'),
  @($btnDrivers, 'electric-plug'), @($btnLoad, 'mobile-phone'), @($btnAll, 'check-box-with-check'), @($btnNone, 'multiply'),
  @($bDisable, 'pause-button'), @($bEnable, 'play-button'), @($bRemove, 'wastebasket'), @($bRestore, 'recycling-symbol'),
  @($bStop, 'stop-button'), @($bClear, 'broom'), @($bExport, 'outbox-tray'), @($bInstall, 'inbox-tray'),
  @($bSave, 'floppy-disk'), @($bOpen, 'open-file-folder'), @($bShell, 'high-voltage'), @($bUnlock, 'locked'), @($bUndo, 'right-arrow-curving-left'), @($bPerms, 'key'))) { Set-BtnIcon $pair[0] $pair[1] }
$bUndo.Add_Click({ Safe { Undo-LastOperation } })
$bPerms.Add_Click({ Safe { Show-Permissions } })
Set-Tip $bUndo 'يعيد كل التطبيقات التي حذفتها أو عطّلتها في آخر عملية على هذا الجهاز، بضغطة واحدة. البرنامج يحفظ سجل العمليات حتى بعد إغلاقه.'
Set-Tip $bPerms 'يعرض صلاحيات التطبيق المحدد، مثل الموقع والكاميرا والميكروفون وجهات الاتصال، ويمكنك منحها أو سحبها بنقرة. حدد تطبيقا واحدا أولا.'

function Set-DangerLock([bool]$Unlocked) {
  $script:DangerUnlocked = $Unlocked
  if ($Unlocked) {
    $bUnlock.Text = 'قفل التطبيقات الخطرة من جديد'; $bUnlock.Tag.Fill = $Theme.DangerStrong; Set-BtnIcon $bUnlock 'unlocked'
    Write-Log 'فُتح قفل التطبيقات الخطرة.'
  } else {
    $bUnlock.Text = 'فتح قفل التطبيقات الخطرة'; $bUnlock.Tag.Fill = $ColWhite; Set-BtnIcon $bUnlock 'locked'
    Write-Log 'التطبيقات الخطرة مقفلة.'
  }
}
$bUnlock.Add_Click({ Safe {
  if ($script:DangerUnlocked) { Set-DangerLock $false; return }
  $m = "التطبيقات المصنفة «خطر» قد يؤدي حذفها أو تعطيلها إلى خلل في النظام، أو توقف ميزات أساسية، أو عدم تشغيل الجهاز.`r`n`r`nبعد فتح القفل يمكن حذفها وتعطيلها، مع تأكيد إضافي قبل كل حذف. الحزم الأساسية للنظام مثل واجهة النظام والإعدادات تبقى محمية دائما.`r`n`r`nهل تريد فتح القفل؟"
  if (Ask-YesNo $m) { Set-DangerLock $true }
} })
Set-Tip $bUnlock 'التطبيقات المصنفة «خطر» مقفلة، فلا يمكن حذفها ولا تعطيلها ولا مسح بياناتها. اضغط هنا ووافق على التحذير لفتح القفل، واضغط مرة أخرى لإعادة القفل.'

$btnWifi.Add_Click({ Safe { Show-WifiDialog } })
$btnDevMode.Add_Click({ Safe { Show-DevHelp } })
Set-Tip $btnDevMode 'شرح خطوة بخطوة لتفعيل خيارات المطوّرين وتصحيح أخطاء USB في جهازك، وهو شرط ليتصل الجهاز بالبرنامج.'
$btnDrivers.Add_Click({ Safe { Start-Process 'https://xq55.com/drivers/' } })
$logoBox.Cursor = [System.Windows.Forms.Cursors]::Hand
$logoBox.Add_Click({ Safe { Start-Process 'https://xq55.com/' } })

Set-Tip $cbDevices 'الأجهزة المتصلة بالكمبيوتر عبر الكيبل أو Wi-Fi. اختر الجهاز الذي تريد إدارة تطبيقاته.'
Set-Tip $btnDevices 'يبحث من جديد عن الأجهزة المتصلة. استخدمه بعد توصيل الجهاز أو بعد الموافقة على نافذة السماح بتصحيح الأخطاء في الهاتف.'
Set-Tip $btnWifi 'يربط الجهاز بالكمبيوتر لاسلكيا عبر شبكة Wi-Fi بدل الكيبل، باستخدام رمز الإقران من خيارات المطوّر.'
Set-Tip $btnDrivers 'يفتح صفحة التعريفات في موقع XQ55.com لتنزيل تعريف USB، إذا لم يتعرّف الكمبيوتر على جهازك.'
Set-Tip $btnLoad 'يقرأ كل التطبيقات الموجودة في الجهاز ويعرضها في الجدول بأسمائها وأيقوناتها وحالتها. اضغطه لتحديث القائمة بعد أي تغيير. الاختصار: F5'
Set-Tip $logoBox 'XQ55.com'
Set-Tip @($searchPanel, $tbSearch) 'ابحث باسم التطبيق بالعربي أو الإنجليزي، أو باسم الحزمة. الاختصار: Ctrl+F، وEsc يمسح البحث.'
Set-Tip $cbFilter 'اعرض نوعا واحدا من التطبيقات. «قائمة الحذف الآمن» تعرض التطبيقات الموجودة في جهازك التي حذفها لا يؤثر على النظام، فحدد ما تريد منها ثم اضغط حذف.'
Set-Tip $btnAll 'يضع علامة التحديد على كل التطبيقات الظاهرة الآن في الجدول.'
Set-Tip $btnNone 'يلغي علامة التحديد عن كل التطبيقات الظاهرة في الجدول.'
Set-Tip $bDisable 'يوقف التطبيقات المحددة ويخفيها من الجهاز دون حذفها، ويمكن إرجاعها بزر تفعيل.'
Set-Tip $bEnable 'يعيد تشغيل التطبيقات المعطّلة لتعمل من جديد.'
Set-Tip $bRemove 'يحذف التطبيقات المحددة من الجهاز. تطبيقات النظام تبقى نسختها الأصلية في الجهاز، وتطبيقات المستخدم يحفظ البرنامج نسخة منها على الكمبيوتر قبل الحذف، فيمكن استرجاعها.'
Set-Tip $bRestore 'يعيد التطبيقات المحذوفة من النسخة الموجودة في الجهاز، أو من النسخة الاحتياطية على الكمبيوتر.'
Set-Tip $bStop 'يغلق التطبيقات المحددة فورا إن كانت تعمل في الخلفية.'
Set-Tip $bClear 'يمسح كل بيانات التطبيق وإعداداته فيعود كأنه مثبت من جديد. لا يمكن التراجع عن ذلك.'
Set-Tip $bExport 'يحفظ ملف APK للتطبيقات المحددة في مجلد تختاره على الكمبيوتر.'
Set-Tip $bInstall 'يثبت في الجهاز تطبيقا من ملف APK موجود على الكمبيوتر.'
Set-Tip $bSave 'يحفظ أسماء التطبيقات المحددة في ملف نصي، لتعيد نفس الاختيار لاحقا أو على جهاز آخر.'
Set-Tip $bOpen 'يفتح ملف قائمة محفوظا ويضع علامة التحديد على تطبيقاته في الجدول.'
Set-Tip @($shellInput, $tbShell) 'اكتب أمرا يُنفذ في الجهاز عبر adb shell، والنتيجة تظهر في السجل. Enter للتنفيذ، وShift مع Enter لسطر جديد.'
Set-Tip $bShell 'ينفذ الأمر المكتوب في الجهاز ويعرض النتيجة في السجل.'
Set-Tip @($mainGrip, $shellGrip) 'اسحب لتغيير المقاس.'
$btnLoad.Add_Click({ Safe { if (-not $script:HelperReady) { Init-Helper }; Load-Apps } })
$tbSearch.Add_TextChanged({ Safe { Apply-Filter } })
$cbFilter.Add_SelectedIndexChanged({ Safe { Apply-Filter } })
$btnAll.Add_Click({ Safe { Set-AllVisible $true } })
$btnNone.Add_Click({ Safe { Set-AllVisible $false } })

$bDisable.Add_Click({ Safe { Invoke-OnSelected -Title 'تعطيل' -Action $ActDisable -BlockProtected } })
$bEnable.Add_Click({ Safe { Invoke-OnSelected -Title 'تفعيل' -Action $ActEnable } })
$bRemove.Add_Click({
  $w = 'الحذف يكون للمستخدم الحالي فقط، ويمكن استعادة التطبيق لاحقا من زر استعادة المحذوف.'
  if ($script:Sdk -ge 37) { $w += ' في أندرويد 17 إن رفض النظام الحذف يُعطَّل التطبيق بدلا منه.' }
  $danger = @(Get-SelectedPackages | Where-Object { $_.Safety -eq $SafeNo -and $Protected -notcontains $_.Package })
  if ($danger.Count -gt 0 -and $script:DangerUnlocked) {
    $list = (@($danger | Select-Object -First 15) | ForEach-Object { $_.Package }) -join "`r`n"
    if (-not (Ask-YesNo "تحذير: هذه التطبيقات مصنفة «خطر»، وحذفها قد يُخل بالنظام أو يمنع تشغيل الجهاز:`r`n`r`n$list`r`n`r`nهل أنت متأكد أنك تريد حذفها؟")) { return }
  }
  Safe { Invoke-OnSelected -Title 'حذف' -Action $ActUninstall -BlockProtected -Warning $w }
})
$bRestore.Add_Click({ Safe { Invoke-OnSelected -Title 'استعادة' -Action $ActRestore } })
$bStop.Add_Click({ Safe { Invoke-OnSelected -Title 'إيقاف إجباري' -Action $ActForceStop } })
$bClear.Add_Click({ Safe { Invoke-OnSelected -Title 'مسح البيانات' -Action $ActClear -BlockProtected -Warning 'تنبيه: مسح البيانات يحذف كل إعدادات التطبيق وملفاته المحفوظة ولا يمكن التراجع عنه.' } })
$bExport.Add_Click({ Safe { Export-Apks } })
$bInstall.Add_Click({ Safe { Install-Apks } })
$bSave.Add_Click({ Safe { Save-List } })
$bOpen.Add_Click({ Safe { Load-List } })

$runShell = {
  if (-not (Test-DeviceReady)) { return }
  $c = (($tbShell.Text -split "`r?`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join '; '
  if (-not $c) { return }
  Set-Busy $true
  Write-Log "adb shell $c"
  $r = Invoke-Adb "shell $c"
  if ($r.Text) { $logBox.AppendText(($r.Text -replace "`r?`n", "`r`n") + "`r`n") }
  Set-Busy $false
}
$bShell.Add_Click({ Safe $runShell })
$tbShell.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Enter' -and -not $e.Shift) { $e.SuppressKeyPress = $true; Safe $runShell } })

function Show-Preview {
  if ($env:XQ55_WA) { $form.Location = New-Object System.Drawing.Point(0, 0) }
  $script:Serials = @(,@('PREVIEW', 'offline'))
  [void]$cbDevices.Items.Add('متصل   •   Pixel 11 Pro XL   •   XQ55DEMO0001')
  $cbDevices.SelectedIndex = 0
  $lblInfo.Text = "الشركة: Google   •   الطراز: Pixel 11 Pro XL   •   إصدار أندرويد: 17   •   مستوى SDK: 37`r`nأندرويد 17 أو أحدث: الحذف يتم عبر الأداة المساعدة، وإن رفضه النظام يُعطَّل التطبيق بدلا منه."
  $rnd = New-Object System.Random 5
  $samples = @(
    @('com.google.android.apps.accessibility.voiceaccess', 'Voice Access', 1, 1, 1),
    @('com.android.chrome', 'Chrome', 1, 1, 1),
    @('com.android.systemui', 'واجهة النظام', 1, 1, 1),
    @('com.whatsapp', 'واتساب', 0, 0, 1),
    @('com.alrajhi.mobile', 'الراجحي', 0, 1, 1),
    @('com.google.android.youtube', 'YouTube', 1, 1, 0),
    @('com.android.egg', 'Android Easter Egg', 1, 0, 1),
    @('com.google.android.apps.privacy.wildlife', 'Private Compute Services', 1, 1, 1),
    @('com.google.android.apps.messaging', 'الرسائل', 1, 1, 1)
  )
  foreach ($a in $samples) {
    Add-AppRow $a[0] $a[1] ($a[2] -eq 1) ($a[3] -eq 1) ($a[4] -eq 1)
    $bmp = New-Object System.Drawing.Bitmap(40, 40)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $pal = @(@(26,115,232), @(52,168,83), @(234,67,53), @(251,140,0), @(142,36,170), @(0,137,123), @(84,110,122))
    $c = $pal[$rnd.Next(0, $pal.Count)]
    $path = New-RoundPath (New-Object System.Drawing.RectangleF(2, 2, 35, 35)) 10
    $g.FillPath((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, $c[0], $c[1], $c[2]))), $path)
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString($a[1].Substring(0, 1), (New-Object System.Drawing.Font('Segoe UI Semibold', 15, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)), [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(2, 3, 36, 36)), $sf)
    $g.Dispose()
    $script:Icons[$a[0]] = $bmp
  }
  Apply-Filter
  Write-Log "$AppName $AppVersion"
  Write-Log 'تم تحميل 414 تطبيق.'
  Write-Log 'حُذف: com.google.android.apps.accessibility.voiceaccess'
  Write-Log "انتهى «حذف»: نجح 2، فشل 0."
  $tbSearch.Text = ''
  $tbShell.Text = 'pm list packages -d'
  Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_clean.png')
  # شرح التطبيق عند المرور عليه
  try {
    $ri = 1; $rr = $grid.GetCellDisplayRectangle(2, $ri, $false)
    $row = $grid.Rows[$ri]
    $tx = Get-AppExplain ([string]$row.Cells['Package'].Value) ([string]$row.Cells['Label'].Value) ([string]$row.Cells['Safety'].Value)
    $Tip.SetToolTip($grid, $tx)
    $Tip.Show($tx, $grid, (S 300), $rr.Bottom + (S 4), 8000)
    Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_explain.png')
    $Tip.Hide($grid)
  } catch { }
  $Tip.Show($Tip.GetToolTip($btnLoad), $btnLoad, 0, 36, 8000)
  Save-Shot $form $env:XQ55_PREVIEW
  $Tip.Hide($btnLoad)
  # نافذة الصلاحيات ببيانات تجريبية
  try {
    function script:Test-DeviceReady { return $true }
    function script:Get-AppPermissions([string]$Pkg) {
      $l = New-Object System.Collections.ArrayList
      foreach ($x in @(@('CAMERA', 1), @('RECORD_AUDIO', 0), @('ACCESS_FINE_LOCATION', 0), @('ACCESS_COARSE_LOCATION', 1), @('READ_CONTACTS', 0), @('POST_NOTIFICATIONS', 1), @('READ_MEDIA_IMAGES', 1), @('BLUETOOTH_CONNECT', 0))) {
        [void]$l.Add([pscustomobject]@{ Perm = "android.permission.$($x[0])"; Name = $PermNames[$x[0]]; Granted = ($x[1] -eq 1) })
      }
      return ,$l
    }
    foreach ($tr in $Table.Rows) { if ([string]$tr['Package'] -eq 'com.android.chrome') { $tr['Sel'] = $true } }
    Show-Permissions ($env:XQ55_PREVIEW -replace '\.png$', '_perms.png')
  } catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content ($env:XQ55_PREVIEW -replace '\.png$', '_perms_error.txt') }
  $form.Width = (S 720); Do-Layout
  Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_narrow.png')
  $form.Width = [math]::Min((S 1000), [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Width); Do-Layout
  try { Show-DevHelp ($env:XQ55_PREVIEW -replace '\.png$', '_dev.png') } catch { }
  try { Show-WifiDialog ($env:XQ55_PREVIEW -replace '\.png$', '_wifi.png') }
  catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content ($env:XQ55_PREVIEW -replace '\.png$', '_error.txt') }
  $form.Close()
}

$form.Add_KeyDown({
  param($s, $e)
  if ($e.KeyCode -eq 'F5') { $e.Handled = $true; Safe { if (-not $script:HelperReady) { Init-Helper }; Load-Apps } }
  elseif ($e.Control -and $e.KeyCode -eq 'F') { $e.Handled = $true; $e.SuppressKeyPress = $true; [void]$tbSearch.Focus() }
  elseif ($e.KeyCode -eq 'Escape' -and $tbSearch.Focused) { $tbSearch.Text = '' }
})

$form.Add_Resize({ Do-Layout })
$lblInfo.Add_TextChanged({ Do-Layout })
function Compare-Version([string]$A, [string]$B) {
  $x = @($A.Split('.') | ForEach-Object { [int]$_ }); $y = @($B.Split('.') | ForEach-Object { [int]$_ })
  for ($i = 0; $i -lt [math]::Max($x.Count, $y.Count); $i++) {
    $p = 0; $q = 0; if ($i -lt $x.Count) { $p = $x[$i] }; if ($i -lt $y.Count) { $q = $y[$i] }
    if ($p -ne $q) { return ($p - $q) }
  }
  return 0
}
# التحقق من وجود إصدار أحدث في الخلفية، دون أن تتوقف الواجهة، ودون تحديث تلقائي
function Start-UpdateCheck {
  try {
    Add-Type -AssemblyName System.Net.Http
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $script:Http = New-Object System.Net.Http.HttpClient
    $script:Http.Timeout = [TimeSpan]::FromSeconds(8)
    # رقم أحدث إصدار يُقرأ من صفحة البرنامج في XQ55.com، من عبارة «XQ55 ADB Manager الإصدار X.Y» في رابط التنزيل
    $script:UpdTask = $script:Http.GetStringAsync($script:UpdateUrl)
    $script:UpdTimer = New-Object System.Windows.Forms.Timer
    $script:UpdTimer.Interval = 500
    $script:UpdTimer.Add_Tick({
      if (-not $script:UpdTask.IsCompleted) { return }
      $script:UpdTimer.Stop()
      try {
        if ($script:UpdTask.Status -eq 'RanToCompletion') {
          $latest = ''
          if ($script:UpdTask.Result -match 'XQ55 ADB Manager\s+(?:&#8211;\s*)?الإصدار\s+(\d+(?:\.\d+)+)') { $latest = $Matches[1] }
          if ($latest -and (Compare-Version $latest $AppVersion) -gt 0) {
            $updBtn.Text = "يتوفر إصدار جديد من XQ55 ADB Manager، رقمه $latest. اضغط هنا لصفحة التنزيل."
            Set-BtnIcon $updBtn 'new-button'
            $updBar.Visible = $true
            Write-Log "يتوفر إصدار جديد: $latest"
          }
        }
      } catch { }
    })
    $script:UpdTimer.Start()
  } catch { }
}
$updBtn.Add_Click({ Safe { Start-Process $script:UpdateUrl } })

$form.Add_Shown({
  Set-TitleBar $form
  if (-not $env:XQ55_PREVIEW) { Start-UpdateCheck }
  Do-Layout
  if ($env:XQ55_PREVIEW) { Show-Preview; return }
  Write-Log "$AppName $AppVersion"
  if ($script:GridError) { Write-Log ('خطأ في إنشاء الجدول: ' + $script:GridError) }
  $script:Adb = Find-Adb
  if (-not $script:Adb) {
    if (Ask-YesNo 'لم يُعثر على أداة ADB في الكمبيوتر. هل تريد تنزيل Platform Tools الرسمية من Google الآن؟') {
      Set-Busy $true
      Write-Log 'جارٍ تنزيل Platform Tools من Google...'
      try { Install-PlatformTools; $script:Adb = Find-Adb } catch { Write-Log ('فشل التنزيل: ' + $_.Exception.Message) }
      Set-Busy $false
    }
  }
  if (-not $script:Adb) {
    Show-Info 'البرنامج يحتاج أداة ADB. ضع مجلد platform-tools بجانب البرنامج ثم أعد تشغيله.' 'Error'
    $form.Close(); return
  }
  $ver = Invoke-Adb 'version' -NoSerial
  Write-Log ('ADB: ' + (($ver.Out -split "`r?`n")[0]))
  Check-Shortcut
  Refresh-Devices
})

# ---------- حفظ شكل النافذة ----------
$SettingsFile = Join-Path $env:APPDATA 'XQ55 ADB Manager\settings.json'
function Save-UiState {
  try {
    $b = $form.RestoreBounds
    if ($form.WindowState -eq 'Normal') { $b = $form.Bounds }
    $st = [ordered]@{
      X = $b.X; Y = $b.Y; W = $b.Width; H = $b.Height; Max = ($form.WindowState -eq 'Maximized')
      V = 2; LabelW = $grid.Columns['Label'].Width; BottomH = $bottomBox.Height; ShellH = $shellPanel.Height; Scale = $Scale
    }
    New-Item -ItemType Directory -Force (Split-Path $SettingsFile) | Out-Null
    Set-Content $SettingsFile ($st | ConvertTo-Json) -Encoding UTF8
  } catch { }
}
function Restore-UiState {
  if ($env:XQ55_PREVIEW -or -not (Test-Path $SettingsFile)) { return }
  try {
    $st = Get-Content $SettingsFile -Raw | ConvertFrom-Json
    if ([math]::Abs([double]$st.Scale - $Scale) -gt 0.01 -or [int]$st.V -ne 2) { return }
    $r = New-Object System.Drawing.Rectangle([int]$st.X, [int]$st.Y, [int]$st.W, [int]$st.H)
    $vis = $false
    foreach ($sc in [System.Windows.Forms.Screen]::AllScreens) { if ($sc.WorkingArea.IntersectsWith($r)) { $vis = $true } }
    if ($vis -and $r.Width -ge $form.MinimumSize.Width -and $r.Height -ge $form.MinimumSize.Height) {
      $form.StartPosition = 'Manual'; $form.Bounds = $r
      $form.WindowState = 'Normal'
      if ($st.Max) { $form.WindowState = 'Maximized' }
    }
    if ([int]$st.LabelW -gt 40) { $grid.Columns['Label'].Width = [int]$st.LabelW }
    if ([int]$st.BottomH -ge $mainGrip.MinSize) { $bottomBox.Height = [int]$st.BottomH }
    if ([int]$st.ShellH -ge $shellGrip.MinSize) { $shellPanel.Height = [int]$st.ShellH }
  } catch { }
}
Restore-UiState

$form.Add_FormClosing({
  Save-UiState
  if ($script:Adb) {
    try {
      $k = New-Object System.Diagnostics.ProcessStartInfo
      $k.FileName = $script:Adb; $k.Arguments = 'kill-server'
      $k.UseShellExecute = $false; $k.CreateNoWindow = $true
      $kp = [System.Diagnostics.Process]::Start($k); [void]$kp.WaitForExit(5000)
    } catch { }
  }
})

try {
  [void]$form.ShowDialog()
} catch {
  [System.Windows.Forms.MessageBox]::Show("حدث خطأ: $($_.Exception.Message)", $AppName) | Out-Null
}
