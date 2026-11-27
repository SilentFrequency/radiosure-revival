# Run the Knob as a watcher from logon, for this user only (no admin rights).
#   .\Install-KnobWatch.ps1              register it and start it now (re-run to update)
#   .\Install-KnobWatch.ps1 -Uninstall   stop it and remove it
# While RadioSure is closed the watcher checks for it every five seconds and does nothing else.
# conhost --headless keeps PowerShell's console from flashing up at logon.
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$name   = 'RadioSure Knob'
$script = Join-Path $PSScriptRoot 'Knob.ps1'

# Stop-ScheduledTask ends conhost but NOT the PowerShell under it (found on the Shaper), and a
# hand-started knob holds the single-instance lock too, so end every Knob.ps1 directly as well.
function Stop-Knobs {
    if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $name }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -match 'Knob\.ps1' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; "stopped knob (pid $($_.ProcessId))" }
}

if ($Uninstall) {
    Stop-Knobs
    if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $name -Confirm:$false
        "Removed '$name'. Knobs are painted-on again from now."
    } else { "'$name' is not installed." }
    return
}
if (-not (Test-Path $script)) { throw "Knob.ps1 not found next to this script ($script)" }

Stop-Knobs
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$action   = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\conhost.exe" `
              -Argument "--headless `"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$script`" -Watch" `
              -WorkingDirectory $PSScriptRoot
$trigger  = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
              -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -Priority 7
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings `
    -Description 'Turns a RadioSure skin''s painted volume knob into a real one. Remove with Install-KnobWatch.ps1 -Uninstall.' -Force | Out-Null
Start-ScheduledTask -TaskName $name
"Installed '$name': starts at logon, and is running now."
