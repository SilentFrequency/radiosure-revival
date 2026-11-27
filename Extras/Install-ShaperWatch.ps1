# Run the Shaper as a watcher from logon, for this user only (no admin rights).
#   .\Install-ShaperWatch.ps1              register it and start it now (re-run to update)
#   .\Install-ShaperWatch.ps1 -Uninstall   stop it and remove it
# While RadioSure is closed the watcher sleeps: Windows wakes it when a new window
# opens, and a check every five seconds is the only other cost.
# conhost --headless keeps PowerShell's console from flashing up at logon.
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$name   = 'RadioSure Shaper'
$script = Join-Path $PSScriptRoot 'Shaper.ps1'

# Stop-ScheduledTask ends conhost but NOT the PowerShell under it - found by
# test, the old watcher kept running and held the single-instance lock. So end
# any Shaper watcher directly as well.
function Stop-Watchers {
    if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $name }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -match 'Shaper\.ps1' -and $_.CommandLine -match '-Watch' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; "stopped watcher (pid $($_.ProcessId))" }
}

if ($Uninstall) {
    Stop-Watchers
    if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $name -Confirm:$false
        "Removed '$name'. RadioSure windows go back to rectangles from the next skin change."
    } else { "'$name' is not installed." }
    return
}
if (-not (Test-Path $script)) { throw "Shaper.ps1 not found next to this script ($script)" }

Stop-Watchers
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$action   = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\conhost.exe" `
              -Argument "--headless `"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$script`" -Watch" `
              -WorkingDirectory $PSScriptRoot
$trigger  = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
              -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -Priority 7
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings `
    -Description 'Keeps RadioSure skin windows cut to their shape masks. Remove with Install-ShaperWatch.ps1 -Uninstall.' -Force | Out-Null
Start-ScheduledTask -TaskName $name
"Installed '$name': starts at logon, and is running now."
