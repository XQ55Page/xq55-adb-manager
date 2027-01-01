# XQ55 ADB Manager
# الإصدار 1.57
# حقوق النشر 2026 عبدالرحمن العنزي XQ55، موقع XQ55.com. جميع الحقوق محفوظة.
# Copyright (c) 2026 Abdulrahman Alenezi (XQ55), XQ55.com. All rights reserved.
# يمنع نسخ هذا الكود أو تعديله أو إعادة نشره دون إذن كتابي. التفاصيل في الملف LICENSE.txt
# إدارة تطبيقات أندرويد من الكمبيوتر عبر ADB، مع دعم قيود أندرويد 17 وما بعده
# XQ55.com

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$AppVersion = '1.57'
$AppName = 'XQ55 ADB Manager'
# لغة الواجهة: هذا الملف هو النسخة العربية، ومنه تُولَّد النسخة الإنجليزية عند البناء بالأداة tools/make-en.ps1 والنصوص في lang/en.tsv
$Rtl = $true
if ($Rtl) { $UiRtl = 'Yes' } else { $UiRtl = 'No' }

# أدوات ويندوز بمساراتها الكاملة، فلا يعمل بدلا منها ملف آخر بالاسم نفسه
$ConExe = Join-Path ([Environment]::SystemDirectory) 'conhost.exe'
$PsExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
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

