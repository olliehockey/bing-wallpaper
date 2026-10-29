# Windows

Windows support lives in this folder.

The Windows version uses:

- PowerShell for the updater
- Windows Task Scheduler for automatic runs
- the user's Pictures folder for downloaded wallpapers
- a small `bing-wallpaper.cmd` launcher for the short command

## Install

Open PowerShell from the repository root, then run:

    cd windows
    powershell -ExecutionPolicy Bypass -File .\install.ps1

Windows blocks unsigned scripts by default, so plain `.\install.ps1` usually fails with "running scripts is disabled on this system". The command above allows it for this one run only.

No administrator rights are needed.

The installer copies the updater to:

    %LOCALAPPDATA%\Programs\bing-wallpaper

It also creates a scheduled task named:

    Bing Wallpaper

## Commands

After installing, open a new terminal if needed, then run:

    bing-wallpaper status
    bing-wallpaper market
    bing-wallpaper info
    bing-wallpaper disable
    bing-wallpaper enable
    bing-wallpaper

## Behaviour

When enabled, the Windows version keeps Bing as the managed wallpaper.

If today's image has not been set successfully, it keeps trying.

If the wallpaper image is deleted, it downloads it again.

If the desktop wallpaper is changed, it restores the Bing wallpaper.

If updates are disabled, scheduled runs exit immediately and leave the wallpaper unchanged.

## Uninstall

From the repository root:

    cd windows
    powershell -ExecutionPolicy Bypass -File .\uninstall.ps1

The uninstaller removes the scheduled task and installed command files.

Downloaded wallpaper images are left in the user's Pictures folder.

## Image information note

The updater writes a human-readable note for the current Bing image beside the downloaded wallpaper.

The note uses this naming pattern:

    bing-YYYYMMDD-info.txt

For example:

    bing-20260622-info.txt

Read it with:

    bing-wallpaper info

## Market selection

The updater supports changing the Bing market.

Show the current market:

    bing-wallpaper market

List supported markets:

    bing-wallpaper market list

Change market:

    bing-wallpaper market en-US
    bing-wallpaper market en-GB

Reset to the default market:

    bing-wallpaper market reset

Changing market clears the last successful update marker and immediately requests a new updater run.

## Help

Show general help:

    bing-wallpaper --help

Show status help:

    bing-wallpaper status --help

Show market help:

    bing-wallpaper market --help

Show image info help:

    bing-wallpaper info --help

Show enable/disable help:

    bing-wallpaper enable --help
    bing-wallpaper disable --help

Invalid markets are rejected. Use:

    bing-wallpaper market list

to see supported values.

### Change the automatic check interval

Run:

    bing-wallpaper interval
    bing-wallpaper interval 120
    bing-wallpaper interval reset

The default interval is 600 seconds. The minimum supported interval is 60 seconds. A shorter interval can help if Windows occasionally restores an old wallpaper after display or monitor changes.
