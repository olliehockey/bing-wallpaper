param(
    [Parameter(Position = 0)]
    [string]$Command = "run",

    [Parameter(Position = 1)]
    [string]$Argument = "",

    [Parameter(Position = 2, ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArguments = @()
)

$ErrorActionPreference = "Stop"

# Windows PowerShell 5.1 draws a progress bar for every download, which makes
# Invoke-WebRequest dramatically slower. Turn it off.
$ProgressPreference = "SilentlyContinue"

# Older Windows PowerShell builds may not offer TLS 1.2 by default, which
# Bing requires.
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
}
catch {
}

$DefaultMarket = if ($env:BING_MARKET) { $env:BING_MARKET } else { "en-GB" }
$WallpaperDir = Join-Path $env:USERPROFILE "Pictures\Bing Wallpaper"
$JsonFile = Join-Path $WallpaperDir "latest.json"
$SuccessFile = Join-Path $WallpaperDir ".last-success-date"
$DisabledFile = Join-Path $WallpaperDir ".disabled"
$MarketFile = Join-Path $WallpaperDir ".market"
$IntervalFile = Join-Path $WallpaperDir ".interval"
$CatalogueDir = Join-Path $WallpaperDir "Saved"
$ModeFile = Join-Path $WallpaperDir ".wallpaper-mode"
$DefaultIntervalSeconds = 600
$MinimumIntervalSeconds = 60
$ProjectRepo = "https://github.com/olliehockey/bing-wallpaper"
$TaskName = "Bing Wallpaper"

if ($Command -ne "uninstall") {
    New-Item -ItemType Directory -Path $WallpaperDir -Force | Out-Null
}

if (Test-Path -LiteralPath $MarketFile) {
    $Market = (Get-Content -LiteralPath $MarketFile -Raw).Trim()
    if ([string]::IsNullOrWhiteSpace($Market)) {
        $Market = $DefaultMarket
    }
}
else {
    $Market = $DefaultMarket
}


$ValidMarkets = @(
    "en-GB",
    "en-US",
    "en-AU",
    "en-CA",
    "en-IN",
    "fr-FR",
    "fr-CA",
    "de-DE",
    "es-ES",
    "es-MX",
    "it-IT",
    "ja-JP",
    "ko-KR",
    "pt-BR",
    "zh-CN",
    "zh-HK",
    "zh-TW",
    "nl-NL"
)

if ($ValidMarkets -notcontains $Market) {
    Write-Host "Saved/default market is not supported: $Market"
    Write-Host "Falling back to en-GB."
    $Market = "en-GB"
}

function Get-IntervalSeconds {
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

function Update-ScheduledTaskInterval {
    $Interval = Get-EffectiveIntervalSeconds
    $Task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue

    if (-not $Task) {
        Write-Host "Scheduled Task is not currently registered."
        Write-Host "The interval has been saved and will be used next time you install."
        return
    }

    $PowerShellExe = (Get-Command powershell.exe).Source
    $ScriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }

    $Action = New-ScheduledTaskAction `
        -Execute $PowerShellExe `
        -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`""

    # A logon trigger for "any user" needs admin rights, so scope it to the
    # current user.
    $LogonTrigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"

    $RepeatingTrigger = New-ScheduledTaskTrigger `
        -Once `
        -At (Get-Date).AddMinutes(1) `
        -RepetitionInterval (New-TimeSpan -Seconds $Interval) `
        -RepetitionDuration (New-TimeSpan -Days 3650)

    $Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $Action `
        -Trigger @($LogonTrigger, $RepeatingTrigger) `
        -Settings $Settings `
        -Description "Downloads Bing's daily wallpaper and keeps it as the Windows desktop wallpaper while enabled." `
        -Force | Out-Null

    Write-Host "Scheduled Task interval updated to $Interval seconds."
}

function Get-CurrentWallpaper {
    try {
        $item = Get-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name WallPaper -ErrorAction Stop
        return [string]$item.WallPaper
    }
    catch {
        return ""
    }
}

function Enable-NativeWallpaperApi {
    if (-not ("BingWallpaperNativeMethods" -as [type])) {
        Add-Type @"
using System;
using System.Runtime.InteropServices;

public class BingWallpaperNativeMethods
{
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@
    }
}

function Test-SamePath {
    param(
        [string]$A,
        [string]$B
    )

    if ([string]::IsNullOrWhiteSpace($A) -or [string]::IsNullOrWhiteSpace($B)) {
        return $false
    }

    return [string]::Equals($A.Trim(), $B.Trim(), [System.StringComparison]::OrdinalIgnoreCase)
}

function Set-BingWallpaper {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ImagePath
    )

    $FullPath = [System.IO.Path]::GetFullPath($ImagePath)

    if (-not (Test-Path -LiteralPath $FullPath)) {
        throw "Wallpaper image does not exist: $FullPath"
    }

    Enable-NativeWallpaperApi

    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name WallPaper -Value $FullPath
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name WallpaperStyle -Value "10"
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name TileWallpaper -Value "0"

    $SPI_SETDESKWALLPAPER = 20
    $SPIF_UPDATEINIFILE = 1
    $SPIF_SENDCHANGE = 2

    $ok = [BingWallpaperNativeMethods]::SystemParametersInfo(
        $SPI_SETDESKWALLPAPER,
        0,
        $FullPath,
        $SPIF_UPDATEINIFILE -bor $SPIF_SENDCHANGE
    )

    Start-Sleep -Seconds 1

    $Current = Get-CurrentWallpaper

    if ($ok -and (Test-SamePath $Current $FullPath)) {
        return $true
    }

    Write-Host "Wallpaper setter did not verify."
    Write-Host "Expected: $FullPath"
    Write-Host "Current:  $Current"
    return $false
}

function Test-ValidImage {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue
        $img = [System.Drawing.Image]::FromFile($Path)
        $width = $img.Width
        $height = $img.Height
        $img.Dispose()

        return ($width -gt 0 -and $height -gt 0)
    }
    catch {
        return $false
    }
}


function Write-InfoFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$JsonPath,

        [Parameter(Mandatory = $true)]
        [string]$EndDate,

        [string]$ImagePath
    )

    if (-not (Test-Path -LiteralPath $JsonPath)) {
        return $null
    }

    if ([string]::IsNullOrWhiteSpace($EndDate)) {
        return $null
    }

    try {
        $data = Get-Content -LiteralPath $JsonPath -Raw | ConvertFrom-Json
        $image = $data.images[0]

        $title = if ($image.title) { $image.title } else { "Unavailable" }
        $copyright = if ($image.copyright) { $image.copyright } else { "Unavailable" }
        $copyrightLink = if ($image.copyrightlink) { $image.copyrightlink } else { "Unavailable" }

        $InfoFile = Join-Path $WallpaperDir "bing-$EndDate-info.txt"

        $content = @"
Bing wallpaper of the day

Date: $EndDate
Market: $Market
Image file: $ImagePath

Title:
$title

Copyright:
$copyright

Source:
$copyrightLink
"@

        Set-Content -LiteralPath $InfoFile -Value $content -Encoding UTF8
        return $InfoFile
    }
    catch {
        return $null
    }
}

function Get-CurrentInfoFile {
    if (Test-Path -LiteralPath $JsonFile) {
        try {
            $data = Get-Content -LiteralPath $JsonFile -Raw | ConvertFrom-Json
            $endDate = $data.images[0].enddate

            if ($endDate) {
                $candidate = Join-Path $WallpaperDir "bing-$endDate-info.txt"
                if (Test-Path -LiteralPath $candidate) {
                    return $candidate
                }
            }
        }
        catch {
        }
    }

    $latest = Get-ChildItem -LiteralPath $WallpaperDir -Filter "bing-*-info.txt" -ErrorAction SilentlyContinue |
        Sort-Object Name |
        Select-Object -Last 1

    if ($latest) {
        return $latest.FullName
    }

    return ""
}

function Get-CatalogueMode {
    if (Test-Path -LiteralPath $ModeFile) {
        return [IO.File]::ReadAllText($ModeFile).Trim()
    }

    return "daily"
}

function Show-CatalogueMode {
    $Mode, $Id, $Day, $Duration, $Timestamp = (Get-CatalogueMode) -split ' ', 5
    if ($Mode -eq "rotate") {
        if (-not $Duration) { $Duration = "daily" }
        Write-Host "Wallpaper mode: rotate ($Duration)"
    }
    else {
        Write-Host "Wallpaper mode: $Mode"
    }
    if ($Id) { Write-Host "Selected saved wallpaper: $Id" }
}

function Move-CatalogueFile {
    param([string]$Source, [string]$Destination)

    try {
        [IO.File]::Move($Source, $Destination)
    }
    catch [IO.IOException] {
        if (-not [IO.File]::Exists($Destination)) { throw }
        [IO.File]::Replace($Source, $Destination, [NullString]::Value)
    }
}

function Set-CatalogueMode {
    param([string]$Mode)

    $TempFile = Join-Path $WallpaperDir ".wallpaper-mode.$PID"
    try {
        [IO.File]::WriteAllText($TempFile, "$Mode`n")
        Move-CatalogueFile $TempFile $ModeFile
    }
    finally {
        Remove-Item -LiteralPath $TempFile -Force -ErrorAction SilentlyContinue
    }
}

