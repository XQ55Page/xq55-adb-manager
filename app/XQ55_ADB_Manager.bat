@echo off
title XQ55 ADB Manager
cd /d "%~dp0files"
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -STA -File "%~dp0files\XQ55_ADB_Manager.ps1"
if errorlevel 1 (
  echo.
  echo XQ55 ADB Manager could not start.
  echo If Windows blocked the downloaded files: delete this folder, right-click the zip file,
  echo choose Properties, tick Unblock, press OK, then extract it again.
  echo.
  pause
)
