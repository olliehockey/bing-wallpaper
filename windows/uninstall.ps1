$ErrorActionPreference = "Stop"

$TaskName = "Bing Wallpaper"
$AppDir = Join-Path $env:USERPROFILE ".bing-wallpaper"
$InstallDir = Join-Path $AppDir "bin"
$CommandDir = Join-Path $env:LOCALAPPDATA "Programs\bing-wallpaper"

Write-Host "==> Uninstalling Bing Wallpaper for Windows"

$Task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($Task) {
    Write-Host "==> Removing scheduled task: $TaskName"
    if ($Task.State -eq "Running") {
        Stop-ScheduledTask -TaskName $TaskName
    }
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
}
else {
    Write-Host "==> Scheduled task not found: $TaskName"
}

$InstalledFiles = @(
    (Join-Path $InstallDir "bing-wallpaper-windows.ps1"),
    (Join-Path $InstallDir "uninstall.ps1"),
    (Join-Path $CommandDir "bing-wallpaper-windows.ps1"),
    (Join-Path $CommandDir "bing-wallpaper.cmd")
)
foreach ($InstalledFile in $InstalledFiles) {
    if (Test-Path -LiteralPath $InstalledFile -PathType Leaf) {
        Remove-Item -LiteralPath $InstalledFile -Force
    }
}
foreach ($Directory in @($InstallDir, $AppDir, $CommandDir)) {
    if ((Test-Path -LiteralPath $Directory -PathType Container) -and
        -not (Get-ChildItem -LiteralPath $Directory -Force | Select-Object -First 1)) {
        [IO.Directory]::Delete($Directory)
    }
}

$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($UserPath) {
    $PathParts = $UserPath -split ";" | Where-Object {
        $_ -and ($_.TrimEnd("\") -ine $CommandDir.TrimEnd("\"))
    }

    $NewPath = ($PathParts -join ";")

    if ($NewPath -ne $UserPath) {
        Write-Host "==> Removing $CommandDir from your user PATH"
        [Environment]::SetEnvironmentVariable("Path", $NewPath, "User")
    }
}

Write-Host ""
Write-Host "==> Done."
Write-Host "    Wallpaper images were left in:"
Write-Host "    $env:USERPROFILE\Pictures\Bing Wallpaper"