function Save-CatalogueWallpaper {
    $BingImage = $null
    if (Test-Path -LiteralPath $JsonFile) {
        $BingImage = (Get-Content -LiteralPath $JsonFile -Raw | ConvertFrom-Json).images[0]
    }
    $ImageDate = $BingImage.enddate
    if ($ImageDate -notmatch '^[0-9]{8}$') {
        throw "No downloaded Bing wallpaper is available. Run bing-wallpaper daily first."
    }

    $SourceImage = Join-Path $WallpaperDir "bing-$ImageDate-UHD.jpg"
    if (-not (Test-Path -LiteralPath $SourceImage -PathType Leaf)) {
        $SourceImage = Join-Path $WallpaperDir "bing-$ImageDate.jpg"
    }
    if (-not (Test-Path -LiteralPath $SourceImage -PathType Leaf)) {
        throw "The latest Bing wallpaper file is missing. Run bing-wallpaper daily first."
    }

    New-Item -ItemType Directory -Path $CatalogueDir -Force | Out-Null
    $TempImage = Join-Path $CatalogueDir ".save.$PID.jpg"
    $TempInfo = Join-Path $CatalogueDir ".save.$PID.info"
    try {
        Copy-Item -LiteralPath $SourceImage -Destination $TempImage
        $Digest = (Get-FileHash -LiteralPath $TempImage -Algorithm SHA256).Hash.Substring(0, 12).ToLowerInvariant()
        $Id = "$ImageDate-$Digest"
        $SavedInfo = Join-Path $CatalogueDir "$Id.info"
        if (-not (Test-Path -LiteralPath $SavedInfo -PathType Leaf)) {
            $Title = $BingImage.title
            $Copyright = $BingImage.copyright
            $SourceUrl = $BingImage.copyrightlink
            $ImageUrl = if ($SourceImage.EndsWith("-UHD.jpg")) {
                if ($BingImage.urlbase) { "$($BingImage.urlbase)_UHD.jpg" }
            }
            else {
                $BingImage.url
            }
            if ($ImageUrl -like "/*") { $ImageUrl = "https://www.bing.com$ImageUrl" }
            if ($SourceUrl -like "/*") { $SourceUrl = "https://www.bing.com$SourceUrl" }

            $InfoFile = Join-Path $WallpaperDir "bing-$ImageDate-info.txt"
            if (-not $Title -and (Test-Path -LiteralPath $InfoFile)) {
                $TitleLine = Select-String -LiteralPath $InfoFile -Pattern '^Title:$' -Context 0,1 | Select-Object -First 1
                if ($TitleLine) { $Title = $TitleLine.Context.PostContext | Select-Object -First 1 }
            }
            if (-not $Title) { $Title = Get-SavedWallpaperTitle $Id }
            if (-not $Copyright) { $Copyright = "Unavailable" }
            if (-not $SourceUrl) { $SourceUrl = "Unavailable" }
            if (-not $ImageUrl) { $ImageUrl = "Unavailable" }

            $InfoText = @"
Title: $Title
Bing date: $ImageDate
Image URL: $ImageUrl
Source page: $SourceUrl
Copyright: $Copyright
"@
            [IO.File]::WriteAllText($TempInfo, "$InfoText`n")
            Move-CatalogueFile $TempInfo $SavedInfo
        }
        Move-CatalogueFile $TempImage (Join-Path $CatalogueDir "$Id.jpg")
        Write-Host "Saved $Id to $CatalogueDir"
    }
    finally {
        Remove-Item -LiteralPath $TempImage, $TempInfo -Force -ErrorAction SilentlyContinue
    }
}

