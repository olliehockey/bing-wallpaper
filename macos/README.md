# macOS

macOS support lives in this folder.

## Install

From the repository root:

    cd macos
    ./install.sh

The installer creates the user-facing command:

    ~/.local/bin/bing-wallpaper

The installed scripts are in `~/.bing-wallpaper/bin` and logs are in
`~/.bing-wallpaper/logs`. Automatic runs are handled by launchd.

## Commands

After installing:

    bing-wallpaper status
    bing-wallpaper market
    bing-wallpaper info
    bing-wallpaper disable
    bing-wallpaper enable
    bing-wallpaper

## Behaviour

When enabled, the macOS version keeps Bing as the managed wallpaper.

If today's image has not been set successfully, it keeps trying.

If the wallpaper image is deleted, it downloads it again.

If the desktop wallpaper is changed, it restores the Bing wallpaper.

If updates are disabled, scheduled runs exit immediately and leave the wallpaper unchanged.

## Uninstall

    bing-wallpaper uninstall

This removes the installed scripts and schedule. Downloaded images and saved
wallpapers remain in Pictures.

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

The default interval is 600 seconds. The minimum supported interval is 60 seconds. A shorter interval can help if macOS occasionally restores an old wallpaper after display, Space, or AirPlay changes.