# ---------- رموز التصميم: كل الألوان من هنا فقط ----------
# كل خلفية لها لون نص مقابل ثابت، بمعيار WCAG 2.2 AA: 4.5 إلى 1 للنص، و3 إلى 1 للحدود وعناصر الواجهة
function Mix($a, $b, [double]$t) {
  return [System.Drawing.Color]::FromArgb(
    [int]($a.R + ($b.R - $a.R) * $t), [int]($a.G + ($b.G - $a.G) * $t), [int]($a.B + ($b.B - $a.B) * $t))
}
function Hex([string]$h) { return [System.Drawing.ColorTranslator]::FromHtml($h) }
# السطوع النسبي ونسبة التباين بمعادلة WCAG
function Get-Luminance($c) {
  $ch = foreach ($v in @($c.R, $c.G, $c.B)) {
    $s = $v / 255.0
    if ($s -le 0.04045) { $s / 12.92 } else { [math]::Pow(($s + 0.055) / 1.055, 2.4) }
  }
  return 0.2126 * $ch[0] + 0.7152 * $ch[1] + 0.0722 * $ch[2]
}
function Get-Contrast($a, $b) {
  $la = Get-Luminance $a; $lb = Get-Luminance $b
  return ([math]::Max($la, $lb) + 0.05) / ([math]::Min($la, $lb) + 0.05)
}
# لون النص لأي خلفية متغيرة: الداكن أو الفاتح، أيهما أعلى تباينا
function Get-ContrastText($bg) {
  if ((Get-Contrast $bg $InkDark) -ge (Get-Contrast $bg $InkLight)) { return $InkDark }
  return $InkLight
}
# خلفية متغيرة: تُبعَد عن نصها قليلا إن لم يبلغ التباين 4.5 إلى 1
function Get-SafeFill($bg) {
  $fg = Get-ContrastText $bg
  $away = $InkDark; if ($fg.ToArgb() -eq $InkDark.ToArgb()) { $away = $InkLight }
  $r = $bg; $t = 0.0
  while ((Get-Contrast $fg $r) -lt 4.5 -and $t -lt 1.0) { $t += 0.05; $r = Mix $bg $away $t }
  return $r
}
# لون متغير يُستعمل حدا أو أيقونة: يُقرَّب من لون النص حتى يبلغ 3 إلى 1 على كل الخلفيات المذكورة
function Get-ContrastSafe($c, $toward, $bgs, [double]$min = 3.0) {
  $t = 0.0; $r = $c
  while ($t -le 1.0) {
    $r = Mix $c $toward $t
    $ok = $true
    foreach ($b in $bgs) { if ((Get-Contrast $r $b) -lt $min) { $ok = $false; break } }
    if ($ok) { return $r }
    $t += 0.05
  }
  return $toward
}
$InkDark  = Hex '#000000'
$InkLight = Hex '#F8FAFC'
# لون التمييز من إعدادات ويندوز للمستخدم
$Accent = Hex '#0067C0'
try {
  $av = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name AccentColor -ErrorAction Stop).AccentColor
  $ab = [BitConverter]::GetBytes([int]$av)
  $Accent = [System.Drawing.Color]::FromArgb($ab[0], $ab[1], $ab[2])
} catch { }
# الثيم الفاتح هو الافتراضي، والداكن بخلفية فحمية ونص أبيض مكسور
$Palettes = @{
  Light = @{
    BgSurface   = '#F3F3F3'; TextOnSurface   = '#000000'
    BgElevated  = '#FFFFFF'; TextOnElevated  = '#000000'; TextOnElevatedSubtle = '#3B3B3B'
    BgSecondary = '#FFFFFF'; TextOnSecondary = '#000000'
    BgMuted     = '#ECECEC'; TextOnMuted     = '#000000'
    BgDisabled  = '#F5F5F5'; TextOnDisabled  = '#8C8C8C'
    BgDanger    = '#FDE7E9'; TextOnDanger    = '#000000'
    BgDangerStrong = '#FAD1D4'; TextOnDangerStrong = '#000000'
    BgWarning   = '#FFF4CE'; TextOnWarning   = '#000000'
    BgSuccess   = '#DFF6DD'; TextOnSuccess   = '#000000'
    BgXq        = '#F0E68C'; TextOnXq        = '#000000'
    Border      = '#858585'; Divider         = '#E5E5E5'
    TextDangerOnSurface = '#C42B1C'; TextWarningOnSurface = '#9D5D00'; TextSuccessOnSurface = '#0F7B0F'
  }
  Dark = @{
    BgSurface   = '#121212'; TextOnSurface   = '#E2E8F0'
    BgElevated  = '#1E1E1E'; TextOnElevated  = '#E2E8F0'; TextOnElevatedSubtle = '#B4BCC8'
    BgSecondary = '#2A2A2A'; TextOnSecondary = '#E2E8F0'
    BgMuted     = '#383838'; TextOnMuted     = '#E2E8F0'
    BgDisabled  = '#242424'; TextOnDisabled  = '#8A8A8A'
    BgDanger    = '#4A1E22'; TextOnDanger    = '#F8FAFC'
    BgDangerStrong = '#6B232A'; TextOnDangerStrong = '#F8FAFC'
    BgWarning   = '#4A3A0A'; TextOnWarning   = '#F8FAFC'
    BgSuccess   = '#1F3D1D'; TextOnSuccess   = '#F8FAFC'
    BgXq        = '#56501F'; TextOnXq        = '#F8FAFC'
    Border      = '#8A8A8A'; Divider         = '#333333'
    TextDangerOnSurface = '#FF9C8F'; TextWarningOnSurface = '#F2C661'; TextSuccessOnSurface = '#7FD17A'
  }
}
$ThemeName = 'Light'
if ($env:XQ55_THEME -eq 'dark') { $ThemeName = 'Dark' }
$Theme = @{ Dark = ($ThemeName -eq 'Dark') }
foreach ($k in $Palettes[$ThemeName].Keys) { $Theme[$k] = Hex $Palettes[$ThemeName][$k] }
# ألوان التمييز تُشتق من لون ويندوز، ولون نصها يُحسب آليا
if ($Theme.Dark) {
  $Theme.BgPrimary = Get-SafeFill (Mix $Theme.BgSecondary $Accent 0.30)
  $Theme.BgPrimarySelected = Get-SafeFill (Mix $Theme.BgElevated $Accent 0.35)
} else {
  $Theme.BgPrimary = Get-SafeFill (Mix $Theme.BgSecondary $Accent 0.16)
  $Theme.BgPrimarySelected = Get-SafeFill (Mix $Theme.BgElevated $Accent 0.22)
}
$Theme.TextOnPrimary = Get-ContrastText $Theme.BgPrimary
$Theme.TextOnPrimarySelected = Get-ContrastText $Theme.BgPrimarySelected
# خط التركيز بلون ويندوز، ويُعدَّل إن كان تباينه أقل من 3 إلى 1
$Theme.Focus = Get-ContrastSafe $Accent $Theme.TextOnSurface @($Theme.BgSurface, $Theme.BgElevated, $Theme.BgSecondary)
# التباين العالي في ويندوز: ألوان النظام التي اختارها المستخدم تحل محل كل الألوان، ومعها نصها المقابل فقط
# كل تصنيف وحالة لها نص مكتوب، فلا يضيع معناها بغياب لونها
function Get-SystemPalette {
  # للاختبار فقط: ألوان ثيم Aquatic دون تغيير إعدادات ويندوز
  if ($env:XQ55_CONTRAST) { return @{ Window = (Hex '#202020'); WindowText = (Hex '#FFFFFF'); Highlight = (Hex '#8EE3F0'); HighlightText = (Hex '#263B50'); GrayText = (Hex '#A6A6A6') } }
  if (-not [System.Windows.Forms.SystemInformation]::HighContrast) { return $null }
  $r = @{}
  foreach ($k in @('Window', 'WindowText', 'Highlight', 'HighlightText', 'GrayText')) { $r[$k] = [System.Drawing.Color]::FromArgb([System.Drawing.SystemColors]::$k.ToArgb()) }
  return $r
}
# وصف الوضع الحالي، فارغ إن كان التباين العالي متوقفا، ويتغير إن اختار المستخدم ثيما آخر منه
function Get-ContrastKey {
  $p = Get-SystemPalette
  if (-not $p) { return '' }
  return (@('Window', 'WindowText', 'Highlight', 'HighlightText', 'GrayText' | ForEach-Object { $p[$_].ToArgb() }) -join ',')
}
function Set-ContrastTheme($T, $P) {
  foreach ($k in @($T.Keys)) {
    if ($k -eq 'Dark') { continue }
    if ($k -like 'Bg*') { $T[$k] = $P.Window } else { $T[$k] = $P.WindowText }
  }
  $T.TextOnDisabled = $P.GrayText; $T.Focus = $P.Highlight
  $T.BgPrimarySelected = $P.Highlight; $T.TextOnPrimarySelected = $P.HighlightText
  $T.Dark = $false
}
$script:ContrastKey = Get-ContrastKey
$HighContrast = [bool]$script:ContrastKey
if ($HighContrast) { Set-ContrastTheme $Theme (Get-SystemPalette) }
# كل خلفية مع نصها، ليُرسم النص دائما بلون خلفيته
$script:OnColor = @{}
foreach ($p in @('Surface', 'Elevated', 'Secondary', 'Muted', 'Disabled', 'Danger', 'DangerStrong', 'Warning', 'Success', 'Xq', 'Primary', 'PrimarySelected')) {
  # في التباين العالي تتساوى الخلفيات، ولون النص الباهت لا يصير لونا لكل نص
  if ($HighContrast -and $p -eq 'Disabled') { continue }
  $script:OnColor[$Theme["Bg$p"].ToArgb()] = $Theme["TextOn$p"]
}
function Get-OnColor($bg) {
  $k = $bg.ToArgb()
  if ($script:OnColor.ContainsKey($k)) { return $script:OnColor[$k] }
  return (Get-ContrastText $bg)
}
# خلفية خلية في جدول مع نصها، في الحالتين العادية والمحددة
function Set-CellFill($style, $bg, [bool]$Selection = $true) {
  $style.BackColor = $bg; $style.ForeColor = (Get-OnColor $bg)
  if ($Selection) { $style.SelectionBackColor = $bg; $style.SelectionForeColor = (Get-OnColor $bg) }
}
# لون الضغط والمرور على الأزرار: يقترب من لون النص، فيغمق في الفاتح ويفتح في الداكن
function Get-PressFill($fill, [double]$t) {
  # في التباين العالي لا تُمزج ألوان النظام، والمرور يظهر بالإطار
  if ($HighContrast) { return $fill }
  $fg = Get-OnColor $fill
  $r = Mix $fill $fg $t
  while ((Get-Contrast $fg $r) -lt 4.5 -and $t -gt 0) { $t -= 0.01; $r = Mix $fill $fg ([math]::Max(0, $t)) }
  return $r
}
# ألوان الجدول: الخلايا والرأس على السطح المرتفع، والصف المحدد بلون التمييز مع نصه
function Set-GridColors($g, [bool]$ShowSelection = $true) {
  $g.BackgroundColor = $Theme.BgElevated; $g.GridColor = $Theme.Divider
  Set-CellFill $g.DefaultCellStyle $Theme.BgElevated
  if ($ShowSelection) { $g.DefaultCellStyle.SelectionBackColor = $Theme.BgPrimarySelected; $g.DefaultCellStyle.SelectionForeColor = $Theme.TextOnPrimarySelected }
  Set-CellFill $g.ColumnHeadersDefaultCellStyle $Theme.BgElevated
}
# لون نص الخلية عند رسمها يدويا: نص الخلفية المحددة أو العادية
function Get-CellText($e) {
  if (($e.State -band [System.Windows.Forms.DataGridViewElementStates]::Selected) -ne 0) { return $e.CellStyle.SelectionForeColor }
  return $e.CellStyle.ForeColor
}
# مساعد صغير مبني مسبقا: دقة الشاشة ودمج شريط العنوان، يُحمَّل دون أي ترجمة عند التشغيل
$script:Native = $false
$nativeDll = Join-Path $PSScriptRoot 'native\XQ55.Native.dll'
$script:NativeError = ''
if (Test-Path $nativeDll) {
  try { if (-not ('XQ55Native' -as [type])) { Add-Type -Path $nativeDll }; $script:Native = $true }
  catch {
    $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }
    $script:NativeError = $ex.Message
  }
} else { $script:NativeError = 'الملف غير موجود' }
# ---------- هوية البرنامج في شريط المهام ----------
# بدونها يعد ويندوز البرنامج جزءا من PowerShell ويعرض أيقونته. لا تعتمد على ملف المساعد، وتُضبط قبل أي نافذة
$TaskbarId = 'XQ55.ADBManager'
$script:Taskbar = $null; $script:PropStoreType = $null; $script:TaskbarError = ''
function New-TaskbarTypes {
  try {
    $an = New-Object System.Reflection.AssemblyName('XQ55Taskbar')
    $ab = [AppDomain]::CurrentDomain.DefineDynamicAssembly($an, [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
    $mb = $ab.DefineDynamicModule('XQ55Taskbar')
    $tb = $mb.DefineType('XQ55Taskbar', 'Public,Class')
    $m = $tb.DefinePInvokeMethod('SetCurrentProcessExplicitAppUserModelID', 'shell32.dll', 'Public,Static,PinvokeImpl', 'Standard', [int], [Type[]]@([string]), 'Winapi', 'Unicode')
    $m.SetImplementationFlags('PreserveSig')
    $m = $tb.DefinePInvokeMethod('SHGetPropertyStoreForWindow', 'shell32.dll', 'Public,Static,PinvokeImpl', 'Standard', [int], [Type[]]@([IntPtr], [Guid].MakeByRefType(), [IntPtr].MakeByRefType()), 'Winapi', 'Unicode')
    $m.SetImplementationFlags('PreserveSig')
    $script:Taskbar = $tb.CreateType()
    # واجهة IPropertyStore في ويندوز، بترتيب دوالها نفسه
    $ib = $mb.DefineType('IXQ55PropertyStore', 'Public, Interface, Abstract, Import')
    $ib.SetCustomAttribute((New-Object System.Reflection.Emit.CustomAttributeBuilder([Runtime.InteropServices.GuidAttribute].GetConstructor([Type[]]@([string])), [object[]]@('886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99'))))
    $ib.SetCustomAttribute((New-Object System.Reflection.Emit.CustomAttributeBuilder([Runtime.InteropServices.InterfaceTypeAttribute].GetConstructor([Type[]]@([Runtime.InteropServices.ComInterfaceType])), [object[]]@([Runtime.InteropServices.ComInterfaceType]::InterfaceIsIUnknown))))
    foreach ($def in @(@('GetCount', @([IntPtr])), @('GetAt', @([int], [IntPtr])), @('GetValue', @([IntPtr], [IntPtr])), @('SetValue', @([IntPtr], [IntPtr])), @('Commit', @()))) {
      $im = $ib.DefineMethod($def[0], 'Public, Abstract, Virtual, HideBySig, NewSlot', [int], [Type[]]$def[1])
      $im.SetImplementationFlags('PreserveSig')
    }
    $script:PropStoreType = $ib.CreateType()
  } catch { $script:TaskbarError = $_.Exception.Message }
}
function Set-TaskbarId([string]$Id) {
  if (-not $script:Taskbar) { return $false }
  return ($script:Taskbar::SetCurrentProcessExplicitAppUserModelID($Id) -eq 0)
}
# خصائص النافذة: أمر فتح البرنامج واسمه وأيقونته، حتى يفتح البرنامج نفسه إن ثُبّت على شريط المهام لا PowerShell
# الهوية تُكتب آخرا لأن شريط المهام يقرأ البقية عند كتابتها. ومع Clear تُزال قبل إغلاق النافذة كما يطلب ويندوز
function Set-WindowAppProps([IntPtr]$Hwnd, [string]$Command, [string]$Icon, [switch]$Clear) {
  if (-not $script:PropStoreType) { return $false }
  $M = [Runtime.InteropServices.Marshal]
  $ptr = [IntPtr]::Zero; $store = $null; $mem = @(); $ok = $true
  try {
    $iid = [Guid]'886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99'
    if ($script:Taskbar::SHGetPropertyStoreForWindow($Hwnd, [ref]$iid, [ref]$ptr) -ne 0 -or $ptr -eq [IntPtr]::Zero) { return $false }
    $store = $M::GetTypedObjectForIUnknown($ptr, $script:PropStoreType)
    $fmt = ([Guid]'9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3').ToByteArray()
    foreach ($p in @(@(2, $Command), @(3, $Icon), @(4, $AppName), @(5, $TaskbarId))) {
      $key = $M::AllocHGlobal(20); $mem += $key
      $M::Copy($fmt, 0, $key, 16); $M::WriteInt32($key, 16, [int]$p[0])
      # قيمة PROPVARIANT: النوع 31 نص، والصفر قيمة فارغة تزيل الخاصية
      $pv = $M::AllocHGlobal(24); $mem += $pv
      $M::Copy((New-Object byte[] 24), 0, $pv, 24)
      $str = [IntPtr]::Zero
      if (-not $Clear) { $str = $M::StringToCoTaskMemUni([string]$p[1]); $M::WriteInt16($pv, 0, [int16]31); $M::WriteIntPtr($pv, 8, $str) }
      try { if ($script:PropStoreType.GetMethod('SetValue').Invoke($store, [object[]]@($key, $pv)) -ne 0) { $ok = $false } }
      finally { if ($str -ne [IntPtr]::Zero) { $M::FreeCoTaskMem($str) } }
    }
    if (-not $Clear) { [void]$script:PropStoreType.GetMethod('Commit').Invoke($store, [object[]]@()) }
    return $ok
  } catch { $script:TaskbarError = $_.Exception.Message; return $false }
  finally {
    foreach ($x in $mem) { $M::FreeHGlobal($x) }
    if ($store) { [void]$M::ReleaseComObject($store) }
    if ($ptr -ne [IntPtr]::Zero) { [void]$M::Release($ptr) }
  }
}
New-TaskbarTypes
[void](Set-TaskbarId $TaskbarId)
# ---------- دقة الشاشة ----------
# البرنامج يرسم نفسه بدقة الشاشة الحقيقية بدل أن يمدّه ويندوز فيصبح ضبابيا عند تكبير 125% و150% وما فوق
if ($script:Native) { try { [void][XQ55Native]::EnableDpiAwareness() } catch { } }
# نافذة الأوامر التي فتحها ملف التشغيل تُخفى هنا، بدل تشغيل PowerShell مخفيا من البداية
if ($script:Native) { try { [XQ55Native]::HideConsole() } catch { } }
# $Dpi دقة الشاشة، و$Zoom المقاس الذي يختاره المستخدم، و$Scale حاصل ضربهما
$Dpi = 1.0; $Zoom = 1.0
try { $gd = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Dpi = $gd.DpiX / 96.0; $gd.Dispose() } catch { }
if ($env:XQ55_SCALE) { $Dpi = [double]$env:XQ55_SCALE }
$Dpi = [math]::Max(1.0, [math]::Min(3.0, $Dpi)); $Scale = $Dpi
# كل المقاسات مكتوبة لدقة 100% وتُضرب في المعامل
function S([double]$v) { return [int][math]::Round($v * $Scale) }
# مقاس النافذة نفسها يتبع دقة الشاشة وحدها، فلا تكبر عن الشاشة إن كبّر المستخدم ما بداخلها
function SD([double]$v) { return [int][math]::Round($v * $Dpi) }
$ZoomLevels = [ordered]@{ hd = 0.9; fhd = 1.0; qhd = 1.15; '4k' = 1.3 }
# للاختبار فقط: XQ55_WA يحاكي مساحة عمل شاشة أخرى، مثل FHD بتكبير 150%
function Get-ScreenArea([switch]$Full) {
  if ($env:XQ55_WA -match '^(\d+)x(\d+)$') { return (New-Object System.Drawing.Rectangle(0, 0, [int]$Matches[1], [int]$Matches[2])) }
  $sc = [System.Windows.Forms.Screen]::PrimaryScreen
  if ($form -and $form.IsHandleCreated) { $sc = [System.Windows.Forms.Screen]::FromControl($form) }
  if ($Full) { return $sc.Bounds }
  return $sc.WorkingArea
}
# فئة الشاشة من عرضها بعد قسمته على تكبير ويندوز
function Get-ScreenClass([double]$Width) {
  if ($Width -lt 1600) { return 'hd' }
  if ($Width -lt 2200) { return 'fhd' }
  if ($Width -lt 3000) { return 'qhd' }
  return '4k'
}
# القيمة المحفوظة: auto أو فئة شاشة أو نسبة من 80 إلى 200، وما عداها يعد تلقائيا
function ConvertTo-ZoomValue($Value) {
  $n = 0
  if ($ZoomLevels.Contains([string]$Value)) { return [string]$Value }
  if ([int]::TryParse([string]$Value, [ref]$n) -and $n -ge 80 -and $n -le 200) { return $n }
  return 'auto'
}
function Get-Zoom($Value, [double]$Width) {
  if ($Value -is [int]) { return $Value / 100.0 }
  if ($ZoomLevels.Contains([string]$Value)) { return $ZoomLevels[[string]$Value] }
  # التلقائي لا ينزل عن 100%، فلا يصغر النص عما اختاره المستخدم في ويندوز
  return [math]::Max(1.0, $ZoomLevels[(Get-ScreenClass $Width)])
}
# شعار البرنامج بجانب الأزرار، يُحسب مقاسه بعد معرفة المعامل
$LogoPath = Join-Path $PSScriptRoot 'assets\xq55-adb.ico'
$AppIcon = $null
$LogoImage = $null
if (Test-Path $LogoPath) { try { $AppIcon = New-Object System.Drawing.Icon($LogoPath) } catch { } }
function New-LogoImage {
  try {
    $png = Join-Path $PSScriptRoot 'assets\xq55-32.png'
    $png256 = Join-Path $PSScriptRoot 'assets\xq55-256.png'
    $ls = S 32
    if ($ls -ne 32 -and (Test-Path $png256)) { $png = $png256 }
    if (-not (Test-Path $png)) { return $null }
    $ms = New-Object IO.MemoryStream(,[IO.File]::ReadAllBytes($png))
    $tmp = [System.Drawing.Image]::FromStream($ms)
    $img = New-Object System.Drawing.Bitmap($ls, $ls)
    $lg = [System.Drawing.Graphics]::FromImage($img)
    $lg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $lg.DrawImage($tmp, 0, 0, $ls, $ls); $lg.Dispose()
    $tmp.Dispose(); $ms.Dispose()
    return $img
  } catch { return $null }
}

# ما يتغير مع المعامل: الاستدارة والخطوط والأيقونات
$Px = [System.Drawing.GraphicsUnit]::Pixel
function Set-ScaleValues {
  # استدارة ويندوز 11: 4 للبطاقات والأزرار والحقول، و8 للنوافذ والقوائم المنبثقة ويرسمها ويندوز نفسه
  $script:RadiusCard = S 4; $script:RadiusControl = S 4
  # الخطوط بسلم ثابت: 12 للتسميات الثانوية و14 للنص الأساسي. القديمة لا يُتخلص منها هنا، فقد تكون قائمة مفتوحة تستعملها
  $reg = [System.Drawing.FontStyle]::Regular
  $script:UiFont      = New-Object System.Drawing.Font('Segoe UI', (14 * $Scale), $reg, $Px)
  $script:CaptionFont = New-Object System.Drawing.Font('Segoe UI', (12 * $Scale), $reg, $Px)
  $script:StrongFont  = New-Object System.Drawing.Font('Segoe UI Semibold', (14 * $Scale), $reg, $Px)
  $script:MonoFont    = New-Object System.Drawing.Font('Consolas', (14 * $Scale), $reg, $Px)
  $script:TipFont = $script:UiFont
  $script:IconCache = @{}
  $script:LogoImage = New-LogoImage
}
# نافذة فرعية لا تتسع لها الشاشة بالمقاس المختار تُعرض بأكبر مقاس يتسع، فلا يخرج منها زر عن الشاشة
$script:InFit = $false
function Get-FitScale([int]$Width, [int]$Height) {
  $a = Get-ScreenArea
  return [math]::Min($Scale, [math]::Min(($a.Width - (SD 20)) / $Width, ($a.Height - (SD 48)) / $Height))
}
function Test-Fit([int]$Width, [int]$Height) { return ((Get-FitScale $Width $Height) -ge $Scale - 0.001) }
function Invoke-Fit([int]$FitW, [int]$FitH, [scriptblock]$FitBlock) {
  $fitOld = $script:Scale; $fitIn = $script:InFit
  $script:Scale = Get-FitScale $FitW $FitH; $script:InFit = $true
  Set-ScaleValues
  try { & $FitBlock }
  finally { $script:Scale = $fitOld; $script:InFit = $fitIn; Set-ScaleValues; if (-not $fitIn -and $form) { Do-Layout; $form.Invalidate($true) } }
}

function Set-TitleBar($frm) {
  # في التباين العالي يلون ويندوز شريط العنوان بنفسه
  if (-not $script:Native -or $HighContrast) { return }
  $rgb = { param($c) ([int]$c.R * 65536) + ([int]$c.G * 256) + [int]$c.B }
  [void][XQ55Native]::StyleTitleBar($frm.Handle, (& $rgb $Theme.BgSurface), (& $rgb $Theme.TextOnSurface), (& $rgb $Theme.Divider))
}

$script:Adb = $null
$script:Serial = $null
$script:SerialState = $null
$script:Sdk = 0
$script:Maker = ''
# مفتاح الجهاز للنسخ الاحتياطية وسجل العمليات: رقم الجهاز نفسه، فلا يتغير مع منفذ الاتصال اللاسلكي
$script:DeviceKey = ''
$script:Serials = @()

# ---------- أدوات عامة ----------
# أيقونة الحالة: دائرة بلون الحالة وعلامة داخلها، واسمها لقارئ الشاشة
function New-StatusIcon([string]$Kind) {
  $p = New-Object System.Windows.Forms.Panel
  $p.Size = New-Object System.Drawing.Size((S 24), (S 24))
  $p.AccessibleRole = 'Graphic'
  $t = @{ Sign = 'i'; Color = $Theme.Focus }; $p.AccessibleName = 'معلومة'
  if ($Kind -eq 'Warning') { $t = @{ Sign = '!'; Color = $Theme.TextWarningOnSurface }; $p.AccessibleName = 'تنبيه' }
  elseif ($Kind -eq 'Error') { $t = @{ Sign = '!'; Color = $Theme.TextDangerOnSurface }; $p.AccessibleName = 'خطر أو خطأ' }
  elseif ($Kind -eq 'Success') { $t = @{ Sign = 'v'; Color = $Theme.TextSuccessOnSurface }; $p.AccessibleName = 'سليم' }
  elseif ($Kind -eq 'Question') { $t = @{ Sign = '?'; Color = $Theme.Focus }; $p.AccessibleName = 'سؤال' }
  $p.Tag = $t
  $p.Add_Paint({
    param($s, $e)
    $g = $e.Graphics; $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $on = Get-ContrastText $s.Tag.Color; $w = $s.Width
    $br = New-Object System.Drawing.SolidBrush($s.Tag.Color); $g.FillEllipse($br, 1, 1, ($w - 3), ($w - 3)); $br.Dispose()
    if ($s.Tag.Sign -eq 'v') {
      $pen = New-Object System.Drawing.Pen($on, [single]($w / 12))
      $g.DrawLines($pen, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(($w * 0.29), ($w * 0.50))), (New-Object System.Drawing.PointF(($w * 0.43), ($w * 0.64))), (New-Object System.Drawing.PointF(($w * 0.69), ($w * 0.36)))))
      $pen.Dispose()
    } else { [System.Windows.Forms.TextRenderer]::DrawText($g, $s.Tag.Sign, $StrongFont, $s.ClientRectangle, $on, ($TF::HorizontalCenter -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::NoPadding)) }
  })
  return $p
}
# النص الأطول من الشاشة يُختصر من وسطه ويبقى كاملا في السجل، فلا يصغر الخط عن 12 بمقاس 100%
function Limit-AskText([string]$Text) {
  $low = [math]::Min($Scale, 0.86 * $Dpi)
  $room = ((Get-ScreenArea).Height - (SD 48)) / $low - 136
  $max = [math]::Max(8, [int][math]::Floor($room / ((Get-LineHeight $UiFont) / $Scale)))
  $lines = Get-WrappedLines $Text $UiFont (S 464)
  if ($lines.Count -le $max) { return $Text }
  Write-Log 'النص الكامل للرسالة:'
  foreach ($ln in ($Text -split "`r?`n")) { if ($ln.Trim()) { Add-LogLine $ln } }
  return ((@($lines | Select-Object -First ($max - 4)) + '...' + @($lines | Select-Object -Last 3)) -join "`r`n")
}
# رد adb قد يكون سجل خطأ طويلا، فتكفي أسطره الأولى والباقي في السجل
function Get-ShortReply([string]$Text) {
  $l = @(($Text -split "`r?`n") | Where-Object { $_.Trim() } | ForEach-Object { $t = $_.Trim(); if ($t.Length -gt 200) { $t.Substring(0, 200) + '...' } else { $t } })
  if ($l.Count -le 3) { return ($l -join "`r`n") }
  return ((@($l | Select-Object -First 3) -join "`r`n") + "`r`n`r`n" + 'التفاصيل كاملة في السجل.')
}
# نافذة السؤال والرسالة: الزر يحمل الفعل نفسه، وهو أولا من جهة القراءة ثم الإلغاء. والتركيز على الإلغاء، فلا ينفذ مفتاح Enter فعلا لم يُقصد
# تعيد Yes أو No، أو نصا فارغا إن أُغلقت دون اختيار
function Show-Ask([string]$Text, [string]$Kind, [string]$Yes, [string]$No, [bool]$Danger, [string]$Shot = '') {
  if (-not $script:InAsk) { $Text = Limit-AskText $Text }
  $tw = [math]::Min((S 464), [math]::Max((S 236), (Measure-Text $Text $UiFont (S 464)).Width + (S 4)))
  $bMin = [math]::Max((Get-TextW $No $UiFont), (Get-TextW $Yes $UiFont)) + (S 24)
  $W = [math]::Min((S 500), [math]::Max($tw + (S 36), 2 * $bMin + (S 8))); $tw = $W - (S 36)
  $th = [math]::Max((S 24), (Measure-Text $Text $UiFont $tw).Height + (S 4))
  $bh = (S 32); if ($Danger) { $bh = (S 40) }
  $H = $th + $bh + (S 72)
  $fw = [int][math]::Ceiling(($W + (S 48)) / $Scale); $fh = [int][math]::Ceiling($H / $Scale) + 12  # هامش لتقريب ارتفاع الخط عند التصغير
  if (-not $script:InAsk -and -not (Test-Fit $fw $fh)) {
    $script:InAsk = $true
    try { return (Invoke-Fit $fw $fh { Show-Ask $Text $Kind $Yes $No $Danger $Shot }) } finally { $script:InAsk = $false }
  }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = $AppName; $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
  $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.ShowInTaskbar = $false
  if ($AppIcon) { $f.Icon = $AppIcon }
  $f.ClientSize = New-Object System.Drawing.Size(($W + (S 48)), $H)
  $x = (S 24); $y = (S 24)
  $ic = New-StatusIcon $Kind; $ic.Location = New-Object System.Drawing.Point(($x + $W - (S 24)), $y)
  $lb = New-RtlLabel $Text; $lb.Dock = 'None'; $lb.SetBounds($x, ($y + (S 2)), $tw, $th)
  $half = [int](($W - (S 8)) / 2); $yb = $y + $th + (S 24)
  $bNo = New-Btn $No $Theme.BgSecondary; $bNo.DialogResult = 'No'; $bNo.AccessibleDescription = $Text
  $bNo.SetBounds($x, $yb, $half, $bh)
  $f.Controls.AddRange(@($lb, $ic))
  if ($Yes) {
    $fill = $Theme.BgPrimary; if ($Danger) { $fill = $Theme.BgDanger }
    $bYes = New-Btn $Yes $fill; $bYes.DialogResult = 'Yes'
    $bYes.SetBounds(($x + $W - $half), $yb, $half, $bh)
    $f.Controls.Add($bYes)
  }
  $f.Controls.Add($bNo)
  Flip-Controls $f.Controls $f.ClientSize.Width
  # Escape يغلق دون اختيار، وCtrl+C ينسخ النص كما في رسائل ويندوز
  $f.KeyPreview = $true
  $f.Add_KeyDown({
    param($s, $e)
    if ($e.KeyCode -eq 'Escape') { $e.Handled = $true; $s.DialogResult = 'Cancel' }
    elseif ($e.Control -and $e.KeyCode -eq 'C') { $e.Handled = $true; Safe { [System.Windows.Forms.Clipboard]::SetText($Text) } }
  })
  if (-not $Shot) {
    if ($Kind -eq 'Warning') { [System.Media.SystemSounds]::Exclamation.Play() } elseif ($Kind -eq 'Error') { [System.Media.SystemSounds]::Hand.Play() }
  }
  $f.Add_Shown({
    Set-TitleBar $this; $this.Activate(); [void]$bNo.Focus()
    if ($Shot) {
      Save-Shot $this $Shot
      $bad = @()
      # الصورة من الشاشة، فإن غطت نافذة أخرى السؤال ظهر ذلك في لون خلفيته
      $im = New-Object System.Drawing.Bitmap($Shot); $pt = $this.PointToScreen((New-Object System.Drawing.Point(6, ($this.ClientSize.Height - 6))))
      $px = $im.GetPixel(($pt.X - $this.Left), ($pt.Y - $this.Top)); $im.Dispose()
      if ($px.ToArgb() -ne $this.BackColor.ToArgb()) { $bad += "another window covers it [$px]" }
      $ar = Get-ScreenArea
      if ($UiFont.Size / $Dpi -lt 11.99) { $bad += "font $($UiFont.Size / $Dpi)" }
      if ($this.Height -gt $ar.Height -or $this.Width -gt $ar.Width -or $bNo.Bottom -gt $this.ClientSize.Height) { $bad += "larger than the screen $($this.Size)" }
      if ($this.ActiveControl -ne $bNo -or $this.AcceptButton) { $bad += 'the focus is not on the safe button' }
      $cw = $this.ClientSize.Width / $Scale; if ($cw -lt 319 -or $cw -gt 549) { $bad += "width $cw" }
      foreach ($b in @($this.Controls | Where-Object { $_ -is [System.Windows.Forms.Button] })) { if ((Get-TextW $b.Text $b.Font) -gt $b.Width) { $bad += "text wider [$($b.Text)]" } }
      Add-Content ($env:XQ55_PREVIEW -replace '\.png$', '_layout.txt') "$([IO.Path]::GetFileName($Shot)) question faults $($bad.Count) $($bad -join '; ')" -Encoding UTF8
      $this.DialogResult = 'Cancel'
    }
  })
  $own = [System.Windows.Forms.Form]::ActiveForm
  if (-not $own -and $form -and $form.Visible) { $own = $form }
  if ($own) { $f.StartPosition = 'CenterParent'; $r = $f.ShowDialog($own) } else { $f.StartPosition = 'CenterScreen'; $r = $f.ShowDialog() }
  $f.Dispose()
  if ($r -eq 'Yes') { return 'Yes' }
  if ($r -eq 'No') { return 'No' }
  return ''
}
function Show-Info([string]$Text, [string]$Icon = 'Information') { [void](Show-Ask $Text $Icon '' 'إغلاق' $false) }
# $script:AskClosed: أُغلقت النافذة دون اختيار، وذلك لمن يفرق بين لا والإلغاء
function Ask-YesNo([string]$Text, [string]$Yes, [string]$No = 'إلغاء', [switch]$Danger) {
  $kind = 'Question'; if ($Danger) { $kind = 'Warning' }
  $r = Show-Ask $Text $kind $Yes $No ([bool]$Danger)
  $script:AskClosed = ($r -eq '')
  return ($r -eq 'Yes')
}
# هامش النوافذ المنبثقة 24 من كل جهة
function Add-DialogMargin($f) {
  foreach ($c in @($f.Controls)) { $c.Location = New-Object System.Drawing.Point(($c.Left + (S 8)), ($c.Top + (S 12))) }
  $f.ClientSize = New-Object System.Drawing.Size(($f.ClientSize.Width + (S 16)), ($f.ClientSize.Height + (S 20)))
}
# كل سطر في السجل محاذى لليسار، والسطر العربي يبقى اتجاه قراءته من اليمين
$script:LogPending = New-Object System.Collections.Generic.List[string]
$script:LogParas = New-Object System.Collections.Generic.List[string]
function Add-LogLine([string]$Line) {
  # قبل أن يُنشأ مربع السجل تُحفظ الأسطر وتظهر عند إنشائه، حتى لا يضيع أي سطر
  if (-not $logBox.IsHandleCreated) { $script:LogPending.Add($Line); return }
  $ar = $Rtl -and $ArabicRx.IsMatch($Line)
  # علامة اتجاه بعد النقطتين في السطر العربي، حتى تبقى بجانب الكلمة العربية ولا تقفز بعد اسم الحزمة الإنجليزي
  if ($ar) { $Line = [regex]::Replace($Line, '([:؛،])(\s)', ('$1' + [char]0x200F + '$2')) }
  # كل سطر فقرة باتجاهها بصيغة RTF، ويُبنى السجل كاملا في كل مرة فيبقى كل سطر في مكانه
  # هذا لا يحتاج ملف المساعد الذي قد يمنعه ويندوز
  $sb = New-Object System.Text.StringBuilder
  # كل الأسطر تبدأ من اليسار كما في نوافذ الأوامر، والعربي يبقى بقراءته من اليمين داخل سطره
  if ($ar) { [void]$sb.Append('\pard\rtlpar\ql ') } else { [void]$sb.Append('\pard\ltrpar\ql ') }
  foreach ($ch in $Line.ToCharArray()) {
    $c = [int]$ch
    if ($ch -eq '\' -or $ch -eq '{' -or $ch -eq '}') { [void]$sb.Append('\').Append($ch) }
    elseif ($c -lt 128) { [void]$sb.Append($ch) }
    else { $n = $c; if ($n -gt 32767) { $n -= 65536 }; [void]$sb.Append('\u').Append($n).Append('?') }
  }
  $script:LogParas.Add($sb.ToString())
  while ($script:LogParas.Count -gt 800) { $script:LogParas.RemoveAt(0) }
  Show-LogText
}
function Show-LogText {
  $fs = [int][math]::Round($logBox.Font.SizeInPoints * 2)
  # لون النص من رموز التصميم صراحة، حتى لا يأخذ لون النظام الافتراضي
  $lc = $logBox.ForeColor
  $ct = '{\colortbl;\red' + $lc.R + '\green' + $lc.G + '\blue' + $lc.B + ';}'
  # الفقرة الأخيرة تُختم أيضا، وإلا أخذت اتجاه السطر الذي قبلها وانقلب ترتيب كلماتها
  $logBox.Rtf = '{\rtf1\ansi\deff0{\fonttbl{\f0 ' + $logBox.Font.Name + ';}}' + $ct + '\f0\cf1\fs' + $fs + ' ' + ($script:LogParas -join '\par ') + '\par}'
  Show-LogEnd
}
# يظهر آخر السجل، وإن كان السجل كله يتسع يبقى أوله ظاهرا
function Show-LogEnd {
  $logBox.Select(0, 0); $logBox.ScrollToCaret()
  $logBox.Select($logBox.TextLength, 0); $logBox.ScrollToCaret()
}
function Write-Log([string]$Text) {
  $stamp = (Get-Date).ToString('HH:mm:ss')
  $first = $true
  foreach ($ln in ([string]$Text -split "`r?`n")) {
    # الوقت في أول السطر من جهة بدايته: يمين العربي ويسار الإنجليزي
    if ($first) { Add-LogLine "[$stamp] $ln"; $first = $false } else { Add-LogLine $ln }
  }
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

# ملفات ADB التي يحتاجها البرنامج، ولا يُفك من ملف Google غيرها
$ToolsUrl = 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip'
$ToolsFiles = @('adb.exe', 'AdbWinApi.dll', 'AdbWinUsbApi.dll', 'NOTICE.txt', 'source.properties')
$ToolsMaxZip = 60MB; $ToolsMaxFile = 40MB

# تنسخ من مجرى إلى ملف جديد وتتوقف إن تجاوز الحد، وتبقى النافذة متجاوبة
function Copy-Limited($From, [string]$To, [long]$Max) {
  $out = New-Object IO.FileStream($To, [IO.FileMode]::CreateNew)
  try {
    $buf = New-Object byte[] 131072; $sum = [long]0
    while (($n = $From.Read($buf, 0, $buf.Length)) -gt 0) {
      $sum += $n
      if ($sum -gt $Max) { throw 'حجم الملف أكبر من المتوقع.' }
      $out.Write($buf, 0, $n)
      [System.Windows.Forms.Application]::DoEvents()
      if ($script:Closing -or $script:OpCancel) { throw 'أوقف التنزيل قبل اكتماله.' }
    }
  } finally { $out.Dispose() }
}
function Get-ToolsZip([string]$Url, [string]$To, [long]$Max) {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  $rq = [Net.HttpWebRequest]::Create($Url)
  $rq.AllowAutoRedirect = $false; $rq.Timeout = 30000; $rq.ReadWriteTimeout = 30000
  $rs = $rq.GetResponse()
  try {
    if ([int]$rs.StatusCode -ne 200) { throw 'لم يرسل موقع Google الملف.' }
    if ($rs.ContentLength -gt $Max) { throw 'حجم الملف أكبر من المتوقع.' }
    $in = $rs.GetResponseStream()
    try { Copy-Limited $in $To $Max } finally { $in.Dispose() }
    if ($rs.ContentLength -ge 0 -and (Get-Item -LiteralPath $To).Length -ne $rs.ContentLength) { throw 'لم يكتمل تنزيل الملف.' }
  } finally { $rs.Close() }
}
# توقيع سليم من Google وحدها. لا تنشر Google بصمة ثابتة لهذا الملف، فالتوقيع هو الدليل
function Test-GoogleSigned([string]$Path) {
  $sig = Get-AuthenticodeSignature -LiteralPath $Path
  if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate) { return $false }
  return (@($sig.SignerCertificate.SubjectName.Format($true) -split "`r?`n" | ForEach-Object { $_.Trim() }) -ccontains 'O=Google LLC')
}
# تفك الملفات المطلوبة وحدها في مجلد مؤقت، وتفحص توقيعها، ثم تضعها. وإن فشل شيء عادت الملفات السابقة كما كانت
function Expand-Tools([string]$Zip, [string]$Work, [string]$Dest) {
  $new = Join-Path $Work 'new'; $old = Join-Path $Work 'old'
  [void][IO.Directory]::CreateDirectory($new); [void][IO.Directory]::CreateDirectory($old)
  $z = [IO.Compression.ZipFile]::OpenRead($Zip)
  try {
    foreach ($f in $ToolsFiles) {
      $e = @($z.Entries | Where-Object { $_.FullName -ceq "platform-tools/$f" })
      if ($e.Count -ne 1) { throw "ملف Google لا يحتوي $f" }
      $in = $e[0].Open()
      try { Copy-Limited $in (Join-Path $new $f) $ToolsMaxFile } finally { $in.Dispose() }
    }
  } finally { $z.Dispose() }
  foreach ($f in @($ToolsFiles | Where-Object { $_ -match '\.(exe|dll)$' })) {
    if (-not (Test-GoogleSigned (Join-Path $new $f))) { throw "تعذر التأكد من توقيع Google على الملف $f فلم يستعمله البرنامج." }
  }
  [void][IO.Directory]::CreateDirectory($Dest)
  $done = @()
  try {
    foreach ($f in $ToolsFiles) {
      $t = Join-Path $Dest $f
      if ([IO.File]::Exists($t)) { [IO.File]::Move($t, (Join-Path $old $f)) }
      $done += $f
      [IO.File]::Move((Join-Path $new $f), $t)
    }
  } catch {
    $why = $_
    foreach ($f in $done) {
      $t = Join-Path $Dest $f; $o = Join-Path $old $f
      if ([IO.File]::Exists($o)) { if ([IO.File]::Exists($t)) { [IO.File]::Delete($t) }; [IO.File]::Move($o, $t) }
      elseif ([IO.File]::Exists($t)) { [IO.File]::Delete($t) }
    }
    throw $why
  }
}
# مجلدات تنزيل سابق قُطع قبل اكتماله. ما بقيت فيه نسخة من ملف سابق لا يُحذف
function Remove-ToolsLeft([string]$Base) {
  foreach ($d in @(Get-ChildItem -LiteralPath $Base -Directory | Where-Object { $_.Name -cmatch '^tools-[0-9a-f]{32}$' })) {
    if (@(Get-ChildItem -LiteralPath (Join-Path $d.FullName 'old') -Force -ErrorAction SilentlyContinue).Count) { continue }
    Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction SilentlyContinue
  }
}
function Install-PlatformTools {
  Remove-ToolsLeft $PSScriptRoot
  # المجلد المؤقت بجانب البرنامج باسم عشوائي، فيكون النقل بعد الفحص على القرص نفسه
  $work = Join-Path $PSScriptRoot ('tools-' + [guid]::NewGuid().ToString('N'))
  [void][IO.Directory]::CreateDirectory($work)
  try {
    $zip = Join-Path $work 'tools.zip'
    Get-ToolsZip $ToolsUrl $zip $ToolsMaxZip
    Expand-Tools $zip $work (Join-Path $PSScriptRoot 'platform-tools')
  } finally {
    # إن تعذرت إعادة ملف سابق إلى مكانه يبقى المجلد المؤقت وفيه نسخته، وإلا حُذف
    $left = @(Get-ChildItem -LiteralPath (Join-Path $work 'old') -File -ErrorAction SilentlyContinue | Where-Object { -not [IO.File]::Exists((Join-Path $PSScriptRoot "platform-tools\$($_.Name)")) })
    if (-not $left.Count) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

# حالة العملية الجارية: طلب الإيقاف، وتوقف أمر قبل اكتماله، وعدم رد الجهاز
$script:OpCancel = $false; $script:OpCancelAt = $null
$script:OpAborted = $false; $script:OpHung = $false; $script:OpLost = $false; $script:Closing = $false
# الثواني التي يُنتظر فيها اكتمال أمر يغيّر الجهاز بعد طلب الإيقاف
$script:OpGrace = 10

# مهلة كل أمر بالثواني، وصفر يعني بلا مهلة. وNow يعني أن الأمر يُقطع فور طلب الإيقاف
# ما يغيّر تطبيقا لا يُقطع في منتصفه، بل يُكمل ثم تتوقف العملية
function Get-AdbKind([string]$Arguments) {
  if ($Arguments -match '^(pull|push|install|install-multiple)\s') { return @{ Limit = 0; Now = $true } }
  if ($Arguments -match '\bpm (uninstall|disable-user|enable|clear|grant|revoke)\b|install-existing|xq55\.Helper (uninstall|reinstall)|\bam force-stop\b|pm list packages --user 0 [A-Za-z]') { return @{ Limit = 180; Now = $false } }
  if ($Arguments -match 'xq55\.Helper (list|scan|icons)|\bdumpsys\b') { return @{ Limit = 300; Now = $true } }
  return @{ Limit = 60; Now = $true }
}
function New-StoppedResult([string]$Text, [string]$Out = '', [bool]$Started = $true) {
  return [pscustomobject]@{ Code = -1; Out = $Out; Err = $Text; Text = ("$Out $Text").Trim(); Killed = $Started }
}

function Invoke-Adb {
  param([string]$Arguments, [switch]$NoSerial, [int]$Limit = -1, [switch]$Raw)
  $kind = Get-AdbKind $Arguments
  if ($Raw) { $kind = @{ Limit = 0; Now = $true } }
  if ($Limit -ge 0) { $kind.Limit = $Limit }
  # بعد توقف أمر لا يُرسل ما بعده من أوامر العملية نفسها
  if ($script:Busy -and ($script:OpAborted -or ($script:OpCancel -and $kind.Now))) {
    $script:OpAborted = $true
    return (New-StoppedResult 'توقفت العملية قبل هذا الأمر.' '' $false)
  }
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $script:Adb
  if (-not $NoSerial -and $script:Serial) { $Arguments = "-s `"$($script:Serial)`" $Arguments" }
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
  $clock = [System.Diagnostics.Stopwatch]::StartNew(); $why = ''
  while (-not $p.HasExited) {
    [System.Windows.Forms.Application]::DoEvents()
    if ($script:Busy) { Update-OpBar }
    if ($kind.Limit -gt 0 -and $clock.Elapsed.TotalSeconds -gt $kind.Limit) { $why = 'limit' }
    elseif ($script:Busy -and $script:OpCancel) {
      if ($kind.Now) { $why = 'stop' }
      elseif (((Get-Date) - $script:OpCancelAt).TotalSeconds -gt $script:OpGrace) { $why = 'late' }
    }
    if ($why) { break }
    Start-Sleep -Milliseconds 30
  }
  if ($why -and -not $p.HasExited) {
    try { $p.Kill(); [void]$p.WaitForExit(2000) } catch { }
    if ($script:Busy) { $script:OpAborted = $true }
    $msg = 'أُوقف الأمر بطلبك.'
    if ($why -ne 'stop') { $script:OpHung = $true; $msg = 'لم يرد الجهاز في الوقت المتوقع، فأُوقف الأمر.' }
    # ما وصل من أمر المستخدم يُعرض له، أما أوامر البرنامج فلا يُبنى على ناتج ناقص
    $part = ''
    if ($Raw) { try { if ($o.Wait(2000)) { $part = $o.Result.TrimEnd() + "`r`n" } } catch { } }
    return (New-StoppedResult $msg $part)
  }
  $p.WaitForExit()
  $out = $o.Result; $err = $e.Result
  # رسائل adb تذكر رقم الجهاز، فلا يصل إلى السجل
  if (-not $Raw -and -not $NoSerial -and $script:Serial) { $err = $err.Replace("'$($script:Serial)'", '').Replace($script:Serial, '') }
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $out; Err = $err; Text = ("$out $err").Trim(); Killed = $false }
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
  $r = Invoke-Adb "push `"$($script:HelperLocal)`" $($script:HelperRemote)" -Limit 60
  if ($r.Code -ne 0) { Write-Log ('تعذّر نقل الأداة المساعدة إلى الجهاز: ' + $r.Text); return }
  $v = Invoke-Helper 'version'
  if ($v.Out -match 'XQ55HELPER') { $script:HelperReady = $true; Write-Log 'الأداة المساعدة تعمل على الجهاز.' }
  else { Write-Log ('الأداة المساعدة لم تعمل: ' + $v.Text) }
}

function Load-Icons {
  if (-not $script:HelperReady -or -not $script:ViewOpts.Icons) { return }
  if ($script:IconsFor -eq $script:Serial -and $script:Icons.Count -gt 0) { return }
  Set-Busy $true 'تحميل الأيقونات'
  Write-Log 'جارٍ تحميل الأيقونات...'
  $r = Invoke-Helper 'icons 40 /data/local/tmp/xq55icons'
  $dir = Join-Path $env:TEMP ('xq55icons_' + ($script:Serial -replace '[^A-Za-z0-9]', '_'))
  if (Test-Path $dir) { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $p = Invoke-Adb "pull /data/local/tmp/xq55icons `"$dir`""
  if ($script:OpAborted) { Set-Busy $false; Write-Log 'توقف تحميل الأيقونات، والقائمة تعمل بدونها.'; return }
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

$script:Busy = $false
function Set-Busy([bool]$Busy, [string]$Title = '') {
  if ($Busy) {
    $script:OpCancel = $false; $script:OpAborted = $false; $script:OpHung = $false; $script:OpLost = $false
    $script:OpTitle = $Title; $script:OpName = ''; $script:OpNow = 0; $script:OpTotal = 0
    $script:OpClock = [System.Diagnostics.Stopwatch]::StartNew(); $script:OpDrawn = -1000
  }
  $script:Busy = $Busy
  if (-not $Busy) { Hide-OpBar }
  $devicePanel.Enabled = -not $Busy
  $filterPanel.Enabled = -not $Busy
  $actionsTable.Enabled = -not $Busy
  $shellPanel.Enabled = -not $Busy
  $grid.Enabled = -not $Busy
  if ($Busy) { $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor }
  else { $form.Cursor = [System.Windows.Forms.Cursors]::Default }
}

# ---------- شريط التقدم وزر الإيقاف ----------
# يظهر مكان سطر الأوامر أثناء العملية، فلا يتحرك شيء في النافذة
$script:OpBar = $null
function Stop-Op {
  if (-not $script:Busy -or $script:OpCancel) { return }
  $script:OpCancelAt = Get-Date; $script:OpCancel = $true
  if ($script:OpBar) { $script:OpBar.Tag.Stop.Enabled = $false; $script:OpBar.Tag.Stop.Text = 'جارٍ الإيقاف' }
}
function Set-Progress([int]$Now, [int]$Total, [string]$Name = '') {
  $script:OpNow = $Now; $script:OpTotal = $Total; $script:OpName = $Name; $script:OpDrawn = -1000
  if ($Total -gt 1) { Update-OpBar -Force }
}
function Update-OpBar([switch]$Force) {
  $bar = $script:OpBar
  if (-not $bar) { return }
  $ms = $script:OpClock.ElapsedMilliseconds
  # العمليات القصيرة لا يظهر لها الشريط حتى لا يومض
  if (-not $bar.Visible -and -not $Force -and $ms -lt 700) { return }
  if (($ms - $script:OpDrawn) -lt 100) { return }
  $script:OpDrawn = $ms
  $t = $script:OpTitle; if (-not $t) { $t = 'جارٍ التنفيذ' }
  if ($script:OpTotal -gt 1) { $t += " $($script:OpNow) من $($script:OpTotal)" }
  else { $t += '   •   ' + $script:OpClock.Elapsed.ToString('m\:ss') }
  if ($script:OpName) { $t += "   •   $($script:OpName)" }
  if ($bar.Tag.Label.Text -ne $t) { $bar.Tag.Label.Text = $t; $bar.Tag.Track.AccessibleDescription = $t }
  if (-not $bar.Visible) {
    if ($bar.Tag.Follow) { $bar.Bounds = $bar.Tag.Follow.Bounds }
    $bar.Visible = $true; $bar.BringToFront()
  }
  $bar.Tag.Track.Invalidate()
}
function Hide-OpBar {
  $bar = $script:OpBar
  if (-not $bar) { return }
  $bar.Visible = $false
  $bar.Tag.Stop.Enabled = $true; $bar.Tag.Stop.Text = 'إيقاف'
}
function Show-Hung {
  if ($script:Closing) { return }
  Write-Log 'لم يرد جهازك في الوقت المتوقع، فتوقفت العملية.'
  Show-Info "لم يرد جهازك في الوقت المتوقع، فتوقفت العملية.`r`n`r`nأولا: افتح شاشة جهازك، ووافق على أي نافذة ظاهرة فيها.`r`nثانيا: افصل السلك وصله من جديد، أو أعد الاتصال اللاسلكي.`r`nثالثا: اضغط «تحديث الأجهزة»، ثم راجع حالة التطبيقات في القائمة." 'Warning'
}
# بعد فشل أمر: هل ما زال الجهاز متصلا؟ إن انقطع تتوقف العملية، فلا يُرسل بقية الأوامر إلى جهاز غير موجود
function Test-LinkLost {
  if ($script:OpAborted -or $script:OpCancel) { return $false }
  if ((Invoke-Adb 'get-state').Out.Trim() -eq 'device' -or $script:OpAborted) { return $false }
  $script:OpLost = $true; $script:OpAborted = $true
  return $true
}
function Show-Lost {
  if ($script:Closing) { return }
  Write-Log 'انقطع الاتصال بجهازك، فتوقفت العملية.'
  Show-Info "انقطع الاتصال بجهازك، فتوقفت العملية.`r`n`r`nأولا: صِل جهازك من جديد.`r`nثانيا: اضغط «تحديث الأجهزة»، ثم راجع حالة التطبيقات في القائمة." 'Warning'
}
# قبل تنفيذ عملية: الجهاز الذي يرد الآن هو الذي عُرضت تطبيقاته. فالعنوان نفسه قد ينتقل إلى جهاز آخر
function Test-SameDevice {
  Set-Busy $true 'التحقق من الجهاز'
  $r = Invoke-Adb 'shell "getprop ro.serialno; getprop ro.boot.serialno; echo XQEND"'
  $hung = $script:OpHung; $stop = $script:OpCancel
  Set-Busy $false
  if ($stop) { return $false }
  if ($hung) { Show-Hung; return $false }
  if ($r.Out -notmatch '(?m)^XQEND') { Show-Lost; return $false }
  $key = ''
  foreach ($k in ($r.Out -split "`r?`n")) {
    $k = $k.Trim() -replace '[^A-Za-z0-9._-]', '_'
    if ($k -eq 'XQEND') { break }
    if ($k -and $k -ne 'unknown') { $key = $k; break }
  }
  if ($script:DeviceKey -and $key -and $key -ne $script:DeviceKey) {
    $Table.Rows.Clear(); Render-Grid
    Write-Log 'الجهاز المتصل الآن غير الجهاز الذي عُرضت تطبيقاته، فلم يُنفّذ شيء.'
    Show-Info "الجهاز المتصل الآن غير الجهاز الذي عُرضت تطبيقاته، فلم يُنفّذ شيء.`r`n`r`nاضغط «تحديث الأجهزة» واختر الجهاز الذي تريده." 'Warning'
    return $false
  }
  return $true
}
# يكتب نتيجة العملية في السجل، ويعيد $true إن كان الجهاز يرد فتُقرأ القائمة من جديد
function Complete-Op([string]$Title, [int]$Ok, [int]$Fail, [int]$Total) {
  $left = $Total - $Ok - $Fail
  if ($script:OpCancel -or $script:OpAborted) {
    $who = ''; if ($script:OpCancel) { $who = ' بطلبك' }
    Write-Log "توقف «$Title»${who}: نجح $Ok، فشل $Fail، لم يُنفذ أو لم يكتمل $left."
  } else { Write-Log "انتهى «$Title»: نجح $Ok، فشل $Fail." }
  if ($script:OpHung) { Show-Hung; return $false }
  if ($script:OpLost) { Show-Lost; return $false }
  return $true
}

# ---------- اختصار سطح المكتب بشعار XQ55 ----------
# الاختصار يشغّل PowerShell الموقّع من مايكروسوفت، فلا يحجبه ويندوز كما يحجب ملفات exe غير الموقعة
$SettingsDir = Join-Path $env:APPDATA 'XQ55 ADB Manager'
# خيارات العرض: أيقونات التطبيقات وشرح التطبيق عند المرور، مفعلة افتراضيا
$OptionsFile = Join-Path $SettingsDir 'options.json'
$script:ViewOpts = @{ Icons = $true; Tips = $true; AutoUpdate = $true; Lang = 'ar'; Zoom = 'auto' }
if (-not $Rtl) { $script:ViewOpts.Lang = 'en' }
try {
  if (-not $env:XQ55_PREVIEW -and (Test-Path $OptionsFile)) {
    $o = Get-Content $OptionsFile -Raw | ConvertFrom-Json
    if ($null -ne $o.Icons) { $script:ViewOpts.Icons = [bool]$o.Icons }
    if ($null -ne $o.Tips) { $script:ViewOpts.Tips = [bool]$o.Tips }
    if ($null -ne $o.AutoUpdate) { $script:ViewOpts.AutoUpdate = [bool]$o.AutoUpdate }
    if ($null -ne $o.Zoom) { $script:ViewOpts.Zoom = ConvertTo-ZoomValue $o.Zoom }
  }
} catch { }
if ($env:XQ55_ZOOM) { $script:ViewOpts.Zoom = ConvertTo-ZoomValue $env:XQ55_ZOOM }
$Zoom = Get-Zoom $script:ViewOpts.Zoom ((Get-ScreenArea -Full).Width / $Dpi)
$Scale = $Dpi * $Zoom
Set-ScaleValues
function Save-ViewOpts {
  try {
    New-Item -ItemType Directory -Force $SettingsDir | Out-Null
    Set-Content $OptionsFile ([pscustomobject]$script:ViewOpts | ConvertTo-Json) -Encoding UTF8
  } catch { }
}
# الاختصار يشغل ملف البدء الصغير، فلا تبقى نافذة الأوامر ظاهرة
# نسخة متجر مايكروسوفت: المتجر يضع اختصار قائمة ابدأ ويتولى التحديثات
$script:StoreEdition = Test-Path (Join-Path $PSScriptRoot 'store.flag')
$StartScript = Join-Path $PSScriptRoot 'XQ55_Start.ps1'
if (-not (Test-Path $StartScript)) { $StartScript = $PSCommandPath }
function Get-ShortcutPath { return (Join-Path ([Environment]::GetFolderPath('Desktop')) 'XQ55 ADB Manager.lnk') }
function Set-Shortcut([string]$Path) {
  $ws = New-Object -ComObject WScript.Shell
  $sc = $ws.CreateShortcut($Path)
  # نافذة الأوامر الكلاسيكية يستطيع البرنامج إغلاقها، أما Windows Terminal في ويندوز 11 فتبقى نافذته ظاهرة
  $sc.TargetPath = $ConExe
  # PowerShell يخفي نافذة الأوامر بنفسه، فلا يعتمد الاختصار على ملف المساعد
  $sc.Arguments = "$PsExe -NoProfile -WindowStyle Hidden -ExecutionPolicy RemoteSigned -STA -File `"$StartScript`""
  $sc.WorkingDirectory = $PSScriptRoot
  $sc.IconLocation = "$LogoPath,0"
  # 7 يبدأ نافذة الأوامر مصغرة، فلا تظهر على الشاشة قبل أن يخفيها PowerShell
  $sc.WindowStyle = 7
  $sc.Description = 'XQ55 ADB Manager - XQ55.com'
  $sc.Save()
}
function Check-Shortcut {
  if ($script:StoreEdition) { return }
  try {
    $lnk = Get-ShortcutPath
    if (Test-Path $lnk) {
      # موجود: نجعله يشير إلى هذا الإصدار
      $ws = New-Object -ComObject WScript.Shell
      $old = $ws.CreateShortcut($lnk)
      if ($old.Arguments -notlike "*$StartScript*" -or -not $old.Arguments.StartsWith($PsExe, [StringComparison]::OrdinalIgnoreCase) -or $old.Arguments -notlike '*-WindowStyle Hidden*' -or $old.TargetPath -notmatch 'conhost\.exe$' -or $old.WindowStyle -ne 7 -or -not $old.IconLocation.StartsWith($LogoPath, [StringComparison]::OrdinalIgnoreCase)) { Set-Shortcut $lnk; Write-Log 'حُدّث اختصار سطح المكتب ليفتح هذا الإصدار بلا نافذة أوامر.' }
      return
    }
    $flag = Join-Path $SettingsDir 'no-shortcut.txt'
    if (Test-Path $flag) { return }
    if (Ask-YesNo 'هل تريد اختصارا على سطح المكتب يحمل شعار XQ55 لتشغيل البرنامج منه في المرات القادمة؟' 'إنشاء الاختصار' 'لا أريده') {
      Set-Shortcut $lnk
      Write-Log 'أُنشئ اختصار XQ55 ADB Manager على سطح المكتب.'
    } else {
      New-Item -ItemType Directory -Force $SettingsDir | Out-Null
      Set-Content $flag 'declined'
    }
  } catch { Write-Log ('تعذّر إنشاء الاختصار: ' + $_.Exception.Message) }
}

# ---------- الأجهزة ----------
# ---------- تشخيص الاتصال حين لا يظهر الجهاز ----------
# يبحث عن السبب في الكمبيوتر نفسه: نسخة ADB أخرى تعمل، أو جهاز موصول بلا تعريف ADB، أو جهاز لا يراه الكمبيوتر أصلا
# معرّف واجهة ADB الذي تبحث عنه أداة adb في ويندوز
$AdbIfGuid = '{F72FE0D4-CBCB-407d-8814-9ED673D0DD6B}'
# أين يحفظ ويندوز معرّفات واجهة الجهاز. يمكن تغييره في الاختبار
$script:EnumRoot = 'HKLM:\SYSTEM\CurrentControlSet\Enum'

# معرّفات الواجهة المسجلة لجهاز في ويندوز
function Get-IfGuids([string]$InstanceId) {
  $k = Join-Path $script:EnumRoot ($InstanceId + '\Device Parameters')
  $g = @()
  try {
    $it = Get-ItemProperty -LiteralPath $k -ErrorAction Stop
    if ($it.DeviceInterfaceGUIDs) { $g += @($it.DeviceInterfaceGUIDs) }
    if ($it.DeviceInterfaceGUID) { $g += [string]$it.DeviceInterfaceGUID }
  } catch { }
  return ,@($g | Where-Object { $_ } | ForEach-Object { $_.Trim() })
}

# معرّف جهاز USB كما يكتبه ويندوز، بلا أي رمز له معنى في الأوامر. ما لا يطابقه لا يصل إلى الجزء المرفوع
$UsbIdRx = '^USB\\VID_[0-9A-Fa-f]{4}&PID_[0-9A-Fa-f]{4}(&[A-Za-z0-9_]+)*\\[A-Za-z0-9&._:+=#-]+\z'
# نص ثابت يعمل بصلاحية المدير: يضيف معرّف ADB إلى واجهات الأجهزة مع إبقاء الموجود ثم يعيد تشغيلها
# يستقبل المعرّفات وحدها ويفحصها من جديد، ولا يقرأ أي ملف، ولا يحمّل وحدات PowerShell إلا من مجلد ويندوز. لا تُكتب فيه علامة تنصيص مزدوجة لأنه يمر في سطر الأوامر
$AdbGuidFixCode = @'
& { param([string]$List)
$env:PSModulePath = [Environment]::SystemDirectory + '\WindowsPowerShell\v1.0\Modules';
$ErrorActionPreference = 'Stop';
$root = 'HKLM:\SYSTEM\CurrentControlSet\Enum'; $restart = $true;
$guid = '{F72FE0D4-CBCB-407d-8814-9ED673D0DD6B}'; $ok = 0;
foreach ($id in $List.Split('|')) {
  if ($id -notmatch '^USB\\VID_[0-9A-Fa-f]{4}&PID_[0-9A-Fa-f]{4}(&[A-Za-z0-9_]+)*\\[A-Za-z0-9&._:+=#-]+\z') { continue };
  try {
    $dev = Join-Path $root $id;
    if (-not (Test-Path -LiteralPath $dev)) { continue };
    $k = Join-Path $dev 'Device Parameters';
    if (-not (Test-Path -LiteralPath $k)) { [void](New-Item -Path $k) };
    $old = @((Get-ItemProperty -LiteralPath $k).DeviceInterfaceGUIDs | Where-Object { $_ -and $_.Trim() -ne $guid });
    Set-ItemProperty -LiteralPath $k -Name DeviceInterfaceGUIDs -Value ([string[]](@($guid) + $old)) -Type MultiString;
    if (@((Get-ItemProperty -LiteralPath $k).DeviceInterfaceGUIDs) -notcontains $guid) { continue };
    $ok++;
    if ($restart) {
      $ErrorActionPreference = 'Continue';
      [void](& (Join-Path ([Environment]::SystemDirectory) 'pnputil.exe') /restart-device $id);
      if ($LASTEXITCODE -ne 0) { Disable-PnpDevice -InstanceId $id -Confirm:$false; Start-Sleep 1; Enable-PnpDevice -InstanceId $id -Confirm:$false };
      $ErrorActionPreference = 'Stop'
    }
  } catch { $ErrorActionPreference = 'Stop' }
};
exit $ok }
'@
# سطر تشغيل النص الثابت مع المعرّفات السليمة، أو فارغ إن لم يبق منها شيء
function Get-AdbGuidFixArgs([string[]]$Ids, [string]$Code = $AdbGuidFixCode) {
  $good = @($Ids | Where-Object { $_ -match $UsbIdRx })
  if (-not $good.Count) { return '' }
  return ('-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -WindowStyle Hidden -Command "' + ($Code -replace '\s*\r?\n\s*', ' ') + " '" + ($good -join '|') + "'`"")
}

# تشغيل الإصلاح بصلاحية المدير، ويعيد عدد الواجهات التي أصلحت أو -1 إذا رفض المستخدم
function Invoke-AdbGuidFix([string[]]$Ids) {
  $a = Get-AdbGuidFixArgs $Ids
  if (-not $a) { return 0 }
  try {
    $pr = Start-Process -FilePath $PsExe -ArgumentList $a -Verb RunAs -WindowStyle Hidden -Wait -PassThru -ErrorAction Stop
    return [int]$pr.ExitCode
  } catch { return -1 }
}

# شرح أخطاء الشركات المصنعة بالعربية، حسب نص الخطأ وشركة الجهاز
function Get-OemHint([string]$Text) {
  if (-not $Text) { return '' }
  $m = [string]$script:Maker
  $xi = $m -match '(?i)xiaomi|redmi|poco'
  $op = $m -match '(?i)oppo|realme|oneplus'
  $vi = $m -match '(?i)vivo|iqoo'
  if ($Text -match 'protected package') { return 'الشركة المصنعة تحمي هذا التطبيق، فلا يمكن تغييره عبر ADB.' }
  if ($Text -match 'cannot change component state') { return 'النظام نفسه عطّل هذا التطبيق، ولا يستطيع ADB تفعيله. فعّله من إعدادات التطبيقات في جهازك إن وجدت ذلك.' }
  if ($Text -match 'INSTALL_FAILED_MISSING_SPLIT') { return 'هذا جزء واحد من تطبيق مقسم. حدد كل أجزائه معا، أو نزّل التطبيق بصيغة XAPK أو APKS أو APKM.' }
  if ($Text -match 'INSTALL_FAILED_NO_MATCHING_ABIS') { return 'هذا التطبيق لا يناسب معالج جهازك. نزّل نسخة أخرى منه تناسبه.' }
  if ($Text -match 'INSTALL_FAILED_USER_RESTRICTED') {
    if ($xi) { return 'شاومي تمنع التثبيت من الكمبيوتر. فعّل «التثبيت عبر USB» في خيارات المطوّرين، ويحتاج ذلك حساب شاومي وشريحة اتصال، ثم أعد المحاولة ووافق على النافذة في جهازك.' }
    if ($vi) { return 'فعّل «التثبيت عبر USB» في خيارات المطوّرين، وقد يطلب جهازك كلمة مرور حساب vivo، ثم أعد المحاولة.' }
    return 'جهازك رفض التثبيت. راقب شاشة جهازك ووافق على نافذة التثبيت، ثم أعد المحاولة.'
  }
  if ($Text -match 'INSTALL_FAILED_ABORTED|User rejected') {
    if ($op) { return 'راقب شاشة جهازك واضغط تثبيت. وإن تكرر الرفض ففعّل «تعطيل مراقبة الأذونات» في آخر خيارات المطوّرين ثم أعد تشغيل جهازك.' }
    return 'راقب شاشة جهازك واضغط تثبيت حين تظهر النافذة، ثم أعد المحاولة.'
  }
  if ($xi -and $Text -match 'SecurityException|RUNTIME_PERMISSIONS|DELETE_FAILED_USER_RESTRICTED|not allowed') {
    return 'شاومي تمنع هذا الأمر حتى تفعّل «تصحيح أخطاء USB، إعدادات الأمان» في خيارات المطوّرين، ويحتاج ذلك حساب شاومي. فعّله ثم صل جهازك من جديد.'
  }
  if ($op -and $Text -match 'SecurityException') {
    return 'فعّل «تعطيل مراقبة الأذونات» في آخر خيارات المطوّرين، ثم أعد تشغيل جهازك وأعد المحاولة.'
  }
  if ($Text -match 'DELETE_FAILED_USER_RESTRICTED') { return 'نظام جهازك يمنع حذف هذا التطبيق، ويمكن تعطيله بدلا من ذلك.' }
  if ($vi -and $Text -match 'SecurityException') { return 'نظام vivo يمنع تغيير هذا التطبيق عبر ADB.' }
  return ''
}
# يكتب سبب الفشل في السجل، ومعه الشرح إن وُجد
function Write-Fail([string]$Msg, [string]$Text) {
  Write-Log "$Msg ← $Text"
  if ($script:OpAborted) { return }
  $h = Get-OemHint $Text
  if ($h) { Write-Log "السبب: $h" }
}

function Get-UsbDiagnosis([string]$AdbText) {
  $msgs = New-Object System.Collections.Generic.List[string]
  $script:GuidFixIds = @()
  # أولا: برنامج آخر يشغل نسخة ADB مختلفة، مثل Honor Suite أو HiSuite أو برامج الهواتف الأخرى
  if ($AdbText -match "doesn't match this client|server version|failed to start daemon|cannot connect to daemon") {
    $msgs.Add('برنامج آخر في الكمبيوتر يشغل نسخة مختلفة من ADB فيتعارض مع هذا البرنامج.')
  }
  $mine = ''; try { $mine = [IO.Path]::GetFullPath($script:Adb) } catch { }
  $others = @()
  try {
    $others = @(Get-Process adb -ErrorAction SilentlyContinue | Where-Object { $_.Path -and ([IO.Path]::GetFullPath($_.Path) -ne $mine) } | ForEach-Object { $_.Path } | Select-Object -Unique)
  } catch { }
  foreach ($o in $others) { $msgs.Add("نسخة ADB أخرى تعمل الآن من هذا المسار: $o") }
  $suites = @()
  try {
    $suites = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '(?i)hisuite|honorsuite|honor.?suite|pcmanager|hnpcmanager|magicsync|smartswitch|mi.?assistant|phoneclone' } | ForEach-Object { $_.ProcessName } | Select-Object -Unique)
  } catch { }
  if ($suites.Count) { $msgs.Add('برامج تعمل الآن قد تأخذ اتصال الجهاز: ' + ($suites -join '، ') + '. أغلقها من شريط المهام ثم اضغط «تحديث الأجهزة».') }
  elseif ($others.Count) { $msgs.Add('أغلق البرنامج الذي يستعمل نسخة ADB الأخرى ثم اضغط «تحديث الأجهزة».') }

  # ثانيا: ما يراه ويندوز من أجهزة USB
  $pnp = @()
  try { $pnp = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.PNPDeviceID -like 'USB\*' -or $_.PNPClass -eq 'AndroidUsbDeviceClass' -or $_.PNPClass -eq 'WPD' }) } catch { }
  $adbIf = @($pnp | Where-Object { $_.PNPClass -eq 'AndroidUsbDeviceClass' -or $_.Name -match '(?i)\badb\b|android composite|android debug' })
  # جهاز محمول موصول فعلا بمنفذ USB، لا الأجهزة الافتراضية
  $phones = @($pnp | Where-Object { ($_.PNPClass -eq 'WPD' -and $_.PNPDeviceID -match 'USB') -or ($_.PNPDeviceID -like 'USB\*' -and $_.Name -match '(?i)honor|huawei|android|mtp|pixel|galaxy|samsung|xiaomi|redmi|oppo|vivo|oneplus|realme|motorola') })
  $broken = @($pnp | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 0 -and ($_.Name -match '(?i)adb|android|honor|huawei|phone|mtp|composite' -or -not $_.Name) })
  # وصف كل واجهة ADB: اسمها ورقم الشركة المصنعة ومن صنع تعريفها، دون الرقم التسلسلي
  $drv = @()
  if ($adbIf.Count) { try { $drv = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object { $_.DeviceID }) } catch { } }
  foreach ($a in $adbIf) {
    $vp = ''; if ($a.PNPDeviceID -match '(VID_[0-9A-F]{4}&PID_[0-9A-F]{4})') { $vp = $Matches[1] }
    $d = $drv | Where-Object { $_.DeviceID -eq $a.PNPDeviceID } | Select-Object -First 1
    $prov = ''; if ($d) { $prov = "$($d.DriverProviderName) $($d.DriverVersion) $($d.InfName)".Trim() }
    $st = 'يعمل'; if ($a.ConfigManagerErrorCode) { $st = "خطأ $($a.ConfigManagerErrorCode)" }
    $gs = Get-IfGuids $a.PNPDeviceID
    $gt = 'غير مسجل'
    if ($gs -contains $AdbIfGuid) { $gt = 'معرّف ADB مسجل' }
    elseif ($gs.Count) { $gt = 'معرّف آخر غير معرّف ADB' }
    $msgs.Add("واجهة ADB في ويندوز: $($a.Name) | $vp | التعريف: $prov | الحالة: $st | المعرّف: $gt")
    if (-not $a.ConfigManagerErrorCode -and -not ($gs -contains $AdbIfGuid) -and ($prov -match '(?i)winusb' -or -not $prov)) { $script:GuidFixIds += ,[string]$a.PNPDeviceID }
  }
  if ($script:GuidFixIds.Count) {
    $msgs.Add('السبب: واجهة جهازك تعمل بتعريف ويندوز العام WinUSB، لكنها غير مسجلة بمعرّف ADB الذي تبحث عنه أداة adb، فلا تراها. هذا يحدث غالبا بعد تحديث من ويندوز. البرنامج يستطيع إصلاحها بإضافة معرّف ADB إليها، ويحتاج ذلك صلاحية المدير.')
  } elseif ($adbIf | Where-Object { -not $_.ConfigManagerErrorCode }) {
    $msgs.Add('ويندوز يرى واجهة ADB لكن ADB لا يجد الجهاز. هذا يحدث إذا كان تعريف الشركة يحجز الواجهة لبرنامجها، أو إذا كانت الواجهة لبرنامج الشركة لا لـ ADB. جرّب: اضغط «تعريفات USB» وثبت تعريف Google، ثم في «إدارة الأجهزة» اضغط على الواجهة بزر الفأرة الأيمن واختر «تحديث برنامج التشغيل» ثم اختر تعريف Android ADB Interface. وإن ظهرت نافذة السماح في جهازك فوافق عليها.')
  } elseif ($broken.Count) {
    $msgs.Add('جهازك موصول لكن تعريف ADB غير مثبت أو لا يعمل: ' + (($broken | ForEach-Object { if ($_.Name) { $_.Name } else { $_.PNPDeviceID -replace '^([^\\]*\\[^\\]*).*$', '$1' } }) -join '، ') + '. اضغط «تعريفات USB» وثبت التعريف ثم صل الجهاز من جديد.')
  } elseif ($phones.Count) {
    $msgs.Add('ويندوز يرى جهازك لكن بدون واجهة تصحيح الأخطاء ADB. تأكد أن «تصحيح أخطاء USB» مفعل في خيارات المطور. في أجهزة Honor وHuawei فعّل أيضا «السماح بتصحيح ADB في وضع الشحن فقط»، أو اسحب الإشعارات في جهازك واختر «نقل الملفات» بدل «الشحن فقط». وفي سامسونج أوقف «الحظر التلقائي» من الإعدادات ثم الأمان والخصوصية، لأنه يمنع أوامر USB.')
  } else {
    $msgs.Add('الكمبيوتر لا يرى جهازك موصولا. جرّب سلكا آخر يدعم نقل البيانات ومنفذ USB آخر، فبعض الأسلاك للشحن فقط.')
  }
  return ,$msgs
}