function Get-SavedWallpapers {
    if (Test-Path -LiteralPath $CatalogueDir) {
        Get-ChildItem -LiteralPath $CatalogueDir -Filter "*.jpg" -File |
            Where-Object { $_.BaseName -cmatch '^[0-9]{8}-[a-f0-9]{12}$' } |
            Sort-Object Name
    }
}

function Get-SavedWallpaperTitle {
    param([string]$Id)

    $InfoFile = Join-Path $CatalogueDir "$Id.info"
    if (Test-Path -LiteralPath $InfoFile -PathType Leaf) {
        $FirstLine = [IO.File]::ReadLines($InfoFile) | Select-Object -First 1
        return $FirstLine -replace '^Title: ', ''
    }
    $TitleFile = Join-Path $CatalogueDir "$Id.title"
    if (Test-Path -LiteralPath $TitleFile -PathType Leaf) {
        return [IO.File]::ReadAllText($TitleFile).Trim()
    }
    return "Unavailable"
}

function Show-Catalogue {
    Show-CatalogueMode
    $Images = @(Get-SavedWallpapers)
    if ($Images.Count -eq 0) {
        Write-Host "No saved wallpapers. Run bing-wallpaper save to add one."
    }
    foreach ($Image in $Images) {
        $Title = Get-SavedWallpaperTitle $Image.BaseName
        Write-Output "$($Image.BaseName)`t$Title"
    }
}

function Set-SavedWallpaper {
    param([string]$Id)

    $Image = Get-SavedWallpaperPath $Id
    if (-not (Test-SamePath (Get-CurrentWallpaper) $Image) -and -not (Set-BingWallpaper -ImagePath $Image)) {
        throw "Windows did not confirm the saved wallpaper was set."
    }
}

function Get-SavedWallpaperPath {
    param([string]$Id)

    if ($Id -cmatch '^[0-9]{8}-[a-f0-9]{12}$') {
        $Image = Join-Path $CatalogueDir "$Id.jpg"
        if (Test-Path -LiteralPath $Image -PathType Leaf) {
            return $Image
        }
    }
    throw "Saved wallpaper not found. Run bing-wallpaper catalogue to see saved IDs."
}

function Invoke-CatalogueCommand {
    param([string]$Action, [string[]]$Remaining)

    if ([string]::IsNullOrEmpty($Action)) { $Action = "list" }
    switch ("$Action/$($Remaining.Count)") {
        "list/0" { Show-Catalogue }
        "path/0" { Write-Output $CatalogueDir }
        "open/0" {
            New-Item -ItemType Directory -Path $CatalogueDir -Force | Out-Null
            Invoke-Item -LiteralPath $CatalogueDir
        }
        "open/1" { Invoke-Item -LiteralPath (Get-SavedWallpaperPath $Remaining[0]) }
        "info/1" {
            $Id = $Remaining[0]
            $Image = Get-SavedWallpaperPath $Id
            $InfoFile = Join-Path $CatalogueDir "$Id.info"
            if (Test-Path -LiteralPath $InfoFile -PathType Leaf) {
                Get-Content -LiteralPath $InfoFile -Encoding UTF8
            }
            else {
                Write-Output "Title: $(Get-SavedWallpaperTitle $Id)"
                Write-Output "Bing date: $($Id.Split('-')[0])"
                Write-Output "Bing metadata: unavailable for this entry"
            }
            Write-Output "Image file: $Image"
        }
        "remove/1" {
            $Id = $Remaining[0]
            $Image = Get-SavedWallpaperPath $Id
            $Selection = (Get-CatalogueMode) -split ' '
            if ($Selection.Count -gt 1 -and $Selection[1] -eq $Id) {
                throw "This wallpaper is selected. Run bing-wallpaper use with another ID, or run bing-wallpaper daily before removing it."
            }
            Remove-Item -LiteralPath $Image
            foreach ($Extension in @("title", "info")) {
                $Sidecar = Join-Path $CatalogueDir "$Id.$Extension"
                if (Test-Path -LiteralPath $Sidecar -PathType Leaf) {
                    Remove-Item -LiteralPath $Sidecar
                }
            }
            Write-Host "Removed $Id"
        }
        default {
            Show-WallpaperUsage "catalogue"
            exit 2
        }
    }
}

function Get-RotationSeconds {
    param([string]$Duration)

    if ($Duration -cmatch '^([1-9][0-9]{0,8})([mh])$') {
        $Amount = [long]$Matches[1]
        if ($Matches[2] -eq "m") { return ($Amount * 60) }
        return ($Amount * 3600)
    }
}

function Get-EffectiveIntervalSeconds {
    $Selection = (Get-CatalogueMode) -split ' '
    if ($Selection.Count -gt 3 -and $Selection[0] -eq "rotate" -and (Get-RotationSeconds $Selection[3])) {
        return $MinimumIntervalSeconds
    }

    return Get-IntervalSeconds
}

