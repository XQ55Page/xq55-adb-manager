# Only for the disposable test machine: writes when a window of another program comes to the front, and closes the one of WSL
Add-Type -Namespace XQ -Name W -MemberDefinition '[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);'
$log = "$env:SystemDrive\xq-windows.txt"; $last = 0; Set-Content $log "watching from $((Get-Date).ToString('HH:mm:ss'))"
for ($i = 0; $i -lt 20000; $i++) {
  $p = [uint32]0; [void][XQ.W]::GetWindowThreadProcessId([XQ.W]::GetForegroundWindow(), [ref]$p)
  if ($p -ne $last) { $last = $p; $n = (Get-Process -Id $p -ErrorAction SilentlyContinue).Name; if ($n -ne 'powershell') { Add-Content $log "other window $((Get-Date).ToString('HH:mm:ss.fff')) in front: $n" } }
  foreach ($w in @(Get-Process wsl -ErrorAction SilentlyContinue)) {
    $c = Get-CimInstance Win32_Process -Filter "ProcessId=$($w.Id)"; $o = Get-CimInstance Win32_Process -Filter "ProcessId=$($c.ParentProcessId)"
    Add-Content $log "other window $((Get-Date).ToString('HH:mm:ss.fff')) wsl [$($c.CommandLine)] started $($w.StartTime.ToString('HH:mm:ss.fff')) by $($o.Name) [$($o.CommandLine)]"
    Stop-Process -Id $w.Id -Force -ErrorAction SilentlyContinue
  }
  Start-Sleep -Milliseconds 50
}
