# XQ55 ADB Manager
# ملف بدء صغير: يغلق نافذة الأوامر فورا ثم يشغل البرنامج، حتى لا تبقى النافذة السوداء ظاهرة أثناء تحميله
# Copyright (c) 2026 Abdulrahman Alenezi (XQ55), XQ55.com. All rights reserved.
$nativeDll = Join-Path $PSScriptRoot 'native\XQ55.Native.dll'
if (Test-Path $nativeDll) { try { Add-Type -Path $nativeDll; [XQ55Native]::HideConsole() } catch { } }
. (Join-Path $PSScriptRoot 'XQ55_ADB_Manager.ps1')