function Update-WallpaperSchedule {
    param([int]$PreviousInterval)

    if ($PreviousInterval -ne (Get-EffectiveIntervalSeconds)) {
        Update-ScheduledTaskInterval
    }
}

function Invoke-CatalogueRotation {
    param([string]$Previous, [string]$Id, [string]$RotatedOn, [string]$Duration, [string]$RotatedAt)

    $Today = Get-Date -Format "yyyy-MM-dd"
    $Now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $Images = @(Get-SavedWallpapers | ForEach-Object { $_.BaseName })
    if ($Images.Count -eq 0) {
        throw "No saved wallpapers. Run bing-wallpaper save to add one."
    }

    $Index = [Array]::IndexOf($Images, $Id)
    $Elapsed = if ($RotatedAt -match '^[0-9]{1,12}$') { $Now - [long]$RotatedAt } else { -1 }
    $Advance = $Index -lt 0
    if ($Duration -eq "daily") {
        $Advance = $Advance -or $RotatedOn -ne $Today
    }
    else {
        $Seconds = Get-RotationSeconds $Duration
        if (-not $Seconds) { throw "Invalid rotation interval. Run bing-wallpaper rotate daily to reset it." }
        $Advance = $Advance -or $Elapsed -ge $Seconds
    }

    if ($Advance) {
        $Id = $Images[($Index + 1) % $Images.Count]
        $RotatedOn = $Today
        $RotatedAt = $Now
        $Elapsed = 0
    }

    $Mode = "rotate $Id $RotatedOn"
    if ($Duration -ne "daily") {
        if ($Elapsed -lt 0) { $RotatedAt = $Now }
        $Mode = "$Mode $Duration $RotatedAt"
    }

    if ((Get-CatalogueMode) -ne $Previous) { return }
    Set-SavedWallpaper $Id
    if ($Mode -ne $Previous -and (Get-CatalogueMode) -eq $Previous) {
        Set-CatalogueMode $Mode
    }
}

function Start-CatalogueRotation {
    param([string]$Requested)

    if ($Requested -and $Requested -cne "daily" -and -not (Get-RotationSeconds $Requested)) {
        Show-WallpaperUsage "rotate"
        exit 2
    }

    $Previous = Get-CatalogueMode
    $Mode, $Id, $RotatedOn, $Duration, $RotatedAt = $Previous -split ' ', 5
    if (-not $Duration) { $Duration = "daily" }
    if ($Mode -ne "rotate" -or ($Requested -and $Requested -ne $Duration)) {
        $RotatedOn = Get-Date -Format "yyyy-MM-dd"
        $RotatedAt = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        $Duration = if ($Requested) { $Requested } else { "daily" }
    }
    $CheckInterval = Get-EffectiveIntervalSeconds
    Invoke-CatalogueRotation $Previous $Id $RotatedOn $Duration $RotatedAt
    Update-WallpaperSchedule $CheckInterval
    Show-CatalogueMode
}

function Show-WallpaperUsage {
    param([string]$Name)

    switch ($Name) {
        "catalogue" {
            Write-Host @'
Usage: bing-wallpaper catalogue [COMMAND]

  list        List saved IDs and titles (the default).
  info ID     Show the saved Bing URL, source page, date, and attribution.
  open [ID]   Open the saved folder or preview a single image.
  path        Print the saved folder's path.
  remove ID   Permanently delete a saved copy. Switch away from it first if selected.
'@
        }
        "rotate" {
            Write-Host @'
Usage: bing-wallpaper rotate [daily | MINUTESm | HOURSh]

Rotate through saved wallpapers in catalogue order. With no interval,
start daily rotation or keep the current rotation setting.

  bing-wallpaper rotate daily   Advance once per local calendar day.
  bing-wallpaper rotate 15m     Advance every 15 minutes.
  bing-wallpaper rotate 2h      Advance every 2 hours.

Timed rotation advances on the first scheduled check after the interval
elapses. Run bing-wallpaper daily to return to Bing's daily wallpaper.
'@
        }
        "save" {
            Write-Host "Usage: bing-wallpaper save"
            Write-Host "Copy the latest downloaded Bing wallpaper and its available details into the catalogue."
        }
        "use" {
            Write-Host "Usage: bing-wallpaper use ID"
            Write-Host "Set a saved image and keep it selected. Find its ID with bing-wallpaper catalogue."
        }
        "daily" {
            Write-Host "Usage: bing-wallpaper daily"
            Write-Host "Switch from saved wallpapers back to Bing's daily wallpaper."
        }
        "uninstall" {
            Write-Host "Usage: bing-wallpaper uninstall"
            Write-Host "Remove the installed command and its scheduler. Downloaded and saved wallpapers are kept."
        }
        "run" {
            Write-Host "Usage: bing-wallpaper [run]"
            Write-Host "Run the updater once using the current wallpaper mode."
        }
    }
}

