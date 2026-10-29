$ErrorActionPreference = "Stop"

$TaskName = "Bing Wallpaper"
$IntervalFile = Join-Path $env:USERPROFILE "Pictures\Bing Wallpaper\.interval"
$DefaultIntervalSeconds = 600
$MinimumIntervalSeconds = 60
$InstallDir = Join-Path $env:LOCALAPPDATA "Programs\bing-wallpaper"
$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceScript = Join-Path $RepoDir "scripts\bing-wallpaper-windows.ps1"
$InstalledScript = Join-Path $InstallDir "bing-wallpaper-windows.ps1"
$InstalledCommand = Join-Path $InstallDir "bing-wallpaper.cmd"

if (-not (Test-Path -LiteralPath $SourceScript)) {
    throw "Could not find source script: $SourceScript"
}

Write-Host "==> Installing Bing Wallpaper for Windows"

New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null

Write-Host "==> Copying script to $InstalledScript"
Copy-Item -LiteralPath $SourceScript -Destination $InstalledScript -Force

# Files downloaded from the internet (e.g. a GitHub ZIP) are marked as
# blocked, which stops them running under the default execution policy.
Unblock-File -LiteralPath $InstalledScript -ErrorAction SilentlyContinue

$CmdContent = @'
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\Programs\bing-wallpaper\bing-wallpaper-windows.ps1" %*
'@

Set-Content -LiteralPath $InstalledCommand -Value $CmdContent -Encoding ASCII

$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (-not $UserPath) {
    $UserPath = ""
}

$PathParts = $UserPath -split ";" | Where-Object { $_ -ne "" }
$AlreadyOnPath = $false

foreach ($Part in $PathParts) {
    if ($Part.TrimEnd("\") -ieq $InstallDir.TrimEnd("\")) {
        $AlreadyOnPath = $true
    }
}

if (-not $AlreadyOnPath) {
    Write-Host "==> Adding $InstallDir to your user PATH"
    $NewPath = if ($UserPath.Trim()) { "$UserPath;$InstallDir" } else { $InstallDir }
    [Environment]::SetEnvironmentVariable("Path", $NewPath, "User")
    $env:Path = "$env:Path;$InstallDir"
}
else {
    Write-Host "==> PATH already contains $InstallDir"
}


function Get-InstallIntervalSeconds {
    $Interval = $DefaultIntervalSeconds

    if (Test-Path -LiteralPath $IntervalFile) {
        $RawInterval = (Get-Content -LiteralPath $IntervalFile -Raw).Trim()

        if ($RawInterval -match '^\d+$') {
            $Interval = [int]$RawInterval
        }
    }

    if ($Interval -lt $MinimumIntervalSeconds) {
        $Interval = $MinimumIntervalSeconds
    }

    return $Interval
}

$IntervalSeconds = Get-InstallIntervalSeconds

Write-Host "==> Creating scheduled task"

$PowerShellExe = (Get-Command powershell.exe).Source
$Action = New-ScheduledTaskAction -Execute $PowerShellExe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$InstalledScript`""

# A logon trigger for "any user" needs admin rights, so scope it to the
# current user.
$LogonTrigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"

$RepeatingTrigger = New-ScheduledTaskTrigger `
    -Once `
    -At (Get-Date).AddMinutes(1) `
    -RepetitionInterval (New-TimeSpan -Seconds $IntervalSeconds) `
    -RepetitionDuration (New-TimeSpan -Days 3650)

$Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $Action `
    -Trigger @($LogonTrigger, $RepeatingTrigger) `
    -Settings $Settings `
    -Description "Downloads Bing's daily wallpaper and keeps it as the Windows desktop wallpaper while enabled." `
    -Force | Out-Null

Write-Host "==> Running once now so you see a result immediately"
try {
    & $InstalledScript
}
catch {
    Write-Host ""
    Write-Host "Note: the first run reported an error (often just a missing network"
    Write-Host "connection): $($_.Exception.Message)"
    Write-Host "The Scheduled Task will keep retrying automatically."
}

Write-Host ""
Write-Host "==> Done."
Write-Host "    Script installed at: $InstalledScript"
Write-Host "    Command installed at: $InstalledCommand"
Write-Host "    Scheduled task: $TaskName"
Write-Host "    Check interval: $IntervalSeconds seconds"
Write-Host ""
Write-Host "    You may need to open a new terminal before the bing-wallpaper command is available."
Write-Host ""
Write-Host "    Commands:"
Write-Host "      bing-wallpaper status"
Write-Host "      bing-wallpaper disable"
Write-Host "      bing-wallpaper enable"
Write-Host ""
Write-Host "    To uninstall, run:"
Write-Host "      cd windows"
Write-Host "      powershell -ExecutionPolicy Bypass -File .\uninstall.ps1"