function Refresh-Devices {
  # نافذة Wi-Fi تبقى مفتوحة أثناء قراءة التطبيقات، فلا تبدأ قراءة ثانية داخل الأولى وتختلط قائمتا جهازين
  if ($script:Busy) { return }
  $keep = $script:Serial
  $r = Invoke-Adb 'devices -l' -NoSerial
  $cbDevices.Items.Clear()
  $script:Serials = @()
  foreach ($line in ($r.Out -split "`r?`n")) {
    if ($line -match '^(\S.*?)\s+(device|unauthorized|offline|recovery|sideload|authorizing)(?=\s|$)(.*)$') {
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
    Write-Log 'لم يُعثر على أي جهاز. جارٍ البحث عن السبب...'
    foreach ($ln in (($r.Text -split "`r?`n") | Where-Object { $_.Trim() })) { Add-LogLine $ln }
    foreach ($m in (Get-UsbDiagnosis $r.Text)) { Write-Log $m }
    if ($script:GuidFixIds.Count -and -not $script:GuidFixAsked) {
      $script:GuidFixAsked = $true
      if (Ask-YesNo "ويندوز يرى واجهة ADB في جهازك، لكنها غير مسجلة بمعرّف ADB فلا تراها أداة adb.`r`n`r`nهل تريد إصلاحها الآن؟ سيطلب ويندوز صلاحية المدير، ثم تُعاد تهيئة الواجهة. لا يُحذف شيء من التعريفات." 'إصلاح') {
        Write-Log 'جارٍ إصلاح واجهة ADB بصلاحية المدير...'
        $n = Invoke-AdbGuidFix $script:GuidFixIds
        if ($n -lt 0) { Write-Log 'لم يتم الإصلاح لأن طلب صلاحية المدير لم يُقبل.' }
        elseif ($n -eq 0) { Write-Log 'تعذّر الإصلاح. اتبع الطريقة اليدوية: «إدارة الأجهزة» ثم الواجهة ثم «تحديث برنامج التشغيل» واختر Android ADB Interface من تعريف Google.' }
        else {
          Write-Log 'تم إصلاح واجهة ADB. إن ظهرت نافذة السماح في جهازك فوافق عليها.'
          [void](Invoke-Adb 'kill-server' -NoSerial)
          Start-Sleep -Seconds 3
          Refresh-Devices
          if ($cbDevices.Items.Count -eq 0) { Write-Log 'إن لم يظهر جهازك بعد، افصله وصله من جديد ثم اضغط «تحديث الأجهزة».' }
        }
      }
    }
  } else {
    # يبقى الجهاز المحدد كما هو إن كان ما زال موصولا
    $at = 0
    for ($i = 0; $i -lt $script:Serials.Count; $i++) { if ($script:Serials[$i][0] -eq $keep) { $at = $i; break } }
    $cbDevices.SelectedIndex = $at
    if (@($script:Serials | Where-Object { $_[1] -eq 'unauthorized' }).Count) {
      Write-Log 'جهازك ينتظر السماح: افتح شاشته ووافق على نافذة «السماح بتصحيح أخطاء USB». إن لم تظهر النافذة: من خيارات المطور اضغط «إلغاء تفويضات تصحيح أخطاء USB» ثم افصل الجهاز وصله من جديد.'
    }
  }
}

function Load-DeviceInfo {
  $script:DeviceKey = ''; $script:Maker = ''
  $r = Invoke-Adb 'shell "getprop ro.product.manufacturer; getprop ro.product.model; getprop ro.build.version.release; getprop ro.build.version.sdk; getprop ro.serialno; getprop ro.boot.serialno"'
  $v = @($r.Out -split "`r?`n")
  if ($v.Count -lt 4) { $lblInfo.Text = 'تعذّرت قراءة معلومات الجهاز.'; return }
  foreach ($k in @($v | Select-Object -Skip 4)) {
    $k = ([string]$k).Trim() -replace '[^A-Za-z0-9._-]', '_'
    if ($k -and $k -ne 'unknown' -and -not $script:DeviceKey) { $script:DeviceKey = $k }
  }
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
    Show-Info 'الجهاز غير جاهز. إن ظهرت في جهازك نافذة السماح بتصحيح الأخطاء فاضغط سماح، ثم اضغط تحديث الأجهزة.' 'Warning'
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
  if ($script:DeviceKey) { $dev = $script:DeviceKey } elseif ($script:Serial) { $dev = $script:Serial -replace '[^A-Za-z0-9._-]', '_' }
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
  # تُحفظ النسخة الجديدة في مجلد مؤقت أولا، فلا تُحذف النسخة السابقة إلا بعد نجاح الجديدة كاملة
  $tmp = "$dest.new"
  if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  foreach ($ap in $paths) {
    $pr = Invoke-Adb "pull `"$ap`" `"$tmp`""
    if ($pr.Code -ne 0) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; return $false }
  }
  [IO.File]::WriteAllText((Join-Path $tmp 'label.txt'), [string]$p.Label, (New-Object System.Text.UTF8Encoding($false)))
  return (Move-NewBackup $tmp $dest)
}
# يضع النسخة الجديدة مكان السابقة، ولا ينجح إلا إذا صارت الجديدة في مكانها. وإن تعذّر ذلك عادت السابقة كما كانت
function Move-NewBackup([string]$New, [string]$Dest) {
  $prev = "$Dest-previous"; $moved = $false
  try {
    $want = @(Get-ChildItem -LiteralPath $New -Filter '*.apk' -ErrorAction Stop | Where-Object { $_.Length -gt 0 })
    if ($want.Count -eq 0) { throw 'empty' }
    if (Test-Path -LiteralPath $Dest) {
      if (Test-Path -LiteralPath $prev) { Remove-Item -LiteralPath $prev -Recurse -Force -ErrorAction Stop }
      [IO.Directory]::Move($Dest, $prev); $moved = $true
    }
    [IO.Directory]::Move($New, $Dest)
    foreach ($a in $want) { if ((Get-Item -LiteralPath (Join-Path $Dest $a.Name) -ErrorAction Stop).Length -ne $a.Length) { throw $a.Name } }
  } catch {
    if ($moved) { try { if (Test-Path -LiteralPath $Dest) { [IO.Directory]::Move($Dest, $New) }; [IO.Directory]::Move($prev, $Dest) } catch { Write-Log "النسخة الاحتياطية السابقة محفوظة في: $prev" } }
    if (Test-Path -LiteralPath $New) { Remove-Item -LiteralPath $New -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Log "لم تُستبدل النسخة الاحتياطية السابقة. أغلق ما هو مفتوح من هذا المجلد ثم أعد المحاولة: $Dest"
    return $false
  }
  if ($moved) { Remove-Item -LiteralPath $prev -Recurse -Force -ErrorAction SilentlyContinue }
  return $true
}
function Restore-FromPc($p) {
  $d = Get-BackupDir $p.Package
  $apks = @(Get-ChildItem -Path $d -Filter '*.apk' -ErrorAction SilentlyContinue | ForEach-Object { "`"$($_.FullName)`"" })
  if ($apks.Count -eq 0) { return $false }
  # للمستخدم الحالي وحده، وإلا ثبّته أندرويد أيضا في الملفات الأخرى مثل Dual Messenger في سامسونج
  if ($apks.Count -eq 1) { $r = Invoke-Adb "install -r --user 0 $($apks[0])" } else { $r = Invoke-Adb "install-multiple -r --user 0 $($apks -join ' ')" }
  if ($r.Text -match 'Success') { return $true }
  Write-Fail "فشل التثبيت من النسخة الاحتياطية: $($p.Package)" $r.Text
  return $false
}

# ---------- أمان الحذف ----------
# التصنيف من القائمة المجتمعية Universal Android Debloater Next Generation، ومعها قائمة الحزم الأساسية في البرنامج
$SafeWarn = 'بحذر'
$SafeNo   = 'خطر'
$SafeXq   = 'معتمد XQ55'
$SafetyMap = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$SafetyDesc = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$SafetyWhy  = New-Object 'System.Collections.Generic.HashSet[string]'
# ما تعدّه القائمة المجتمعية آمنا لا يعتمده XQ55، فيبقى «بحذر» ما لم يكن في قائمة «معتمد XQ55»
$CommunitySafe = New-Object 'System.Collections.Generic.HashSet[string]'
$safetyFile = Join-Path $PSScriptRoot 'assets\safety.tsv'
if (Test-Path $safetyFile) {
  foreach ($ln in [IO.File]::ReadAllLines($safetyFile)) {
    if ($ln.StartsWith('#')) { continue }
    $f = $ln.Split("`t")
    if ($f.Count -ge 2 -and $f[0]) {
      $v = $SafeWarn
      if ($f[1] -eq 'D') { $v = $SafeNo } elseif ($f[1] -eq 'S') { [void]$CommunitySafe.Add($f[0]) }
      $SafetyMap[$f[0]] = $v
      if ($f.Count -ge 3 -and $f[2] -eq 'r') { [void]$SafetyWhy.Add($f[0]) }
      if ($f.Count -ge 4 -and $f[3]) { $SafetyDesc[$f[0]] = $f[3] }
    }
  }
}
# مراجعة XQ55 فوق القائمة المجتمعية: تشدد التصنيف فقط ولا ترفع أي تطبيق إلى «آمن»
$XqStrict = @{
  'com.google.android.grilservice'                      = @('D', 'مرتبط بخدمة المودم في أجهزة Pixel. حذفه قد يؤثر على الشبكة والاتصال.')
  'com.google.android.overlay.udfpsoverlay'             = @('D', 'يحمل إعدادات حساس البصمة تحت الشاشة. حذفه قد يفسد البصمة.')
  'com.google.android.ondevicepersonalization.services' = @('C', 'وحدة من وحدات النظام التي تحدثها Google، ويعتمد عليها جزء من خدمات الخصوصية.')
  'com.google.android.federatedcompute'                 = @('C', 'وحدة من وحدات النظام التي تحدثها Google، ويعتمد عليها جزء من خدمات الخصوصية.')
  'com.google.android.turboadapter'                     = @('C', 'تابع لخدمة صحة البطارية في Pixel. حذفه قد يغير إدارة البطارية.')
  'com.google.android.adservices.api'                   = @('C', 'وحدة من وحدات النظام التي تحدثها Google وتخص خصوصية الإعلانات، وبعض التطبيقات قد تعتمد عليها.')
  'com.google.android.apps.scone'                       = @('C', 'خدمة الاتصال التكيفي. تعالج مشكلات الاتصال وتبدل بين Wi-Fi وبيانات الجوال للحصول على أفضل اتصال مع توفير البطارية.')
  'com.google.android.gms.location.history'             = @('C', 'سجل المواقع والمخطط الزمني في خرائط Google يتوقف بعد حذفه.')
  'com.google.android.tag'                              = @('C', 'يقرأ بطاقات NFC ويفتح محتواها، وحذفه يوقف قراءة هذه البطاقات.')
}
# قائمة «معتمد XQ55»: تطبيقات راجعها XQ55 ويمكن حذفها بدون مشاكل، ولونها خاكي
# لا تغلب الحزم الأساسية المحمية ولا تصنيف «خطر»
$XqApproved = New-Object 'System.Collections.Generic.HashSet[string]' (,[string[]]@(
  'com.google.android.apps.aiwallpapers'
  'com.google.android.marvin.talkback'
  'com.android.dreams.basic'
  'com.samsung.android.bixby.agent'
  'com.samsung.android.visionintelligence'
  'com.samsung.android.bixbyvision.framework'
  'com.facebook.katana'
  'com.google.android.apps.docs'
  'com.google.android.apps.youtube.music'
  'com.google.android.videos'
  'com.linkedin.android'
  'com.microsoft.office.officehubrow'
  'com.microsoft.office.outlook'
  'com.netflix.mediaclient'
  'com.samsung.android.app.find'
  'com.samsung.android.app.spage'
  'com.samsung.android.app.tips'
  'com.samsung.android.app.watchmanager'
  'com.samsung.android.galaxy'
  'com.samsung.android.game.gamehome'
  'com.samsung.android.oneconnect'
  'com.samsung.android.voc'
  'com.samsung.SMT.lang_es_us_l01'
  'com.samsung.sree'
  'com.sec.android.app.kidshome'
  'com.sec.android.app.sbrowser'
  'com.sec.android.app.shealth'
  'com.sec.penup'
  'com.spotify.music'
  'com.samsung.android.app.sketchbook'
  'com.sec.android.widgetapp.easymodecontactswidget'
  'com.monotype.android.font.foundation'
  'com.samsung.android.aremoji'
  'com.samsung.accessory.budsunitemgr'
  'com.samsung.storyservice'
  'com.samsung.android.game.gametools'
  'com.android.hotwordenrollment.xgoogle'
  'com.microsoft.appmanager'
  'com.samsung.android.mdx'
  'com.google.android.feedback'
  'com.google.android.apps.tachyon'
  'com.facebook.system'
  'com.facebook.appmanager'
  'com.facebook.services'
  'com.mygalaxy.service'
  'com.microsoft.skydrive'
  'com.samsung.android.app.parentalcare'
  'com.monotype.android.font.samsungone'
  'com.samsung.SMT.lang_pt_br_f00'
  'com.samsung.SMT.lang_fr_fr_f00'
  'com.samsung.SMT.lang_de_de_f00'
  'com.samsung.SMT.lang_hi_in_f00'
  'com.samsung.SMT.lang_id_id_f00'
  'com.samsung.SMT.lang_it_it_f00'
  'com.samsung.SMT.lang_es_mx_f00'
  'com.samsung.SMT.lang_pl_pl_f00'
  'com.samsung.SMT.lang_ru_ru_f00'
  'com.samsung.SMT.lang_es_es_f00'
  'com.samsung.SMT.lang_th_th_f00'
  'com.samsung.SMT.lang_en_gb_f00'
  'com.samsung.SMT.lang_es_us_f00'
  'com.samsung.SMT.lang_vi_vn_f00'
  'com.sec.android.easyMover.Agent'
  'com.samsung.android.service.stplatform'
  'com.google.android.gms.supervision'
  'com.android.virtualization.terminal'
  'com.google.android.apps.accessibility.voiceaccess'
  'com.google.android.youtube'
  'com.google.android.apps.restore'
  'com.verizon.services'
  'com.android.bookmarkprovider'
  'com.google.ambient.streaming'
  'com.google.android.apps.pixel.dcservice'
  'com.google.android.apps.work.clouddpc'
  'com.google.assistant.hubui'
  'com.google.android.apps.adm'
  'com.google.android.glasses.core'
  'com.google.audio.hearing.visualization.accessibility.scribe'
  'com.google.android.apps.tips'
  'com.verizon.mips.services'
  'com.android.hotwordenrollment.okgoogle'
  'com.google.android.apps.credentialmanager'
  'com.google.android.apps.safetyhub'
  'com.google.pixel.livewallpaper'
  'com.google.android.apps.pixel.agent'
  'com.google.android.apps.dreamliner'
  'com.android.privatespace'
  'com.google.android.apps.recorder'
  'com.android.safetyregulatoryinfo'
  'com.google.android.apps.stargate'
  'com.google.android.apps.setupwizard.searchselector'
  'com.google.android.accessibility.soundamplifier'
  'com.google.android.accessibility.switchaccess'
  'com.google.android.apps.privacy.wildlife'
))
function Get-XqRule([string]$Pkg) {
  if ($XqStrict.ContainsKey($Pkg)) { return $XqStrict[$Pkg] }
  if ($Pkg -match '^com\.google\.mainline\.') { return @('C', 'حزمة تتبع إصدار وحدات النظام التي تصل عبر تحديثات نظام Google Play، وحذفها قد يؤثر على هذه التحديثات.') }
  if ($Pkg -match 'omadm') { return @('C', 'خدمة إعداد الشبكة من المشغل، وبعض المشغلين يحتاجونها لتفعيل خدمات الشبكة.') }
  if ($Pkg -match 'cellbroadcast') { return @('C', 'مرتبط بتنبيهات الطوارئ الحكومية. حذفه قد يوقف وصولها أو يغير إعداداتها.') }
  if ($Pkg -match 'auto_generated_rro|(^|\.)overlay(\.|$)|overlay$') { return @('C', 'حزمة إعدادات تغير سلوك جزء آخر من النظام. حذفها يعيد تلك الإعدادات إلى قيمها الأصلية، والنتيجة تختلف من جهاز لآخر.') }
  return $null
}
function Get-SafetyRank([string]$V) { if ($V -eq $SafeNo) { return 2 } elseif ($V -eq $SafeWarn) { return 1 } else { return 0 } }
function Get-AppExplain([string]$Pkg, [string]$Label, [string]$Safety) {
  $lines = @()
  if ($Label -and $Label -ne $Pkg) { $lines += "التطبيق: $Label" }
  $lines += "الحزمة: $Pkg"
  if ($Protected -contains $Pkg) { $lines += 'أمان الحذف: خطر. هذه حزمة أساسية للنظام، والبرنامج يمنع حذفها وتعطيلها دائما.' }
  elseif ($Safety -eq $SafeXq) { $lines += 'أمان الحذف: معتمد XQ55. راجعه XQ55 ويمكن حذفه بدون مشاكل، ويمكن استعادته من زر استعادة المحذوفات إن احتجت إليه.' }
  elseif ($Safety -eq $SafeNo) { $lines += 'أمان الحذف: خطر. حذفه أو تعطيله قد يُخل بالنظام أو يمنع تشغيل الجهاز، وهو مقفل حتى تفتح القفل.' }
  elseif ($Safety -eq $SafeWarn) {
    if ($CommunitySafe.Contains($Pkg)) { $lines += 'أمان الحذف: بحذر. القائمة المجتمعية تعدّه آمنا، لكن XQ55 لا يعتمد تصنيفها الآمن، فلم يُصنَّف آمنا.' }
    elseif ($SafetyWhy.Contains($Pkg)) { $lines += 'أمان الحذف: بحذر. القائمة تعدّه قابلا للحذف، لكن وصفه يذكر تحذيرا أو اعتمادا عليه أو شكا، فلم يُصنَّف آمنا.' }
    else { $lines += 'أمان الحذف: بحذر. حذفه قد يوقف ميزة تعتمد عليها.' }
  } else { $lines += 'أمان الحذف: غير مصنّف. التطبيق ليس في القائمة المجتمعية.' }
  $xr = Get-XqRule $Pkg
  if ($xr -and -not ($Protected -contains $Pkg)) { $lines += ('مراجعة XQ55: ' + $xr[1]) }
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
  if (-not $SafetyMap.TryGetValue($Pkg, [ref]$v)) { $v = '' }
  $xr = Get-XqRule $Pkg
  if ($xr) {
    $xv = $SafeWarn; if ($xr[0] -eq 'D') { $xv = $SafeNo }
    if ((Get-SafetyRank $xv) -gt (Get-SafetyRank $v)) { $v = $xv }
  }
  if ($XqApproved.Contains($Pkg) -and $v -ne $SafeNo) { $v = $SafeXq }
  return $v
}

# ---------- التطبيقات ----------
function Add-AppRow([string]$Pkg, [string]$Label, [bool]$IsSys, [bool]$Installed, [bool]$Enabled, [bool]$OnDevice = $true) {
  if ($IsSys) { $type = $TypeSystem } else { $type = $TypeUser }
  if (-not $Installed) { $st = $StRemoved } elseif (-not $Enabled) { $st = $StDisabled } else { $st = $StEnabled }
  if (-not $Label) { $Label = $Pkg }
  $pc = Test-PcBackup $Pkg
  $bk = ''
  # تطبيق النظام المحذوف تبقى نسخته في الجهاز. تطبيق المستخدم المحذوف يبقى منه بياناته فقط، فاسترجاعه من نسخة الكمبيوتر
  if (-not $Installed -and $OnDevice -and $IsSys -and $pc) { $bk = $BkBoth }
  elseif (-not $Installed -and $OnDevice -and $IsSys) { $bk = $BkDevice }
  elseif ($pc) { $bk = $BkPc }
  [void]$Table.Rows.Add($false, $Label, $Pkg, $type, (Get-Safety $Pkg), $st, $bk)
}

# تطبيقات حُذفت من الجهاز كليا ولها نسخة على الكمبيوتر
function Add-PcOnlyRows {
  $root = Get-BackupDir ''
  if (-not (Test-Path $root)) { return 0 }
  $n = 0
  foreach ($d in (Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue)) {
    if ($d.Name -like '*.new' -or $d.Name -like '*-previous') { continue }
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

# ---------- التطبيقات التي تعمل الآن ----------
# التطبيق صاحب العملية: اسم العملية قبل النقطتين إن كان من تطبيقاتها، وإلا أطول تطبيق يبدأ به اسمها، وإلا أولها
function Get-ProcessOwner([string]$Name, [string[]]$Pkgs) {
  $base = $Name.Split(':')[0]
  if (-not $Pkgs.Count) { return $base }
  if ($Pkgs -ccontains $base) { return $base }
  $near = @($Pkgs | Where-Object { $base.StartsWith("$_.", [StringComparison]::Ordinal) } | Sort-Object Length -Descending)
  if ($near.Count) { return $near[0] }
  return $Pkgs[0]
}
# تقرأ ناتج الجهاز بأجزائه الثلاثة، وتعيد لكل تطبيق ما يستعمله من الرام بالكيلوبايت وهل هو خامل
# الخامل كل عملياته محفوظة في الذاكرة ليُفتح بسرعة، ونظام أندرويد يغلقه وحده عند الحاجة
function ConvertTo-Running([string]$Text) {
  $part = @($Text -split '(?m)^==XQ==\s*$')
  $map = @{}; $script:RunRough = $false
  # قائمة العمليات المقطوعة لا تُعرض، حتى لا تنقص التطبيقات دون علم المستخدم
  if ($part.Count -lt 4 -or $part[1] -match 'DUMP TIMEOUT') { return $map }
  $own = @{}; $id = ''; $nm = ''
  foreach ($ln in ($part[1] -split "`r?`n")) {
    if ($ln -match '^\s*\*(APP|PERS)\*.*ProcessRecord\{\S+\s+(\d+):(.+)/(\S+)\}') {
      $id = $Matches[2]; $nm = $Matches[3]
      # عمليات المستخدم الحالي وحده، لا الملف الشخصي الثاني
      if ($Matches[4] -match '^u[1-9]\d*' -or $id -eq '0') { $id = '' }
    } elseif ($id -and $ln -match '^\s*packageList=\{([^}]*)\}') {
      $own[$id] = Get-ProcessOwner $nm @($Matches[1] -split ',\s*' | Where-Object { $_ })
      $id = ''
    }
  }
  $mem = @{}; $idle = @{}
  foreach ($ln in ($part[0] -split "`r?`n")) {
    if ($ln -match '^proc,([^,]*),.*?,(\d+),(\d+),') { $mem[$Matches[2]] = [int64]$Matches[3]; $idle[$Matches[2]] = ($Matches[1] -eq 'cached') }
  }
  # إن لم يعط الجهاز قياسه المفصل فمن قائمة العمليات، وهو أعلى قليلا لأنه يحسب الذاكرة المشتركة
  if ($part[0] -match 'DUMP TIMEOUT' -or -not @($mem.Values | Where-Object { $_ -gt 0 }).Count) {
    $mem = @{}; $idle = @{}; $script:RunRough = $true
    foreach ($ln in ($part[2] -split "`r?`n")) { if ($ln -match '^\s*(\d+)\s+(\d+)\s+\S') { $mem[$Matches[1]] = [int64]$Matches[2] } }
  }
  foreach ($k in $own.Keys) {
    if (-not $mem.ContainsKey($k) -or $mem[$k] -le 0) { continue }
    $o = $own[$k]
    if (-not $map.ContainsKey($o)) { $map[$o] = @{ Kb = [int64]0; Idle = $true } }
    $map[$o].Kb += $mem[$k]
    if (-not $idle[$k]) { $map[$o].Idle = $false }
  }
  return $map
}
function Read-Running {
  # المهلة المعتادة 10 ثوان لا تكفي بعض الهواتف، وأندرويد القديم لا يعرف الخيار -t فتعاد القراءة بدونه
  $map = @{}
  foreach ($t in '-t 60 ', '') {
    $map = ConvertTo-Running (Invoke-Adb "shell `"dumpsys ${t}meminfo -c; echo; echo ==XQ==; dumpsys ${t}activity processes; echo; echo ==XQ==; ps -A -o PID,RSS,NAME; echo; echo ==XQ==`"").Out
    if ($map.Count -or $script:OpAborted -or $script:OpCancel) { break }
  }
  return $map
}
function Format-Ram([int64]$Kb, [bool]$Idle) {
  if ($Kb -le 0) { return '' }
  # علامة اتجاه تبقي الرقم قبل وحدته داخل النص العربي
  $t = [char]0x200E + [string][math]::Max(1, [math]::Round($Kb / 1024)) + ' MB'
  if ($Idle) { $t += '   •   خامل' }
  return $t
}
function Set-Running($Map) {
  $n = 0; $sum = [int64]0
  foreach ($r in $Table.Rows) {
    $x = $Map[[string]$r['Package']]
    if ($x -and $r['State'] -ne $StRemoved) { $r['Ram'] = $x.Kb; $r['Idle'] = $x.Idle; $n++; $sum += $x.Kb } else { $r['Ram'] = [int64]0; $r['Idle'] = $false }
  }
  $script:RunRead = $true
  if ($script:RunRough) { Write-Log 'لم يعط جهازك القياس المفصل، فالأرقام تقريبية وأعلى من الحقيقة، ولا يُعرف الخامل من التطبيقات.' }
  Write-Log "التطبيقات التي تعمل الآن: $n، وتستعمل من الرام $([math]::Round($sum / 1024)) ميجابايت. ما يستعمله نظام أندرويد نفسه لا يدخل كله في المجموع."
}
# قراءة لم تكتمل: تعود القائمة إلى كل التطبيقات، فلا يبقى في الجدول ما عُرض من قبل
function Reset-Running {
  if ($cbFilter.SelectedIndex -eq $RunFilter) { $cbFilter.SelectedIndex = 0 }
}
function Show-Running {
  if ($script:Closing -or -not (Test-DeviceReady)) { return }
  $script:RunRead = $false
  if ($Table.Rows.Count -eq 0) {
    if (-not $script:HelperReady) { Init-Helper }
    # والقائمة تعرض «تعمل الآن» تتولى Load-Apps القراءة، فلا تتكرر إن أوقفها المستخدم
    $done = ($cbFilter.SelectedIndex -eq $RunFilter)
    Load-Apps
    if ($done -or $Table.Rows.Count -eq 0) { return }
  }
  if (-not $script:RunRead) {
    if (-not (Test-SameDevice)) { Reset-Running; return }
    Set-Busy $true 'قراءة التطبيقات التي تعمل الآن'
    $map = Read-Running
    if ($script:Closing) { return }
    $stop = $script:OpAborted -or $script:OpCancel; $hung = $script:OpHung
    Set-Busy $false
    if ($stop -or $map.Count -eq 0) {
      Reset-Running
      Write-Log 'لم تكتمل قراءة التطبيقات التي تعمل الآن. اضغط الزر للمحاولة من جديد.'
      if ($hung) { Show-Hung }
      return
    }
    Set-Running $map
  }
  if ($cbFilter.SelectedIndex -eq $RunFilter) { Apply-Filter } else { $cbFilter.SelectedIndex = $RunFilter }
}
function Load-Apps {
  if ($script:Closing) { return }
  if (-not (Test-DeviceReady)) { return }
  Set-Busy $true 'قراءة التطبيقات'
  Write-Log 'جارٍ تحميل قائمة التطبيقات...'
  $script:RunRead = $false
  $Table.BeginLoadData()
  $Table.Rows.Clear()
  $count = 0; $full = $false
  if ($script:HelperReady) {
    $r = Invoke-Helper 'list'
    foreach ($line in ($r.Out -split "`r?`n")) {
      $f = $line.Split("`t")
      if ($f.Count -ge 6 -and $f[0] -eq 'P') {
        Add-AppRow $f[1] $f[2] ($f[3] -eq '1') ($f[4] -eq '1') ($f[5] -eq '1')
        $count++
      }
    }
    # السطر END يأتي بعد آخر تطبيق، وغيابه يعني أن الاتصال انقطع في منتصف القائمة
    $full = ($count -gt 0 -and $r.Out -match '(?m)^END\t')
    if (-not $full) { $count = 0; $Table.Rows.Clear() }
    if (-not $full -and -not $script:OpAborted) { Write-Log ('الأداة المساعدة لم تُرجع القائمة كاملة: ' + $r.Err.Trim()) }
  }
  if ($count -eq 0 -and -not $script:OpAborted) {
    $sep = '===XQ==='
    $cmd = "shell `"pm list packages -s -u --user 0; echo $sep; pm list packages -d --user 0; echo $sep; pm list packages -u --user 0; echo $sep; pm list packages --user 0; echo $sep`""
    $r = Invoke-Adb $cmd
    $parts = @($r.Out -split [regex]::Escape($sep))
    if ($parts.Count -ge 5) {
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
      $full = ($count -gt 0)
    } elseif (-not $script:OpAborted) { Write-Log ('تعذّرت قراءة القائمة: ' + $r.Err.Trim()) }
  }
  # قائمة لم تكتمل لا تُعرض، حتى لا تظهر تطبيقات مثبتة كأنها محذوفة
  if ($script:OpAborted -or -not $full) {
    $Table.Rows.Clear(); $Table.EndLoadData()
    Set-Busy $false; Apply-Filter
    Write-Log 'توقفت قراءة التطبيقات. اضغط «عرض تطبيقات الجهاز» للمحاولة من جديد.'
    if ($script:OpHung) { Show-Hung }
    return
  }
  $pcOnly = Add-PcOnlyRows
  $Table.EndLoadData()
  Set-Busy $false
  # بعد الحذف أو الإيقاف تُقرأ الذاكرة من جديد إن كانت القائمة تعرض ما يعمل الآن
  if ($cbFilter -and $cbFilter.SelectedIndex -eq $RunFilter) { Show-Running } else { Apply-Filter }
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
    6 { $parts += "Safety = '$SafeXq' AND State <> '$StRemoved'" }
    7 { $parts += "Safety = '$SafeWarn'" }
    8 { $parts += "Safety = '$SafeNo'" }
    $RunFilter { $parts += 'Ram > 0' }
  }
  $run = ($cbFilter.SelectedIndex -eq $RunFilter)
  $sort = 'Label ASC, Package ASC'; if ($run) { $sort = 'Ram DESC, Label ASC' }
  if ($Table.DefaultView.Sort -ne $sort) { $Table.DefaultView.Sort = $sort }
  if ($grid.Columns['Ram'].Visible -ne $run) { $grid.Columns['Ram'].Visible = $run }
  $Table.DefaultView.RowFilter = ($parts -join ' AND ')
  Render-Grid
}

function Render-Grid {
  $script:Rendering = $true
  $grid.SuspendLayout()
  $grid.Rows.Clear()
  foreach ($drv in $Table.DefaultView) {
    $pkg = [string]$drv.Row['Package']
    [void]$grid.Rows.Add(($drv.Row['Sel'] -eq $true), $script:Icons[$pkg], [string]$drv.Row['Label'], $pkg, [string]$drv.Row['Type'], [string]$drv.Row['Safety'], [string]$drv.Row['State'], [string]$drv.Row['Backup'], (Format-Ram $drv.Row['Ram'] $drv.Row['Idle']))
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
  $dev = 'device'
  if ($script:DeviceKey) { $dev = $script:DeviceKey } elseif ($script:Serial) { $dev = $script:Serial -replace '[^A-Za-z0-9._-]', '_' }
  return (Join-Path $HistoryDir "$dev.tsv")
}
function Add-OpHistory([string]$OpId, [string]$Kind, $p) {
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
  if (-not (Ask-YesNo $msg 'تراجع')) { return }
  if (-not (Test-SameDevice)) { return }
  Set-Busy $true 'التراجع'
  $ok = 0; $fail = 0; $n = 0; $total = @($op.Items).Count
  foreach ($it in $op.Items) {
    if ($script:OpCancel -or $script:OpAborted) { break }
    $n++; Set-Progress $n $total $it[3]
    $p = [pscustomobject]@{ Package = $it[3]; IsSystem = $true; State = $StRemoved; Label = $it[4] }
    if ($it[2] -eq 'uninstall') { $res = & $ActRestore $p } else { $res = & $ActEnable $p }
    if ($res -eq $true) { $ok++ } elseif (-not (Test-LinkLost) -and -not $script:OpAborted) { $fail++ }
    [System.Windows.Forms.Application]::DoEvents()
  }
  # لا تُعلَّم العملية منتهية إلا إذا عاد كل شيء، حتى يمكن إعادة المحاولة لما فشل
  if ($ok -eq $total) { [IO.File]::AppendAllText((Get-HistoryFile), "#undone`t$($op.Id)`r`n", (New-Object System.Text.UTF8Encoding($false))) }
  Set-Busy $false
  $alive = Complete-Op 'التراجع عن آخر عملية' $ok $fail $total
  if ($fail -gt 0) { Show-Info "لم يعد $fail تطبيق. السبب مكتوب في السجل أسفل النافذة، ويمكنك الضغط على «التراجع عن آخر عملية» مرة أخرى لإعادة المحاولة." 'Warning' }
  if ($alive) { Load-Apps }
}

# تحذير واضح لمن لا يعرف شيئا عن التطبيقات قبل حذف أو تعطيل ما فيه خطر
function Confirm-Risky($Pkgs, [string]$Title, [string]$Shot) {
  $danger = @($Pkgs | Where-Object { $_.Safety -eq $SafeNo })
  $warn = @($Pkgs | Where-Object { $_.Safety -eq $SafeWarn })
  if ($danger.Count -eq 0 -and $warn.Count -eq 0) { return $true }
  if (-not (Test-Fit 656 580)) { return (Invoke-Fit 656 580 { Confirm-Risky $Pkgs $Title $Shot }) }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = $AppName
  $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $f.ClientSize = New-Object System.Drawing.Size((S 640), (S 560))
  $W = (S 608); $x = (S 16); $y = (S 12)
  if ($danger.Count) {
    $head = "تحذير شديد: قد يتوقف جهازك عن العمل"
    $body = "اخترت $($danger.Count) تطبيق مصنف «خطر». هذه التطبيقات جزء من نظام جهازك نفسه، وليست تطبيقات عادية.`r`n`r`n$Title هذه التطبيقات قد يجعل جهازك يعلق عند التشغيل ولا يفتح، أو يفقد الشبكة أو الاتصال أو الشاشة. إذا حدث ذلك فقد لا يمكن إصلاحه إلا بإعادة ضبط المصنع، وإعادة ضبط المصنع تمسح كل صورك ورسائلك وبياناتك.`r`n`r`nإذا لم تكن تعرف ما هذا التطبيق بالضبط فلا تكمل، واضغط «إلغاء»."
  } else {
    $head = "تنبيه: قد تتوقف ميزة تستخدمها"
    $body = "اخترت $($warn.Count) تطبيق مصنف «بحذر». $Title هذه التطبيقات قد يوقف ميزة تستخدمها، مثل الإشعارات أو الحساب أو المزامنة أو الكاميرا.`r`n`r`nإذا لاحظت مشكلة بعد ذلك تستطيع إعادتها من زر «التراجع عن آخر عملية» أو «استعادة المحذوف»."
  }
  $lh = New-RtlLabel $head; $lh.Dock = 'None'; $lh.Font = $StrongFont
  if ($danger.Count) { $lh.ForeColor = $Theme.TextDangerOnSurface; $kind = 'Error' } else { $lh.ForeColor = $Theme.TextWarningOnSurface; $kind = 'Warning' }
  $lh.SetBounds($x, $y, ($W - (S 36)), (S 32)); $y += (S 36)
  $si = New-StatusIcon $kind; $si.Location = New-Object System.Drawing.Point(($x + $W - (S 24)), ($y - (S 36))); $f.Controls.Add($si)
  $bh = (Measure-Text $body $UiFont $W).Height + (S 8)
  $lb = New-RtlLabel $body; $lb.Dock = 'None'; $lb.SetBounds($x, $y, $W, $bh); $y += $bh + (S 8)
  # جدول التطبيقات: التصنيف واسم التطبيق بالعربي، واسم الحزمة من اليسار
  $list = New-Object System.Windows.Forms.DataGridView
  $list.AllowUserToAddRows = $false; $list.AllowUserToDeleteRows = $false; $list.AllowUserToResizeRows = $false; $list.ReadOnly = $true
  $list.RowHeadersVisible = $false; $list.ColumnHeadersVisible = $false; $list.SelectionMode = 'FullRowSelect'; $list.MultiSelect = $false
  $list.BorderStyle = 'FixedSingle'; $list.CellBorderStyle = 'SingleHorizontal'
  $list.RowTemplate.Height = (S 40); $list.ShowCellToolTips = $false; $list.RightToLeft = $UiRtl
  Set-GridColors $list $false; $list.AccessibleName = 'التطبيقات التي تحتاج انتباهك'
  # الرأس مخفي، وقارئ الشاشة يقرأ أسماء الأعمدة مع خلاياها
  $i0 = $list.Columns.Add('Cls', 'أمان الحذف'); $list.Columns[$i0].Width = (S 64)
  $i1 = $list.Columns.Add('Name', 'اسم التطبيق'); $list.Columns[$i1].Width = (S 200)
  $i2 = $list.Columns.Add('Pkg', 'اسم الحزمة'); $list.Columns[$i2].AutoSizeMode = 'Fill'
  foreach ($p in $danger) { $ri = $list.Rows.Add('خطر', $p.Label, $p.Package); Set-CellFill $list.Rows[$ri].Cells[0].Style $Theme.BgDanger }
  foreach ($p in $warn) { $ri = $list.Rows.Add('بحذر', $p.Label, $p.Package); Set-CellFill $list.Rows[$ri].Cells[0].Style $Theme.BgWarning }
  $list.Columns[0].DefaultCellStyle.Alignment = 'MiddleCenter'
  $list.Add_CellPainting({
    param($s2, $e2)
    if ($e2.RowIndex -lt 0 -or $e2.ColumnIndex -ne 2) { return }
    $e2.PaintBackground($e2.CellBounds, $false)
    $r = $e2.CellBounds; $r.Inflate(-(S 8), 0)
    [System.Windows.Forms.TextRenderer]::DrawText($e2.Graphics, [string]$e2.Value, $CaptionFont, $r, $Theme.TextOnElevatedSubtle, [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter, SingleLine, EndEllipsis, NoPrefix, NoPadding')
    $e2.Handled = $true
  })
  $list.Add_SelectionChanged({ $list.ClearSelection() })
  $chk = New-Object System.Windows.Forms.CheckBox
  $chk.RightToLeft = $UiRtl; $chk.Text = 'فهمت أن جهازي قد يتوقف عن العمل، وأتحمل المسؤولية'; $chk.Font = $StrongFont
  $bCancel = New-Btn 'إلغاء، لا أريد' $Theme.BgSecondary
  $bGo = New-Btn "$Title رغم التحذير" $Theme.BgDanger
  if ($danger.Count) { $bGo.Tag.Fill = $Theme.BgDangerStrong }
  $bottom = (S 560) - (S 16) - (S 40)
  $chkH = 0; if ($danger.Count) { $chkH = (S 40) }
  $list.SetBounds($x, $y, $W, ($bottom - $chkH - (S 8) - $y))
  if ($danger.Count) { $chk.SetBounds($x, ($bottom - $chkH), $W, (S 32)); $bGo.Enabled = $false; $chk.Add_CheckedChanged({ $bGo.Enabled = $chk.Checked; $bGo.Invalidate() }) }
  $half = [int](($W - (S 12)) / 2)
  $bGo.SetBounds(($x + $W - $half), $bottom, $half, (S 40))
  $bCancel.SetBounds($x, $bottom, $half, (S 40))
  $bCancel.DialogResult = 'Cancel'; $bGo.DialogResult = 'OK'
  $f.Controls.AddRange(@($lh, $lb, $list, $bGo, $bCancel))
  if ($danger.Count) { $f.Controls.Add($chk) }
  $f.CancelButton = $bCancel; $f.AcceptButton = $bCancel
  Add-DialogMargin $f
  Flip-Controls $f.Controls $f.ClientSize.Width
  $f.Add_Shown({ Set-TitleBar $this; $bCancel.Focus(); if ($Shot) { Save-Shot $this $Shot; $this.Close() } })
  $r = $f.ShowDialog($form)
  if ($r -eq 'OK') {
    if ($danger.Count) { Write-Log "وافق المستخدم على $Title $($danger.Count) تطبيق مصنف خطر." }
    return $true
  }
  return $false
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
  if ($BlockProtected) { if (-not (Confirm-Risky $pkgs $Title)) { return } }
  $msg = "سيُنفّذ «$Title» على $($pkgs.Count) تطبيق:`r`n`r`n" + ((@($pkgs | Select-Object -First 15) | ForEach-Object { $_.Package }) -join "`r`n")
  if ($pkgs.Count -gt 15) { $msg += "`r`n... و$($pkgs.Count - 15) غيرها" }
  if ($Warning) { $msg += "`r`n`r`n$Warning" }
  $msg += "`r`n`r`nهل تتابع؟"
  if (-not (Ask-YesNo $msg $Title -Danger:($Title -in 'حذف', 'مسح البيانات'))) { return }
  if (-not (Test-SameDevice)) { return }

  Set-Busy $true $Title
  $ok = 0; $fail = 0; $n = 0
  $opId = (Get-Date).ToString('yyyyMMddHHmmss')
  foreach ($p in $pkgs) {
    if ($script:OpCancel -or $script:OpAborted) { break }
    $n++; Set-Progress $n $pkgs.Count $p.Package
    $script:ActKind = ''; $script:ActTry = ''
    if (-not (Test-PackageName $p.Package)) { Write-Log "اسم حزمة غير صالح: $($p.Package)"; $fail++; continue }
    $res = & $Action $p
    if ($res -eq $true) { $ok++; if ($script:ActKind) { Add-OpHistory $opId $script:ActKind $p } }
    elseif (-not (Test-LinkLost) -and -not $script:OpAborted) { $fail++ }
    # أمر أُرسل ولم تصل نتيجته قد يكون نُفّذ في الجهاز، فيُسجَّل حتى يمكن التراجع عنه
    if ($res -ne $true -and $script:OpAborted -and $script:ActTry) { Add-OpHistory $opId $script:ActTry $p; Write-Log "لم تصل نتيجة الأمر، وقد يكون نُفّذ: $($p.Package)" }
    [System.Windows.Forms.Application]::DoEvents()
  }
  Set-Busy $false
  if (Complete-Op $Title $ok $fail $pkgs.Count) { Load-Apps }
}

# ---------- الإجراءات ----------
$ActDisable = {
  param($p)
  if ($p.State -eq $StEnabled) { $script:ActTry = 'disable' }
  $r = Invoke-Adb "shell pm disable-user --user 0 $($p.Package)"
  $ok = ($r.Text -match 'new state')
  if ($ok) { $script:ActKind = 'disable'; Write-Log "عُطّل: $($p.Package)" } else { Write-Fail "فشل التعطيل: $($p.Package)" $r.Text }
  return $ok
}
$ActEnable = {
  param($p)
  # التطبيق المحذوف لا يعود بالتفعيل، بل بالاستعادة
  if ($p.State -eq $StRemoved) { return (& $ActRestore $p) }
  $r = Invoke-Adb "shell pm enable --user 0 $($p.Package)"
  $ok = ($r.Text -match 'new state')
  if ($ok) { Write-Log "فُعّل: $($p.Package)" } else { Write-Fail "فشل التفعيل: $($p.Package)" $r.Text }
  return $ok
}
$ActUninstall = {
  param($p)
  $h = $null
  if (-not $p.IsSystem -and $p.State -ne $StRemoved) {
    if (Save-Backup $p) { Write-Log "حُفظت نسخة احتياطية على الكمبيوتر: $($p.Package)" }
    else { Write-Log "تعذّر حفظ نسخة احتياطية، فلم يُحذف: $($p.Package)"; return $false }
    if ($script:OpCancel) { $script:OpAborted = $true; Write-Log "طُلب الإيقاف قبل الحذف، فلم يُحذف: $($p.Package)"; return $false }
  }
  if ($p.State -ne $StRemoved) { $script:ActTry = 'uninstall' }
  if ($script:HelperReady) {
    $h = Invoke-Helper "uninstall $($p.Package)"
    if ($h.Out -match '(?m)^OK\t') { $script:ActKind = 'uninstall'; Write-Log "حُذف: $($p.Package)"; return $true }
    if ($script:OpAborted) { Write-Log "لم يكتمل الحذف: $($p.Package) ← $($h.Text)"; return $false }
    Write-Log "الأداة المساعدة لم تحذفه: $($p.Package) ← $($h.Text)"
  }
  $r = Invoke-Adb "shell pm uninstall -k --user 0 $($p.Package)"
  if ($r.Text -match 'Success') { $script:ActKind = 'uninstall'; Write-Log "حُذف للمستخدم الحالي: $($p.Package)"; return $true }
  # محذوف من قبل للمستخدم الحالي، فلا يُعد فشلا. وإن كان مثبتا في القائمة فقد حذفه أمر الأداة المساعدة ولم تصل نتيجته، فيُسجَّل
  if ($r.Text -match 'not installed for 0' -and -not (Test-Installed $p.Package)) {
    if ($script:ActTry -and -not $script:OpAborted) { $script:ActKind = 'uninstall'; Write-Log "حُذف: $($p.Package)"; return $true }
    Write-Log "محذوف من قبل: $($p.Package)"; return $true
  }
  $hint = Get-OemHint "$($h.Text) $($r.Text)"
  if ($p.IsSystem) {
    $r2 = Invoke-Adb "shell pm disable-user --user 0 $($p.Package)"
    if ($r2.Text -match 'new state') {
      $script:ActKind = 'disable'
      if ($script:Sdk -ge 37) { Write-Log "أندرويد 17 منع الحذف، فعُطّل بدلا منه: $($p.Package)" }
      else { Write-Log "تعذّر الحذف، فعُطّل بدلا منه: $($p.Package)" }
      if ($hint) { Write-Log "سبب منع الحذف: $hint" }
      return $true
    }
    Write-Fail "فشل الحذف والتعطيل: $($p.Package)" "$($r.Text) $($r2.Text)"
    return $false
  }
  Write-Fail "فشل الحذف: $($p.Package)" $r.Text
  return $false
}
# هل التطبيق مثبت فعلا للمستخدم الحالي؟ النجاح يُحكم عليه بهذا فقط، لا برسائل الأوامر
function Test-Installed([string]$Pkg) {
  $r = Invoke-Adb "shell pm list packages --user 0 $Pkg"
  return ($r.Out -match "(?m)^package:$([regex]::Escape($Pkg))\s*$")
}
$ActRestore = {
  param($p)
  # أولا من نسخة الجهاز، ثم بالأداة المساعدة، ثم من النسخة الاحتياطية على الكمبيوتر
  $r = Invoke-Adb "shell cmd package install-existing --user 0 $($p.Package)"
  $how = ''
  if (Test-Installed $p.Package) { $how = 'device' }
  if (-not $how -and $script:HelperReady) {
    $h = Invoke-Helper "reinstall $($p.Package)"
    if (Test-Installed $p.Package) { $how = 'device' }
  }
  if (-not $how -and (Test-PcBackup $p.Package)) {
    if ((Restore-FromPc $p) -and (Test-Installed $p.Package)) { $how = 'pc' }
  }
  if ($how) {
    # إن كان معطلا يُفعَّل أيضا
    $re = Invoke-Adb "shell pm enable --user 0 $($p.Package)"
    if ($re.Text -notmatch 'new state') { Write-Fail "استُعيد لكن تعذّر تفعيله: $($p.Package)" $re.Text; return $false }
    if ($how -eq 'pc') { Write-Log "استُعيد من النسخة الاحتياطية على الكمبيوتر: $($p.Package)" } else { Write-Log "استُعيد: $($p.Package)" }
    return $true
  }
  Write-Fail "فشلت الاستعادة: $($p.Package)" $r.Text
  return $false
}
$ActForceStop = {
  param($p)
  $r = Invoke-Adb "shell am force-stop $($p.Package)"
  $ok = ($r.Code -eq 0 -and -not $r.Err.Trim())
  if ($ok) { Write-Log "أُوقف: $($p.Package)" } else { Write-Log "فشل الإيقاف: $($p.Package) ← $($r.Text)" }
  return $ok
}
$ActClear = {
  param($p)
  $r = Invoke-Adb "shell pm clear --user 0 $($p.Package)"
  $ok = ($r.Text -match 'Success')
  if ($ok) { Write-Log "مُسحت بياناته: $($p.Package)" } else { Write-Fail "فشل مسح البيانات: $($p.Package)" $r.Text }
  return $ok
}

# ملف توقف سحبه في منتصفه لا يُترك في الكمبيوتر، حتى لا يُظن أنه سليم
function Remove-Partial([string]$Path) {
  if (Test-Path -LiteralPath $Path -PathType Leaf) { Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue }
}
# ما كان موجودا بالاسم نفسه لا يُستبدل إلا بعد موافقة المستخدم
function Get-PcConflicts([string[]]$Names, [string]$Dest) {
  return @($Names | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $Dest $_)) })
}
function Confirm-Overwrite([string[]]$Names) {
  $Names = @($Names | Where-Object { $_ })
  if ($Names.Count -eq 0) { return $true }
  $t = (@($Names | Select-Object -First 15)) -join "`r`n"
  if ($Names.Count -gt 15) { $t += "`r`n... و$($Names.Count - 15) غيرها" }
  return (Ask-YesNo "هذه الأسماء موجودة في المكان الذي اخترته، وستُستبدل ملفاتها:`r`n`r`n$t`r`n`r`nهل تتابع؟" 'استبدال' -Danger)
}
function Export-Apks {
  if (-not (Test-DeviceReady)) { return }
  $pkgs = @(Get-SelectedPackages)
  if ($pkgs.Count -eq 0) { Show-Info 'لم تحدد أي تطبيق.' 'Warning'; return }
  $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
  $dlg.Description = 'اختر مجلد حفظ ملفات APK'
  if ($dlg.ShowDialog($form) -ne 'OK') { return }
  if (-not (Confirm-Overwrite (Get-PcConflicts @($pkgs | ForEach-Object { $_.Package }) $dlg.SelectedPath))) { return }
  Set-Busy $true 'استخراج APK'
  $ok = 0; $fail = 0; $n = 0
  foreach ($p in $pkgs) {
    if ($script:OpCancel -or $script:OpAborted) { break }
    $n++; Set-Progress $n $pkgs.Count $p.Package
    $r = Invoke-Adb "shell pm path --user 0 $($p.Package)"
    $paths = @(($r.Out -split "`r?`n") | Where-Object { $_ -match '^package:' } | ForEach-Object { $_.Substring(8).Trim() })
    if ($script:OpAborted) { break }
    if ($paths.Count -eq 0) { Write-Log "لا يوجد ملف APK: $($p.Package) ← $($r.Text)"; $fail++; continue }
    $dest = Join-Path $dlg.SelectedPath $p.Package
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    $good = $true
    foreach ($ap in $paths) {
      $pr = Invoke-Adb "pull `"$ap`" `"$dest`""
      if ($pr.Killed) { Remove-Partial (Join-Path $dest ($ap -replace '^.*/', '')) }
      if ($pr.Code -ne 0) { $good = $false; Write-Log "فشل سحب ${ap}: $($p.Package) ← $($pr.Text)" }
    }
    if ($good) { $ok++; Write-Log "حُفظ في ${dest}: $($p.Package)" } elseif (-not $script:OpAborted) { $fail++ }
  }
  Set-Busy $false
  [void](Complete-Op 'استخراج APK' $ok $fail $pkgs.Count)
}

# حزم التطبيقات XAPK وAPKS وAPKM ملفات مضغوطة، فيها أجزاء APK للتطبيق وقد تكون معها ملفات بيانات OBB
$InstallRx = '(?i)\.(apk|apks|xapk|apkm)$'
$AbiRx = '(?i)(arm64[-_]v8a|armeabi[-_]v7a|armeabi|x86_64|x86)(?=(_\d+)?\.apk$)'

# يختار من أجزاء الحزمة ما يناسب جهازك. Abis معالجات الجهاز، والأفضل أولا
function Select-Splits([string[]]$Names, [string[]]$Abis) {
  $list = @($Names | Where-Object { $_ -match '(?i)\.apk$' -and $_ -notmatch '__MACOSX' })
  # ملفات bundletool: الأجزاء في مجلد splits، والبقية نسخ كاملة لأجهزة قديمة
  $sp = @($list | Where-Object { $_ -match '(?i)(^|/)splits/' })
  $uni = @($list | Where-Object { $_ -match '(?i)(^|/)universal\.apk$' })
  if ($sp.Count) {
    $best = @{}
    foreach ($n in $sp) {
      $key = $n; $ver = 1
      # الاسم مع _2 نسخة من الجزء نفسه لإصدار أندرويد أحدث
      if ($n -match '^(.*)_(\d+)\.apk$' -and $sp -contains ($Matches[1] + '.apk')) { $key = $Matches[1] + '.apk'; $ver = [int]$Matches[2] }
      if (-not $best.ContainsKey($key) -or $best[$key][0] -lt $ver) { $best[$key] = @($ver, $n) }
    }
    $keep = @($best.Values | ForEach-Object { $_[1] })
    $list = @($sp | Where-Object { $keep -contains $_ })
  } elseif ($uni.Count) { return [pscustomobject]@{ Files = @($uni[0]); Error = '' } }
  if ($list.Count -eq 0) { return [pscustomobject]@{ Files = @(); Error = 'empty' } }
  if ($list.Count -eq 1) { return [pscustomobject]@{ Files = $list; Error = '' } }
  $have = @{}
  foreach ($n in $list) { if ($n -match $AbiRx) { $have[$n] = $Matches[1].ToLower().Replace('-', '_') } }
  if ($have.Count) {
    $use = ''
    foreach ($ab in $Abis) { $k = $ab.Trim().ToLower().Replace('-', '_'); if ($k -and $have.Values -contains $k) { $use = $k; break } }
    if (-not $use) { return [pscustomobject]@{ Files = @(); Error = 'abi' } }
    $list = @($list | Where-Object { -not $have.ContainsKey($_) -or $have[$_] -eq $use })
  }
  return [pscustomobject]@{ Files = $list; Error = '' }
}

# نسخ جزء من الحزمة إلى ملف مؤقت على دفعات، فتبقى النافذة تستجيب ويعمل زر الإيقاف
function Copy-ZipEntry($Entry, [string]$Dest) {
  $in = $Entry.Open(); $out = $null
  try {
    $out = [IO.File]::Create($Dest); $buf = New-Object byte[] 1048576
    while (($got = $in.Read($buf, 0, $buf.Length)) -gt 0) {
      $out.Write($buf, 0, $got)
      [System.Windows.Forms.Application]::DoEvents()
      if ($script:Busy) { Update-OpBar }
      if ($script:OpCancel) { $script:OpAborted = $true; return $false }
    }
  } finally { if ($out) { $out.Dispose() }; $in.Dispose() }
  return $true
}
# يفك الحزمة في مجلد مؤقت، والأسماء داخلها لا تُستعمل مسارات في الكمبيوتر
function Expand-Bundle([string]$Path, [string]$Dir, [string[]]$Abis) {
  $res = [pscustomobject]@{ Files = @(); Obb = @(); Error = '' }
  try { $zip = [IO.Compression.ZipFile]::OpenRead($Path) } catch { $res.Error = 'zip'; return $res }
  try {
    $map = @{}; foreach ($en in $zip.Entries) { $map[$en.FullName.Replace('\', '/')] = $en }
    $sel = Select-Splits @($map.Keys | Sort-Object) $Abis
    if ($sel.Error) { $res.Error = $sel.Error; return $res }
    New-Item -ItemType Directory -Path $Dir -Force | Out-Null
    $i = 0
    foreach ($n in $sel.Files) {
      $f = Join-Path $Dir "part$i.apk"; $i++
      if (-not (Copy-ZipEntry $map[$n] $f)) { $res.Error = 'stop'; return $res }
      $res.Files += $f
    }
    foreach ($n in @($map.Keys | Sort-Object)) {
      if ($n -notmatch '^Android/obb/([A-Za-z0-9_]+(?:\.[A-Za-z0-9_]+)+)/([A-Za-z0-9_][A-Za-z0-9_.\-]*\.obb)$') { continue }
      $pk = $Matches[1]; $nm = $Matches[2]
      $f = Join-Path $Dir "data$i.obb"; $i++
      if (-not (Copy-ZipEntry $map[$n] $f)) { $res.Error = 'stop'; return $res }
      $res.Obb += [pscustomobject]@{ Local = $f; Package = $pk; Name = $nm }
    }
  } catch { $res.Error = 'read: ' + $_.Exception.Message }
  finally { $zip.Dispose() }
  return $res
}
# يحذف المجلد المؤقت الذي أنشأه البرنامج لفك الحزمة، ولا يقبل مجلدا غيره
function Remove-BundleTemp([string]$Dir) {
  if ($Dir -match '[\\/]XQ55-[0-9a-f]{32}$' -and (Test-Path -LiteralPath $Dir -PathType Container)) { Remove-Item -LiteralPath $Dir -Recurse -Force -ErrorAction SilentlyContinue }
}
function Get-BundleError([string]$Code) {
  switch ($Code) {
    'zip'   { return 'الملف تالف أو مشفر فلا يمكن فتحه. نزّله من جديد، أو نزّل التطبيق بصيغة أخرى.' }
    'empty' { return 'لا يوجد ملف APK داخل الحزمة.' }
    'abi'   { return 'هذه الحزمة لا تناسب معالج جهازك. نزّل نسخة أخرى من التطبيق تناسبه.' }
  }
  return ('تعذّر فك الحزمة: ' + ($Code -replace '^read: ', ''))
}

function Install-Apks {
  if (-not (Test-DeviceReady)) { return }
  $dlg = New-Object System.Windows.Forms.OpenFileDialog
  $dlg.Filter = 'ملفات التطبيقات|*.apk;*.apks;*.xapk;*.apkm'
  $dlg.Multiselect = $true
  $dlg.Title = 'اختر ملف تطبيق أو أكثر'
  if ($dlg.ShowDialog($form) -ne 'OK') { return }
  Install-Files @($dlg.FileNames)
}
# ملفات أُفلتت على النافذة: يُسأل المستخدم قبل التثبيت، لأن الإفلات قد يكون بالخطأ
function Install-Dropped([string[]]$Paths) {
  if ($script:Busy) { return }
  $files = @($Paths | Where-Object { $_ -match $InstallRx -and (Test-Path -LiteralPath $_ -PathType Leaf) })
  if ($files.Count -eq 0) { Show-Info 'الملفات التي أفلتها ليست تطبيقات. الصيغ المقبولة: APK وAPKS وXAPK وAPKM.' 'Warning'; return }
  if (-not (Test-DeviceReady)) { return }
  $names = (@($files | Select-Object -First 15) | ForEach-Object { [IO.Path]::GetFileName($_) }) -join "`r`n"
  if ($files.Count -gt 15) { $names += "`r`n... و$($files.Count - 15) غيرها" }
  if (Ask-YesNo "سيُثبّت في جهازك:`r`n`r`n$names`r`n`r`nهل تتابع؟" 'تثبيت') { Install-Files $files }
}
function Install-Files([string[]]$Paths) {
  $apks = @($Paths | Where-Object { $_ -match '(?i)\.apk$' }); $bundles = @($Paths | Where-Object { $_ -match '(?i)\.(apks|xapk|apkm)$' })
  $split = $false
  if ($apks.Count -gt 1) {
    $split = Ask-YesNo 'هل هذه الملفات أجزاء لتطبيق واحد من نوع Split APK؟ اختر «تطبيق واحد» لتثبيتها معا، أو «تطبيقات مستقلة» لتثبيت كل ملف وحده.' 'تطبيق واحد' 'تطبيقات مستقلة'
    if ($script:AskClosed) { return }
  }
  $jobs = @()
  if ($split) { $jobs += [pscustomobject]@{ Files = $apks; Bundle = $false } }
  else { foreach ($a in $apks) { $jobs += [pscustomobject]@{ Files = @($a); Bundle = $false } } }
  foreach ($b in $bundles) { $jobs += [pscustomobject]@{ Files = @($b); Bundle = $true } }
  if ($jobs.Count -eq 0) { return }
  if (-not (Test-SameDevice)) { return }
  Set-Busy $true 'تثبيت APK'
  $ok = 0; $fail = 0; $n = 0; $abis = $null; $hints = New-Object System.Collections.Generic.List[string]
  $tmpRoot = Join-Path ([IO.Path]::GetTempPath()) ('XQ55-' + [guid]::NewGuid().ToString('N'))
  try {
    foreach ($j in $jobs) {
      if ($script:OpCancel -or $script:OpAborted) { break }
      $n++; $name = [IO.Path]::GetFileName($j.Files[0]); Set-Progress $n $jobs.Count $name
      $files = $j.Files; $obb = @()
      if ($j.Bundle) {
        if (-not $abis) { $abis = @((Invoke-Adb 'shell getprop ro.product.cpu.abilist').Out.Trim() -split ',') }
        if ($script:OpAborted) { break }
        Write-Log "جارٍ فك الحزمة $name..."
        $x = Expand-Bundle $j.Files[0] $tmpRoot $abis
        if ($x.Error -eq 'stop') { break }
        if ($x.Error) {
          $fail++; $h = Get-BundleError $x.Error; Write-Log "فشل التثبيت: $name ← $h"
          if (-not $hints.Contains($h)) { $hints.Add($h) }
          Remove-BundleTemp $tmpRoot; continue
        }
        $files = $x.Files; $obb = $x.Obb
      }
      $quoted = ($files | ForEach-Object { "`"$_`"" }) -join ' '
      Write-Log "جارٍ تثبيت $name، وعدد أجزائه $($files.Count)..."
      if ($files.Count -gt 1) { $r = Invoke-Adb "install-multiple -r --user 0 $quoted" } else { $r = Invoke-Adb "install -r --user 0 $quoted" }
      if ($r.Text -match '(?m)^Success') {
        $good = $true
        foreach ($d in $obb) {
          $to = "/sdcard/Android/obb/$($d.Package)"
          $pr = Invoke-Adb "shell mkdir -p $to"
          if ($pr.Code -eq 0) { $pr = Invoke-Adb "push `"$($d.Local)`" $to/$($d.Name)" }
          if ($pr.Code -ne 0) { $good = $false; Write-Log "ثُبّت التطبيق لكن لم يكتمل نقل ملف بياناته، وقد لا يعمل: $($d.Name) ← $($pr.Text)"
            # يحدث في أندرويد 11، ففيه يُمنع إنشاء مجلد البيانات عبر ADB في بعض الأجهزة
            if ($pr.Text -match 'Permission denied|Operation not permitted') { $h = 'التطبيق مثبت، لكن جهازك منع نقل ملف بياناته OBB. افتح التطبيق فقد ينزّل بياناته بنفسه، وإلا فانقل الملف يدويا من جهازك.'; if (-not $hints.Contains($h)) { $hints.Add($h) } }
            break
          }
          Write-Log "نُقل ملف البيانات: $($d.Name)"
        }
        if ($good) { $ok++; Write-Log 'النتيجة: نجح التثبيت.' } elseif (-not $script:OpAborted) { $fail++ }
      }
      elseif (-not (Test-LinkLost) -and -not $script:OpAborted) {
        $fail++; Write-Fail 'فشل التثبيت' $r.Text
        $h = Get-OemHint $r.Text
        if ($h -and -not $hints.Contains($h)) { $hints.Add($h) }
      }
      if ($j.Bundle) { Remove-BundleTemp $tmpRoot }
      [System.Windows.Forms.Application]::DoEvents()
    }
  } finally { Remove-BundleTemp $tmpRoot; Set-Busy $false }
  $alive = Complete-Op 'تثبيت APK' $ok $fail $jobs.Count
  if ($hints.Count) { Show-Info ("لم يكتمل التثبيت.`r`n`r`n" + ($hints -join "`r`n`r`n")) 'Warning' }
  if ($alive) { Load-Apps }
}

function Save-List {
  $pkgs = @(Get-SelectedPackages)
  if ($pkgs.Count -eq 0) { Show-Info 'لم تحدد أي تطبيق لحفظه في القائمة.' 'Warning'; return }
  $dlg = New-Object System.Windows.Forms.SaveFileDialog
  $dlg.Filter = 'قائمة نصية (*.txt)|*.txt'
  $dlg.FileName = 'XQ55_List.txt'
  if ($dlg.ShowDialog($form) -ne 'OK') { return }
  [IO.File]::WriteAllLines($dlg.FileName, [string[]]($pkgs | ForEach-Object { $_.Package }), (New-Object System.Text.UTF8Encoding($false)))
  Write-Log "حُفظت قائمة من $($pkgs.Count) تطبيق في $($dlg.FileName)"
}

function Load-List {
  if ($Table.Rows.Count -eq 0) { Show-Info 'حمّل قائمة التطبيقات من الجهاز أولا.' 'Warning'; return }
  $dlg = New-Object System.Windows.Forms.OpenFileDialog
  $dlg.Filter = 'قائمة نصية (*.txt)|*.txt'
  if ($dlg.ShowDialog($form) -ne 'OK') { return }
  $wanted = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($l in [IO.File]::ReadAllLines($dlg.FileName)) { $x = $l.Trim(); if ($x -and -not $x.StartsWith('#')) { [void]$wanted.Add($x) } }
  $found = 0
  foreach ($row in $Table.Rows) {
    $row['Sel'] = $wanted.Contains([string]$row['Package'])
    if ($row['Sel']) { $found++ }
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
  if (-not (Test-Fit 576 420)) { return (Invoke-Fit 576 420 { Show-WifiDialog $PreviewPath }) }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = 'الاتصال عبر Wi-Fi'
  $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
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
    $ib[1].AccessibleName = $label
    $f.Controls.Add($l); $f.Controls.Add($ib[0])
    return $ib[1]
  }
  $tbPair = & $mk $y0 'عنوان الإقران IP:Port'
  $tbCode = & $mk ($y0 + (S 44)) 'رمز الإقران'
  $tbConn = & $mk ($y0 + (S 88)) 'عنوان الاتصال IP:Port'
  $yb = $y0 + (S 140)
  $f.ClientSize = New-Object System.Drawing.Size((S 560), ($yb + (S 48)))

  $btnPair = New-Btn 'إقران' $Theme.BgSecondary; $btnPair.Size = New-Object System.Drawing.Size((S 160), (S 32))
  $btnPair.Location = New-Object System.Drawing.Point((S 384), $yb); $btnPair.BackColor = $Theme.BgSecondary
  $btnConn = New-Btn 'اتصال' $Theme.BgSecondary; $btnConn.Size = New-Object System.Drawing.Size((S 160), (S 32))
  $btnConn.Location = New-Object System.Drawing.Point((S 200), $yb); $btnConn.BackColor = $Theme.BgSecondary
  $btnClose = New-Btn 'إغلاق' $Theme.BgSecondary; $btnClose.Size = New-Object System.Drawing.Size((S 160), (S 32))
  $btnClose.Location = New-Object System.Drawing.Point((S 16), $yb); $btnClose.BackColor = $Theme.BgSecondary
  $btnClose.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($btnPair, $btnConn, $btnClose))
  $btnPair.Tag.Fill = $Theme.BgPrimary
  Set-BtnIcon $btnPair 'link'; Set-BtnIcon $btnConn 'wireless'
  Add-DialogMargin $f
  Flip-Controls $f.Controls $f.ClientSize.Width
  $f.Add_Shown({ Set-TitleBar $this })
  $f.CancelButton = $btnClose

  $btnPair.Add_Click({ Safe {
    if ($script:Busy) { return }
    $a = $tbPair.Text.Trim(); $c = $tbCode.Text.Trim()
    if ($a -notmatch '^[0-9A-Za-z\.\-:\[\]]+:\d+$' -or $c -notmatch '^\d{4,10}$') { Show-Info 'تحقق من عنوان الإقران ورمز الإقران.' 'Warning'; return }
    $r = Invoke-Adb "pair $a $c" -NoSerial
    Write-Log ('الإقران: ' + $r.Text)
    Show-Info (Get-ShortReply $r.Text)
  } })
  $btnConn.Add_Click({ Safe {
    if ($script:Busy) { return }
    $a = $tbConn.Text.Trim()
    if ($a -notmatch '^[0-9A-Za-z\.\-:\[\]]+:\d+$') { Show-Info 'تحقق من عنوان الاتصال.' 'Warning'; return }
    $r = Invoke-Adb "connect $a" -NoSerial
    Write-Log ('الاتصال: ' + $r.Text)
    Refresh-Devices
    for ($i = 0; $i -lt $script:Serials.Count; $i++) { if ($script:Serials[$i][0] -eq $a) { $cbDevices.SelectedIndex = $i } }
    Show-Info (Get-ShortReply $r.Text)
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
  if ($r.Code -ne 0) { throw ('تعذّرت قراءة صلاحيات التطبيق: ' + $r.Text) }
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
  if (-not (Test-Fit 656 540)) { return (Invoke-Fit 656 540 { Show-Permissions $Shot }) }
  if (-not (Test-DeviceReady)) { return }
  $sel = @(Get-SelectedPackages)
  if ($sel.Count -ne 1) { Show-Info 'ضع علامة التحديد على تطبيق واحد فقط لعرض صلاحياته.' 'Warning'; return }
  $p = $sel[0]
  if ($p.State -eq $StRemoved) { Show-Info 'التطبيق محذوف للمستخدم الحالي، فلا صلاحيات له الآن.' 'Warning'; return }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = "صلاحيات $($p.Label)"
  $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $f.ClientSize = New-Object System.Drawing.Size((S 640), (S 520))
  $hint = New-RtlLabel 'نقرة على المربع أو مفتاح المسافة يمنح الصلاحية أو يسحبها فورا. الصلاحيات المعروضة هي التي يطلبها التطبيق ويمكن التحكم فيها.'
  $hint.Dock = 'None'; $hint.Font = $CaptionFont
  $hint.SetBounds((S 16), (S 8), (S 608), (S 48))
  $pg = New-Object System.Windows.Forms.DataGridView
  $pg.SetBounds((S 16), (S 60), (S 608), (S 392))
  $pg.AllowUserToAddRows = $false; $pg.AllowUserToDeleteRows = $false; $pg.AllowUserToResizeRows = $false
  $pg.RowHeadersVisible = $false; $pg.SelectionMode = 'FullRowSelect'; $pg.MultiSelect = $false
  $pg.BorderStyle = 'FixedSingle'; $pg.CellBorderStyle = 'SingleHorizontal'
  $pg.EnableHeadersVisualStyles = $false; $pg.ColumnHeadersDefaultCellStyle.Font = $StrongFont
  $pg.ColumnHeadersHeightSizeMode = 'DisableResizing'; $pg.ColumnHeadersHeight = (S 40)
  $pg.RowTemplate.Height = (S 36); Set-GridColors $pg; $pg.AccessibleName = 'صلاحيات التطبيق'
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
    $r = $e2.CellBounds; $r.Inflate(-(S 8), 0)
    [System.Windows.Forms.TextRenderer]::DrawText($e2.Graphics, [string]$e2.Value, $CaptionFont, $r, (Get-CellText $e2), [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter, SingleLine, EndEllipsis, NoPrefix, NoPadding')
    $e2.Handled = $true
  })
  $fill = {
    $pg.Rows.Clear()
    foreach ($x in (Get-AppPermissions $p.Package)) { [void]$pg.Rows.Add($x.Granted, $x.Name, $x.Perm) }
    if ($pg.Rows.Count -eq 0) { $hint.Text = 'هذا التطبيق لا يطلب صلاحيات يمكن التحكم فيها.' }
  }
  $toggle = {
    param([int]$Row)
    $perm = [string]$pg.Rows[$Row].Cells[2].Value
    $now = ($pg.Rows[$Row].Cells[0].Value -eq $true)
    if ($now) { $cmd = 'revoke' } else { $cmd = 'grant' }
    $r = Invoke-Adb "shell pm $cmd --user 0 $($p.Package) $perm"
    if ($r.Code -eq 0 -and -not $r.Err.Trim()) {
      $pg.Rows[$Row].Cells[0].Value = -not $now
      if ($now) { Write-Log "سُحبت صلاحية $perm من $($p.Package)" } else { Write-Log "مُنحت صلاحية $perm لـ $($p.Package)" }
    } else {
      $msg = "لم يقبل النظام تغيير هذه الصلاحية:`r`n" + (Get-ShortReply $r.Text)
      Write-Log "لم تتغير صلاحية $perm في $($p.Package):"
      foreach ($ln in ($r.Text -split "`r?`n")) { if ($ln.Trim()) { Add-LogLine $ln } }
      $h = Get-OemHint $r.Text
      if ($h) { $msg += "`r`n`r`n$h" }
      Show-Info $msg 'Warning'
    }
  }
  $pg.Add_CellMouseClick({ param($s2, $e2) if ($e2.RowIndex -ge 0 -and $e2.ColumnIndex -eq 0) { Safe { & $toggle $e2.RowIndex } } })
  # التنفيذ عند رفع المفتاح، فلا تتكرر الضغطة الطويلة
  $pg.Add_KeyDown({ param($s2, $e2) if ($e2.KeyCode -eq 'Space') { $e2.Handled = $true; $pg.Tag = 'space' } })
  $pg.Add_KeyUp({ param($s2, $e2) if ($e2.KeyCode -eq 'Space' -and $pg.Tag -eq 'space') { $e2.Handled = $true; $pg.Tag = $null; if ($pg.CurrentRow) { Safe { & $toggle $pg.CurrentRow.Index } } } })
  $bClose = New-Btn 'إغلاق' $Theme.BgSecondary
  $bClose.SetBounds((S 16), (S 468), (S 160), (S 32)); $bClose.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($hint, $pg, $bClose)); $f.CancelButton = $bClose
  Add-DialogMargin $f
  Flip-Controls $f.Controls $f.ClientSize.Width
  $f.Add_Shown({ Set-TitleBar $this; if ($Shot) { Save-Shot $this $Shot; $this.Close() } })
  & $fill
  [void]$f.ShowDialog($form)
}

# ---------- فحص التطبيقات المشبوهة ----------
# يبحث عن علامات تطبيقات التجسس والمراقبة والتطبيقات المدسوسة والصلاحيات الأعلى من الطبيعي، ولا يغير شيئا في الجهاز
$SpyPkg  = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$SpyCert = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$spyFile = Join-Path $PSScriptRoot 'assets\stalkerware.tsv'
if (Test-Path $spyFile) {
  foreach ($ln in [IO.File]::ReadAllLines($spyFile)) {
    if ($ln.StartsWith('#')) { continue }
    $f = $ln.Split("`t")
    if ($f.Count -ge 3) {
      if ($f[0] -eq 'P') { $SpyPkg[$f[1]] = $f[2] } elseif ($f[0] -eq 'C') { $SpyCert[$f[1].ToUpperInvariant()] = $f[2] }
    }
  }
}
$KnownStores = @('com.android.vending', 'com.sec.android.app.samsungapps', 'com.huawei.appmarket', 'com.xiaomi.market', 'com.xiaomi.mipicks',
  'com.heytap.market', 'com.oppo.market', 'com.bbk.appstore', 'com.amazon.venezia', 'org.fdroid.fdroid', 'com.aurora.store', 'com.hihonor.appmarket', 'com.transsion.phoenix')
$PermAr = @{
  READ_SMS = 'قراءة الرسائل'; RECEIVE_SMS = 'استقبال الرسائل'; SEND_SMS = 'إرسال الرسائل'; RECEIVE_MMS = 'رسائل الوسائط'
  READ_CALL_LOG = 'سجل المكالمات'; PROCESS_OUTGOING_CALLS = 'مراقبة المكالمات الصادرة'; ANSWER_PHONE_CALLS = 'الرد على المكالمات'
  RECORD_AUDIO = 'الميكروفون'; CAMERA = 'الكاميرا'; ACCESS_FINE_LOCATION = 'الموقع الدقيق'; ACCESS_BACKGROUND_LOCATION = 'الموقع في الخلفية'
  READ_CONTACTS = 'جهات الاتصال'; READ_PHONE_NUMBERS = 'رقم الهاتف'; BODY_SENSORS = 'حساسات الجسم'; READ_MEDIA_IMAGES = 'الصور'; READ_EXTERNAL_STORAGE = 'الملفات'
}
# الصلاحيات التي تعتمد عليها تطبيقات المراقبة عادة
$WatchPerms = @('READ_SMS', 'RECEIVE_SMS', 'READ_CALL_LOG', 'PROCESS_OUTGOING_CALLS', 'RECORD_AUDIO', 'ACCESS_BACKGROUND_LOCATION')
$ScanLevelText = @{ 3 = 'عالية'; 2 = 'متوسطة'; 1 = 'ملاحظة' }

function Get-PkgSet([string]$Text, $Known) {
  $h = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($m in [regex]::Matches([string]$Text, '[A-Za-z][\w]*(?:\.[\w]+)+')) { if ($Known.ContainsKey($m.Value)) { [void]$h.Add($m.Value) } }
  return ,$h
}
function Get-ComponentPkgs([string]$Text) {
  $h = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($it in ([string]$Text -split '[:\r\n]')) {
    $it = $it.Trim(); if (-not $it -or $it -eq 'null') { continue }
    $pk = ($it -split '[/;]')[0].Trim()
    if ($pk -match '^[A-Za-z][\w]*(\.[\w]+)+$') { [void]$h.Add($pk) }
  }
  return ,$h
}

# يجمع حقائق الجهاز ثم يقيّم كل تطبيق، والنتيجة قائمة مرتبة من الأخطر
function Get-ScanFindings {
  $apps = @{}
  $r = Invoke-Helper 'scan'
  foreach ($line in ($r.Out -split "`r?`n")) {
    $f = $line.Split("`t")
    if ($f.Count -ge 10 -and $f[0] -eq 'A') {
      $apps[$f[1]] = [pscustomobject]@{ Package = $f[1]; Label = $f[2]; Sys = ($f[3] -eq '1'); Upd = ($f[4] -eq '1'); Installer = $f[5]
        Launcher = ($f[6] -eq '1'); Certs = @($f[7].Split(',') | Where-Object { $_ }); Perms = @($f[8].Split(',') | Where-Object { $_ }) }
    }
  }
  if ($apps.Count -eq 0 -or $r.Out -notmatch '(?m)^END\t') { throw ('الأداة المساعدة لم تُرجع بيانات الفحص كاملة: ' + $r.Err.Trim()) }
  $sep = '@@XQ@@'
  $q = @('settings get secure enabled_accessibility_services', 'settings get secure enabled_notification_listeners', 'settings get secure enabled_input_methods',
    'settings get secure always_on_vpn_app', 'cmd role get-role-holders --user 0 android.app.role.SMS', 'cmd appops query-op --user 0 GET_USAGE_STATS allow',
    'cmd appops query-op --user 0 SYSTEM_ALERT_WINDOW allow', 'cmd appops query-op --user 0 REQUEST_INSTALL_PACKAGES allow', 'dumpsys device_policy')
  $r2 = Invoke-Adb ("shell `"" + (($q | ForEach-Object { "echo $sep; $_ 2>/dev/null" }) -join '; ') + "; echo $sep`"")
  $parts = @($r2.Out -split [regex]::Escape($sep))
  # الفاصل الأخير يؤكد أن كل الأوامر اكتملت، فلا تُبنى النتيجة على بيانات ناقصة
  if ($parts.Count -lt 11) { throw ('الأداة المساعدة لم تُرجع بيانات الفحص كاملة: ' + $r2.Err.Trim()) }
  $acc = Get-ComponentPkgs $parts[1]; $nls = Get-ComponentPkgs $parts[2]; $ime = Get-ComponentPkgs $parts[3]
  $vpn = Get-PkgSet $parts[4] $apps; $sms = Get-PkgSet $parts[5] $apps; $usage = Get-PkgSet $parts[6] $apps
  $overlay = Get-PkgSet $parts[7] $apps; $installer = Get-PkgSet $parts[8] $apps
  $dp = [string]$parts[9]
  $admins = New-Object 'System.Collections.Generic.HashSet[string]'
  # المسؤولون المفعلون يظهرون في سطر بصيغة الحزمة/الفئة: ، والمالك بصيغة admin=ComponentInfo{...}
  foreach ($m in [regex]::Matches($dp, '(?m)^\s+([A-Za-z][\w.]*)/[\w.$]+:\s*$')) { [void]$admins.Add($m.Groups[1].Value) }
  foreach ($m in [regex]::Matches($dp, 'admin=ComponentInfo\{([^/}]+)/')) { [void]$admins.Add($m.Groups[1].Value) }
  $owner = ''; if ($dp -match '(?s)Device Owner:.{0,400}?ComponentInfo\{([^/}]+)/') { $owner = $Matches[1] }
  $profOwner = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($m in [regex]::Matches($dp, '(?s)Profile Owner[^\r\n]*:.{0,400}?ComponentInfo\{([^/}]+)/')) { [void]$profOwner.Add($m.Groups[1].Value) }

  $out = New-Object System.Collections.ArrayList
  foreach ($a in $apps.Values) {
    $why = New-Object System.Collections.ArrayList
    $add = { param($l, $t) [void]$why.Add($t); if ($l -gt $script:lvTmp) { $script:lvTmp = $l } }
    $script:lvTmp = 0
    $p = $a.Package
    $spy = $null
    if ($SpyPkg.ContainsKey($p)) { $spy = $SpyPkg[$p] }
    foreach ($c in $a.Certs) { if (-not $spy -and $SpyCert.ContainsKey($c.ToUpperInvariant())) { $spy = $SpyCert[$c.ToUpperInvariant()] } }
    if ($spy) { & $add 3 "مدرج في قائمة تطبيقات التجسس المعروفة باسم $spy." }
    $user = -not $a.Sys
    if ($user) {
      $store = ($KnownStores -contains $a.Installer)
      $watch = @($a.Perms | Where-Object { $WatchPerms -contains $_ })
      $priv = 0
      if ($owner -eq $p) { & $add 3 'يتحكم في الجهاز كاملا بصفة مالك الجهاز Device Owner. هذا طبيعي فقط في أجهزة الشركات.' }
      elseif ($profOwner.Contains($p)) { & $add 2 'يدير ملف عمل أو ملفا مراقبا في الجهاز Profile Owner.' }
      if ($admins.Contains($p) -and $owner -ne $p) { $priv++; & $add 2 'مسؤول جهاز Device Admin، فيصعب حذفه ويستطيع قفل الجهاز أو مسح بياناته.' }
      if ($acc.Contains($p)) { $priv++; & $add 2 'مفعل له خدمة إمكانية الوصول، فيستطيع قراءة كل ما على الشاشة والضغط بدلا منك.' }
      if ($nls.Contains($p)) { $priv++; & $add 2 'يقرأ كل إشعاراتك وما فيها من رسائل ورموز تحقق.' }
      if ($ime.Contains($p)) { $priv++; & $add 2 'لوحة مفاتيح من خارج النظام، ترى كل ما تكتبه ومنه كلمات المرور.' }
      if ($sms.Contains($p)) { $priv++; & $add 2 'هو تطبيق الرسائل الافتراضي، فيقرأ كل رسائلك ويرسل باسمك.' }
      if ($vpn.Contains($p)) { & $add 2 'شبكة VPN دائمة، فكل إنترنت الجهاز يمر عبره.' }
      if ($usage.Contains($p)) { & $add 1 'يعرف التطبيقات التي تستخدمها ومتى تستخدمها.' }
      if ($installer.Contains($p)) { & $add 1 'مسموح له بتثبيت تطبيقات أخرى.' }
      if ($overlay.Contains($p) -and -not $store) { & $add 1 'يستطيع الظهور فوق التطبيقات الأخرى.' }
      if ($p -match '^(android|com\.android|com\.google\.android)\.' -and -not $store) { & $add 3 'اسم حزمته يشبه حزم النظام، لكنه ليس من النظام ولم يُثبت من متجر.' }
      elseif (-not $store -and $a.Label -match '(?i)^(system|android|settings|update|system ?update|google ?services?|services?|wi-?fi|sync|security|الإعدادات|إعدادات|النظام|تحديث|تحديث النظام|خدمات|خدمة)( |$)') { & $add 2 "اسمه $($a.Label) يوحي بأنه جزء من النظام، لكنه ليس من النظام." }
      if ($watch.Count -ge 3 -or ($watch.Count -ge 2 -and -not $store)) { & $add 2 ('يملك صلاحيات مراقبة: ' + (($watch | ForEach-Object { $PermAr[$_] }) -join '، ') + '.') }
      if (-not $a.Launcher -and ($priv -gt 0 -or $watch.Count -ge 2)) { & $add 3 'مخفي بلا أيقونة في قائمة التطبيقات، ومع ذلك يملك صلاحيات حساسة. هذه أوضح علامة لتطبيقات التجسس.' }
      elseif (-not $a.Launcher -and -not $store) { & $add 1 'ليس له أيقونة في قائمة التطبيقات.' }
      if ($priv -ge 2 -and -not $store) { & $add 3 'يجمع أكثر من صلاحية مراقبة عالية، ولم يُثبت من متجر.' }
      if (-not $store -and $why.Count -gt 0) {
        if ($a.Installer) { [void]$why.Add("ثُبّت بواسطة $($a.Installer) وليس من متجر معروف.") } else { [void]$why.Add('ثُبّت من ملف أو من كمبيوتر وليس من متجر.') }
      }
    }
    if ($script:lvTmp -gt 0) {
      $lbl = $a.Label; if (-not $lbl) { $lbl = $p }
      [void]$out.Add([pscustomobject]@{ Level = $script:lvTmp; Label = $lbl; Package = $p; Why = ($why -join "`r`n") })
    }
  }
  return @($out | Sort-Object @{ Expression = 'Level'; Descending = $true }, Label)
}

function Start-SuspiciousScan {
  if (-not (Test-DeviceReady)) { return }
  if (-not $script:HelperReady) { Init-Helper }
  if (-not $script:HelperReady) { Show-Info 'الفحص يحتاج الأداة المساعدة على الجهاز، ولم تعمل. افصل الجهاز وصله من جديد ثم حاول.' 'Warning'; return }
  Set-Busy $true 'فحص التطبيقات'
  Write-Log 'جارٍ فحص التطبيقات بحثا عن تطبيقات مشبوهة...'
  $res = @()
  try { $res = @(Get-ScanFindings) } catch { if (-not $script:OpAborted) { Set-Busy $false; Write-Log ([string]$_); Show-Info 'تعذر إكمال الفحص. افصل الجهاز وصله من جديد ثم حاول.' 'Warning'; return } }
  Set-Busy $false
  # فحص لم يكتمل لا تُعرض نتيجته، حتى لا يبدو جهازك سليما وهو لم يُفحص
  if ($script:OpAborted) { Write-Log 'توقف الفحص قبل أن يكتمل، فلا نتيجة له.'; if ($script:OpHung) { Show-Hung }; return }
  $hi = @($res | Where-Object { $_.Level -eq 3 }).Count; $md = @($res | Where-Object { $_.Level -eq 2 }).Count
  Write-Log "انتهى الفحص: خطورة عالية $hi، متوسطة $md، ملاحظات $($res.Count - $hi - $md)."
  Show-ScanResult $res
}

function Show-ScanResult($Res, [string]$Shot) {
  if (-not (Test-Fit 916 640)) { return (Invoke-Fit 916 640 { Show-ScanResult $Res $Shot }) }
  $hi = @($Res | Where-Object { $_.Level -eq 3 }).Count; $md = @($Res | Where-Object { $_.Level -eq 2 }).Count
  $f = New-Object System.Windows.Forms.Form
  $f.Text = 'فحص التطبيقات المشبوهة'
  $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $FH = (S 620); $f.ClientSize = New-Object System.Drawing.Size((S 900), $FH)
  $W = (S 868); $x = (S 16); $y = (S 12)
  if ($hi) { $head = "تحذير: وُجد $hi تطبيق مشبوه بدرجة عالية"; $col = $Theme.TextDangerOnSurface; $kind = 'Error' }
  elseif ($md) { $head = "تنبيه: $md تطبيق يملك صلاحيات حساسة، راجعها"; $col = $Theme.TextWarningOnSurface; $kind = 'Warning' }
  else { $head = 'لم يُعثر على تطبيق مشبوه'; $col = $Theme.TextSuccessOnSurface; $kind = 'Success' }
  $body = 'الفحص يبحث عن تطبيقات التجسس المعروفة، والتطبيقات المخفية بلا أيقونة، والتطبيقات التي تنتحل اسم النظام، والتطبيقات التي تملك صلاحيات أعلى من الطبيعي. ظهور تطبيق هنا لا يعني أنه ضار، فاقرأ السبب واسأل نفسك: هل ثبته أنا وهل أعرفه؟ وعدم ظهور شيء لا يضمن خلو الجهاز تماما.'
  if ($hi) { $body += "`r`n`r`nإذا وجدت تطبيقا لا تعرفه بدرجة عالية فحدده ثم اضغط «تعطيل»، وغيّر كلمة مرور حسابك في Google من جهاز آخر." }
  $lh = New-RtlLabel $head; $lh.Dock = 'None'; $lh.Font = $StrongFont; $lh.ForeColor = $col
  $lh.SetBounds($x, $y, ($W - (S 36)), (S 32)); $y += (S 36)
  $si = New-StatusIcon $kind; $si.Location = New-Object System.Drawing.Point(($x + $W - (S 24)), ($y - (S 36))); $f.Controls.Add($si)
  $bh = (Measure-Text $body $UiFont $W).Height + (S 8)
  $lb = New-RtlLabel $body; $lb.Dock = 'None'; $lb.SetBounds($x, $y, $W, $bh); $y += $bh + (S 8)
  $list = New-Object System.Windows.Forms.DataGridView
  $list.AllowUserToAddRows = $false; $list.AllowUserToDeleteRows = $false; $list.AllowUserToResizeRows = $false; $list.ReadOnly = $true
  $list.RowHeadersVisible = $false; $list.SelectionMode = 'FullRowSelect'; $list.MultiSelect = $false
  $list.BorderStyle = 'FixedSingle'; $list.CellBorderStyle = 'SingleHorizontal'
  $list.EnableHeadersVisualStyles = $false; $list.ColumnHeadersDefaultCellStyle.Font = $StrongFont
  $list.ColumnHeadersHeightSizeMode = 'DisableResizing'; $list.ColumnHeadersHeight = (S 40); $list.RightToLeft = $UiRtl; $list.ShowCellToolTips = $false
  Set-GridColors $list $false; $list.AccessibleName = 'نتيجة الفحص'
  $list.DefaultCellStyle.WrapMode = 'True'; $list.AutoSizeRowsMode = 'AllCells'
  $list.DefaultCellStyle.Padding = New-Object System.Windows.Forms.Padding((S 8), (S 8), (S 8), (S 8))
  $i0 = $list.Columns.Add('Lvl', 'الخطورة'); $list.Columns[$i0].Width = (S 84)
  $i1 = $list.Columns.Add('Name', 'التطبيق'); $list.Columns[$i1].Width = (S 170)
  $i2 = $list.Columns.Add('Pkg', 'اسم الحزمة'); $list.Columns[$i2].Width = (S 250)
  $i3 = $list.Columns.Add('Why', 'السبب'); $list.Columns[$i3].AutoSizeMode = 'Fill'
  foreach ($c in $list.Columns) { $c.SortMode = 'NotSortable'; $c.Resizable = 'False' }
  $list.Columns[0].DefaultCellStyle.Alignment = 'MiddleCenter'
  foreach ($it in $Res) {
    $ri = $list.Rows.Add($ScanLevelText[[int]$it.Level], $it.Label, $it.Package, $it.Why)
    $fill = $Theme.BgMuted; if ($it.Level -eq 3) { $fill = $Theme.BgDangerStrong } elseif ($it.Level -eq 2) { $fill = $Theme.BgWarning }
    Set-CellFill $list.Rows[$ri].Cells[0].Style $fill
  }
  $list.Add_CellPainting({
    param($s2, $e2)
    if ($e2.RowIndex -lt 0 -or $e2.ColumnIndex -ne 2) { return }
    $e2.PaintBackground($e2.CellBounds, $false)
    $r = $e2.CellBounds; $r.Inflate(-(S 8), 0)
    [System.Windows.Forms.TextRenderer]::DrawText($e2.Graphics, [string]$e2.Value, $CaptionFont, $r, $Theme.TextOnElevatedSubtle, [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter, SingleLine, EndEllipsis, NoPrefix, NoPadding')
    $e2.Handled = $true
  })
  $list.Add_SelectionChanged({ $list.ClearSelection() })
  $bottom = $FH - (S 16) - (S 36)
  $list.SetBounds($x, $y, $W, ($bottom - (S 8) - $y))
  if ($Res.Count -eq 0) { $list.Visible = $false }
  $bw = [int](($W - (S 24)) / 3)
  $bClose = New-Btn 'إغلاق' $Theme.BgSecondary
  $bMark = New-Btn 'تحديدها في القائمة' $Theme.BgPrimary
  $bSaveR = New-Btn 'حفظ التقرير' $Theme.BgSecondary
  $bMark.SetBounds(($x + $W - $bw), $bottom, $bw, (S 36))
  $bSaveR.SetBounds(($x + $W - 2 * $bw - (S 12)), $bottom, $bw, (S 36))
  $bClose.SetBounds($x, $bottom, $bw, (S 36))
  $bClose.DialogResult = 'Cancel'
  Set-BtnIcon $bMark 'check-box-with-check'; Set-BtnIcon $bSaveR 'floppy-disk'
  if ($Res.Count -eq 0) { $bMark.Enabled = $false; $bSaveR.Enabled = $false }
  $bMark.Add_Click({ Safe {
    $marked = 0
    if ($Table.Rows.Count -eq 0) { Load-Apps }
    $cbFilter.SelectedIndex = 0; $tbSearch.Text = ''
    foreach ($drv in $Table.DefaultView) { $drv.Row['Sel'] = $false }
    foreach ($it in $Res) { $dr = $Table.Rows.Find($it.Package); if ($dr) { $dr['Sel'] = $true; $marked++ } }
    Apply-Filter
    Write-Log "حُدد $marked تطبيق من نتيجة الفحص. راجعها ثم اختر الإجراء."
    $f.Close()
  } })
  $bSaveR.Add_Click({ Safe {
    $dlg = New-Object System.Windows.Forms.SaveFileDialog
    $dlg.Filter = 'ملف نصي (*.txt)|*.txt'; $dlg.FileName = 'XQ55 فحص التطبيقات ' + (Get-Date -Format 'yyyy-MM-dd') + '.txt'
    if ($dlg.ShowDialog($f) -ne 'OK') { return }
    $t = @("$AppName $AppVersion - فحص التطبيقات المشبوهة", (Get-Date -Format 'yyyy-MM-dd HH:mm'), $head, '')
    foreach ($it in $Res) { $t += "[$($ScanLevelText[[int]$it.Level])] $($it.Label) - $($it.Package)"; $t += ($it.Why -split "`r`n" | ForEach-Object { "  $_" }); $t += '' }
    [IO.File]::WriteAllLines($dlg.FileName, $t, (New-Object System.Text.UTF8Encoding($true)))
    Write-Log "حُفظ تقرير الفحص: $($dlg.FileName)"
  } })
  $f.Controls.AddRange(@($lh, $lb, $list, $bMark, $bSaveR, $bClose)); $f.CancelButton = $bClose
  Add-DialogMargin $f
  Flip-Controls $f.Controls $f.ClientSize.Width
  $f.Add_Shown({ Set-TitleBar $this; if ($Shot) { Save-Shot $this $Shot; $this.Close() } })
  [void]$f.ShowDialog($form)
}

# ---------- متصفح ملفات الجهاز ----------
# يعرض ملفات الجهاز ويسحب المحدد منها إلى الكمبيوتر، مثل الخطوط والنغمات والتطبيقات، ويرفع ملفات إلى التخزين الداخلي
$FilePlaces = @(
  @('التخزين الداخلي', '/sdcard/'),
  @('التنزيلات', '/sdcard/Download/'),
  @('الصور والفيديو', '/sdcard/DCIM/'),
  @('النغمات المحفوظة', '/sdcard/Ringtones/'),
  @('نغمات النظام', '/system/media/audio/'),
  @('نغمات الشركة', '/product/media/audio/'),
  @('خطوط النظام', '/system/fonts/'),
  @('خطوط الشركة', '/product/fonts/'),
  @('التطبيقات المثبتة', '::apps'),
  @('تطبيقات النظام', '/system/app/'),
  @('تطبيقات النظام الأساسية', '/system/priv-app/'),
  @('تطبيقات الشركة', '/product/app/')
)
$AppsPlace = '::apps'
$FileKindText = @{ dir = 'مجلد'; link = 'اختصار'; file = 'ملف'; app = 'تطبيق'; sysapp = 'تطبيق نظام' }

# مسار الجهاز داخل علامتي اقتباس مفردة لأوامر الجهاز، مع حماية علامة الاقتباس المزدوجة لسطر أوامر ويندوز
function ConvertTo-DevicePath([string]$Path) {
  $q = "'" + ($Path -replace "'", "'\''") + "'"
  return ($q -replace '"', '\"')
}
function Format-Size([int64]$Bytes) {
  if ($Bytes -ge 1GB) { return ('{0:0.0} GB' -f ($Bytes / 1GB)) }
  if ($Bytes -ge 1MB) { return ('{0:0.0} MB' -f ($Bytes / 1MB)) }
  if ($Bytes -ge 1KB) { return ('{0:0} KB' -f ($Bytes / 1KB)) }
  return "$Bytes B"
}
function Get-FileIconName($It) {
  if ($It.Kind -eq 'dir') { return 'folder' }
  if ($It.Kind -eq 'link') { return 'link' }
  if ($It.Kind -eq 'app' -or $It.Kind -eq 'sysapp' -or $It.Name -match '\.(apk|apks|xapk)$') { return 'apps' }
  if ($It.Name -match '(?i)\.(ttf|otf|ttc)$') { return 'font' }
  if ($It.Name -match '(?i)\.(mp3|ogg|wav|m4a|aac|flac|opus|amr|mid)$') { return 'music' }
  return 'document'
}

# محتوى مجلد في الجهاز من أمر ls، مع رسالة الخطأ إن لم يمكن قراءته
$LinkError = 'تعذّرت القراءة من جهازك. تأكد من الاتصال ثم اضغط «تحديث».'
function Get-RemoteDir([string]$Path) {
  if (-not $Path.EndsWith('/')) { $Path += '/' }
  $r = Invoke-Adb ("shell `"ls -la " + (ConvertTo-DevicePath $Path) + " 2>&1; echo; echo XQEND`"")
  $items = New-Object System.Collections.ArrayList
  $err = ''
  foreach ($ln in ($r.Out -split "`r?`n")) {
    if ($ln -match '^([dlcbsp-])[rwxsStT-]{9}\S*\s+\d+\s+\S+\s+\S+\s+(\d+)\s+(\d{4}-\d{2}-\d{2} \d{2}:\d{2})\s(.+)$') {
      $t = $Matches[1]; $size = [int64]$Matches[2]; $date = $Matches[3]; $name = $Matches[4]; $target = ''
      if ($t -eq 'l' -and $name -match '^(.*?) -> (.*)$') { $name = $Matches[1]; $target = $Matches[2] }
      if ($name -eq '.' -or $name -eq '..') { continue }
      $kind = 'file'; if ($t -eq 'd') { $kind = 'dir' } elseif ($t -eq 'l') { $kind = 'link' }
      [void]$items.Add([pscustomobject]@{ Name = $name; Kind = $kind; Size = $size; Date = $date; Path = $Path + $name; Target = $target; Package = '' })
    } elseif ($ln -match 'Permission denied') { $err = 'لا توجد صلاحية لقراءة هذا المجلد. الملفات المحمية في أندرويد لا تُقرأ بدون روت.' }
    elseif ($ln -match 'No such file') { $err = 'هذا المجلد غير موجود في جهازك.' }
    elseif ($ln -match 'Not a directory') { $err = 'notdir' }
  }
  # رسالة الخطأ فقط إذا لم يُقرأ شيء، فبعض المجلدات تُقرأ جزئيا
  if ($items.Count -gt 0 -and $err -ne 'notdir') { $err = '' }
  # غياب السطر الأخير يعني أن الاتصال انقطع، فلا يُعرض المجلد فارغا أو ناقصا
  if ($r.Out -notmatch '(?m)^XQEND') { $items.Clear(); $err = $LinkError }
  $sorted = @($items | Sort-Object @{ Expression = { if ($_.Kind -eq 'file') { 1 } else { 0 } } }, @{ Expression = { $_.Name.ToLowerInvariant() } })
  return [pscustomobject]@{ Path = $Path; Items = $sorted; Error = $err }
}

# التطبيقات المثبتة مع مسار ملف APK الأساسي لكل تطبيق
function Get-InstalledApkItems {
  $user = New-Object 'System.Collections.Generic.HashSet[string]'
  $r3 = Invoke-Adb 'shell pm list packages -3 --user 0'; $rf = Invoke-Adb 'shell pm list packages -f --user 0'
  if ($r3.Code -ne 0 -or $rf.Code -ne 0) { return [pscustomobject]@{ Path = $AppsPlace; Items = @(); Error = $LinkError } }
  foreach ($ln in ($r3.Out -split "`r?`n")) { if ($ln -match '^package:(\S+)') { [void]$user.Add($Matches[1]) } }
  $items = New-Object System.Collections.ArrayList
  foreach ($ln in ($rf.Out -split "`r?`n")) {
    if ($ln -match '^package:(.+)=([A-Za-z0-9_.]+)\s*$') {
      $apk = $Matches[1]; $pkg = $Matches[2]
      $label = $pkg
      $dr = $Table.Rows.Find($pkg)
      if ($dr -and [string]$dr['Label']) { $label = [string]$dr['Label'] }
      $kind = 'sysapp'; if ($user.Contains($pkg)) { $kind = 'app' }
      [void]$items.Add([pscustomobject]@{ Name = $label; Kind = $kind; Size = -1; Date = ''; Path = $apk; Target = ''; Package = $pkg })
    }
  }
  $sorted = @($items | Sort-Object @{ Expression = { if ($_.Kind -eq 'app') { 0 } else { 1 } } }, @{ Expression = { $_.Name.ToLowerInvariant() } })
  return [pscustomobject]@{ Path = $AppsPlace; Items = $sorted; Error = '' }
}

# يسحب العناصر إلى مجلد في الكمبيوتر: المجلد بكل ما فيه، والتطبيق بكل ملفات APK الخاصة به
function Invoke-PullItems($Items, [string]$Dest) {
  # المسار المنتهي بالشرطة مثل D:\ يفسد علامة التنصيص في سطر الأوامر
  if ($Dest.EndsWith('\')) { $Dest += '.' }
  $ok = 0; $fail = 0; $n = 0
  foreach ($it in $Items) {
    if ($script:OpCancel -or $script:OpAborted) { break }
    $n++; Set-Progress $n @($Items).Count ([string]$it.Name)
    if ($it.Package) {
      $r = Invoke-Adb "shell pm path --user 0 $($it.Package)"
      $paths = @(($r.Out -split "`r?`n") | Where-Object { $_ -match '^package:' } | ForEach-Object { $_.Substring(8).Trim() })
      if ($script:OpAborted) { break }
      if ($paths.Count -eq 0) { $fail++; Write-Log "لا يوجد ملف APK: $($it.Package)"; continue }
      if ($paths.Count -eq 1) {
        $one = Join-Path $Dest ($it.Package + '.apk')
        $pr = Invoke-Adb "pull `"$($paths[0])`" `"$one`""; $good = ($pr.Code -eq 0)
        if ($pr.Killed) { Remove-Partial $one }
      }
      else {
        $d = Join-Path $Dest $it.Package; New-Item -ItemType Directory -Path $d -Force | Out-Null
        $good = $true
        foreach ($ap in $paths) {
          $pr = Invoke-Adb "pull `"$ap`" `"$d`""; if ($pr.Code -ne 0) { $good = $false }
          if ($pr.Killed) { Remove-Partial (Join-Path $d ($ap -replace '^.*/', '')) }
        }
      }
    } else {
      $pr = Invoke-Adb ("pull `"" + ($it.Path -replace '"', '\"') + "`" `"$Dest`"")
      $good = ($pr.Code -eq 0)
      if ($pr.Killed) {
        if ($it.Kind -eq 'dir') { Write-Log "توقف سحب المجلد في منتصفه، وقد يكون آخر ملف فيه ناقصا: $($it.Path)" }
        else { Remove-Partial (Join-Path $Dest ([string]$it.Name)) }
      }
    }
    if ($good) { $ok++; Write-Log "سُحب: $($it.Path)" } elseif (-not $script:OpAborted) { $fail++; Write-Log "فشل السحب: $($it.Path) ← $($pr.Text)" }
  }
  return @($ok, $fail)
}
function Test-WritablePlace([string]$Path) { return ($Path -match '^/(sdcard|storage/emulated/0|storage/self/primary)(/|$)') }

function Show-FileBrowser([string]$Shot) {
  if (-not (Test-Fit 760 480)) { return (Invoke-Fit 760 480 { Show-FileBrowser $Shot }) }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = 'ملفات الجهاز'
  $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
  $f.StartPosition = 'CenterParent'; $f.MinimizeBox = $false
  $area = Get-ScreenArea
  $f.MinimumSize = New-Object System.Drawing.Size([math]::Min((S 760), $area.Width), [math]::Min((S 480), $area.Height))
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $f.ClientSize = New-Object System.Drawing.Size([math]::Min((S 1000), $area.Width - (SD 20)), [math]::Min((S 640), $area.Height - (SD 48)))
  $script:FbItems = @(); $script:FbPath = '/sdcard/'

  $lblPlace = New-RtlLabel 'المكان:'; $lblPlace.Dock = 'None'
  $cbPlace = New-Object System.Windows.Forms.ComboBox
  $cbPlace.DropDownStyle = 'DropDownList'; $cbPlace.RightToLeft = $UiRtl; $cbPlace.BackColor = $Theme.BgSecondary
  Set-ComboRtl $cbPlace
  foreach ($pl in $FilePlaces) { [void]$cbPlace.Items.Add($pl[0]) }
  $bUp = New-Btn 'للأعلى' $Theme.BgSecondary; Set-BtnIcon $bUp 'arrow-up'
  $bRef = New-Btn 'تحديث' $Theme.BgSecondary; Set-BtnIcon $bRef 'counterclockwise-arrows-button'
  $pathBox = New-InputBox $true $MonoFont
  $pathPanel = $pathBox[0]; $tbPath = $pathBox[1]; $pathPanel.Dock = 'None'
  $tbPath.AccessibleName = 'مسار المجلد في الجهاز'; $cbPlace.AccessibleName = 'المكان'

  $fg = New-Object System.Windows.Forms.DataGridView
  $fg.AllowUserToAddRows = $false; $fg.AllowUserToDeleteRows = $false; $fg.AllowUserToResizeRows = $false; $fg.ReadOnly = $true
  $fg.RowHeadersVisible = $false; $fg.SelectionMode = 'FullRowSelect'; $fg.MultiSelect = $false
  $fg.BorderStyle = 'FixedSingle'; $fg.CellBorderStyle = 'SingleHorizontal'
  $fg.EnableHeadersVisualStyles = $false; $fg.ColumnHeadersDefaultCellStyle.Font = $StrongFont
  $fg.ColumnHeadersHeightSizeMode = 'DisableResizing'; $fg.ColumnHeadersHeight = (S 40); $fg.RightToLeft = $UiRtl
  Set-GridColors $fg; $fg.AccessibleName = 'ملفات الجهاز'
  $fg.RowTemplate.Height = (S 40); $fg.ShowCellToolTips = $false
  $cSel = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
  $cSel.Name = 'Sel'; $cSel.HeaderText = 'تحديد'; $cSel.Width = (S 64); $cSel.ReadOnly = $true
  [void]$fg.Columns.Add($cSel)
  $cIco = New-Object System.Windows.Forms.DataGridViewImageColumn
  $cIco.Name = 'Icon'; $cIco.HeaderText = ''; $cIco.Width = (S 40); $cIco.ImageLayout = 'Normal'
  $cIco.DefaultCellStyle.Alignment = 'MiddleCenter'; $cIco.DefaultCellStyle.NullValue = $null; $cIco.Description = 'أيقونة النوع'
  # الأيقونة بلون نص ويندوز، فتبقى خلفيتها كما هي في الصف المحدد
  if ($HighContrast) { $cIco.DefaultCellStyle.SelectionBackColor = $Theme.BgElevated }
  [void]$fg.Columns.Add($cIco)
  $i = $fg.Columns.Add('Name', 'الاسم'); $fg.Columns[$i].AutoSizeMode = 'Fill'; $fg.Columns[$i].MinimumWidth = (S 200)
  $i = $fg.Columns.Add('Kind', 'النوع'); $fg.Columns[$i].Width = (S 110)
  $i = $fg.Columns.Add('Size', 'الحجم'); $fg.Columns[$i].Width = (S 110)
  $i = $fg.Columns.Add('Date', 'التاريخ'); $fg.Columns[$i].Width = (S 160)
  foreach ($c in $fg.Columns) { $c.SortMode = 'NotSortable'; $c.Resizable = 'False' }
  $fg.Columns['Name'].Resizable = 'True'
  # العربي من اليمين والإنجليزي من اليسار، مثل الجدول الرئيسي
  $fg.Add_CellPainting({
    param($s2, $e2)
    if ($e2.ColumnIndex -lt 0) { return }
    $nm = $fg.Columns[$e2.ColumnIndex].Name
    if ($nm -eq 'Sel' -or $nm -eq 'Icon') { return }
    $e2.Paint($e2.CellBounds, ([System.Windows.Forms.DataGridViewPaintParts]::All -bxor [System.Windows.Forms.DataGridViewPaintParts]::ContentForeground))
    $t = [string]$e2.FormattedValue; if ($e2.RowIndex -lt 0) { $t = [string]$e2.Value }
    $fl = $TF::NoPrefix -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::EndEllipsis
    if ($Rtl -and $ArabicRx.IsMatch($t)) { $fl = $fl -bor $TF::Right -bor $TF::RightToLeft } else { $fl = $fl -bor $TF::Left }
    $rc = New-Object System.Drawing.Rectangle(($e2.CellBounds.X + (S 8)), $e2.CellBounds.Y, ($e2.CellBounds.Width - (S 16)), $e2.CellBounds.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e2.Graphics, $t, $UiFont, $rc, (Get-CellText $e2), $fl)
    $e2.Handled = $true
  })

  $lblStatus = New-RtlLabel ''; $lblStatus.Dock = 'None'; $lblStatus.Font = $CaptionFont
  $bPull = New-Btn 'سحب المحدد إلى الكمبيوتر' $Theme.BgPrimary; Set-BtnIcon $bPull 'arrow-download'
  $bPush = New-Btn 'رفع ملفات إلى هنا' $Theme.BgSecondary; Set-BtnIcon $bPush 'arrow-upload'
  $bClose = New-Btn 'إغلاق' $Theme.BgSecondary; $bClose.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($lblPlace, $cbPlace, $bUp, $bRef, $pathPanel, $fg, $lblStatus, $bPull, $bPush, $bClose))
  $f.CancelButton = $bClose
  $fbBar = New-OpBar $f $null

  # أثناء السحب والرفع يظهر شريط التقدم مكان الأزرار، وتتوقف بقية النافذة
  $fbBusy = {
    param([bool]$On, [string]$Title)
    foreach ($c in @($cbPlace, $bUp, $bRef, $pathPanel, $fg, $bPull, $bPush, $bClose)) { $c.Enabled = -not $On }
    if ($On) { $script:OpBar = $fbBar; $f.Cursor = [System.Windows.Forms.Cursors]::WaitCursor; Set-Busy $true $Title }
    else { Set-Busy $false; $script:OpBar = $mainOpBar; $f.Cursor = [System.Windows.Forms.Cursors]::Default }
  }
  $f.Add_FormClosing({ param($s2, $e2) if ($script:Busy) { Stop-Op; $e2.Cancel = $true } })

  $layout = {
    $W = $f.ClientSize.Width - (S 48); $x0 = (S 24); $y = (S 24); $h = (S 32)
    $lw = (S 64); $bw = (S 120)
    $lblPlace.SetBounds(($x0 + $W - $lw), $y, $lw, $h)
    $cbPlace.SetBounds(($x0 + $W - $lw - (S 300)), ($y + [int](($h - $cbPlace.Height) / 2)), (S 292), $cbPlace.Height)
    $bRef.SetBounds($x0, $y, $bw, $h)
    $bUp.SetBounds(($x0 + $bw + (S 8)), $y, $bw, $h)
    $pathX = $x0 + 2 * $bw + (S 16); $pathW = ($x0 + $W - $lw - (S 300) - (S 8)) - $pathX
    $pathPanel.SetBounds($pathX, $y, [math]::Max((S 120), $pathW), $h)
    $yb = $f.ClientSize.Height - (S 24) - $h
    $fg.SetBounds($x0, ($y + $h + (S 12)), $W, ($yb - (S 12) - ($y + $h + (S 12))))
    $bw2 = (S 240)
    $bPull.SetBounds(($x0 + $W - $bw2), $yb, $bw2, $h)
    $bPush.SetBounds(($x0 + $W - 2 * $bw2 - (S 8)), $yb, $bw2, $h)
    $bClose.SetBounds($x0, $yb, (S 120), $h)
    $lblStatus.SetBounds(($x0 + (S 128)), $yb, ($W - 2 * $bw2 - (S 8) - (S 136)), $h)
    $fbBar.SetBounds(($x0 - (S 4)), ($yb - (S 4)), ($W + (S 8)), ($h + (S 8)))
    Flip-Controls $f.Controls $f.ClientSize.Width
  }
  $f.Add_Resize($layout)

  $updateStatus = {
    $n = 0; foreach ($row in $fg.Rows) { if ($row.Cells['Sel'].Value -eq $true) { $n++ } }
    $msg = "العناصر: $($script:FbItems.Count)   •   المحدد: $n"
    if ($script:FbError) { $msg = $script:FbError }
    $lblStatus.Text = $msg
    $bPull.Enabled = ($n -gt 0)
    $bPush.Enabled = (Test-WritablePlace $script:FbPath)
    $bUp.Enabled = ($script:FbPath -ne $AppsPlace -and $script:FbPath -ne '/')
  }
  $fill = {
    param($res)
    $script:FbPath = $res.Path; $script:FbItems = @($res.Items); $script:FbError = $res.Error
    if ($res.Path -eq $AppsPlace) { $tbPath.Text = 'التطبيقات المثبتة' } else { $tbPath.Text = $res.Path }
    $fg.Rows.Clear()
    foreach ($it in $script:FbItems) {
      $size = ''; if ($it.Kind -eq 'file') { $size = Format-Size $it.Size }
      $ic = Get-FileIconName $it
      $kt = $FileKindText[$it.Kind]
      if ($it.Kind -eq 'file') { if ($ic -eq 'font') { $kt = 'خط' } elseif ($ic -eq 'music') { $kt = 'صوت' } elseif ($ic -eq 'apps') { $kt = 'ملف APK' } }
      $ri = $fg.Rows.Add($false, (Get-UiIcon $ic), $it.Name, $kt, $size, $it.Date)
      $fg.Rows[$ri].Tag = $it
    }
    $fg.ClearSelection()
    & $updateStatus
  }
  $go = {
    param([string]$Path)
    $f.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    try {
      if ($Path -eq $AppsPlace) { $res = Get-InstalledApkItems } else { $res = Get-RemoteDir $Path }
      if ($res.Error -eq 'notdir') { return $false }
      & $fill $res
    } finally { $f.Cursor = [System.Windows.Forms.Cursors]::Default }
    return $true
  }
  $cbPlace.Add_SelectedIndexChanged({ if (-not $Shot) { Safe { [void](& $go $FilePlaces[$cbPlace.SelectedIndex][1]) } } })
  $bRef.Add_Click({ Safe { [void](& $go $script:FbPath) } })
  $bUp.Add_Click({ Safe {
    $p = $script:FbPath.TrimEnd('/')
    $i2 = $p.LastIndexOf('/'); if ($i2 -le 0) { $up = '/' } else { $up = $p.Substring(0, $i2 + 1) }
    [void](& $go $up)
  } })
  $tbPath.Add_KeyDown({ param($s2, $e2) if ($e2.KeyCode -eq 'Enter') { $e2.SuppressKeyPress = $true; Safe { $t = $tbPath.Text.Trim(); if ($t.StartsWith('/')) { [void](& $go $t) } } } })
  $fg.Add_CellMouseClick({
    param($s2, $e2)
    if ($e2.RowIndex -lt 0 -or $e2.ColumnIndex -ne 0 -or $e2.Button -ne 'Left') { return }
    $cell = $fg.Rows[$e2.RowIndex].Cells[0]; $cell.Value = -not ($cell.Value -eq $true); & $updateStatus
  })
  # الضغط المزدوج يفتح المجلد، ويحدد الملف أو يلغي تحديده
  $fg.Add_CellDoubleClick({
    param($s2, $e2)
    if ($e2.RowIndex -lt 0 -or $e2.ColumnIndex -eq 0) { return }
    $it = $fg.Rows[$e2.RowIndex].Tag
    Safe {
      if ($it.Kind -eq 'dir' -or $it.Kind -eq 'link') { if (& $go ($it.Path + '/')) { return } }
      $cell = $fg.Rows[$e2.RowIndex].Cells[0]; $cell.Value = -not ($cell.Value -eq $true); & $updateStatus
    }
  })
  $fg.Add_KeyDown({ param($s2, $e2) if ($e2.KeyCode -eq 'Back') { $e2.Handled = $true; $bUp.PerformClick() } })
  $bPull.Add_Click({ Safe {
    $sel = @(foreach ($row in $fg.Rows) { if ($row.Cells['Sel'].Value -eq $true) { $row.Tag } })
    if ($sel.Count -eq 0) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'اختر المجلد الذي تُحفظ فيه الملفات في الكمبيوتر'
    if ($script:PullDir -and (Test-Path $script:PullDir)) { $dlg.SelectedPath = $script:PullDir }
    if ($dlg.ShowDialog($f) -ne 'OK') { return }
    $script:PullDir = $dlg.SelectedPath
    $nm = @($sel | ForEach-Object { if ($_.Package) { $_.Package; $_.Package + '.apk' } else { [string]$_.Name } })
    if (-not (Confirm-Overwrite (Get-PcConflicts $nm $dlg.SelectedPath))) { return }
    & $fbBusy $true 'سحب'
    try { $res = Invoke-PullItems $sel $dlg.SelectedPath } finally { & $fbBusy $false }
    & $updateStatus
    [void](Complete-Op "السحب إلى $($script:PullDir)" $res[0] $res[1] $sel.Count)
    if ($res[0] -eq 0 -and $script:OpAborted) { return }
    if ((Ask-YesNo "انتهى السحب: نجح $($res[0])، فشل $($res[1]).`r`n`r`nهل تريد فتح المجلد؟" 'فتح المجلد' 'إغلاق')) { Start-Process (Join-Path $env:SystemRoot 'explorer.exe') "`"$($script:PullDir)`"" }
  } })
  $bPush.Add_Click({ Safe {
    if (-not (Test-WritablePlace $script:FbPath)) { return }
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Multiselect = $true; $dlg.Title = 'اختر الملفات التي تُرفع إلى هذا المجلد في جهازك'
    if ($dlg.ShowDialog($f) -ne 'OK') { return }
    $ok = 0; $fail = 0; $n = 0; $names = @($dlg.FileNames)
    $now = Get-RemoteDir $script:FbPath
    if ($now.Error -eq $LinkError) { Show-Info $LinkError 'Warning'; return }
    $have = @($now.Items | ForEach-Object { $_.Name })
    if (-not (Confirm-Overwrite @($names | ForEach-Object { [IO.Path]::GetFileName($_) } | Where-Object { $have -contains $_ }))) { return }
    & $fbBusy $true 'رفع'
    try {
      foreach ($fn in $names) {
        if ($script:OpCancel -or $script:OpAborted) { break }
        $n++; Set-Progress $n $names.Count ([IO.Path]::GetFileName($fn))
        $pr = Invoke-Adb ("push `"$fn`" `"" + ($script:FbPath -replace '"', '\"') + "`"")
        if ($pr.Code -eq 0) { $ok++; Write-Log "رُفع إلى ${script:FbPath}: $([IO.Path]::GetFileName($fn))" }
        elseif ($script:OpAborted) { Write-Log "توقف الرفع في منتصفه، وقد يبقى في جهازك ملف ناقص: $([IO.Path]::GetFileName($fn))" }
        else { $fail++; Write-Log "فشل الرفع: $fn ← $($pr.Text)" }
      }
    } finally { & $fbBusy $false }
    & $updateStatus
    if (Complete-Op 'الرفع' $ok $fail $names.Count) { [void](& $go $script:FbPath) }
  } })

  $f.Add_Shown({
    Set-TitleBar $this
    & $layout
    if ($Shot) {
      # بيانات تجريبية للصورة فقط
      $demo = @(
        [pscustomobject]@{ Name = 'Alarms'; Kind = 'dir'; Size = 0; Date = '2026-12-01 09:12'; Path = '/sdcard/Alarms'; Target = ''; Package = '' },
        [pscustomobject]@{ Name = 'DCIM'; Kind = 'dir'; Size = 0; Date = '2026-12-12 21:40'; Path = '/sdcard/DCIM'; Target = ''; Package = '' },
        [pscustomobject]@{ Name = 'Download'; Kind = 'dir'; Size = 0; Date = '2026-12-13 08:05'; Path = '/sdcard/Download'; Target = ''; Package = '' },
        [pscustomobject]@{ Name = 'Ringtones'; Kind = 'dir'; Size = 0; Date = '2026-11-30 17:22'; Path = '/sdcard/Ringtones'; Target = ''; Package = '' },
        [pscustomobject]@{ Name = 'XQ55-Mohannad.ttf'; Kind = 'file'; Size = 412736; Date = '2026-12-13 10:31'; Path = '/sdcard/XQ55-Mohannad.ttf'; Target = ''; Package = '' },
        [pscustomobject]@{ Name = 'نغمة XQ55.mp3'; Kind = 'file'; Size = 1843200; Date = '2026-12-10 14:02'; Path = '/sdcard/x.mp3'; Target = ''; Package = '' },
        [pscustomobject]@{ Name = 'XQ55 Click.apk'; Kind = 'file'; Size = 3355443; Date = '2026-12-13 11:47'; Path = '/sdcard/x.apk'; Target = ''; Package = '' })
      $cbPlace.SelectedIndex = 0
      & $fill ([pscustomobject]@{ Path = '/sdcard/'; Items = $demo; Error = '' })
      $fg.Rows[4].Cells[0].Value = $true; $fg.Rows[5].Cells[0].Value = $true; & $updateStatus
      Save-Shot $this $Shot
      & $fbBusy $true 'سحب'; Set-Progress 2 3 'نغمة الرنين.mp3'
      Save-Shot $this ($Shot -replace '\.png$', '_progress.png')
      & $fbBusy $false
      $this.Close(); return
    }
    $cbPlace.SelectedIndex = 0
  })
  [void]$f.ShowDialog($form)
}

# ---------- شرح تفعيل وضع المطوّر ----------
$DevHelpText = @"
أولا: افتح الإعدادات في جهازك، ثم «حول الهاتف» أو «حول الجهاز».
ثانيا: اضغط على «رقم الإصدار» سبع مرات متتالية حتى تظهر رسالة «أنت الآن مطوّر». في سامسونج تجده في «معلومات البرامج»، وفي شاومي اضغط على «إصدار HyperOS».
ثالثا: ارجع إلى الإعدادات وافتح «خيارات المطوّرين». في Pixel تجدها داخل «النظام»، وفي سامسونج في آخر قائمة الإعدادات، وفي شاومي داخل «إعدادات إضافية».
رابعا: فعّل «تصحيح أخطاء USB». في شاومي فعّل أيضا «تصحيح أخطاء USB، إعدادات الأمان» و«التثبيت عبر USB». في أوبو وريلمي وون بلس فعّل «تعطيل مراقبة الأذونات» في آخر القائمة. في vivo فعّل «التثبيت عبر USB». في سامسونج أوقف «الحظر التلقائي» من الأمان والخصوصية.
خامسا: صِل الجهاز بالكمبيوتر بالكيبل، ووافق في الجهاز على نافذة «السماح بتصحيح أخطاء USB»، واختر «السماح دائما من هذا الكمبيوتر».
سادسا: اضغط «تحديث الأجهزة» في البرنامج. إن لم يظهر جهازك فاضغط «تعريفات USB» لتنزيل التعريف من موقع XQ55.com.
"@

function Show-DevHelp([string]$PreviewPath = '') {
  if (-not (Test-Fit 656 460)) { return (Invoke-Fit 656 460 { Show-DevHelp $PreviewPath }) }
  $f = New-Object System.Windows.Forms.Form
  $f.Text = 'تفعيل وضع المطوّر وتصحيح أخطاء USB'
  $f.RightToLeft = $UiRtl; $f.RightToLeftLayout = $false
  $f.Font = $UiFont; $f.BackColor = $Theme.BgSurface; $f.ForeColor = $Theme.TextOnSurface
  $f.StartPosition = 'CenterParent'; $f.FormBorderStyle = 'FixedDialog'
  $f.MaximizeBox = $false; $f.MinimizeBox = $false
  if ($AppIcon) { $f.Icon = $AppIcon; $f.ShowIcon = $true }
  $txt = New-RtlLabel $DevHelpText.Trim()
  $txt.Dock = 'None'
  $txt.Location = New-Object System.Drawing.Point((S 16), (S 16))
  $txt.Size = New-Object System.Drawing.Size((S 608), ((Measure-Text $txt.Text $UiFont (S 608)).Height + (S 4)))
  $f.Controls.Add($txt)
  $yb = $txt.Bottom + (S 16)
  $bRefresh = New-Btn 'تحديث الأجهزة' $Theme.BgPrimary
  $bRefresh.Size = New-Object System.Drawing.Size((S 160), (S 32)); $bRefresh.Location = New-Object System.Drawing.Point((S 464), $yb)
  $bClose = New-Btn 'إغلاق' $Theme.BgSecondary
  $bClose.Size = New-Object System.Drawing.Size((S 160), (S 32)); $bClose.Location = New-Object System.Drawing.Point((S 16), $yb)
  $bClose.DialogResult = 'Cancel'
  Set-BtnIcon $bRefresh 'counterclockwise-arrows-button'
  $f.Controls.AddRange(@($bRefresh, $bClose))
  $f.CancelButton = $bClose
  $f.ClientSize = New-Object System.Drawing.Size((S 640), ($yb + (S 48)))
  Add-DialogMargin $f
  Flip-Controls $f.Controls $f.ClientSize.Width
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
  elseif (-not $Rtl -or ($Align -eq 'Auto' -and -not $ar)) { $f = $f -bor $TF::Left }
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
# التخطيط كله مكتوب من اليمين، وفي الواجهة الإنجليزية تُعكس مواضع العناصر داخل عرض الحاوية
function Flip-Controls($Ctrls, [int]$W) {
  if ($Rtl) { return }
  foreach ($c in @($Ctrls)) { $c.Left = $W - $c.Left - $c.Width }
}
function New-RtlLabel([string]$Text = '', [string]$Align = 'Right') {
  $p = New-Object System.Windows.Forms.Panel
  $p.Text = $Text; $p.Dock = 'Fill'; $p.Tag = $Align
  # النص مرسوم، فيأخذه قارئ الشاشة من الاسم
  $p.AccessibleRole = 'StaticText'; $p.AccessibleName = $Text
  $p.Margin = New-Object System.Windows.Forms.Padding(4)
  $p.Add_TextChanged({ $this.AccessibleName = $this.Text; $this.Invalidate() })
  $p.Add_Resize({ $this.Invalidate() })
  $p.Add_Paint({
    param($s, $e)
    $al = 'Right'; if ($s.Tag -eq 'Center') { $al = 'Center' }
    $col = $Theme.TextOnSurface; if ($s.Parent) { $col = Get-OnColor $s.Parent.BackColor }
    if ($s.Parent -and $s.ForeColor.ToArgb() -ne $s.Parent.ForeColor.ToArgb()) { $col = $s.ForeColor }
    Draw-Text $e.Graphics ([string]$s.Text) $s.Font $s.ClientRectangle $col $al
  })
  return $p
}

# قائمة منسدلة بارتفاع كاف ونص عربي محاذى لليمين
function Set-ComboRtl($cb) {
  $cb.DrawMode = 'OwnerDrawFixed'
  $cb.ItemHeight = (S 26)
  $cb.Add_DrawItem({
    param($s, $e)
    $sel = ($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0
    $edit = ($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0
    $bg = $Theme.BgSecondary
    if ($sel -and -not $edit) { $bg = $Theme.BgPrimarySelected }
    $br = New-Object System.Drawing.SolidBrush($bg); $e.Graphics.FillRectangle($br, $e.Bounds); $br.Dispose()
    if ($e.Index -lt 0) { return }
    $t = [string]$s.Items[$e.Index]
    $c = Get-OnColor $bg
    $f = $TF::NoPrefix -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::EndEllipsis
    if ($Rtl) { $f = $f -bor $TF::RightToLeft -bor $TF::Right } else { $f = $f -bor $TF::Left }
    $r = New-Object System.Drawing.Rectangle(($e.Bounds.X + (S 8)), $e.Bounds.Y, ($e.Bounds.Width - (S 16)), $e.Bounds.Height)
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
    $tb.BackColor = (Hex $Palettes.Light.BgSecondary); $tb.ForeColor = (Hex $Palettes.Light.TextOnSecondary)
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

# مربع إدخال بارتفاع موحد وزوايا 8 وخط تمييز عند التركيز
function New-InputBox([bool]$Ltr = $true, $Font = $null, [bool]$Multi = $false) {
  $p = New-Object System.Windows.Forms.Panel
  $p.Dock = 'Fill'; $p.BackColor = $Theme.BgElevated; $p.BorderStyle = 'None'
  $p.Margin = New-Object System.Windows.Forms.Padding(4)
  $p.Add_Paint({
    param($s, $e)
    $tb = $s.Controls[0]
    $line = $Theme.Border
    if ($tb.Focused) { $line = $Theme.Focus }
    if ($s.Parent) { $e.Graphics.Clear($s.Parent.BackColor) }
    Draw-Round $e.Graphics $s.Width $s.Height $RadiusControl $Theme.BgSecondary $line ([math]::Max(1, [int]$Scale))
    if ($tb.Focused) {
      $pen = New-Object System.Drawing.Pen($Theme.Focus, 2)
      $e.Graphics.DrawLine($pen, $RadiusControl, ($s.Height - 1), ($s.Width - 1 - $RadiusControl), ($s.Height - 1)); $pen.Dispose()
    }
  })
  $p.Add_Resize({ $this.Invalidate() })
  $t = New-Object System.Windows.Forms.TextBox
  $t.BorderStyle = 'None'; $t.BackColor = $Theme.BgSecondary; $t.ForeColor = $Theme.TextOnSecondary
  if ($Font) { $t.Font = $Font }
  $t.Add_Enter({ $this.Parent.Invalidate() })
  $t.Add_Leave({ $this.Parent.Invalidate() })
  if ($Ltr) { $t.RightToLeft = 'No' } else { $t.RightToLeft = $UiRtl }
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

# للاختبار فقط: عناصر النافذة التي يصل إليها التركيز وليس لها اسم
function Get-Unnamed($Parent) {
  foreach ($c in $Parent.Controls) {
    $fld = $c -is [System.Windows.Forms.TextBoxBase] -or $c -is [System.Windows.Forms.ComboBox] -or $c -is [System.Windows.Forms.DataGridView] -or $c -is [System.Windows.Forms.PictureBox]
    $own = $c -is [System.Windows.Forms.ButtonBase]
    if (($fld -and -not $c.AccessibleName) -or ($own -and $c.Visible -and -not $c.AccessibleName -and -not $c.Text)) { "$($c.GetType().Name) $($c.Bounds)" }
    if ($c -isnot [System.Windows.Forms.DataGridView]) { Get-Unnamed $c }
  }
}
# للاختبار فقط: تراكب العناصر وخروجها عن الحافة، والنص الأعرض من زره، وحافتا الأجزاء
function Get-LayoutFaults {
  $bad = @()
  foreach ($p in $devicePanel, $filterPanel, $actionsTable, $shellPanel) {
    $ks = @($p.Controls | Where-Object { $_.Visible -and $_ -ne $mainOpBar })
    for ($i = 0; $i -lt $ks.Count; $i++) {
      $c = $ks[$i]; $n = [string]$c.AccessibleName; if ($c -is [System.Windows.Forms.Button]) { $n = $c.Text }
      if ($c.Left -lt 0 -or $c.Top -lt 0 -or $c.Right -gt $p.ClientSize.Width -or $c.Bottom -gt $p.ClientSize.Height) { $bad += "outside [$n] $($c.Bounds) in $($p.ClientSize)" }
      if ($c -is [System.Windows.Forms.Button] -and (Get-TextW $c.Text $c.Font) -gt $c.Width) { $bad += "text wider [$n] $($c.Width)" }
      if ($c -is [System.Windows.Forms.Button] -and $c.Tag.Icon -and ((Get-TextW $c.Text $c.Font) + (S 48)) -gt $c.Width) { $bad += "icon hidden [$n] $($c.Width)" }
      if ($c -is [System.Windows.Forms.Button] -and $c.Height -lt (S 32)) { $bad += "button height [$n] $($c.Height)" }
      if ($c.Width -lt (S 40) -or $c.Height -lt (S 20)) { $bad += "small [$n] $($c.Size)" }
      for ($j = $i + 1; $j -lt $ks.Count; $j++) { if ($c.Bounds.IntersectsWith($ks[$j].Bounds)) { $bad += "overlap [$n] $($c.Bounds) $($ks[$j].Bounds)" } }
    }
  }
  # الحافتان: العليا والسفلى ومنطقة الجدول
  $box = { param($c) $form.RectangleToClient($c.RectangleToScreen($c.ClientRectangle)) }
  $t = & $box $topCard[1]; $b = & $box $bottomCard[1]; $g = & $box $gridCard[1]; $a = & $box $actionsCard[1]
  $l = [math]::Min($g.Left, $a.Left); $r = [math]::Max($g.Right, $a.Right)
  if ($t.Left -ne $b.Left -or $t.Left -ne $l -or $t.Right -ne $b.Right -or $t.Right -ne $r) { $bad += "edges $t $b $l $r" }
  if ($t.Left -ne $form.ClientSize.Width - $t.Right) { $bad += "margins $t in $($form.ClientSize)" }
  if ($g.Height -lt (S 110)) { $bad += "list height $($g.Height)" }
  if ($b.Bottom -gt $form.DisplayRectangle.Bottom) { $bad += "bottom $b in $($form.DisplayRectangle)" }
  return $bad
}
function Save-Shot($frm, [string]$Path) {
  if ($env:XQ55_PREVIEW) {
    $un = @(Get-Unnamed $frm)
    # زر خرج جزء منه عن حدود لوحته
    if ($frm -eq $form) { $un += @(($btns + $extraBtns) | Where-Object { $_.Bottom -gt $actionsTable.ClientSize.Height -or $_.Left -lt 0 -or $_.Right -gt $actionsTable.ClientSize.Width } | ForEach-Object { "cut off $($_.Bounds) in $($actionsTable.ClientSize)" }) }
    Add-Content ($env:XQ55_PREVIEW -replace '\.png$', '_access.txt') "$([IO.Path]::GetFileName($Path)): unnamed $($un.Count) $($un -join '; ')"
  }
  # للمعاينة فقط: لا تبقى النافذة الرئيسية فوق الكل مع نافذة فرعية، وإلا غطتها إن كان التركيز لبرنامج آخر
  if ($env:XQ55_PREVIEW) { if ($frm -ne $form) { $form.TopMost = $false }; $frm.TopMost = $true; $frm.Activate() }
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
$Tip.Add_Popup({
  param($s, $e)
  $t = $s.GetToolTip($e.AssociatedControl)
  $sz = Measure-Text $t $TipFont (S 460)
  $e.ToolTipSize = New-Object System.Drawing.Size(($sz.Width + (S 24)), ($sz.Height + (S 16)))
})
$Tip.Add_Draw({
  param($s, $e)
  $br = New-Object System.Drawing.SolidBrush($Theme.BgElevated); $e.Graphics.FillRectangle($br, $e.Bounds); $br.Dispose()
  $pen = New-Object System.Drawing.Pen($Theme.Border)
  $e.Graphics.DrawRectangle($pen, 0, 0, ($e.Bounds.Width - 1), ($e.Bounds.Height - 1)); $pen.Dispose()
  $r = New-Object System.Drawing.Rectangle((S 12), (S 8), ($e.Bounds.Width - (S 24)), ($e.Bounds.Height - (S 16)))
  Draw-Text $e.Graphics $e.ToolTipText $TipFont $r $Theme.TextOnElevated 'Auto'
})
# الشرح نفسه وصف يقرؤه قارئ الشاشة
function Set-Tip($Controls, [string]$Text) {
  foreach ($c in @($Controls)) {
    # في ويندوز 11 قد يغطي الشرح الزر التالي ويأخذ نقرته، فيختفي فور خروج المؤشر من زره
    if (-not $c.AccessibleDescription) { $c.Add_MouseLeave({ $Tip.Active = $false; $Tip.Active = $true }) }
    $Tip.SetToolTip($c, $Text); $c.AccessibleDescription = $Text
  }
}

# أيقونات خطية من مجموعة Fluent UI System Icons من مايكروسوفت، بلون يدل على نوع العملية، تُحمَّل مرة واحدة بالمقاس المناسب للشاشة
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
      if ($HighContrast) {
        # في التباين العالي تُرسم الأيقونة كلها بلون نص ويندوز
        $tc = $Theme.TextOnSurface
        $lm = New-Object System.Drawing.Imaging.ColorMatrix
        $lm.Matrix00 = 0; $lm.Matrix11 = 0; $lm.Matrix22 = 0
        $lm.Matrix40 = $tc.R / 255; $lm.Matrix41 = $tc.G / 255; $lm.Matrix42 = $tc.B / 255
        $la = New-Object System.Drawing.Imaging.ImageAttributes; $la.SetColorMatrix($lm)
        $g.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, $n, $n)), 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $la)
        $la.Dispose()
      } elseif ($Theme.Dark) {
        # في الثيم الداكن تُفتَّح ألوان الأيقونة حتى يبقى تباينها 3 إلى 1 على الخلفيات الداكنة
        $lm = New-Object System.Drawing.Imaging.ColorMatrix
        $lm.Matrix00 = 0.55; $lm.Matrix11 = 0.55; $lm.Matrix22 = 0.55
        $lm.Matrix40 = 0.45; $lm.Matrix41 = 0.45; $lm.Matrix42 = 0.45
        $la = New-Object System.Drawing.Imaging.ImageAttributes; $la.SetColorMatrix($lm)
        $g.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, $n, $n)), 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $la)
        $la.Dispose()
      } else { $g.DrawImage($src, 0, 0, $n, $n) }
      $g.Dispose(); $src.Dispose(); $ms.Dispose()
    } catch { $img = $null }
  }
  $script:IconCache[$Name] = $img
  return $img
}
$DimAttr = New-Object System.Drawing.Imaging.ImageAttributes
$dm = New-Object System.Drawing.Imaging.ColorMatrix
$dm.Matrix33 = 0.35
$DimAttr.SetColorMatrix($dm)
function Set-BtnIcon($b, [string]$Name) { $b.Tag.IconName = $Name; $b.Tag.Icon = Get-UiIcon $Name; $b.Invalidate() }

function New-Btn([string]$Text, $Back) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $Text; $b.BackColor = $Back; $b.ForeColor = (Get-OnColor $Back)
  $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
  $b.Margin = New-Object System.Windows.Forms.Padding(4)
  $b.Tag = @{ Fill = $Back; Hover = $false; Down = $false; Icon = $null; IconName = '' }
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
    $bg = $Theme.BgElevated
    if ($s.Parent) { $bg = $s.Parent.BackColor }
    $g.Clear($bg)
    $fill = $s.Tag.Fill; $txt = Get-OnColor $fill; $line = $Theme.Border; $lw = 1
    if (-not $s.Enabled) { $fill = $Theme.BgDisabled; $txt = $Theme.TextOnDisabled }
    elseif ($s.Tag.Down) { $fill = Get-PressFill $fill 0.08 }
    elseif ($s.Tag.Hover) { $fill = Get-PressFill $fill 0.04 }
    if (($s.Focused -and $script:KbNav) -or ($HighContrast -and $s.Enabled -and ($s.Tag.Hover -or $s.Tag.Down))) { $line = $Theme.Focus; $lw = 2 }
    if ($HighContrast -and -not $s.Enabled) { $line = $Theme.TextOnDisabled }
    Draw-Round $g $s.Width $s.Height $RadiusControl $fill $line ($lw * [math]::Max(1, [int]$Scale))
    $f = $TF::HorizontalCenter -bor $TF::VerticalCenter -bor $TF::SingleLine -bor $TF::EndEllipsis -bor $TF::NoPrefix
    if ($ArabicRx.IsMatch($s.Text)) { $f = $f -bor $TF::RightToLeft }
    $ic = $s.Tag.Icon
    $drawn = $false
    if ($ic) {
      # الأيقونة ثابتة على يمين الزر بنفس المسافة في كل الأزرار، والنص في منتصف المساحة الباقية
      $tw = [System.Windows.Forms.TextRenderer]::MeasureText($g, $s.Text, $s.Font, (New-Object System.Drawing.Size(10000, 100)), ($TF::SingleLine -bor $TF::NoPadding)).Width
      $ix = $s.Width - (S 12) - $ic.Width
      $areaL = S 8
      $areaR = $ix - (S 8)
      if (-not $Rtl) { $ix = S 12; $areaL = $ix + $ic.Width + (S 8); $areaR = $s.Width - (S 8) }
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

# بطاقة بزوايا 12 وحد رفيع، داخل غلاف يحدد المسافات من حولها
function New-Card([string]$Dock, [int]$Height, [int]$Top, [int]$Bottom) {
  $wrap = New-Object System.Windows.Forms.Panel
  $wrap.Dock = $Dock
  if ($Height -gt 0) { $wrap.Height = (S $Height) }
  $wrap.BackColor = $Theme.BgSurface
  $wrap.Padding = New-Object System.Windows.Forms.Padding((S 12), (S $Top), (S 12), (S $Bottom))
  $card = New-Object System.Windows.Forms.Panel
  $card.Dock = 'Fill'; $card.BackColor = $Theme.BgSurface
  $card.Padding = New-Object System.Windows.Forms.Padding((S 8))
  $card.Add_Paint({ param($s, $e) Draw-Round $e.Graphics $s.Width $s.Height $RadiusCard $Theme.BgElevated $Theme.Divider ([math]::Max(1, [int]$Scale)) })
  $card.Add_Resize({ $this.Invalidate() })
  $wrap.Controls.Add($card)
  return ,@($wrap, $card)
}

# النافذة من الملف XQ55_Form.ps1. إن تعذر، كأن تمنع سياسة الجهاز تعريف النوع، تعمل النافذة العادية ويُكتب ذلك في السجل
$script:FormError = ''
try { $form = . (Join-Path $PSScriptRoot 'XQ55_Form.ps1') } catch { $script:FormError = $_.Exception.Message; $form = New-Object System.Windows.Forms.Form }
$form.Text = "$AppName $AppVersion   -   XQ55.com"
$form.RightToLeft = $UiRtl; $form.RightToLeftLayout = $false
$form.Font = $UiFont; $form.BackColor = $Theme.BgSurface; $form.ForeColor = $Theme.TextOnSurface
$form.KeyPreview = $true
$wa = Get-ScreenArea
# المقاس المناسب لشاشة FHD بدقة 100%، ويكبر مع دقة الشاشة وحدها، ولا يتجاوز 92% من مساحة العمل
$form.Size = New-Object System.Drawing.Size([math]::Min((SD 1600), [int]($wa.Width * 0.92)), [math]::Min((SD 960), [int]($wa.Height * 0.92)))
$form.MinimumSize = New-Object System.Drawing.Size([math]::Min((SD 560), $wa.Width), [math]::Min((SD 480), $wa.Height))
# إذا كانت الشاشة أقصر من المقاس المثالي، مثل FHD بتكبير 125% أو 150%، تفتح النافذة مكبّرة لتستفيد من كل المساحة
if ((SD 900) -gt [int]($wa.Height * 0.92) -and -not $env:XQ55_PREVIEW) { $form.WindowState = 'Maximized' }
$form.StartPosition = 'CenterScreen'
if ($AppIcon) { $form.Icon = $AppIcon }
# نسخة متجر مايكروسوفت لها هويتها واختصارها، فلا تُكتب لها هذه الخصائص
$LaunchBat = Join-Path (Split-Path $PSScriptRoot -Parent) 'XQ55 ADB Manager.bat'
if (-not $script:StoreEdition -and (Test-Path -LiteralPath $LaunchBat)) {
  $form.Add_HandleCreated({ [void](Set-WindowAppProps $form.Handle "`"$LaunchBat`"" "$LogoPath,0") })
  $form.Add_HandleDestroyed({ if ($form.IsHandleCreated) { [void](Set-WindowAppProps $form.Handle -Clear) } })
  if ($form.IsHandleCreated) { [void](Set-WindowAppProps $form.Handle "`"$LaunchBat`"" "$LogoPath,0") }
}

# الجدول
$Table = New-Object System.Data.DataTable
[void]$Table.Columns.Add('Sel', [bool])
[void]$Table.Columns.Add('Label', [string])
[void]$Table.Columns.Add('Package', [string])
[void]$Table.Columns.Add('Type', [string])
[void]$Table.Columns.Add('Safety', [string])
[void]$Table.Columns.Add('State', [string])
[void]$Table.Columns.Add('Backup', [string])
# ما يستعمله التطبيق من الرام الآن بالكيلوبايت، وصفر إن لم يكن يعمل أو لم يُقرأ
[void]$Table.Columns.Add('Ram', [int64]); $Table.Columns['Ram'].DefaultValue = [int64]0
[void]$Table.Columns.Add('Idle', [bool]); $Table.Columns['Idle'].DefaultValue = $false
$RunFilter = 9; $script:RunRead = $false; $script:RunRough = $false
$Table.PrimaryKey = @($Table.Columns['Package'])
$Table.DefaultView.Sort = 'Label ASC, Package ASC'

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'
$grid.AutoGenerateColumns = $false
$grid.AllowUserToAddRows = $false; $grid.AllowUserToDeleteRows = $false
$grid.AllowUserToResizeRows = $false
$grid.RowHeadersVisible = $false
$grid.SelectionMode = 'FullRowSelect'; $grid.MultiSelect = $true
Set-GridColors $grid; $grid.AccessibleName = 'قائمة التطبيقات'
$grid.EnableHeadersVisualStyles = $false
$grid.ColumnHeadersDefaultCellStyle.Font = $StrongFont
$grid.ColumnHeadersBorderStyle = 'Single'
$grid.CellBorderStyle = 'SingleHorizontal'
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
  $colIcon.DefaultCellStyle.NullValue = $null; $colIcon.Description = 'أيقونة التطبيق'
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
  $grid.Columns[$ci].ToolTipText = 'خاكي معتمد XQ55: راجعه XQ55 ويمكن حذفه بدون مشاكل. أصفر بحذر: قد تفقد ميزة. أحمر خطر: حذفه قد يُخل بالنظام أو يمنع تشغيل الجهاز. التصنيف من القائمة المجتمعية Universal Android Debloater مع مراجعة XQ55، وما تعدّه القائمة آمنا يبقى بحذر.'
  $ci = $grid.Columns.Add('State', 'الحالة')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 150)
  $ci = $grid.Columns.Add('Backup', 'نسخة احتياطية')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 168)
  $grid.Columns[$ci].ToolTipText = 'مكان النسخة التي يمكن استرجاع التطبيق المحذوف منها: نسخة النظام على الجهاز، أو نسخة حفظها البرنامج على الكمبيوتر قبل الحذف.'
  $ci = $grid.Columns.Add('Ram', 'الرام')
  $grid.Columns[$ci].ReadOnly = $true; $grid.Columns[$ci].Width = (S 150); $grid.Columns[$ci].SortMode = 'NotSortable'
  $grid.Columns[$ci].Visible = $false; $grid.Columns[$ci].DisplayIndex = 4
  $grid.Columns[$ci].ToolTipText = 'ما يستعمله التطبيق من الرام وقت القراءة. خامل يعني أن أندرويد يحفظه في الذاكرة ليفتح بسرعة، ويغلقه وحده عند الحاجة، فلا يبطئ جهازك.'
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
function Set-GridColumns {
  $grid.ColumnHeadersHeight = (S 40)
  $grid.Columns['Icon'].Width = (S 52)
  $grid.Columns['Icon'].DefaultCellStyle.Padding = New-Object System.Windows.Forms.Padding((S 4))
  $grid.Columns['Package'].MinimumWidth = (S 256)
  Set-FixedColumn 'Sel' @()
  $grid.Columns['Icon'].Resizable = [System.Windows.Forms.DataGridViewTriState]::False
  $grid.Columns['Icon'].Visible = $script:ViewOpts.Icons
  Set-FixedColumn 'Type' @($TypeSystem, $TypeUser)
  Set-FixedColumn 'Safety' @($SafeWarn, $SafeNo, $SafeXq)
  Set-FixedColumn 'State' @($StEnabled, $StDisabled, $StRemoved)
  Set-FixedColumn 'Ram' @('8888 MB   •   خامل')
  Set-FixedColumn 'Backup' @('على الجهاز', 'على الكمبيوتر', 'على الجهاز والكمبيوتر')
  $grid.Columns['Label'].Resizable = [System.Windows.Forms.DataGridViewTriState]::True
  $grid.Columns['Package'].Resizable = [System.Windows.Forms.DataGridViewTriState]::True
}
try { Set-GridColumns } catch { $script:GridError = $_.Exception.Message }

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
  if (-not $script:ViewOpts.Tips) { $Tip.SetToolTip($grid, ''); return }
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
  if ($Rtl -and ($name -eq 'Ram' -or $ArabicRx.IsMatch($t))) { $f = $f -bor $TF::Right -bor $TF::RightToLeft } else { $f = $f -bor $TF::Left }
  $r = New-Object System.Drawing.Rectangle(($e.CellBounds.X + (S 8)), $e.CellBounds.Y, ($e.CellBounds.Width - (S 16)), $e.CellBounds.Height)
  $font = $e.CellStyle.Font
  if (-not $font) { $font = $grid.Font }
  [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $t, $font, $r, (Get-CellText $e), $f)
  $e.Handled = $true
})
$grid.Add_CellFormatting({
  param($s, $e)
  if ($e.RowIndex -lt 0) { return }
  $col = $grid.Columns[$e.ColumnIndex].Name
  if ($col -eq 'Backup' -and $e.Value) { Set-CellFill $e.CellStyle $Theme.BgPrimary $false }
  elseif ($col -eq 'State' -and $e.Value) {
    if ($e.Value -eq $StDisabled) { Set-CellFill $e.CellStyle $Theme.BgWarning $false }
    elseif ($e.Value -eq $StRemoved) { Set-CellFill $e.CellStyle $Theme.BgMuted $false }
  }
  elseif ($col -eq 'Safety' -or $col -eq 'Label') {
    $sv = [string]$grid.Rows[$e.RowIndex].Cells['Safety'].Value
    if ($sv -eq $SafeXq) { Set-CellFill $e.CellStyle $Theme.BgXq $false }
    elseif ($sv -eq $SafeNo) { Set-CellFill $e.CellStyle $Theme.BgDangerStrong $false }
    elseif ($sv -eq $SafeWarn -and $col -eq 'Safety') { Set-CellFill $e.CellStyle $Theme.BgWarning $false }
  }
})

# لوحة الجهاز ولوحة البحث وأزرار الإجراءات: مواضعها تُحسب حسب عرض النافذة
$devicePanel = New-Object System.Windows.Forms.Panel
$devicePanel.Dock = 'Top'; $devicePanel.Height = 92; $devicePanel.BackColor = $Theme.BgElevated
$filterPanel = New-Object System.Windows.Forms.Panel
$filterPanel.Dock = 'Top'; $filterPanel.Height = 40; $filterPanel.BackColor = $Theme.BgElevated
$actionsTable = New-Object System.Windows.Forms.Panel
$actionsTable.Dock = 'Fill'; $actionsTable.BackColor = $Theme.BgElevated

$lblDev = New-RtlLabel 'الجهاز:'
$cbDevices = New-Object System.Windows.Forms.ComboBox
$cbDevices.AccessibleName = 'الجهاز'; $cbDevices.DropDownStyle = 'DropDownList'; $cbDevices.BackColor = $Theme.BgSecondary
Set-ComboRtl $cbDevices
$btnDevices = New-Btn 'تحديث الأجهزة' $Theme.BgSecondary
$btnWifi    = New-Btn 'الاتصال عبر Wi-Fi' $Theme.BgSecondary
$btnDevMode = New-Btn 'تفعيل وضع المطوّر' $Theme.BgSecondary
$btnDrivers = New-Btn 'تعريفات USB' $Theme.BgSecondary
$btnLoad    = New-Btn 'عرض تطبيقات الجهاز' $Theme.BgPrimary
# الترتيب من اليمين: تحديث الأجهزة أولا ثم البقية، وعرض التطبيقات آخرها بجانب الشعار
$topButtons = @($btnDevices, $btnWifi, $btnDevMode, $btnDrivers, $btnLoad)
$lblInfo = New-RtlLabel 'صِل جهازك ثم اضغط تحديث الأجهزة.'
$lblInfo.Font = $CaptionFont
$logoBox = New-Object System.Windows.Forms.PictureBox
$logoBox.SizeMode = 'CenterImage'; $logoBox.AccessibleName = $AppName; $logoBox.AccessibleRole = 'Graphic'
if ($LogoImage) { $logoBox.Image = $LogoImage }
foreach ($c in (@($lblDev, $cbDevices, $logoBox, $lblInfo) + $topButtons)) { $c.Dock = 'None'; $devicePanel.Controls.Add($c) }

$lblSearch = New-RtlLabel 'بحث:'
$searchBox = New-InputBox $true
$searchPanel = $searchBox[0]; $tbSearch = $searchBox[1]
$tbSearch.AccessibleName = 'بحث'
Set-AutoDirection $tbSearch
$cbFilter = New-Object System.Windows.Forms.ComboBox
$cbFilter.AccessibleName = 'التطبيقات المعروضة'; $cbFilter.DropDownStyle = 'DropDownList'; $cbFilter.BackColor = $Theme.BgSecondary
Set-ComboRtl $cbFilter
[void]$cbFilter.Items.AddRange(@('كل التطبيقات', 'تطبيقات المستخدم', 'تطبيقات النظام', 'المفعّلة', 'المعطّلة', 'المحذوفة وقابلة للاستعادة', $SafeXq, 'بحذر', 'خطر حذفها', 'تعمل الآن'))
$cbFilter.SelectedIndex = 0
$btnAll  = New-Btn 'تحديد المعروض' $Theme.BgSecondary
$btnNone = New-Btn 'إلغاء التحديد' $Theme.BgSecondary
$lblCount = New-RtlLabel 'المعروض: 0   •   المحدد: 0' 'Center'
$lblCount.Font = $CaptionFont
$btnView = New-Btn 'الخيارات' $Theme.BgSecondary
$viewMenu = New-Object System.Windows.Forms.ContextMenuStrip
$viewMenu.RightToLeft = $UiRtl; $viewMenu.Font = $UiFont; $viewMenu.ShowCheckMargin = $true; $viewMenu.ShowImageMargin = $false
$miIcons = New-Object System.Windows.Forms.ToolStripMenuItem('إظهار أيقونات التطبيقات')
$miTips  = New-Object System.Windows.Forms.ToolStripMenuItem('إظهار شرح التطبيق عند المرور عليه')
$miIcons.CheckOnClick = $true; $miTips.CheckOnClick = $true
$miIcons.Checked = $script:ViewOpts.Icons; $miTips.Checked = $script:ViewOpts.Tips
$miUpdNow  = New-Object System.Windows.Forms.ToolStripMenuItem('التحقق من وجود تحديث الآن')
$miUpdAuto = New-Object System.Windows.Forms.ToolStripMenuItem('التحقق من التحديث تلقائيا عند التشغيل')
$miUpdAuto.CheckOnClick = $true; $miUpdAuto.Checked = $script:ViewOpts.AutoUpdate
$miUpdNow.Font = $StrongFont
# اسم اللغة الأخرى مكتوب بلغتها، والتبديل يحفظ الاختيار ثم يعيد تشغيل البرنامج
$miLang = New-Object System.Windows.Forms.ToolStripMenuItem('English')
if (-not $Rtl) { $miLang.Text = 'العربية' }
# المقاس: تلقائي أو لفئة شاشة أو نسبة يدوية
$miSize = New-Object System.Windows.Forms.ToolStripMenuItem('المقاس')
function New-SizeItem([string]$Text, $Value, [string]$Keys = '') {
  $it = New-Object System.Windows.Forms.ToolStripMenuItem($Text)
  $it.Tag = $Value
  if ($Keys) { $it.ShortcutKeyDisplayString = [char]0x200E + $Keys + [char]0x200E }  # علامة اتجاه، فلا تنقلب + و - إلى اليسار
  # التغيير بعد إغلاق القائمة، فلا يتغير خطها وهي مفتوحة
  $it.Add_Click({ $script:PendingZoom = @{ V = $this.Tag }; $zoomTimer.Start() })
  return $it
}
$miManual = New-Object System.Windows.Forms.ToolStripMenuItem('نسبة يدوية')
foreach ($p in 80, 90, 100, 110, 125, 150, 175, 200) { [void]$miManual.DropDownItems.Add((New-SizeItem "$p%" $p)) }
[void]$miSize.DropDownItems.AddRange(@((New-SizeItem 'تلقائي حسب شاشتك' 'auto' 'Ctrl+0'), (New-Object System.Windows.Forms.ToolStripSeparator),
  (New-SizeItem 'HD  1280×720' 'hd'), (New-SizeItem 'FHD  1920×1080' 'fhd'), (New-SizeItem 'QHD  2560×1440' 'qhd'), (New-SizeItem '4K  3840×2160' '4k'),
  (New-Object System.Windows.Forms.ToolStripSeparator), $miManual, (New-SizeItem 'تكبير' 'step:1' 'Ctrl++'), (New-SizeItem 'تصغير' 'step:-1' 'Ctrl+-')))
# شكل قوائم ويندوز 11: صف بارتفاع 32، وخلفية مستديرة للصف الذي تحت المؤشر، وعلامة بلا مربع. وفي التباين العالي يبقى رسم ويندوز
$MenuStyle = New-Object System.Windows.Forms.ToolStripProfessionalRenderer
$MenuStyle.RoundedEdges = $false
function Fill-Menu($g, $r, $color) { $b = New-Object System.Drawing.SolidBrush($color); $g.FillRectangle($b, $r); $b.Dispose() }
$MenuStyle.Add_RenderToolStripBackground({ param($s, $e) Fill-Menu $e.Graphics $e.AffectedBounds $Theme.BgElevated })
$MenuStyle.Add_RenderImageMargin({ param($s, $e) Fill-Menu $e.Graphics $e.AffectedBounds $Theme.BgElevated })
$MenuStyle.Add_RenderToolStripBorder({
  param($s, $e)
  # الحد يتبع زوايا ويندوز 11 المستديرة، وفي غيره مستقيم
  $c = $Theme.Border; if ($script:MenuRound) { $c = $Theme.BgElevated }
  $pen = New-Object System.Drawing.Pen($c); $e.Graphics.DrawRectangle($pen, 0, 0, ($e.ToolStrip.Width - 1), ($e.ToolStrip.Height - 1)); $pen.Dispose()
  if ($script:MenuRound) { Draw-Round $e.Graphics $e.ToolStrip.Width $e.ToolStrip.Height (S 8) $null $Theme.Border 1 }
})
$MenuStyle.Add_RenderMenuItemBackground({
  param($s, $e)
  $w = $e.Item.Width; $h = $e.Item.Height
  Fill-Menu $e.Graphics (New-Object System.Drawing.Rectangle(0, 0, $w, $h)) $Theme.BgElevated
  if ($e.Item.Selected -or $e.Item.Pressed) {
    $st = $e.Graphics.Save(); $e.Graphics.TranslateTransform((S 4), 1)
    Draw-Round $e.Graphics ($w - (S 8)) ($h - 2) $RadiusControl $Theme.BgMuted $Theme.BgMuted 1
    $e.Graphics.Restore($st)
  }
})
$MenuStyle.Add_RenderItemCheck({
  param($s, $e)
  # مربع ويندوز خلف العلامة بارتفاع الصف كله، فيُغطى كله
  $bg = $Theme.BgElevated; $cx = $e.ImageRectangle.X - 4; $cw = $e.ImageRectangle.Width + 8
  Fill-Menu $e.Graphics (New-Object System.Drawing.Rectangle($cx, 0, $cw, $e.Item.Height)) $bg
  if ($e.Item.Selected) { $bg = $Theme.BgMuted; Fill-Menu $e.Graphics (New-Object System.Drawing.Rectangle($cx, 2, $cw, ($e.Item.Height - 4))) $bg }
  $r = $e.ImageRectangle; $k = (S 12); $x = $r.X + ($r.Width - $k) / 2; $y = $r.Y + ($r.Height - $k) / 2
  $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $pen = New-Object System.Drawing.Pen((Get-ContrastText $bg), [single](1.5 * $Scale))
  $e.Graphics.DrawLines($pen, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(($x + $k * 0.08), ($y + $k * 0.54))), (New-Object System.Drawing.PointF(($x + $k * 0.36), ($y + $k * 0.82))), (New-Object System.Drawing.PointF(($x + $k * 0.94), ($y + $k * 0.22)))))
  $pen.Dispose()
})
$MenuStyle.Add_RenderSeparator({
  param($s, $e)
  $w = $e.Item.Width; $h = $e.Item.Height
  Fill-Menu $e.Graphics (New-Object System.Drawing.Rectangle(0, 0, $w, $h)) $Theme.BgElevated
  $pen = New-Object System.Drawing.Pen($Theme.Divider); $e.Graphics.DrawLine($pen, 0, [int]($h / 2), $w, [int]($h / 2)); $pen.Dispose()
})
$script:MenuRound = $false
function Set-MenuLook($Drop) {
  if (-not $HighContrast) { $Drop.Renderer = $MenuStyle; $Drop.BackColor = $Theme.BgElevated; $Drop.ForeColor = $Theme.TextOnElevated }
  foreach ($it in $Drop.Items) {
    if ($it -isnot [System.Windows.Forms.ToolStripMenuItem]) { continue }
    $pad = [math]::Max(0, [int](((S 32) - $it.Font.Height - 2) / 2)); $it.Padding = New-Object System.Windows.Forms.Padding(0, $pad, 0, $pad)
    if ($it.HasDropDownItems) { Set-MenuLook $it.DropDown }
  }
  if ($Drop.Tag -ne 'round') {
    $Drop.Tag = 'round'
    $Drop.Add_Opened({
      if (-not $script:Native -or $HighContrast) { return }
      # الطلب يهمله ويندوز 10، والمكتبة الأقدم لا تعرفه، فتبقى الزوايا قائمة
      try { $was = $script:MenuRound; $script:MenuRound = [XQ55Native]::RoundCorners($this.Handle); if ($was -ne $script:MenuRound) { $this.Invalidate() } } catch { $script:MenuRound = $false }
    })
  }
}
function Set-SizeMenu {
  foreach ($m in $miSize, $miManual) { $m.DropDown.Font = $UiFont; $m.DropDown.RightToLeft = $UiRtl; $m.DropDown.ShowCheckMargin = $true; $m.DropDown.ShowImageMargin = $false }
  foreach ($it in @($miSize.DropDownItems) + @($miManual.DropDownItems)) {
    if ($it -is [System.Windows.Forms.ToolStripMenuItem]) { $it.Checked = ($null -ne $it.Tag -and [string]$it.Tag -eq [string]$script:ViewOpts.Zoom) }
  }
  $miManual.Checked = ($script:ViewOpts.Zoom -is [int])
  Set-MenuLook $viewMenu; Set-MenuLook $miSize.DropDown
}
Set-SizeMenu
if ($script:StoreEdition) { [void]$viewMenu.Items.AddRange(@($miLang, $miSize, (New-Object System.Windows.Forms.ToolStripSeparator), $miIcons, $miTips)) }
else { [void]$viewMenu.Items.AddRange(@($miLang, $miSize, (New-Object System.Windows.Forms.ToolStripSeparator), $miIcons, $miTips, (New-Object System.Windows.Forms.ToolStripSeparator), $miUpdNow, $miUpdAuto)) }
Set-SizeMenu
foreach ($c in @($lblSearch, $searchPanel, $cbFilter, $btnAll, $btnNone, $btnView, $lblCount)) { $c.Dock = 'None'; $filterPanel.Controls.Add($c) }

$bDisable = New-Btn 'تعطيل' $Theme.BgSecondary
$bEnable  = New-Btn 'تفعيل' $Theme.BgSecondary
$bRemove  = New-Btn 'حذف' $Theme.BgDanger
$bRestore = New-Btn 'استعادة المحذوف' $Theme.BgSuccess
$bStop    = New-Btn 'إيقاف إجباري' $Theme.BgSecondary
$bClear   = New-Btn 'مسح البيانات' $Theme.BgDanger
$bExport  = New-Btn 'استخراج APK' $Theme.BgSecondary
$bInstall = New-Btn 'تثبيت APK' $Theme.BgSecondary
$bSave    = New-Btn 'حفظ المحدد في ملف' $Theme.BgSecondary
$bOpen    = New-Btn 'فتح قائمة محفوظة' $Theme.BgSecondary
$btns = @($bDisable, $bEnable, $bRemove, $bRestore, $bStop, $bClear, $bExport, $bInstall, $bSave, $bOpen)
foreach ($c in $btns) { $c.Dock = 'None'; $actionsTable.Controls.Add($c) }
$bUnlock = New-Btn 'فتح قفل التطبيقات الخطرة' $Theme.BgSecondary
$bUndo  = New-Btn 'التراجع عن آخر عملية' $Theme.BgSecondary
$bPerms = New-Btn 'صلاحيات التطبيق' $Theme.BgSecondary
$bScan  = New-Btn 'فحص التطبيقات المشبوهة' $Theme.BgSecondary
$bFiles = New-Btn 'ملفات الجهاز' $Theme.BgSecondary
$bRun   = New-Btn 'التطبيقات التي تعمل الآن' $Theme.BgSecondary
$extraBtns = @($bPerms, $bUndo, $bRun, $bFiles, $bScan, $bUnlock)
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
# أقل عرض لأزرار الصف حتى يظهر نص كل زر كاملا ومعه أيقونته
function Get-BtnMin($ctrls, [int]$Least) {
  $m = $Least
  foreach ($c in $ctrls) { $p = (S 24); if ($c.Tag.Icon) { $p = (S 48) + (S 8) }; $m = [math]::Max($m, (Get-TextW $c.Text $UiFont) + $p) }
  return $m
}
function Layout-Top([int]$W) {
  $y = 0
  $labelW = (S 72); $logoW = (S 48); $comboMin = (S 220); $btnMin = Get-BtnMin $topButtons (S 144); $btnMax = [math]::Max($btnMin, (S 176))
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
  $filterW = (S 232); $cntW = (S 232); $bW = Get-BtnMin @($btnAll, $btnNone, $btnView) (S 140); $searchMin = (S 180)
  if ($W -ge ($labelW + $searchMin + $filterW + 3 * $bW + $cntW)) {
    $searchW = $W - $labelW - $filterW - 3 * $bW - $cntW
    $x = $W - $labelW; Place $lblSearch $x $y $labelW
    $x -= $searchW; Place $searchPanel $x $y $searchW
    $x -= $filterW; Place $cbFilter $x $y $filterW
    $x -= $bW; Place $btnAll $x $y $bW
    $x -= $bW; Place $btnNone $x $y $bW
    $x -= $bW; Place $btnView $x $y $bW
    Place $lblCount 0 $y $cntW
    $y += $RowH
  } else {
    if ($W -ge ($labelW + 2 * (S 160))) {
      $fw = [math]::Min($filterW, [math]::Max((S 160), [int](($W - $labelW) / 2)))
      $searchW = $W - $labelW - $fw
      Place $cbFilter 0 $y $fw
    } else { $searchW = $W - $labelW }
    Place $lblSearch ($W - $labelW) $y $labelW
    Place $searchPanel ($W - $labelW - $searchW) $y $searchW
    $y += $RowH
    if ($W -lt ($labelW + 2 * (S 160))) { Place $cbFilter 0 $y $W; $y += $RowH }
    $fb = @($btnAll, $btnNone, $btnView); $bm = Get-BtnMin $fb (S 120); $cw = (S 200)
    if ($W -ge (3 * $bm + $cw)) {
      $q = [math]::Max($bm, [int]($W / 4)); if ($W - 3 * $q -lt $cw) { $q = [int][math]::Floor(($W - $cw) / 3) }
      for ($i = 0; $i -lt 3; $i++) { Place $fb[$i] ($W - ($i + 1) * $q) $y $q }
      Place $lblCount 0 $y ($W - 3 * $q)
      $y += $RowH
    } else {
      $y += Place-Grid $fb $y $W $bm 3
      Place $lblCount 0 $y $W
      $y += $RowH
    }
  }
  $filterPanel.Height = $y
  return ($devicePanel.Height + $filterPanel.Height)
}
$script:InLayout = $false
function New-Pad([int]$L, [int]$T, [int]$R, [int]$B) { return (New-Object System.Windows.Forms.Padding($L, $T, $R, $B)) }
function Do-Layout {
  if ($script:InLayout -or $script:InFit -or -not $form.IsHandleCreated -or $form.WindowState -eq 'Minimized') { return }
  if ($form.ClientSize.Width -lt 200) { return }
  $script:InLayout = $true
  try {
    # ظهور شريط التمرير يغير العرض، فيُعاد الحساب مرة واحدة
    for ($pass = 0; $pass -lt 2; $pass++) {
      $cw = $form.ClientSize.Width
      $form.SuspendLayout()
      try { $need = Layout-Window $cw $form.ClientSize.Height }
      finally {
        # إن ضاق الارتفاع عن كل الأجزاء تُمرَّر النافذة كلها، فلا يُقص زر ولا يتراكب شيء
        if ($need -gt $form.ClientSize.Height) { $form.AutoScrollMinSize = New-Object System.Drawing.Size(0, $need) }
        elseif ($form.AutoScroll) {
          $form.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
          $form.AutoScrollMinSize = [System.Drawing.Size]::Empty; $form.AutoScroll = $false
        }
        $form.ResumeLayout($true)
      }
      if ($form.ClientSize.Width -eq $cw) { break }
    }
  } finally { $script:InLayout = $false }
}
# يضع الأجزاء كلها على حافتين واحدتين: النص والأزرار على بعد 24 من طرف النافذة، و16 في النوافذ الضيقة. ويعيد أقل ارتفاع يكفيها
function Layout-Window([int]$CW, [int]$CH) {
  $edge = (S 12); if ($CW -lt (S 700)) { $edge = (S 4) }
  $W = $CW - 2 * $edge - (S 16)
  # ارتفاع الزر 32 وحوله 4 من كل جهة، فالمسافة بين الأزرار 8 دائما
  $script:RowH = (S 40)
  $topCard[0].Padding = New-Pad $edge (S 12) $edge (S 4)
  $bottomBox.Padding = New-Pad $edge 0 $edge (S 12)
  $updBar.Padding = New-Pad $edge (S 8) $edge 0
  $updH = 0
  if ($updBar.Visible) {
    $updH = $updBar.Height
    if ($updBtn.Tag.Long) { $updBtn.Text = $updBtn.Tag.Long; if ((Get-TextW $updBtn.Text $UiFont) -gt ($W - (S 48))) { $updBtn.Text = $updBtn.Tag.Short } }
  }
  # سطر الأوامر: في العرض الضيق يختفي العنوان ويصغر الزر، فيبقى المكان لكتابة الأمر
  $wide = ($W -ge (S 480))
  $lblShell.Visible = $wide
  $bShell.Margin = New-Object System.Windows.Forms.Padding((S 4)); $bShell.Height = (S 32)
  $shellPanel.ColumnStyles[0].Width = 0; $shellPanel.ColumnStyles[2].Width = Get-BtnMin @($bShell) (S 88)
  if ($wide) { $shellPanel.ColumnStyles[0].Width = (Get-TextW $lblShell.Text $UiFont) + (S 16); $shellPanel.ColumnStyles[2].Width = (S 152) }
  $topH = Layout-Top $W
  Flip-Controls $devicePanel.Controls $W; Flip-Controls $filterPanel.Controls $W
  $topCard[0].Height = $topH + (S 16) + (S 16)
  $others = $topCard[0].Height + $updH + $mainGrip.Height
  # في النافذة العريضة تنتقل الأزرار إلى عمود بجانب الجدول، فيأخذ الجدول كامل الارتفاع المتاح
  $side = ($W -ge (S 1120))
  $aw = $actionsCard[0]; $gw = $gridPanel
  if ($side) {
    $bm = [math]::Max((Get-BtnMin $btns (S 176)), (Get-BtnMin $extraBtns (S 176)))
    $WS = [math]::Max((S 368), 2 * $bm)
    $aw.Dock = 'Left'; $aw.Width = $WS + $edge + (S 20)
    $aw.Padding = New-Pad $edge (S 8) (S 4) (S 4)
    $gw.Padding = New-Pad (S 8) (S 8) $edge (S 4)
    if (-not $Rtl) { $aw.Dock = 'Right'; $pd = $aw.Padding; $aw.Padding = $gw.Padding; $gw.Padding = $pd }
    $actH = Place-Grid $btns 0 $WS $bm 2
    $actH += (S 8)
    $actH += Place-Grid $extraBtns $actH $WS $bm 2
    Flip-Controls $actionsTable.Controls $WS
    $usedH = 0
    # عمود الأزرار يظهر كاملا دائما، فيتنازل الجزء السفلي عن ارتفاعه إذا لزم
    $least = [math]::Max((S 130), $actH + (S 32)); $minGrid = [math]::Max((S 300), $least)
  } else {
    $aw.Dock = 'Bottom'
    $aw.Padding = New-Pad $edge (S 8) $edge (S 4)
    $gw.Padding = New-Pad $edge (S 8) $edge (S 4)
    $actH = Place-Grid $btns 0 $W (Get-BtnMin $btns (S 148)) 5
    $actH += Place-Grid $extraBtns $actH $W (Get-BtnMin $extraBtns (S 148)) 5
    Flip-Controls $actionsTable.Controls $W
    $aw.Height = $actH + (S 16) + (S 12)
    $usedH = $aw.Height
    $least = (S 130); $minGrid = (S 300)
  }
  $need = $others + $usedH + $least + (S 124)
  # الجدول لا يقل عن 300، فيتنازل الجزء السفلي عن جزء من ارتفاعه في الشاشات القصيرة
  $free = [math]::Max($CH, $need) - $others - $usedH - $bottomBox.Height
  if ($free -lt $minGrid) { $bottomBox.Height = [math]::Max((S 124), $bottomBox.Height - ($minGrid - $free)) }
  $rh = (S 40)
  if ($grid.RowTemplate.Height -ne $rh) {
    $grid.RowTemplate.Height = $rh
    foreach ($r in $grid.Rows) { $r.Height = $rh }
  }
  return $need
}
# يعيد أيقونات الأزرار بالمقاس الجديد
function Reset-Icons($Parent) {
  foreach ($c in $Parent.Controls) {
    if ($c -is [System.Windows.Forms.Button] -and $c.Tag -is [hashtable] -and $c.Tag.IconName) { Set-BtnIcon $c $c.Tag.IconName }
    Reset-Icons $c
  }
}
# يطبق المعامل الجديد على النافذة المفتوحة، وتبقى القائمة والتحديد والسجل كما هي
function Update-Scale {
  $new = $Dpi * $script:Zoom
  Set-SizeMenu
  if ([math]::Abs($new - $script:Scale) -lt 0.005) { return }
  $ratio = $new / $script:Scale
  $script:Scale = $new; Set-ScaleValues
  $script:InLayout = $true
  $form.SuspendLayout()
  try {
    $form.Font = $UiFont
    foreach ($c in $lblInfo, $lblCount, $logBox) { $c.Font = $CaptionFont }
    foreach ($c in $tbShell, $shellPrefix) { $c.Font = $MonoFont }
    $viewMenu.Font = $UiFont; $miUpdNow.Font = $StrongFont
    Set-SizeMenu
    foreach ($c in $cbDevices, $cbFilter) { $c.ItemHeight = (S 26) }
    $grid.DefaultCellStyle.Font = $UiFont; $grid.ColumnHeadersDefaultCellStyle.Font = $StrongFont
    $grid.Columns['Package'].DefaultCellStyle.Font = $MonoFont
    $lw = [int]($grid.Columns['Label'].Width * $ratio)
    Set-GridColumns
    $grid.Columns['Label'].Width = [math]::Max(20, $lw)
    foreach ($c in $topCard[1], $actionsCard[1], $bottomCard[1]) { $c.Padding = New-Object System.Windows.Forms.Padding((S 8)) }
    $gridCard[1].Padding = New-Object System.Windows.Forms.Padding((S 4)); $logPanel.Padding = New-Object System.Windows.Forms.Padding((S 4))
    $shellInput.Padding = New-Pad (S 8) (S 6) (S 8) (S 6)
    $shellPrefix.Width = [System.Windows.Forms.TextRenderer]::MeasureText('adb shell ', $MonoFont).Width
    foreach ($c in $bShell, $lblShell) { $c.Height = (S 32) }
    $updBar.Height = (S 40)
    $shellGrip.Height = (S 8); $shellGrip.MinSize = (S 40); $shellGrip.MinExtra = (S 48)
    $mainGrip.Height = (S 8); $mainGrip.MinSize = (S 124); $mainGrip.MinExtra = (S 160)
    $shellPanel.Height = [math]::Max((S 40), [int]($shellPanel.Height * $ratio))
    $bottomBox.Height = [math]::Max((S 124), [int]($bottomBox.Height * $ratio))
    # شريط التقدم يحسب أجزاءه عند تغير مقاسه
    if (-not $mainOpBar.Visible) { $mainOpBar.Size = New-Object System.Drawing.Size(1, 1) }
    $logoBox.Image = $LogoImage
    Reset-Icons $form
    Show-LogText
  } finally { $form.ResumeLayout($false); $script:InLayout = $false }
  Do-Layout
  # إن احتاجت النافذة تمريرا فلتبدأ من أعلاها
  if ($form.AutoScroll) { $form.AutoScrollPosition = New-Object System.Drawing.Point(0, 0) }
  foreach ($c in $searchPanel, $shellInput) { Set-InputPosition $c }
  $form.Invalidate($true)
}
function Set-Zoom($Value) {
  if ($script:Busy) { return }
  $script:ViewOpts.Zoom = ConvertTo-ZoomValue $Value; Save-ViewOpts
  $script:Zoom = Get-Zoom $script:ViewOpts.Zoom ((Get-ScreenArea -Full).Width / $Dpi)
  Update-Scale
  Write-Log "المقاس: $([int][math]::Round($script:Zoom * 100))%"
}
function Step-Zoom([int]$Dir) {
  $p = $script:Zoom * 100 / 10
  # إلى العشرة التالية في الاتجاه المطلوب، بين 80 و200
  if ($Dir -gt 0) { $n = [math]::Floor($p + 0.01) + 1 } else { $n = [math]::Ceiling($p - 0.01) - 1 }
  Set-Zoom ([int][math]::Max(80, [math]::Min(200, $n * 10)))
}

# سطر أوامر ADB: تحت السجل كما في نوافذ الأوامر، فتظهر النتيجة فوق الأمر مباشرة
$shellPanel = New-Object System.Windows.Forms.TableLayoutPanel
$shellPanel.Dock = 'Bottom'; $shellPanel.Height = (S 40); $shellPanel.Padding = New-Object System.Windows.Forms.Padding(0)
$shellPanel.BackColor = $Theme.BgElevated
[void]$shellPanel.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Percent', 100)))
$shellPanel.ColumnCount = 3; $shellPanel.RowCount = 1
[void]$shellPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', ((Get-TextW 'أمر للجهاز:' $UiFont) + (S 16)))))
[void]$shellPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
[void]$shellPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', (S 152))))
$lblShell = New-RtlLabel 'أمر للجهاز:'
$shellBox = New-InputBox $true $MonoFont $true
$shellInput = $shellBox[0]; $tbShell = $shellBox[1]
$tbShell.AccessibleName = 'أمر للجهاز بعد adb shell'
# بداية الأمر ثابتة بلون رمادي داخل الخانة، فيظهر الأمر كاملا كما يُنفذ
$shellPrefix = New-Object System.Windows.Forms.Label
$shellPrefix.Text = 'adb shell'; $shellPrefix.Font = $MonoFont; $shellPrefix.RightToLeft = 'No'
$shellPrefix.ForeColor = $Theme.TextOnElevatedSubtle; $shellPrefix.BackColor = $Theme.BgSecondary
$shellPrefix.AutoSize = $false; $shellPrefix.Dock = 'Left'; $shellPrefix.Padding = New-Object System.Windows.Forms.Padding(0)
$shellPrefix.Width = [System.Windows.Forms.TextRenderer]::MeasureText('adb shell ', $MonoFont).Width
$shellPrefix.Add_Click({ $tbShell.Focus() })
$shellInput.Controls.Add($shellPrefix)
$tbShell.BringToFront()
$bShell = New-Btn 'تنفيذ' $Theme.BgSecondary; $bShell.Dock = 'None'; $bShell.Anchor = 'Top, Left, Right'; $bShell.Height = (S 32)
$lblShell.Dock = 'None'; $lblShell.Anchor = 'Top, Left, Right'; $lblShell.Height = (S 32)
$shellPanel.Controls.Add($lblShell, 0, 0)
$shellPanel.Controls.Add($shellInput, 1, 0)
$shellPanel.Controls.Add($bShell, 2, 0)

# شريط التقدم: النص في اليمين، ثم الشريط، ثم زر الإيقاف في مكان زر «تنفيذ»
function New-OpBar($Parent, $Follow) {
  $bar = New-Object System.Windows.Forms.Panel
  $bar.Dock = 'None'; $bar.Visible = $false; $bar.BackColor = $Parent.BackColor
  if ($Follow) { $bar.BackColor = $Follow.BackColor }
  $bar.Cursor = [System.Windows.Forms.Cursors]::Default
  $lb = New-RtlLabel ''; $lb.Dock = 'None'
  $tr = New-Object System.Windows.Forms.Panel
  $tr.AccessibleRole = 'ProgressBar'; $tr.AccessibleName = 'تقدم العملية'
  foreach ($c in @($lb, $tr)) { [System.Windows.Forms.Control].GetProperty('DoubleBuffered', [System.Reflection.BindingFlags]'NonPublic, Instance').SetValue($c, $true, $null) }
  $tr.Add_Paint({
    param($s, $e)
    $g = $e.Graphics; $g.Clear($s.Parent.BackColor)
    Draw-Round $g $s.Width $s.Height (($s.Height - 1) / 2) $Theme.BgMuted $Theme.Border 1
    if ($script:OpTotal -gt 1) {
      $w = [int]($s.Width * [math]::Max(0, $script:OpNow - 1) / $script:OpTotal); $x = $s.Width - $w
    } else {
      # لا يُعرف المتبقي، فيتحرك جزء من الشريط من اليمين إلى اليسار
      $w = [int]($s.Width / 4); $ms = 0; if ($script:OpClock) { $ms = $script:OpClock.ElapsedMilliseconds % 2000 }
      $x = $s.Width - $w - [int](($s.Width - $w) * $ms / 2000)
    }
    if (-not $Rtl) { $x = $s.Width - $x - $w }
    if ($w -lt $s.Height) { return }
    $path = New-RoundPath (New-Object System.Drawing.RectangleF($x, 0, ($w - 1), ($s.Height - 1))) (($s.Height - 1) / 2)
    $br = New-Object System.Drawing.SolidBrush($Theme.Focus)
    $g.FillPath($br, $path); $br.Dispose(); $path.Dispose()
  })
  $st = New-Btn 'إيقاف' $Theme.BgDanger; Set-BtnIcon $st 'stop-button'
  $st.Add_Click({ Stop-Op })
  Set-Tip $st 'يوقف العملية الجارية. التطبيق الذي بدأ حذفه أو تعطيله يكتمل أولا، ثم يتوقف البرنامج ولا ينفذ على البقية.'
  $bar.Tag = @{ Label = $lb; Track = $tr; Stop = $st; Follow = $Follow }
  $bar.Controls.AddRange(@($lb, $tr, $st))
  $bar.Add_Resize({
    $t = $this.Tag; $sw = [math]::Min((S 144), [int]($this.Width / 3)); $h = (S 32); $th = (S 8)
    $t.Stop.SetBounds((S 4), (S 4), $sw, $h)
    $free = $this.Width - $sw - (S 24); $lw = [int]($free * 0.55)
    $t.Label.SetBounds(($this.Width - (S 4) - $lw), (S 4), $lw, $h)
    $t.Track.SetBounds(($sw + (S 16)), ((S 4) + [int](($h - $th) / 2)), [math]::Max(0, $free - $lw - (S 4)), $th)
    Flip-Controls $this.Controls $this.Width
  })
  $Parent.Controls.Add($bar)
  return $bar
}

# السجل
$logPanel = New-Object System.Windows.Forms.Panel
$logPanel.Dock = 'Fill'; $logPanel.Padding = New-Object System.Windows.Forms.Padding((S 4), (S 4), (S 4), (S 4))
$logPanel.BackColor = $Theme.BgElevated
$logBox = New-Object System.Windows.Forms.RichTextBox
$logBox.AccessibleName = 'السجل'; $logBox.Dock = 'Fill'; $logBox.RightToLeft = 'No'; $logBox.BorderStyle = 'None'; $logBox.Font = $CaptionFont
$logBox.DetectUrls = $false; $logBox.HideSelection = $true
$logBox.Add_Resize({ if ($this.IsHandleCreated) { Show-LogEnd } })
$logBox.Add_HandleCreated({
  $pend = @($script:LogPending); $script:LogPending.Clear()
  foreach ($l in $pend) { Add-LogLine $l }
})
$logPanel.Controls.Add($logBox)
$logBox.Multiline = $true; $logBox.ReadOnly = $true; $logBox.ScrollBars = 'Vertical'
$logBox.BackColor = $Theme.BgElevated; $logBox.ForeColor = $Theme.TextOnElevatedSubtle

# ترتيب الإضافة يحدد ترتيب الالتصاق
$gridCard = New-Card 'Fill' 0 4 4
$gridPanel = $gridCard[0]
# المسافة 5 حتى لا تغطي زاوية الجدول المربعة حد البطاقة المستدير
$gridCard[1].Padding = New-Object System.Windows.Forms.Padding((S 4))
$gridCard[1].Controls.Add($grid)
function New-Grip([string]$Dock) {
  $sp = New-Object System.Windows.Forms.Splitter
  $sp.Dock = $Dock; $sp.Height = (S 8); $sp.AccessibleName = 'فاصل يغير ارتفاع الجزء السفلي'
  $sp.BackColor = $Theme.BgSurface
  $sp.Add_Paint({
    param($s, $e)
    $cx = [int]($s.Width / 2); $cy = [int]($s.Height / 2)
    $pen = New-Object System.Drawing.Pen($Theme.Border, 1)
    $e.Graphics.DrawLine($pen, ($cx - (S 20)), ($cy - 1), ($cx + (S 20)), ($cy - 1))
    $e.Graphics.DrawLine($pen, ($cx - (S 20)), ($cy + 1), ($cx + (S 20)), ($cy + 1))
    $pen.Dispose()
  })
  return $sp
}

# شريط الإصدار الجديد، يظهر فقط عند وجود تحديث
$updBar = New-Object System.Windows.Forms.Panel
$updBar.Dock = 'Top'; $updBar.Height = (S 40); $updBar.BackColor = $Theme.BgSurface; $updBar.Visible = $false
$updBar.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 8), (S 12), 0)
$updBtn = New-Btn '' $Theme.BgPrimary
$updBtn.Dock = 'Fill'
$updBar.Controls.Add($updBtn)
$script:UpdateUrl = 'https://xq55.com/xq55-adb-manager/'

# الجزء السفلي: سطر الأوامر والسجل، ويمكن تغيير ارتفاعهما بالسحب
$bottomCard = New-Card 'Bottom' 200 4 12
$bottomBox = $bottomCard[0]
$shellGrip = New-Grip 'Bottom'
$shellGrip.BackColor = $Theme.BgElevated
$shellGrip.MinSize = (S 40); $shellGrip.MinExtra = (S 48)
$bottomCard[1].Controls.Add($logPanel)
$bottomCard[1].Controls.Add($shellGrip)
$bottomCard[1].Controls.Add($shellPanel)
$mainOpBar = New-OpBar $bottomCard[1] $shellPanel
$script:OpBar = $mainOpBar
$shellPanel.Add_Resize({ if ($mainOpBar.Visible) { $mainOpBar.Bounds = $shellPanel.Bounds } })
$shellPanel.Add_LocationChanged({ if ($mainOpBar.Visible) { $mainOpBar.Bounds = $shellPanel.Bounds } })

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
$mainArea.Dock = 'Fill'; $mainArea.BackColor = $Theme.BgSurface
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
  if ($script:SerialState -eq 'device') { $script:IconsFor = $null; Safe {
    Set-Busy $true 'الاتصال بالجهاز'
    Load-DeviceInfo; Init-Helper
    Set-Busy $false
    if ($script:OpAborted) { if ($script:OpHung) { Show-Hung }; return }
    Load-Apps
  } }
  elseif ($script:SerialState -eq 'unauthorized') {
    $lblInfo.Text = 'وافق على نافذة السماح بتصحيح الأخطاء في جهازك، ثم اضغط تحديث الأجهزة.'
  } else { $lblInfo.Text = "حالة الجهاز: $($script:SerialState)" }
})
$btnDevices.Add_Click({ Safe { Refresh-Devices } })
foreach ($pair in @(
  @($btnDevices, 'counterclockwise-arrows-button'), @($btnWifi, 'wireless'), @($btnDevMode, 'hammer-and-wrench'),
  @($btnDrivers, 'electric-plug'), @($btnLoad, 'mobile-phone'), @($btnAll, 'check-box-with-check'), @($btnNone, 'multiply'), @($btnView, 'gear'),
  @($bDisable, 'pause-button'), @($bEnable, 'play-button'), @($bRemove, 'wastebasket'), @($bRestore, 'recycling-symbol'),
  @($bStop, 'stop-button'), @($bClear, 'broom'), @($bExport, 'outbox-tray'), @($bInstall, 'inbox-tray'),
  @($bSave, 'floppy-disk'), @($bOpen, 'open-file-folder'), @($bShell, 'high-voltage'), @($bUnlock, 'locked'), @($bUndo, 'right-arrow-curving-left'), @($bPerms, 'key'), @($bScan, 'magnifier'), @($bFiles, 'folder-open'), @($bRun, 'pulse'))) { Set-BtnIcon $pair[0] $pair[1] }
$bUndo.Add_Click({ Safe { Undo-LastOperation } })
$bPerms.Add_Click({ Safe { Show-Permissions } })
$bRun.Add_Click({ Safe { Show-Running } })
Set-Tip $bRun 'يقرأ التطبيقات التي تعمل الآن في جهازك، ويعرضها في الجدول من الأكثر استعمالا للرام إلى الأقل مع أمان حذف كل منها. حدد ما تريد ثم اضغط إيقاف إجباري أو تعطيل أو حذف. القراءة قد تأخذ نصف دقيقة.'
$bScan.Add_Click({ Safe { Start-SuspiciousScan } })
$bFiles.Add_Click({ Safe { if (Test-DeviceReady) { Show-FileBrowser } } })
Set-Tip $bFiles 'يعرض ملفات جهازك لتسحب منها ما تريد إلى الكمبيوتر، مثل الخطوط والنغمات وملفات APK للتطبيقات، وترفع ملفات إلى التخزين الداخلي. الملفات المحمية في النظام لا تُقرأ بدون روت.'
Set-Tip $bScan 'يفحص كل التطبيقات ويبحث عن تطبيقات التجسس والمراقبة المعروفة، والتطبيقات المخفية بلا أيقونة، والتطبيقات التي تنتحل اسم النظام، والتطبيقات التي تملك صلاحيات أعلى من الطبيعي مثل قراءة الشاشة والإشعارات ولوحة المفاتيح. لا يغير شيئا في جهازك.'
Set-Tip $bUndo 'يعيد كل التطبيقات التي حذفتها أو عطّلتها في آخر عملية على هذا الجهاز، بضغطة واحدة. البرنامج يحفظ سجل العمليات حتى بعد إغلاقه.'
Set-Tip $bPerms 'يعرض صلاحيات التطبيق المحدد، مثل الموقع والكاميرا والميكروفون وجهات الاتصال، ويمكنك منحها أو سحبها بنقرة. حدد تطبيقا واحدا أولا.'

function Set-DangerLock([bool]$Unlocked) {
  $script:DangerUnlocked = $Unlocked
  if ($Unlocked) {
    $bUnlock.Text = 'قفل التطبيقات الخطرة من جديد'; $bUnlock.Tag.Fill = $Theme.BgDangerStrong; Set-BtnIcon $bUnlock 'unlocked'
    Write-Log 'فُتح قفل التطبيقات الخطرة.'
  } else {
    $bUnlock.Text = 'فتح قفل التطبيقات الخطرة'; $bUnlock.Tag.Fill = $Theme.BgSecondary; Set-BtnIcon $bUnlock 'locked'
    Write-Log 'التطبيقات الخطرة مقفلة.'
  }
}
$bUnlock.Add_Click({ Safe {
  if ($script:DangerUnlocked) { Set-DangerLock $false; return }
  $m = "انتبه: هذا الخيار للمستخدم الخبير فقط.`r`n`r`nالتطبيقات المصنفة «خطر» جزء من نظام جهازك. حذفها أو تعطيلها قد يجعل الجهاز يعلق عند التشغيل، أو يفقد الشبكة أو الاتصال أو الشاشة، وقد لا يُصلح ذلك إلا بإعادة ضبط المصنع التي تمسح كل بياناتك.`r`n`r`nإذا لم تكن متأكدا مما تفعل فاضغط «إلغاء» واترك القفل مغلقا. الحزم الأساسية مثل واجهة النظام والإعدادات تبقى محمية دائما حتى بعد فتح القفل.`r`n`r`nهل تريد فتح القفل؟"
  if (Ask-YesNo $m 'فتح القفل' -Danger) { Set-DangerLock $true }
} })
Set-Tip $bUnlock 'التطبيقات المصنفة «خطر» مقفلة، فلا يمكن حذفها ولا تعطيلها ولا مسح بياناتها. اضغط هنا ووافق على التحذير لفتح القفل، واضغط مرة أخرى لإعادة القفل.'

$btnWifi.Add_Click({ Safe { Show-WifiDialog } })
$btnDevMode.Add_Click({ Safe { Show-DevHelp } })
Set-Tip $btnDevMode 'شرح خطوة بخطوة لتفعيل خيارات المطوّرين وتصحيح أخطاء USB في جهازك، وهو شرط ليتصل الجهاز بالبرنامج.'
$btnDrivers.Add_Click({ Safe { Start-Process 'https://xq55.com/drivers/' } })
$logoBox.Cursor = [System.Windows.Forms.Cursors]::Hand
$logoBox.Add_Click({ Safe { Start-Process 'https://xq55.com/' } })

Set-Tip $cbDevices 'الأجهزة المتصلة بالكمبيوتر عبر الكيبل أو Wi-Fi. اختر الجهاز الذي تريد إدارة تطبيقاته.'
Set-Tip $btnDevices 'يبحث من جديد عن الأجهزة المتصلة. استخدمه بعد توصيل الجهاز أو بعد الموافقة على نافذة السماح بتصحيح الأخطاء في الجهاز.'
Set-Tip $btnWifi 'يربط الجهاز بالكمبيوتر لاسلكيا عبر شبكة Wi-Fi بدل الكيبل، باستخدام رمز الإقران من خيارات المطوّر.'
Set-Tip $btnDrivers 'يفتح صفحة التعريفات في موقع XQ55.com لتنزيل تعريف USB، إذا لم يتعرّف الكمبيوتر على جهازك.'
Set-Tip $btnLoad 'يقرأ كل التطبيقات الموجودة في الجهاز ويعرضها في الجدول بأسمائها وأيقوناتها وحالتها. اضغطه لتحديث القائمة بعد أي تغيير. الاختصار: F5'
Set-Tip $logoBox 'XQ55.com'
Set-Tip @($searchPanel, $tbSearch) 'ابحث باسم التطبيق بالعربي أو الإنجليزي، أو باسم الحزمة. الاختصار: Ctrl+F، وEsc يمسح البحث.'
Set-Tip $cbFilter 'اعرض نوعا واحدا من التطبيقات. «معتمد XQ55» تعرض التطبيقات الموجودة في جهازك التي راجعها XQ55 ويمكن حذفها بدون مشاكل، فحدد ما تريد منها ثم اضغط حذف.'
Set-Tip $btnAll 'يضع علامة التحديد على كل التطبيقات الظاهرة الآن في الجدول.'
Set-Tip $btnNone 'يلغي علامة التحديد عن كل التطبيقات الظاهرة في الجدول.'
Set-Tip $bDisable 'يوقف التطبيقات المحددة ويخفيها من الجهاز دون حذفها، ويمكن إرجاعها بزر تفعيل.'
Set-Tip $bEnable 'يعيد تشغيل التطبيقات المعطّلة لتعمل من جديد.'
Set-Tip $bRemove 'يحذف التطبيقات المحددة من الجهاز. تطبيقات النظام تبقى نسختها الأصلية في الجهاز، وتطبيقات المستخدم يحفظ البرنامج نسخة منها على الكمبيوتر قبل الحذف، فيمكن استرجاعها.'
Set-Tip $bRestore 'يعيد التطبيقات المحذوفة. تطبيقات النظام تعود من نسختها في الجهاز، وتطبيقات المستخدم تعود من النسخة الاحتياطية على الكمبيوتر مع بياناتها.'
Set-Tip $bStop 'يغلق التطبيقات المحددة فورا إن كانت تعمل في الخلفية.'
Set-Tip $bClear 'يمسح كل بيانات التطبيق وإعداداته فيعود كأنه مثبت من جديد. لا يمكن التراجع عن ذلك.'
Set-Tip $bExport 'يحفظ ملف APK للتطبيقات المحددة في مجلد تختاره على الكمبيوتر.'
Set-Tip $bInstall 'يثبت في الجهاز تطبيقا من ملف موجود على الكمبيوتر، بصيغة APK أو APKS أو XAPK أو APKM. ويمكنك أيضا سحب الملف وإفلاته على النافذة.'
Set-Tip $bSave 'يحفظ أسماء التطبيقات المحددة في ملف نصي، لتعيد نفس الاختيار لاحقا أو على جهاز آخر.'
Set-Tip $bOpen 'يفتح ملف قائمة محفوظا ويضع علامة التحديد على تطبيقاته في الجدول.'
Set-Tip @($shellInput, $tbShell, $shellPrefix) 'اكتب أمرا يُنفذ في جهازك عبر adb shell، والنتيجة تظهر في السجل فوقه. Enter للتنفيذ، وShift مع Enter لسطر جديد، والسهم للأعلى والأسفل لاستعادة الأوامر السابقة.'
Set-Tip $bShell 'ينفذ الأمر المكتوب في الجهاز ويعرض النتيجة في السجل.'
Set-Tip @($mainGrip, $shellGrip) 'اسحب لتغيير المقاس.'
$btnLoad.Add_Click({ Safe { if (-not $script:HelperReady) { Init-Helper }; Load-Apps } })
$tbSearch.Add_TextChanged({ Safe { Apply-Filter } })
$cbFilter.Add_SelectedIndexChanged({ Safe {
  # اختيار «تعمل الآن» من القائمة يقرؤها إن لم تكن مقروءة
  if ($cbFilter.SelectedIndex -eq $RunFilter -and -not $script:RunRead) { Show-Running; if (-not $script:RunRead) { $cbFilter.SelectedIndex = 0 } } else { Apply-Filter }
} })
$btnAll.Add_Click({ Safe { Set-AllVisible $true } })
$btnNone.Add_Click({ Safe { Set-AllVisible $false } })
$script:Restart = $false
$miLang.Add_Click({ Safe {
  if ($script:Busy) { return }
  if ($Rtl) { $script:ViewOpts.Lang = 'en' } else { $script:ViewOpts.Lang = 'ar' }
  Save-ViewOpts
  $script:Restart = $true
  $form.Close()
} })
# تغيير التباين العالي والبرنامج مفتوح: يُسأل المستخدم بعد انتهاء العملية الجارية وإغلاق النوافذ الفرعية
$contrastTimer = New-Object System.Windows.Forms.Timer; $contrastTimer.Interval = 1000
$contrastTimer.Add_Tick({ Safe {
  if ($script:Closing) { $contrastTimer.Stop(); return }
  if ($script:Busy -or -not $form.CanFocus) { return }
  $contrastTimer.Stop()
  $now = Get-ContrastKey
  if ($now -eq $script:ContrastKey) { return }
  $script:ContrastKey = $now
  if (Ask-YesNo 'تغير وضع التباين في ويندوز. هل تعيد تشغيل البرنامج الآن ليأخذ ألوانه؟' 'إعادة التشغيل' 'لاحقا') {
    $script:Restart = $true
    $form.Close()
  }
} })
if (-not $env:XQ55_PREVIEW) { $form.Add_SystemColorsChanged({ $contrastTimer.Stop(); $contrastTimer.Start() }) }
# المقاس من القائمة يتغير بعد إغلاقها
$script:PendingZoom = $null
$zoomTimer = New-Object System.Windows.Forms.Timer; $zoomTimer.Interval = 1
$zoomTimer.Add_Tick({ $zoomTimer.Stop(); Safe {
  $p = $script:PendingZoom; $script:PendingZoom = $null
  if (-not $p) { return }
  if ([string]$p.V -match '^step:(-?\d+)$') { Step-Zoom ([int]$Matches[1]) } else { Set-Zoom $p.V }
} })
# المقاس التلقائي يتبع الشاشة التي انتقلت إليها النافذة، أو دقتها إن تغيرت
$screenTimer = New-Object System.Windows.Forms.Timer; $screenTimer.Interval = 400
$screenTimer.Add_Tick({ $screenTimer.Stop(); Safe {
  if ($script:Closing -or $script:ViewOpts.Zoom -ne 'auto' -or $form.WindowState -eq 'Minimized') { return }
  if ($script:Busy -or $script:InFit -or -not $form.CanFocus) { $screenTimer.Start(); return }
  $z = Get-Zoom 'auto' ((Get-ScreenArea -Full).Width / $Dpi)
  if ([math]::Abs($z - $script:Zoom) -gt 0.001) { $script:Zoom = $z; Update-Scale }
} })
if (-not $env:XQ55_PREVIEW) { foreach ($ev in 'Move', 'Resize', 'Activated') { $form."Add_$ev"({ $screenTimer.Stop(); $screenTimer.Start() }) } }
$btnView.Add_Click({ $viewMenu.Show($btnView, (New-Object System.Drawing.Point(0, $btnView.Height))) })
$miIcons.Add_CheckedChanged({ Safe {
  $script:ViewOpts.Icons = $miIcons.Checked; Save-ViewOpts
  $grid.Columns['Icon'].Visible = $miIcons.Checked
  if ($miIcons.Checked -and $script:HelperReady -and $script:Serial) { Load-Icons }
  Write-Log $(if ($miIcons.Checked) { 'أيقونات التطبيقات ظاهرة.' } else { 'أيقونات التطبيقات مخفية، والقائمة تُحمَّل أسرع.' })
} })
$miTips.Add_CheckedChanged({ Safe {
  $script:ViewOpts.Tips = $miTips.Checked; Save-ViewOpts
  $script:TipRow = -2; $Tip.SetToolTip($grid, '')
  Write-Log $(if ($miTips.Checked) { 'شرح التطبيق عند المرور عليه ظاهر.' } else { 'شرح التطبيق عند المرور عليه مخفي.' })
} })
Set-Tip $btnView 'منه تختار لغة البرنامج ومقاس ما بداخل النافذة، وإظهار أيقونات التطبيقات وشرح التطبيق عند المرور عليه أو إخفاءهما، وتتحقق من وجود إصدار أحدث. البرنامج يتذكر اختيارك.'

$bDisable.Add_Click({ Safe { Invoke-OnSelected -Title 'تعطيل' -Action $ActDisable -BlockProtected } })
$bEnable.Add_Click({ Safe { Invoke-OnSelected -Title 'تفعيل' -Action $ActEnable } })
$bRemove.Add_Click({
  $w = 'الحذف يكون للمستخدم الحالي فقط، ويمكن استعادة التطبيق لاحقا من زر استعادة المحذوف.'
  if ($script:Sdk -ge 37) { $w += ' في أندرويد 17 إن رفض النظام الحذف يُعطَّل التطبيق بدلا منه.' }
  Safe { Invoke-OnSelected -Title 'حذف' -Action $ActUninstall -BlockProtected -Warning $w }
})
$bRestore.Add_Click({ Safe { Invoke-OnSelected -Title 'استعادة' -Action $ActRestore } })
$bStop.Add_Click({ Safe { Invoke-OnSelected -Title 'إيقاف إجباري' -Action $ActForceStop } })
$bClear.Add_Click({ Safe { Invoke-OnSelected -Title 'مسح البيانات' -Action $ActClear -BlockProtected -Warning 'تنبيه: مسح البيانات يحذف كل إعدادات التطبيق وملفاته المحفوظة ولا يمكن التراجع عنه.' } })
$bExport.Add_Click({ Safe { Export-Apks } })
$bInstall.Add_Click({ Safe { Install-Apks } })
# إفلات ملفات التطبيقات على النافذة. التثبيت يبدأ بعد انتهاء الإفلات، حتى لا تتوقف نافذة الملفات في ويندوز
$script:Dropped = @()
$dropTimer = New-Object System.Windows.Forms.Timer; $dropTimer.Interval = 50
$dropTimer.Add_Tick({ $dropTimer.Stop(); $d = $script:Dropped; $script:Dropped = @(); $form.Activate(); Safe { Install-Dropped $d } })
# البيانات القادمة من برنامج .NET آخر لا يقرؤها PowerShell مباشرة، فتوضع في DataObject أولا
function Get-DroppedFiles($Data) {
  try {
    $o = New-Object System.Windows.Forms.DataObject -ArgumentList $Data
    if ($o.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) { return @($o.GetData([System.Windows.Forms.DataFormats]::FileDrop)) }
  } catch { }
  return @()
}
$onDragEnter = {
  param($s, $e)
  if (-not $script:Busy -and @(Get-DroppedFiles $e.Data).Count) { $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy }
}
$onDragDrop = {
  param($s, $e)
  $script:Dropped = @(Get-DroppedFiles $e.Data); $dropTimer.Start()
}
# مربع السجل يستقبل الإفلات وحده في ويندوز، فيُربط بالدالتين نفسيهما
foreach ($c in $form, $logBox) { $c.AllowDrop = $true; $c.Add_DragEnter($onDragEnter); $c.Add_DragDrop($onDragDrop) }
$bSave.Add_Click({ Safe { Save-List } })
$bOpen.Add_Click({ Safe { Load-List } })

# الأوامر السابقة: السهم للأعلى والأسفل يعيدانها كما في نوافذ الأوامر
$script:ShellHist = New-Object System.Collections.Generic.List[string]
$script:ShellHistAt = 0
$runShell = {
  if (-not (Test-DeviceReady)) { return }
  $raw = $tbShell.Text.Trim()
  $c = (($tbShell.Text -split "`r?`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join '; '
  if (-not $c) { return }
  if ($script:ShellHist.Count -eq 0 -or $script:ShellHist[$script:ShellHist.Count - 1] -ne $raw) { $script:ShellHist.Add($raw) }
  $script:ShellHistAt = $script:ShellHist.Count
  Set-Busy $true 'أمر الجهاز'
  try {
    Write-Log "adb shell $c"
    $r = Invoke-Adb "shell $c" -Raw
    if ($r.Text) { foreach ($ln in ($r.Text -split "`r?`n")) { Add-LogLine $ln } }
  } finally { Set-Busy $false }
  $tbShell.Text = ''
  $tbShell.Focus()
}
$bShell.Add_Click({ Safe $runShell })
$tbShell.Add_KeyDown({
  param($s, $e)
  if ($e.KeyCode -eq 'Enter' -and -not $e.Shift) { $e.SuppressKeyPress = $true; Safe $runShell; return }
  # الأمر ذو السطر الواحد فقط، حتى تبقى الأسهم تتنقل بين أسطر الأمر الطويل
  if (($e.KeyCode -eq 'Up' -or $e.KeyCode -eq 'Down') -and -not $s.Text.Contains("`n") -and $script:ShellHist.Count -gt 0) {
    $e.SuppressKeyPress = $true; $e.Handled = $true
    if ($e.KeyCode -eq 'Up') { $script:ShellHistAt = [math]::Max(0, $script:ShellHistAt - 1) }
    else { $script:ShellHistAt = [math]::Min($script:ShellHist.Count, $script:ShellHistAt + 1) }
    if ($script:ShellHistAt -lt $script:ShellHist.Count) { $s.Text = $script:ShellHist[$script:ShellHistAt] } else { $s.Text = '' }
    $s.SelectionStart = $s.Text.Length
  }
})

function Show-Preview {
  if ($env:XQ55_WA) { $form.Location = New-Object System.Drawing.Point(0, 0) }
  $script:Serials = @(,@('PREVIEW', 'offline'))
  [void]$cbDevices.Items.Add('متصل   •   Pixel 11 Pro XL   •   XQ55DEMO0001')
  $cbDevices.SelectedIndex = 0
  $lblInfo.Text = "الشركة: Google   •   الطراز: Pixel 11 Pro XL   •   إصدار أندرويد: 17   •   مستوى SDK: 37`r`nأندرويد 17 أو أحدث: الحذف يتم عبر الأداة المساعدة، وإن رفضه النظام يُعطَّل التطبيق بدلا منه."
  Write-Log 'adb shell pm list packages -d'
  foreach ($ln in @('package:com.google.android.tag', 'package:com.android.egg')) { Add-LogLine $ln }
  $rnd = New-Object System.Random 5
  $samples = @(
    @('com.google.android.apps.accessibility.voiceaccess', 'Voice Access', 1, 1, 1),
    @('com.android.chrome', 'Chrome', 1, 1, 1),
    @('com.android.systemui', 'واجهة النظام', 1, 1, 1),
    @('com.whatsapp', 'واتساب', 0, 0, 1),
    @('com.alrajhi.mobile', 'الراجحي', 0, 1, 1),
    @('com.google.android.youtube', 'YouTube', 1, 1, 0),
    @('com.android.egg', 'Android Easter Egg', 1, 0, 1),
    @('com.google.android.grilservice', 'com.google.android.grilservice', 1, 1, 1),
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
    $ic = [System.Drawing.Color]::FromArgb(255, $c[0], $c[1], $c[2])
    $g.FillPath((New-Object System.Drawing.SolidBrush($ic)), $path)
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    # لون الحرف يُحسب من سطوع لون الأيقونة
    $g.DrawString($a[1].Substring(0, 1), (New-Object System.Drawing.Font('Segoe UI Semibold', 15, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)), (New-Object System.Drawing.SolidBrush((Get-ContrastText $ic))), (New-Object System.Drawing.RectangleF(2, 3, 36, 36)), $sf)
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
  # التطبيقات التي تعمل الآن ببيانات تجريبية
  try {
    Set-Running @{ 'com.google.android.youtube' = @{ Kb = 418000; Idle = $false }; 'com.android.chrome' = @{ Kb = 1240000; Idle = $false }; 'com.android.systemui' = @{ Kb = 365000; Idle = $false }
      'com.google.android.apps.messaging' = @{ Kb = 96000; Idle = $true }; 'com.google.android.apps.accessibility.voiceaccess' = @{ Kb = 143000; Idle = $false }; 'com.alrajhi.mobile' = @{ Kb = 211000; Idle = $true } }
    $cbFilter.SelectedIndex = $RunFilter
    Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_running.png')
  } catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content ($env:XQ55_PREVIEW -replace '\.png$', '_perms_error.txt') } finally { $cbFilter.SelectedIndex = 0 }
  # عملية جارية: شريط التقدم وزر الإيقاف
  try {
    Set-Busy $true 'حذف'; Set-Progress 12 50 'com.google.android.youtube'
    Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_progress.png')
  } catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content ($env:XQ55_PREVIEW -replace '\.png$', '_perms_error.txt') } finally { Set-Busy $false }
  # قائمة الخيارات مفتوحة، وفيها التحقق من وجود تحديث
  try {
    $viewMenu.AutoClose = $false
    $viewMenu.Show($btnView, (New-Object System.Drawing.Point(0, $btnView.Height)))
    Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_options.png')
    $miSize.DropDown.AutoClose = $false; $miSize.ShowDropDown()
    Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_size.png')
  } catch { } finally { $miSize.DropDown.AutoClose = $true; $miSize.HideDropDown(); $viewMenu.Close(); $viewMenu.AutoClose = $true }
  # نافذتا السؤال والرسالة
  [void](Show-Ask "سيُنفّذ «حذف» على 2 تطبيق:`r`n`r`ncom.google.android.youtube`r`ncom.google.android.apps.accessibility.voiceaccess`r`n`r`nهل تتابع؟" 'Warning' 'حذف' 'إلغاء' $true ($env:XQ55_PREVIEW -replace '\.png$', '_ask.png'))
  [void](Show-Ask 'لم تحدد أي تطبيق. ضع علامة بجانب التطبيقات أولا.' 'Warning' '' 'إغلاق' $false ($env:XQ55_PREVIEW -replace '\.png$', '_info.png'))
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
    $rk = @(
      [pscustomobject]@{ Package = 'com.android.phone'; Label = 'الهاتف'; Safety = $SafeNo },
      [pscustomobject]@{ Package = 'com.google.android.gms'; Label = 'خدمات Google Play'; Safety = $SafeNo },
      [pscustomobject]@{ Package = 'com.android.chrome'; Label = 'Chrome'; Safety = $SafeWarn })
    [void](Confirm-Risky $rk 'حذف' ($env:XQ55_PREVIEW -replace '\.png$', '_risk.png'))
    # نتيجة فحص التطبيقات المشبوهة ببيانات تجريبية
    $sr = @(
      [pscustomobject]@{ Level = 3; Label = 'System Service'; Package = 'com.systemservice'; Why = "مدرج في قائمة تطبيقات التجسس المعروفة باسم TheTruthSpy.`r`nمخفي بلا أيقونة في قائمة التطبيقات، ومع ذلك يملك صلاحيات حساسة. هذه أوضح علامة لتطبيقات التجسس.`r`nثُبّت من ملف أو من كمبيوتر وليس من متجر." },
      [pscustomobject]@{ Level = 2; Label = 'SwiftKey'; Package = 'com.touchtype.swiftkey'; Why = 'لوحة مفاتيح من خارج النظام، ترى كل ما تكتبه ومنه كلمات المرور.' },
      [pscustomobject]@{ Level = 2; Label = 'Galaxy Wearable'; Package = 'com.samsung.android.app.watchmanager'; Why = 'يقرأ كل إشعاراتك وما فيها من رسائل ورموز تحقق.' },
      [pscustomobject]@{ Level = 1; Label = 'Screen Time'; Package = 'com.example.screentime'; Why = "يعرف التطبيقات التي تستخدمها ومتى تستخدمها.`r`nثُبّت بواسطة com.google.android.packageinstaller وليس من متجر معروف." })
    Show-ScanResult $sr ($env:XQ55_PREVIEW -replace '\.png$', '_scan.png')
    Show-FileBrowser ($env:XQ55_PREVIEW -replace '\.png$', '_files.png')
  } catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content ($env:XQ55_PREVIEW -replace '\.png$', '_perms_error.txt') }
  $form.Width = (S 720); Do-Layout
  Save-Shot $form ($env:XQ55_PREVIEW -replace '\.png$', '_narrow.png')
  $form.Width = [math]::Min((S 1000), [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Width); Do-Layout
  try { Show-DevHelp ($env:XQ55_PREVIEW -replace '\.png$', '_dev.png') } catch { }
  try { Show-WifiDialog ($env:XQ55_PREVIEW -replace '\.png$', '_wifi.png') }
  catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content ($env:XQ55_PREVIEW -replace '\.png$', '_error.txt') }
  # المقاسات على عروض مختلفة، ثم العودة إلى 100%
  try {
    $base = $env:XQ55_PREVIEW -replace '\.png$', ''
    foreach ($z in 100, 150, 200, 80) {
      $script:ViewOpts.Zoom = $z; $script:Zoom = $z / 100; Update-Scale
      foreach ($sz in @(@(560, 720), @(760, 720), @(1000, 720), @(1366, 728), @(1900, 1030))) {
        $form.Size = New-Object System.Drawing.Size($sz[0], $sz[1]); Do-Layout
        [System.Windows.Forms.Application]::DoEvents()
        $bad = @(Get-LayoutFaults)
        Add-Content "${base}_layout.txt" "$([IO.Path]::GetFileName($base)) $($form.Width)x$($form.Height) $z% faults $($bad.Count) $($bad -join '; ')" -Encoding UTF8
        if ($z -in 150, 200 -and $sz[0] -in 560, 1366, 1900) { Save-Shot $form "${base}_z$z-$($sz[0]).png" }
      }
    }
    $script:ViewOpts.Zoom = 200; $script:Zoom = 2; $form.Size = New-Object System.Drawing.Size(1366, 728); Update-Scale
    $waWas = $env:XQ55_WA; $env:XQ55_WA = '1366x728'
    Show-ScanResult $sr "${base}_z200-scan.png"
    [void](Show-Ask ((1..60 | ForEach-Object { "$_ java.lang.SecurityException: at com.android.server.pm" }) -join "`r`n") 'Warning' '' 'إغلاق' $false "${base}_z200-long.png")
    $env:XQ55_WA = $waWas
    "$([IO.Path]::GetFileName($base)) done" | Add-Content "${base}_layout.txt" -Encoding UTF8
  } catch { ($_ | Out-String) + $_.ScriptStackTrace | Set-Content "${base}_perms_error.txt" }
  Set-Content "${base}_done.txt" 'done'
  $form.Close()
}

$form.Add_KeyDown({
  param($s, $e)
  if ($e.KeyCode -eq 'F5') { $e.Handled = $true; if ($script:Busy) { return }; Safe { if (-not $script:HelperReady) { Init-Helper }; Load-Apps } }
  elseif ($e.Control -and $e.KeyCode -eq 'F') { $e.Handled = $true; $e.SuppressKeyPress = $true; [void]$tbSearch.Focus() }
  elseif ($e.Control -and -not $e.Alt -and $e.KeyCode -in 'Oemplus', 'Add') { $e.Handled = $true; $e.SuppressKeyPress = $true; Safe { Step-Zoom 1 } }
  elseif ($e.Control -and -not $e.Alt -and $e.KeyCode -in 'OemMinus', 'Subtract') { $e.Handled = $true; $e.SuppressKeyPress = $true; Safe { Step-Zoom -1 } }
  elseif ($e.Control -and -not $e.Alt -and $e.KeyCode -in 'D0', 'NumPad0') { $e.Handled = $true; $e.SuppressKeyPress = $true; Safe { Set-Zoom 'auto' } }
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
function Start-UpdateCheck([switch]$Manual) {
  if ($script:UpdTimer -and $script:UpdTimer.Enabled) { if ($Manual) { $script:UpdManual = $true; $miUpdNow.Enabled = $false }; return }
  $script:UpdManual = [bool]$Manual
  if ($Manual) { Write-Log 'جار التحقق من وجود تحديث...'; $miUpdNow.Enabled = $false }
  try {
    Add-Type -AssemblyName System.Net.Http
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    if (-not $script:Http) {
      $script:Http = New-Object System.Net.Http.HttpClient
      $script:Http.Timeout = [TimeSpan]::FromSeconds(8)
    }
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
            $updBtn.Tag.Long = "يتوفر إصدار جديد من XQ55 ADB Manager، رقمه $latest. اضغط هنا لصفحة التنزيل."
            $updBtn.Tag.Short = "إصدار جديد: $latest"
            $updBtn.Text = $updBtn.Tag.Long
            Set-BtnIcon $updBtn 'new-button'
            $updBar.Visible = $true; Do-Layout
            Write-Log "يتوفر إصدار جديد: $latest"
            if ($script:UpdManual -and (Ask-YesNo "يتوفر إصدار جديد من XQ55 ADB Manager.`r`n`r`nإصدارك الحالي: $AppVersion`r`nالإصدار الجديد: $latest`r`n`r`nهل تريد فتح صفحة التنزيل الآن؟" 'فتح الصفحة' 'لاحقا')) { Start-Process $script:UpdateUrl }
          } elseif ($latest) {
            Write-Log "لديك أحدث إصدار: $AppVersion"
            if ($script:UpdManual) { Show-Info "لديك أحدث إصدار من XQ55 ADB Manager، وهو $AppVersion." }
          } else {
            Write-Log 'تعذر قراءة رقم الإصدار من صفحة البرنامج.'
            if ($script:UpdManual) { Show-Info 'تعذر قراءة رقم أحدث إصدار من صفحة البرنامج في XQ55.com. حاول مرة أخرى لاحقا.' 'Warning' }
          }
        } else {
          Write-Log 'تعذر الاتصال بموقع XQ55.com للتحقق من التحديث.'
          if ($script:UpdManual) { Show-Info 'تعذر الاتصال بموقع XQ55.com. تأكد من اتصال الإنترنت ثم حاول مرة أخرى.' 'Warning' }
        }
      } catch { }
      $miUpdNow.Enabled = $true
    })
    $script:UpdTimer.Start()
  } catch {
    $miUpdNow.Enabled = $true
    if ($Manual) { Show-Info 'تعذر التحقق من وجود تحديث. تأكد من اتصال الإنترنت ثم حاول مرة أخرى.' 'Warning' }
  }
}
$miUpdNow.Add_Click({ Safe { Start-UpdateCheck -Manual } })
$miUpdAuto.Add_CheckedChanged({ Safe {
  $script:ViewOpts.AutoUpdate = $miUpdAuto.Checked; Save-ViewOpts
  Write-Log $(if ($miUpdAuto.Checked) { 'التحقق من التحديث عند التشغيل مفعل.' } else { 'التحقق من التحديث عند التشغيل متوقف. يمكنك التحقق يدويا من زر الخيارات.' })
} })
$updBtn.Add_Click({ Safe { Start-Process $script:UpdateUrl } })

