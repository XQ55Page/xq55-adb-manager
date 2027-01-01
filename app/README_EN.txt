XQ55 ADB Manager - version 1.56
XQ55.com
Copyright (c) 2026 Abdulrahman Alenezi (XQ55). All rights reserved. See LICENSE.txt.

What it is
A Windows program that manages the apps on an Android device over ADB: list apps with their names and icons, disable, enable, delete for the current user, restore, force stop, clear data, extract APKs, install APK, APKS, XAPK and APKM files with a button or by dropping them on the window, manage app permissions, undo the last operation, and check for suspicious apps. It works on Android 17 and later, where the usual "pm uninstall" command is refused for system apps.

Language
The program opens in Arabic. For English press the third button after the search filter, "الخيارات" (Options), and choose English. The program restarts in English. To go back choose العربية from the same button.

Getting started
1. The program comes as a .7z file. Windows 11 opens it directly; on Windows 10 use the free 7-Zip from 7-zip.org.
   Before extracting, right-click the .7z file, choose Properties, tick "Unblock" at the bottom, then OK. Windows blocks files downloaded from the internet otherwise.
2. Extract it anywhere, for example D:\, but not inside Program Files.
3. Run "XQ55 ADB Manager.bat". On first run the program offers a desktop shortcut with the XQ55 logo.
4. On the device, enable Developer options and USB debugging, connect the cable and accept the "Allow USB debugging" prompt. Wireless debugging over Wi-Fi is also supported.
5. If you extracted before unblocking, open the folder, type powershell in the address bar, press Enter and run:
   Get-ChildItem -Recurse | Unblock-File

Requirements
Windows 10 or 11. Nothing else to install: Google's official ADB is included in the "files" folder.

Files in the package
- files\XQ55_ADB_Manager.ps1: the program itself, a plain text PowerShell script.
- files\XQ55_ADB_Manager_EN.ps1: the same program with English text, generated from the file above.
- files\XQ55_Start.ps1: a tiny starter that closes the command window at once and then runs the program.
- files\XQ55_Form.ps1: the program window, which keeps its place when you click in it.
- files\native\XQ55.Native.dll: a small library that runs on the PC. It only makes the window sharp on scaled displays and colors the title bar. It does not access the internet or your files. Source: app/native/Native.cs
- files\helper\xq55-helper.jar: a helper that does not run on the PC and needs no Java there. The program copies it to /data/local/tmp on the phone, where it runs through Android's own app_process. It reads app names and icons, deletes and restores apps on Android 17 and later, and collects the data for the suspicious apps check. Source: helper/src/xq55/Helper.java
- files\platform-tools: adb.exe and its two DLLs from Google's SDK Platform-Tools, with Google's NOTICE.txt.
- files\assets\safety.tsv: the delete-safety list, derived from Universal Android Debloater Next Generation (GPL-3.0).
- files\assets\stalkerware.tsv: the known stalkerware list, derived from Echap stalkerware-indicators (CC BY 4.0).
- files\assets\icons: button icons from Microsoft Fluent UI System Icons (MIT).
- SHA256SUMS.txt: SHA-256 hashes of every file, to check that nothing was changed:
   Get-FileHash "file name" -Algorithm SHA256
The DLL and JAR are built automatically on GitHub's servers from the source above for every release.
Repository: https://github.com/XQ55Page/xq55-adb-manager

Delete safety
Every app is rated XQ55 approved (khaki), caution (yellow) or danger (red). XQ55 approved apps were reviewed by XQ55 and can be deleted without problems; choose "XQ55 approved" in the filter list to see the ones on your device. There is no "safe" rating: an app the community list calls safe stays caution, because XQ55 does not rely on that rating. XQ55 approved never overrides protected core packages or a danger rating. On top of the community list, an XQ55 review only ever makes ratings stricter: modem and fingerprint packages are danger, and emergency alerts, overlay packages, system modules and carrier provisioning services are caution. Before deleting or disabling any danger or caution app a warning window explains what can happen. Dangerous apps are locked until you press "Unlock dangerous apps" and confirm. Deleting only removes an app for the current user: it stays in the system and can be restored from the program, and a factory reset brings all of them back.

Backups and undo
Before deleting a user app, the program saves its APK to Documents\XQ55 ADB Manager\backups. A deleted user app keeps its data on the device and comes back with it from the PC copy. Every delete or disable is recorded per device, and "Undo last operation" reverses the last one in a single click.

Running apps
The "Running apps" button lists the apps running on your device from the most RAM to the least, with the delete safety of each. "Idle" means Android keeps the app in memory so it opens quickly and closes it by itself when needed. Select what you want, then press Force stop, Disable or Delete. Apps rated Danger stay locked.

Suspicious apps check
The "Check suspicious apps" button looks for known stalkerware by package name and signing certificate, hidden apps with no launcher icon that hold sensitive access, apps that pretend to be system apps, and apps with more access than normal: accessibility service, notification access, third-party keyboard, device admin or owner, default SMS app, always-on VPN, usage access, and monitoring permissions such as SMS, call log, microphone and background location. Each app gets a high, medium or note level with the reason. The check changes nothing on the device. An app in the results is not necessarily harmful, and an empty result is not a guarantee.

Options
The "Options" button shows or hides app icons and the app explanation on hover, checks for a new version now, and turns the check at startup on or off. Your choices are remembered.

Device files
The "Device files" button opens a browser for the files on your device. Pick a place such as internal storage, downloads, ringtones, system fonts, installed apps or system apps, double-click a folder to open it, tick what you want and press "Pull selected to PC". An app is pulled with all of its APK files. You can also upload files to internal storage. Protected system files cannot be read without root.
