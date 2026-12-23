# XQ55 ADB Manager
# ملف بدء صغير: يغلق نافذة الأوامر فورا ثم يشغل البرنامج، حتى لا تبقى النافذة السوداء ظاهرة أثناء تحميله
# Copyright (c) 2026 Abdulrahman Alenezi (XQ55), XQ55.com. All rights reserved.
$nativeDll = Join-Path $PSScriptRoot 'native\XQ55.Native.dll'
if (Test-Path $nativeDll) { try { Add-Type -Path $nativeDll; [XQ55Native]::HideConsole() } catch { } }
# اللغة من خيارات البرنامج، والعربية هي الأصل
$mainFile = Join-Path $PSScriptRoot 'XQ55_ADB_Manager.ps1'
$enFile = Join-Path $PSScriptRoot 'XQ55_ADB_Manager_EN.ps1'
$uiLang = $env:XQ55_LANG
if (-not $uiLang) { try { $uiLang = (Get-Content (Join-Path $env:APPDATA 'XQ55 ADB Manager\options.json') -Raw -ErrorAction Stop | ConvertFrom-Json).Lang } catch { } }
if ($uiLang -eq 'en' -and (Test-Path $enFile)) { $mainFile = $enFile }
. $mainFile