$form.Add_Shown({
  if ($script:FormError) { Write-Log "تعذر تحميل الملف XQ55_Form.ps1، فقد تتحرك النافذة عند النقر إن كانت أقصر من محتواها: $($script:FormError)" }
  # نافذة الأوامر تبدأ مصغرة، فإن ورثت النافذة الرئيسية ذلك تعود إلى حجمها
  if ($form.WindowState -eq 'Minimized') { $form.WindowState = 'Normal' }
  if (-not $env:XQ55_PREVIEW) { $form.Activate() }
  Set-TitleBar $form
  if (-not $env:XQ55_PREVIEW -and -not $script:StoreEdition -and $script:ViewOpts.AutoUpdate) { Start-UpdateCheck }
  Do-Layout
  if ($env:XQ55_PREVIEW) { Show-Preview; return }
  Write-Log "$AppName $AppVersion"
  if (-not $script:Native) {
    if ($script:NativeError -match 'Application Control|0x800711C7') {
      Write-Log 'ويندوز في جهازك يمنع ملف المساعد XQ55.Native.dll لأنه غير موقع، وهذا من حماية Smart App Control. البرنامج يعمل بدونه، والفرق فقط في لون شريط العنوان.'
    } else {
      Write-Log 'لم يُحمَّل ملف المساعد XQ55.Native.dll، والبرنامج يعمل بدونه. السبب:'
      Write-Log $script:NativeError
    }
  }
  if ($script:TaskbarError) { Write-Log ('تعذر ضبط اسم البرنامج وأيقونته في شريط المهام: ' + $script:TaskbarError) }
  if ($script:GridError) { Write-Log ('خطأ في إنشاء الجدول: ' + $script:GridError) }
  $script:Adb = Find-Adb; $why = ''
  if (-not $script:Adb) {
    if (Ask-YesNo 'لم يُعثر على أداة ADB في الكمبيوتر. هل تريد تنزيل Platform Tools الرسمية من Google الآن؟' 'تنزيل') {
      Set-Busy $true
      Write-Log 'جارٍ تنزيل Platform Tools من Google...'
      try { Install-PlatformTools; $script:Adb = Find-Adb } catch { $why = $_.Exception.Message; Write-Log ('فشل التنزيل: ' + $why) }
      Set-Busy $false
    }
  }
  if ($script:Closing) { return }
  if (-not $script:Adb) {
    $need = 'البرنامج يحتاج أداة ADB. ضع مجلد platform-tools بجانب البرنامج ثم أعد تشغيله.'
    if ($why) { $need = "فشل تنزيل أداة ADB: $why`r`n`r`n$need" }
    Show-Info $need 'Error'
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
      V = 3; Dpi = $Dpi; LabelW = $grid.Columns['Label'].Width; BottomH = $bottomBox.Height; ShellH = $shellPanel.Height; Scale = $Scale
    }
    New-Item -ItemType Directory -Force (Split-Path $SettingsFile) | Out-Null
    Set-Content $SettingsFile ($st | ConvertTo-Json) -Encoding UTF8
  } catch { }
}
function Restore-UiState {
  if ($env:XQ55_PREVIEW -or -not (Test-Path $SettingsFile)) { return }
  try {
    $st = Get-Content $SettingsFile -Raw | ConvertFrom-Json
    # قبل 1.56 لم يكن للمقاس اختيار، فكان المعامل هو دقة الشاشة
    if ([int]$st.V -eq 2) { $sd = [double]$st.Scale } elseif ([int]$st.V -eq 3) { $sd = [double]$st.Dpi } else { return }
    if ([math]::Abs($sd - $Dpi) -gt 0.01) { return }
    $ra = $Scale / [double]$st.Scale
    $r = New-Object System.Drawing.Rectangle([int]$st.X, [int]$st.Y, [int]$st.W, [int]$st.H)
    $vis = $false
    foreach ($sc in [System.Windows.Forms.Screen]::AllScreens) { if ($sc.WorkingArea.IntersectsWith($r)) { $vis = $true } }
    if ($vis -and $r.Width -ge $form.MinimumSize.Width -and $r.Height -ge $form.MinimumSize.Height) {
      $form.StartPosition = 'Manual'; $form.Bounds = $r
      $form.WindowState = 'Normal'
      if ($st.Max) { $form.WindowState = 'Maximized' }
    }
    if ([int]$st.LabelW -gt 40) { $grid.Columns['Label'].Width = [int]([int]$st.LabelW * $ra) }
    $bh = [int]([int]$st.BottomH * $ra); if ($bh -ge $mainGrip.MinSize) { $bottomBox.Height = $bh }
    $sh = [int]([int]$st.ShellH * $ra); if ($sh -ge $shellGrip.MinSize) { $shellPanel.Height = $sh }
  } catch { }
}
Restore-UiState

$form.Add_FormClosing({
  param($s, $e)
  if ($script:Busy -and -not (Ask-YesNo 'عملية جارية الآن على جهازك. إن أغلقت البرنامج قد لا تكتمل. هل تغلقه؟' 'إغلاق البرنامج' 'متابعة العملية')) { $e.Cancel = $true; return }
  # لا يُرسل أمر جديد إلى الجهاز بعد الإغلاق
  if ($script:Busy) { $script:OpCancelAt = Get-Date; $script:OpCancel = $true; $script:OpAborted = $true }
  $script:Closing = $true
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
  # رسالة ويندوز نفسها هنا، فقد يكون الخطأ قبل اكتمال نوافذ البرنامج
  [System.Windows.Forms.MessageBox]::Show("حدث خطأ: $($_.Exception.Message)", $AppName) | Out-Null
}
# بعد تغيير اللغة يعمل البرنامج من جديد، بعد أن يتوقف خادم ADB للنسخة المغلقة
if ($script:Restart) {
  Start-Process $ConExe -ArgumentList "$PsExe -NoProfile -WindowStyle Hidden -ExecutionPolicy RemoteSigned -STA -File `"$StartScript`"" -WorkingDirectory $PSScriptRoot -WindowStyle Minimized
}
