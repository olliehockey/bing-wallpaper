# Linux

Linux support lives in this folder. It is built for Fedora, and works on other systemd-based distributions too.

The Linux version uses:

- a bash script for the updater
- a systemd user service and timer for automatic runs (no root needed)
- the user's Pictures folder for downloaded wallpapers

## Supported desktops

- GNOME (Fedora Workstation), including light and dark mode wallpapers
- KDE Plasma (Fedora KDE), on every monitor
- Cinnamon
- MATE
- Xfce, on every monitor and workspace

The desktop is detected automatically. If detection fails, set it explicitly:

    BING_WALLPAPER_DESKTOP=gnome bing-wallpaper

## Requirements

`curl`, `python3` and `systemd` — all installed by default on Fedora. If one is missing:

    sudo dnf install curl python3

## Install

From the repository root, as your normal user (not with sudo):

    cd linux
    ./install.sh

To choose a different Bing market at install time:

    BING_MARKET=en-US ./install.sh

The installer creates:

    ~/.bing-wallpaper/bin/bing-wallpaper-linux
    ~/.bing-wallpaper/bin/uninstall.sh
    ~/.local/bin/bing-wallpaper
    ~/.config/systemd/user/bing-wallpaper.service
    ~/.config/systemd/user/bing-wallpaper.timer

Automatic runs happen when you log in, just after midnight, and every 10 minutes by default.

Wallpapers are saved in:

    ~/Pictures/Bing-Wallpaper

(or the localised Pictures folder reported by `xdg-user-dir PICTURES`).

The Linux folder name has no space, unlike macOS and Windows. With a space in the path, GNOME can fail to show the image and draw a plain background colour instead (seen with extra virtual monitors). A `Bing Wallpaper` folder from an earlier version is moved automatically.

## Commands

After installing:

    bing-wallpaper status
    bing-wallpaper market
    bing-wallpaper info
    bing-wallpaper logs
    bing-wallpaper disable
    bing-wallpaper enable
    bing-wallpaper

`bing-wallpaper logs` shows recent output from the systemd service. The same output is available with:

    journalctl --user -u bing-wallpaper.service

## Behaviour

When enabled, the Linux version keeps Bing as the managed wallpaper.

If today's image has not been set successfully, it keeps trying.

If the wallpaper image is deleted, it downloads it again.

If the desktop wallpaper is changed, it restores the Bing wallpaper.

If updates are disabled, scheduled runs exit immediately and leave the wallpaper unchanged.

Just after midnight Bing can still be serving yesterday's image. The updater keeps that image set but does not count the day as done until Bing publishes today's image, so the new picture appears as soon as it is available.

If no supported desktop session is running yet (for example straight after boot, before login), the run exits quietly and the timer tries again later.

## Uninstall

    bing-wallpaper uninstall

This removes the installed scripts and schedule. Downloaded images and saved
wallpapers remain in Pictures.

## Image information note

The updater writes a human-readable note for the current Bing image beside the downloaded wallpaper.

The note uses this naming pattern:

    bing-YYYYMMDD-info.txt

Read it with:

    bing-wallpaper info

## Market selection

Show the current market:

    bing-wallpaper market

List supported markets:

    bing-wallpaper market list

Change market:

    bing-wallpaper market en-US

Reset to the default market:

    bing-wallpaper market reset

Changing market clears the last successful update marker and immediately requests a new updater run.

## Change the automatic check interval

    bing-wallpaper interval
    bing-wallpaper interval 120
    bing-wallpaper interval reset

The default interval is 600 seconds. The minimum supported interval is 60 seconds.

## Help

    bing-wallpaper --help
    bing-wallpaper status --help
    bing-wallpaper market --help
    bing-wallpaper info --help
    bing-wallpaper logs --help
    bing-wallpaper enable --help
    bing-wallpaper disable --help
