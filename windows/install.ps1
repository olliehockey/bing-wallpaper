$ErrorActionPreference = "Stop"

$TaskName = "Bing Wallpaper"
$InstallDir = Join-Path $env:USERPROFILE ".bing-wallpaper\bin"
$CommandDir = Join-Path $env:LOCALAPPDATA "Programs\bing-wallpaper"
$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceScript = Join-Path $RepoDir "scripts\bing-wallpaper-windows.ps1"
$InstalledScript = Join-Path $InstallDir "bing-wallpaper-windows.ps1"
$InstalledUninstaller = Join-Path $InstallDir "uninstall.ps1"
$InstalledCommand = Join-Path $CommandDir "bing-wallpaper.cmd"

if (-not (Test-Path -LiteralPath $SourceScript)) {
    throw "Could not find source script: $SourceScript"
}

Write-Host "==> Installing Bing Wallpaper for Windows"

New-Item -ItemType Directory -Path $InstallDir, $CommandDir -Force | Out-Null

Write-Host "==> Copying script to $InstalledScript"
Copy-Item -LiteralPath $SourceScript -Destination $InstalledScript -Force
Copy-Item -LiteralPath (Join-Path $RepoDir "uninstall.ps1") -Destination $InstalledUninstaller -Force

# Files downloaded from the internet (e.g. a GitHub ZIP) are marked as
# blocked, which stops them running under the default execution policy.
Unblock-File -LiteralPath $InstalledScript, $InstalledUninstaller -ErrorAction SilentlyContinue

$CmdContent = @'
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%USERPROFILE%\.bing-wallpaper\bin\bing-wallpaper-windows.ps1" %* & exit /b
'@

Set-Content -LiteralPath $InstalledCommand -Value $CmdContent -Encoding ASCII

$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (-not $UserPath) {
    $UserPath = ""
}

$PathParts = $UserPath -split ";" | Where-Object { $_ -ne "" }
$AlreadyOnPath = $false

foreach ($Part in $PathParts) {
    if ($Part.TrimEnd("\") -ieq $CommandDir.TrimEnd("\")) {
        $AlreadyOnPath = $true
    }
}

if (-not $AlreadyOnPath) {
    Write-Host "==> Adding $CommandDir to your user PATH"
    $NewPath = if ($UserPath.Trim()) { "$UserPath;$CommandDir" } else { $CommandDir }
    [Environment]::SetEnvironmentVariable("Path", $NewPath, "User")
    $env:Path = "$env:Path;$CommandDir"
}
else {
    Write-Host "==> PATH already contains $CommandDir"
}


$IntervalSeconds = & $InstalledScript interval effective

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

$LegacyScript = Join-Path $CommandDir "bing-wallpaper-windows.ps1"
if (Test-Path -LiteralPath $LegacyScript -PathType Leaf) {
    Remove-Item -LiteralPath $LegacyScript -Force
}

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
Write-Host "    To uninstall, run: bing-wallpaper uninstall"
