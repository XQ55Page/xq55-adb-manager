XQ55 ADB Manager - version 1.25
XQ55.com
Copyright (c) 2026 Abdulrahman Alenezi (XQ55). All rights reserved. See LICENSE.txt.

What it is
A Windows program that manages the apps on an Android device over ADB: list apps with their names and icons, disable, enable, delete for the current user, restore, force stop, clear data, extract and install APKs, manage app permissions, and undo the last operation. It works on Android 17 and later, where the usual "pm uninstall" command is refused for system apps.

Getting started
1. The program comes as a .7z file. Windows 11 opens it directly; on Windows 10 use the free 7-Zip from 7-zip.org.
   Before extracting, right-click the .7z file, choose Properties, tick "Unblock" at the bottom, then OK. Windows blocks files downloaded from the internet otherwise.
2. Extract it anywhere, for example D:\, but not inside Program Files.
3. Run "XQ55 ADB Manager.bat". On first run the program offers a desktop shortcut with the XQ55 logo.
4. On the phone, enable Developer options and USB debugging, connect the cable and accept the "Allow USB debugging" prompt. Wireless debugging over Wi-Fi is also supported.
5. If you extracted before unblocking, open the folder, type powershell in the address bar, press Enter and run:
   Get-ChildItem -Recurse | Unblock-File

Requirements
Windows 10 or 11. Nothing else to install: Google's official ADB is included in the "files" folder.

Files in the package
- files\XQ55_ADB_Manager.ps1: the program itself, a plain text PowerShell script.
- files\native\XQ55.Native.dll: a small library that runs on the PC. It only makes the window sharp on scaled displays and colors the title bar. It does not access the internet or your files. Source: app/native/Native.cs
- files\helper\xq55-helper.jar: a helper that does not run on the PC and needs no Java there. The program copies it to /data/local/tmp on the phone, where it runs through Android's own app_process. It reads app names and icons, and deletes and restores apps on Android 17 and later. Source: helper/src/xq55/Helper.java
- files\platform-tools: adb.exe and its two DLLs from Google's SDK Platform-Tools, with Google's NOTICE.txt.
- files\assets\safety.tsv: the delete-safety list, derived from Universal Android Debloater Next Generation (GPL-3.0).
- files\assets\icons: button icons from Microsoft Fluent UI System Icons (MIT).
- SHA256SUMS.txt: SHA-256 hashes of every file, to check that nothing was changed:
   Get-FileHash "file name" -Algorithm SHA256
The DLL and JAR are built automatically on GitHub's servers from the source above for every release.
Repository: https://github.com/XQ55Page/xq55-adb-manager

Delete safety
Every app is rated safe (green), caution (yellow) or danger (red). An app is rated safe only when the community list describes it as safe without any warning. Dangerous apps are locked until you press "Unlock dangerous apps" and confirm. Deleting only removes an app for the current user: it stays in the system and can be restored from the program, and a factory reset brings all of them back.

Backups and undo
Before deleting a user app, the program saves its APK to Documents\XQ55 ADB Manager\backups. Every delete or disable is recorded per device, and "Undo last operation" reverses the last one in a single click.
