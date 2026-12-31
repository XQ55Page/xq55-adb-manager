@echo off
cd /d "%~dp0files"
rem Windows marks downloaded files as blocked. Show how to fix it instead of failing silently.
dir /r "%~dp0files\XQ55_Start.ps1" | "%SystemRoot%\System32\find.exe" /i "Zone.Identifier" >nul
if not errorlevel 1 (
  title XQ55 ADB Manager
  echo.
  echo Windows blocked the downloaded files of XQ55 ADB Manager.
  echo Delete this folder, right-click the .7z file, choose Properties,
  echo tick Unblock, press OK, then extract it again.
  echo.
  pause
  exit /b 1
)
rem Windows tools are called by their full path, so no other file with the same name can run instead.
rem Start the program in the classic console host, which XQ55_Start.ps1 can close at once
rem (Windows Terminal ignores hidden or minimized windows), and close this window right away.
rem /min: the console starts minimized, so it is never drawn on screen before PowerShell hides it.
start "XQ55 ADB Manager" /min "%SystemRoot%\System32\conhost.exe" %SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy RemoteSigned -STA -File "%~dp0files\XQ55_Start.ps1"
