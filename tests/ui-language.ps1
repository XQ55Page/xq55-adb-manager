# Switches the language from the Options button in the real program on Windows, there and back, using UI Automation.
param([Parameter(Mandatory = $true)][string]$Package)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$A = [System.Windows.Automation.AutomationElement]; $Tree = [System.Windows.Automation.TreeScope]
$dir = Join-Path $env:APPDATA 'XQ55 ADB Manager'; New-Item -ItemType Directory -Force $dir | Out-Null
Set-Content (Join-Path $dir 'no-shortcut.txt') 'declined'
Remove-Item (Join-Path $dir 'options.json') -ErrorAction SilentlyContinue
function Find-Name([string]$Name, [int]$Seconds = 60) {
  $c = New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $Name)
  for ($i = 0; $i -lt $Seconds * 2; $i++) {
    foreach ($p in @(Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $PID })) {
      $pc = New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, $p.Id)
      foreach ($w in $A::RootElement.FindAll($Tree::Children, $pc)) { $e = $w.FindFirst($Tree::Subtree, $c); if ($e) { return $e } }
    }
    Start-Sleep -Milliseconds 500
  }
  throw "Not found on screen: $Name"
}
function Press($e) { $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Lang { return (Get-Content (Join-Path $dir 'options.json') -Raw | ConvertFrom-Json).Lang }
Start-Process (Join-Path $Package 'XQ55 ADB Manager.bat')
$o = Find-Name 'الخيارات'; 'PASS  starts in Arabic'
Start-Sleep 8
Press $o; Press (Find-Name 'English' 10)
$o = Find-Name 'Options'; if ((Lang) -ne 'en') { throw 'English was not saved' }; 'PASS  restarts in English'
Start-Sleep 8
Press $o; Press (Find-Name 'العربية' 10)
[void](Find-Name 'الخيارات'); if ((Lang) -ne 'ar') { throw 'Arabic was not saved' }; 'PASS  restarts in Arabic'
Start-Sleep 5
$n = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*XQ55_Start*' }).Count
if ($n -ne 1) { throw "running copies: $n" }; 'PASS  one copy is running'