function Show-Usage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper [command]"
    Write-Host ""
    Write-Host "Commands:"
    Write-Host "  bing-wallpaper"
    Write-Host "      Run the updater normally."
    Write-Host ""
    Write-Host "  bing-wallpaper status"
    Write-Host "      Show whether updates are enabled, the current market, the latest recorded"
    Write-Host "      Bing image date, the current wallpaper path, and the info file path."
    Write-Host ""
    Write-Host "  bing-wallpaper save"
    Write-Host "      Keep a permanent copy of the latest downloaded Bing wallpaper."
    Write-Host ""
    Write-Host "  bing-wallpaper catalogue [list | info ID | path | open [ID] | remove ID]"
    Write-Host "      List saved wallpapers, show their details, preview or remove an image, or find the folder."
    Write-Host ""
    Write-Host "  bing-wallpaper use ID"
    Write-Host "      Set and keep a saved wallpaper."
    Write-Host ""
    Write-Host "  bing-wallpaper rotate [daily | MINUTESm | HOURSh]"
    Write-Host "      Cycle through saved wallpapers, for example every 15m or 2h."
    Write-Host ""
    Write-Host "  bing-wallpaper daily"
    Write-Host "      Return to Bing's daily wallpaper."
    Write-Host ""
    Write-Host "  bing-wallpaper about"
    Write-Host "      Show project, repository, license, and platform information."
    Write-Host ""

    Write-Host "  bing-wallpaper info"
    Write-Host "      Print the current Bing image information note."
    Write-Host ""
    Write-Host "  bing-wallpaper market"
    Write-Host "      Show the current Bing market."
    Write-Host ""
    Write-Host "  bing-wallpaper market list"
    Write-Host "      Show supported Bing markets."
    Write-Host ""
    Write-Host "  bing-wallpaper market MARKET"
    Write-Host "      Change the Bing market, clear the success marker, and request an"
    Write-Host "      immediate updater run."
    Write-Host ""
    Write-Host "  bing-wallpaper market reset"
    Write-Host "      Reset to the default market."
    Write-Host ""
    Write-Host "  bing-wallpaper interval"
    Write-Host "      Show the current automatic check interval."
    Write-Host ""
    Write-Host "  bing-wallpaper interval SECONDS"
    Write-Host "      Change how often the Scheduled Task checks the wallpaper. Minimum: 60 seconds."
    Write-Host ""
    Write-Host "  bing-wallpaper interval reset"
    Write-Host "      Reset the automatic check interval to 600 seconds."
    Write-Host ""
    Write-Host "  bing-wallpaper disable"
    Write-Host "      Pause automatic wallpaper updates without uninstalling."
    Write-Host ""
    Write-Host "  bing-wallpaper enable"
    Write-Host "      Re-enable updates and request an immediate updater run."
    Write-Host ""
    Write-Host "  bing-wallpaper uninstall"
    Write-Host "      Remove the installed command and scheduler and keep your wallpapers."
    Write-Host ""
    Write-Host "Run bing-wallpaper COMMAND --help for command details."
}



function Show-MarketList {
    Write-Host "Supported markets:"
    Write-Host ""

    foreach ($ValidMarket in $ValidMarkets) {
        Write-Host "  $ValidMarket"
    }
}

function Show-MarketUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper market"
    Write-Host "  bing-wallpaper market MARKET"
    Write-Host "  bing-wallpaper market list"
    Write-Host "  bing-wallpaper market reset"
    Write-Host ""
    Write-Host "Show or change the Bing market."
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  bing-wallpaper market"
    Write-Host "  bing-wallpaper market en-GB"
    Write-Host "  bing-wallpaper market en-US"
    Write-Host "  bing-wallpaper market fr-FR"
    Write-Host "  bing-wallpaper market de-DE"
    Write-Host "  bing-wallpaper market reset"
    Write-Host ""
    Write-Host "Market format:"
    Write-Host "  language-REGION"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  en-GB   United Kingdom English"
    Write-Host "  en-US   United States English"
    Write-Host "  fr-FR   France French"
    Write-Host "  de-DE   Germany German"
    Write-Host "  ja-JP   Japan Japanese"
    Write-Host ""
    Write-Host "Changing market clears the last successful update marker and requests an"
    Write-Host "immediate updater run."
}

function Show-AboutUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper about"
    Write-Host ""
    Write-Host "Show project, repository, license, and platform information."
}

function Show-InfoUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper info"
    Write-Host ""
    Write-Host "Print the current Bing image information note."
    Write-Host ""
    Write-Host "The note is stored beside the downloaded wallpaper using this pattern:"
    Write-Host ""
    Write-Host "  bing-YYYYMMDD-info.txt"
    Write-Host ""
    Write-Host "Example:"
    Write-Host ""
    Write-Host "  %USERPROFILE%\Pictures\Bing Wallpaper\bing-20260623-info.txt"
    Write-Host ""
    Write-Host "The note contains the date, market, image file path, title, copyright/credit,"
    Write-Host "and source link from Bing metadata."
}


function Show-StatusUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper status"
    Write-Host ""
    Write-Host "Show the current updater state."
    Write-Host ""
    Write-Host "It reports:"
    Write-Host "  status enabled/disabled"
    Write-Host "  current market"
    Write-Host "  last successful update date"
    Write-Host "  latest recorded Bing image date"
    Write-Host "  current wallpaper path"
    Write-Host "  image info file path"
}

function Show-IntervalUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper interval"
    Write-Host "  bing-wallpaper interval SECONDS"
    Write-Host "  bing-wallpaper interval reset"
    Write-Host ""
    Write-Host "Show or change how often the Windows Scheduled Task checks the wallpaper."
    Write-Host ""
    Write-Host "Default: 600 seconds"
    Write-Host "Minimum: 60 seconds"
    Write-Host "Timed catalogue rotation temporarily checks every 60 seconds."
}

function Show-EnableUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper enable"
    Write-Host ""
    Write-Host "Re-enable automatic wallpaper updates."
    Write-Host ""
    Write-Host "This removes the disabled marker and triggers an immediate scheduler run."
    Write-Host ""
    Write-Host "On Windows, this starts the Scheduled Task."
    Write-Host ""
    Write-Host "Use this after:"
    Write-Host ""
    Write-Host "  bing-wallpaper disable"
}

function Show-DisableUsage {
    Write-Host "Usage:"
    Write-Host "  bing-wallpaper disable"
    Write-Host ""
    Write-Host "Pause automatic wallpaper updates without uninstalling."
    Write-Host ""
    Write-Host "When disabled:"
    Write-Host "  scheduled runs exit immediately"
    Write-Host "  the current wallpaper is left unchanged"
    Write-Host "  the Scheduled Task remains installed"
    Write-Host ""
    Write-Host "Re-enable with:"
    Write-Host ""
    Write-Host "  bing-wallpaper enable"
}

