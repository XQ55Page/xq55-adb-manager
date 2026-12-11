@echo off
cd /d "%~dp0files"
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0files\XQ55_ADB_Manager.ps1"
