# Only for the disposable test machine of GitHub: closes the first-run privacy screen of Windows 11, which covers the desktop and takes the keys,
# and turns the firewall question off, so neither covers the program during the tests.
$k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OOBE'; New-Item $k -Force | Out-Null; Set-ItemProperty $k DisablePrivacyExperience 1 -Type DWord
Set-NetFirewallProfile -All -NotifyOnListen False
Get-Process | Where-Object { $_.MainWindowTitle } | ForEach-Object { "window: $($_.Name) [$($_.MainWindowTitle)]" }
foreach ($n in 'WWAHost', 'CloudExperienceHostBroker', 'UserOOBEBroker', 'WebExperienceHostApp') { Get-Process $n -ErrorAction SilentlyContinue | ForEach-Object { "closing $($_.Name)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue } }
# the machine starts "wsl --update" every 30 seconds, and its window takes the keys for a moment: run a program without a window in its place
$w = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wsl.exe'; New-Item $w -Force | Out-Null; Set-ItemProperty $w Debugger "$env:SystemRoot\System32\rundll32.exe"
# its desktop then opens the Start menu and a window of WSL: wait for them and close both
Add-Type -AssemblyName System.Windows.Forms
Start-Sleep 12
Get-Process wsl, wslhost, StartMenuExperienceHost -ErrorAction SilentlyContinue | ForEach-Object { "closing $($_.Name)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
Get-Process | Where-Object { $_.MainWindowTitle -in 'System Properties', 'Get Started' } | ForEach-Object { "closing $($_.MainWindowTitle)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
# the window of WSL comes back later, so it is closed whenever it opens
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'test-windows.ps1')
Start-Sleep 2; try { (New-Object -ComObject Shell.Application).MinimizeAll() } catch { 'the other windows stay open' }; Start-Sleep 1
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe; Start-Sleep 5 }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
$g = [System.Drawing.Graphics]::FromImage($m); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $ms = New-Object IO.MemoryStream; $m.Save($ms, [System.Drawing.Imaging.ImageFormat]::Jpeg)
$t = [Convert]::ToBase64String($ms.ToArray()); for ($i = 0; $i -lt $t.Length; $i += 4000) { 'SHOT desktop ' + $t.Substring($i, [math]::Min(4000, $t.Length - $i)) }