$HelpArguments = @("-h", "-help", "--help", "help")
# With -File, PowerShell can bind dashed help flags as remaining arguments.
if ($RemainingArguments.Count -eq 1 -and $HelpArguments -contains $RemainingArguments[0]) {
    if (-not $PSBoundParameters.ContainsKey("Command")) {
        $Command = $RemainingArguments[0]
        $RemainingArguments = @()
    }
    elseif (-not $Argument) {
        $Argument = $RemainingArguments[0]
        $RemainingArguments = @()
    }
}
$Command = $Command.ToLowerInvariant()
if ($Command -in @("catalogue", "save", "use", "rotate", "daily", "uninstall", "run")) {
    if (($HelpArguments -contains $Argument) -or
        ($Command -eq "catalogue" -and $RemainingArguments.Count -eq 1 -and
         $HelpArguments -contains $RemainingArguments[0])) {
        Show-WallpaperUsage $Command
        exit 0
    }
}

if ($Command -in @("save", "use", "rotate", "daily")) {
    if ($RemainingArguments.Count -gt 0 -or ($Command -eq "use" -and -not $Argument) -or
        ($Command -in @("save", "daily") -and $Argument)) {
        Show-WallpaperUsage $Command
        exit 2
    }
}

switch ($Command) {
    "uninstall" {
        if ($Argument -or $RemainingArguments.Count -gt 0) {
            Show-WallpaperUsage "uninstall"
            exit 2
        }
        $Uninstaller = Join-Path $env:USERPROFILE ".bing-wallpaper\bin\uninstall.ps1"
        if (-not (Test-Path -LiteralPath $Uninstaller -PathType Leaf)) {
            throw "Uninstaller missing. Run windows/uninstall.ps1 from the source folder."
        }
        & $Uninstaller
        exit 0
    }

    "save" {
        Save-CatalogueWallpaper
        exit 0
    }

    "catalogue" {
        Invoke-CatalogueCommand $Argument $RemainingArguments
        exit 0
    }

    "use" {
        $CheckInterval = Get-EffectiveIntervalSeconds
        Set-SavedWallpaper $Argument
        Set-CatalogueMode "pinned $Argument"
        Update-WallpaperSchedule $CheckInterval
        Write-Host "Using saved wallpaper $Argument"
        exit 0
    }

    "rotate" {
        Start-CatalogueRotation $Argument
        exit 0
    }

    "daily" {
        $CheckInterval = Get-EffectiveIntervalSeconds
        Set-CatalogueMode "daily"
        Update-WallpaperSchedule $CheckInterval
    }

    "enable" {
        if ($HelpArguments -contains $Argument) {
            Show-EnableUsage
            exit 0
        }

        Remove-Item -LiteralPath $DisabledFile -Force -ErrorAction SilentlyContinue
        Write-Host "Bing wallpaper updates enabled."
        Write-Host "Triggering a Scheduled Task run now."

        $Task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue

        if ($Task) {
            Start-ScheduledTask -TaskName $TaskName
            Write-Host "Scheduled Task triggered."
            exit 0
        }

        Write-Host "Scheduled Task is not currently registered. Running updater directly instead."

        $ScriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        & $ScriptPath
        exit $LASTEXITCODE
    }

    "disable" {
        if ($HelpArguments -contains $Argument) {
            Show-DisableUsage
            exit 0
        }

        (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") | Set-Content -LiteralPath $DisabledFile -Encoding UTF8
        Write-Host "Bing wallpaper updates disabled."
        Write-Host "Current wallpaper has not been changed."
        Write-Host "Run this to re-enable:"
        Write-Host "  bing-wallpaper enable"
        exit 0
    }

    "market" {
        if ($HelpArguments -contains $Argument) {
            Show-MarketUsage
            exit 0
        }

        if ([string]::IsNullOrWhiteSpace($Argument)) {
            Write-Host "Current market: $Market"
            Write-Host ""
            Write-Host "Change market with:"
            Write-Host "  bing-wallpaper market en-US"
            Write-Host "  bing-wallpaper market en-GB"
            Write-Host ""
            Write-Host "Reset to default with:"
            Write-Host "  bing-wallpaper market list"
            Write-Host "  bing-wallpaper market reset"
            exit 0
        }

        if ($Argument -eq "list") {
            Show-MarketList
            exit 0
        }

        if ($Argument -eq "reset") {
            Remove-Item -LiteralPath $MarketFile -Force -ErrorAction SilentlyContinue
            $Market = $DefaultMarket
            Write-Host "Market reset to default: $Market"
        }
        elseif ($ValidMarkets -notcontains $Argument) {
            Write-Host "Invalid or unsupported market: $Argument"
            Write-Host ""
            Show-MarketList
            exit 2
        }
        else {
            $Argument | Set-Content -LiteralPath $MarketFile -Encoding UTF8
            $Market = $Argument
            Write-Host "Market set to: $Market"
        }

        Remove-Item -LiteralPath $SuccessFile -Force -ErrorAction SilentlyContinue
        Write-Host "Cleared last successful update marker so the new market can update immediately."
        Write-Host "Triggering an updater run now."

        $Task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue

        if ($Task) {
            Start-ScheduledTask -TaskName $TaskName
            Write-Host "Scheduled Task triggered."
            exit 0
        }

        Write-Host "Scheduled Task is not currently registered. Running updater directly instead."

        $ScriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
        & $ScriptPath
        exit $LASTEXITCODE
    }

    "interval" {
        if ($Argument -eq "effective" -and $RemainingArguments.Count -eq 0) {
            Get-EffectiveIntervalSeconds
            exit 0
        }

        if ($HelpArguments -contains $Argument) {
            Show-IntervalUsage
            exit 0
        }

        if ([string]::IsNullOrWhiteSpace($Argument)) {
            Write-Host "Current interval: $(Get-IntervalSeconds) seconds"
            Write-Host "Effective check interval: $(Get-EffectiveIntervalSeconds) seconds"
            Write-Host ""
            Write-Host "Change interval with:"
            Write-Host "  bing-wallpaper interval 120"
            Write-Host ""
            Write-Host "Reset to default with:"
            Write-Host "  bing-wallpaper interval reset"
            exit 0
        }

        if ($Argument -eq "reset") {
            Remove-Item -LiteralPath $IntervalFile -Force -ErrorAction SilentlyContinue
            Write-Host "Interval reset to default: $DefaultIntervalSeconds seconds"
            Update-ScheduledTaskInterval
            exit 0
        }

        if ($Argument -notmatch '^\d+$') {
            Write-Host "Invalid interval: $Argument"
            Write-Host ""
            Show-IntervalUsage
            exit 2
        }

        $RequestedInterval = [int]$Argument

        if ($RequestedInterval -lt $MinimumIntervalSeconds) {
            Write-Host "Invalid interval: $RequestedInterval"
            Write-Host "Minimum interval is $MinimumIntervalSeconds seconds."
            exit 2
        }

        $RequestedInterval | Set-Content -LiteralPath $IntervalFile -Encoding UTF8
        Write-Host "Interval set to: $RequestedInterval seconds"
        Update-ScheduledTaskInterval
        exit 0
    }

    "about" {
        if ($HelpArguments -contains $Argument) {
            Show-AboutUsage
            exit 0
        }

        Write-Host "bing-wallpaper"
        Write-Host "Repository: $ProjectRepo"
        Write-Host "License: MIT"
        Write-Host "Platform: Windows"
        exit 0
    }

    "info" {
        if ($HelpArguments -contains $Argument) {
            Show-InfoUsage
            exit 0
        }

        $InfoFile = Get-CurrentInfoFile

        if (-not $InfoFile -and (Test-Path -LiteralPath $JsonFile)) {
            try {
                $data = Get-Content -LiteralPath $JsonFile -Raw | ConvertFrom-Json
                $infoEndDate = $data.images[0].enddate
                $infoImage = ""

                $uhdCandidate = Join-Path $WallpaperDir "bing-$infoEndDate-UHD.jpg"
                $standardCandidate = Join-Path $WallpaperDir "bing-$infoEndDate.jpg"

                if (Test-Path -LiteralPath $uhdCandidate) {
                    $infoImage = [System.IO.Path]::GetFullPath($uhdCandidate)
                }
                elseif (Test-Path -LiteralPath $standardCandidate) {
                    $infoImage = [System.IO.Path]::GetFullPath($standardCandidate)
                }

                $InfoFile = Write-InfoFile -JsonPath $JsonFile -EndDate $infoEndDate -ImagePath $infoImage
            }
            catch {
            }
        }

        if ($InfoFile -and (Test-Path -LiteralPath $InfoFile)) {
            Get-Content -LiteralPath $InfoFile
            exit 0
        }

        Write-Host "No Bing wallpaper info file found yet."
        exit 1
    }

    "status" {
        if ($HelpArguments -contains $Argument) {
            Show-StatusUsage
            exit 0
        }

        if (Test-Path -LiteralPath $DisabledFile) {
            Write-Host "Status: disabled"
            Write-Host "Disabled marker: $DisabledFile"
            Write-Host "Disabled since: $((Get-Content -LiteralPath $DisabledFile -Raw).Trim())"
            Write-Host ""
            Write-Host "Run this to re-enable:"
            Write-Host "  bing-wallpaper enable"
        }
        else {
            Write-Host "Status: enabled"
            Write-Host "Updates are allowed."
        }

        Show-CatalogueMode
        Write-Host "Current market: $Market"

        if (Test-Path -LiteralPath $SuccessFile) {
            Write-Host "Last successful update: $((Get-Content -LiteralPath $SuccessFile -Raw).Trim())"
        }
        else {
            Write-Host "Last successful update: none recorded"
        }

        if (Test-Path -LiteralPath $JsonFile) {
            try {
                $existingJson = Get-Content -LiteralPath $JsonFile -Raw | ConvertFrom-Json
                $endDate = $existingJson.images[0].enddate
                if ($endDate) {
                    Write-Host "Latest recorded Bing image date: $endDate"
                }
            }
            catch {
            }
        }

        $current = Get-CurrentWallpaper
        if ($current) {
            Write-Host "Current wallpaper: $current"
        }

        $InfoFile = Get-CurrentInfoFile
        if ($InfoFile) {
            Write-Host "Info file: $InfoFile"
        }

        exit 0
    }

    "run" {
    }

    "" {
    }

    "-h" {
        Show-Usage
        exit 0
    }

    "--help" {
        Show-Usage
        exit 0
    }

    "-help" {
        Show-Usage
        exit 0
    }

    "help" {
        Show-Usage
        exit 0
    }

    default {
        Write-Host "Unknown command: $Command"
        Write-Host ""
        Show-Usage
        exit 2
    }
}

if (Test-Path -LiteralPath $DisabledFile) {
    Write-Host "Bing wallpaper updates are disabled. Leaving wallpaper unchanged."
    Write-Host "Run this to re-enable:"
    Write-Host "  bing-wallpaper enable"
    exit 0
}

$CatalogueMode = Get-CatalogueMode
$Mode, $Id, $RotatedOn, $Duration, $RotatedAt = $CatalogueMode -split ' ', 5
switch ($Mode) {
    "pinned" {
        Set-SavedWallpaper $Id
        exit 0
    }
    "rotate" {
        if (-not $Duration) { $Duration = "daily" }
        Invoke-CatalogueRotation $CatalogueMode $Id $RotatedOn $Duration $RotatedAt
        exit 0
    }
    "daily" {}
    default { throw "Invalid wallpaper mode. Run bing-wallpaper daily to reset it." }
}

$Today = Get-Date -Format "yyyy-MM-dd"
$LastSuccess = ""

if (Test-Path -LiteralPath $SuccessFile) {
    $LastSuccess = (Get-Content -LiteralPath $SuccessFile -Raw).Trim()
}

$ExpectedImage = ""

if (Test-Path -LiteralPath $JsonFile) {
    try {
        $existingJson = Get-Content -LiteralPath $JsonFile -Raw | ConvertFrom-Json
        $expectedEndDate = $existingJson.images[0].enddate

        if ($expectedEndDate) {
            $uhdCandidate = Join-Path $WallpaperDir "bing-$expectedEndDate-UHD.jpg"
            $standardCandidate = Join-Path $WallpaperDir "bing-$expectedEndDate.jpg"

            if (Test-Path -LiteralPath $uhdCandidate) {
                $ExpectedImage = [System.IO.Path]::GetFullPath($uhdCandidate)
            }
            elseif (Test-Path -LiteralPath $standardCandidate) {
                $ExpectedImage = [System.IO.Path]::GetFullPath($standardCandidate)
            }
        }
    }
    catch {
    }
}

if (($LastSuccess -eq $Today) -and $ExpectedImage) {
    $CurrentWallpaper = Get-CurrentWallpaper

    if (Test-SamePath $CurrentWallpaper $ExpectedImage) {
        Write-InfoFile -JsonPath $JsonFile -EndDate $expectedEndDate -ImagePath $ExpectedImage | Out-Null
        Write-Host "Wallpaper already successfully updated today ($Today). Local image exists and is currently set: $ExpectedImage. Leaving as-is."
        exit 0
    }

    if ((Get-CatalogueMode) -ne "daily" -or (Test-Path -LiteralPath $DisabledFile)) { exit 0 }

    Write-Host "Today's Bing wallpaper exists, but the desktop is not using it. Restoring wallpaper."
    Write-Host "Expected: $ExpectedImage"
    Write-Host "Current:  $CurrentWallpaper"

    if (-not (Set-BingWallpaper -ImagePath $ExpectedImage)) {
        Write-Host "Could not restore Bing wallpaper. Not marking this run as successful."
        exit 1
    }

    $Today | Set-Content -LiteralPath $SuccessFile -Encoding UTF8
    Write-InfoFile -JsonPath $JsonFile -EndDate $expectedEndDate -ImagePath $ExpectedImage | Out-Null
    Write-Host "Restored wallpaper to $ExpectedImage"
    exit 0
}

if ($LastSuccess -eq $Today) {
    Write-Host "Today was marked successful, but the local Bing wallpaper file is missing. Re-downloading."
}

$TmpJson = Join-Path $WallpaperDir ".latest.$PID.json"
$TmpImage = Join-Path $WallpaperDir ".bing.$PID.jpg"

try {
    $ApiUrl = "https://www.bing.com/HPImageArchive.aspx?format=js&uhd=1&idx=0&n=1&mkt=$Market"

    $JsonResponse = Invoke-WebRequest -Uri $ApiUrl -UseBasicParsing -TimeoutSec 60
    $JsonText = $JsonResponse.Content
    $BingData = $JsonText | ConvertFrom-Json

    $Image = $BingData.images[0]
    $UrlBase = $Image.urlbase
    $EndDate = $Image.enddate

    $UhdUrl = "https://www.bing.com${UrlBase}_UHD.jpg"
    $ImageFile = Join-Path $WallpaperDir "bing-$EndDate-UHD.jpg"

    try {
        Invoke-WebRequest -Uri $UhdUrl -UseBasicParsing -TimeoutSec 120 -OutFile $TmpImage
    }
    catch {
        Remove-Item -LiteralPath $TmpImage -Force -ErrorAction SilentlyContinue

        $StandardUrl = "https://www.bing.com$($Image.url)"
        $ImageFile = Join-Path $WallpaperDir "bing-$EndDate.jpg"

        Invoke-WebRequest -Uri $StandardUrl -UseBasicParsing -TimeoutSec 120 -OutFile $TmpImage
    }

    if (-not (Test-ValidImage -Path $TmpImage)) {
        Write-Host "Downloaded file was not a valid image. Leaving wallpaper unchanged."
        exit 1
    }

    $JsonText | Set-Content -LiteralPath $TmpJson -Encoding UTF8

    Move-Item -LiteralPath $TmpJson -Destination $JsonFile -Force
    Move-Item -LiteralPath $TmpImage -Destination $ImageFile -Force

    if ((Get-CatalogueMode) -ne "daily" -or (Test-Path -LiteralPath $DisabledFile)) { exit 0 }

    $ImageFile = [System.IO.Path]::GetFullPath($ImageFile)

    if (-not (Set-BingWallpaper -ImagePath $ImageFile)) {
        Write-Host "Wallpaper was downloaded, but Windows did not confirm it was set."
        Write-Host "Not marking today as successful so Task Scheduler can retry later."
        exit 1
    }

    $Today | Set-Content -LiteralPath $SuccessFile -Encoding UTF8
    $InfoFile = Write-InfoFile -JsonPath $JsonFile -EndDate $EndDate -ImagePath $ImageFile

    Get-ChildItem -LiteralPath $WallpaperDir -Filter "bing-*.jpg" -ErrorAction SilentlyContinue |
        Where-Object { -not (Test-SamePath $_.FullName $ImageFile) } |
        Remove-Item -Force -ErrorAction SilentlyContinue

    $CurrentInfoName = "bing-$EndDate-info.txt"
    Get-ChildItem -LiteralPath $WallpaperDir -Filter "bing-*-info.txt" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne $CurrentInfoName } |
        Remove-Item -Force -ErrorAction SilentlyContinue

    Write-Host "Set wallpaper to $ImageFile"
    Write-Host "Marked $Today as successfully updated."
    Write-Host "Old Bing wallpapers cleaned up."
}
finally {
    Remove-Item -LiteralPath $TmpJson -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $TmpImage -Force -ErrorAction SilentlyContinue
}
