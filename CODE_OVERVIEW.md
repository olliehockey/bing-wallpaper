# Code overview

This document describes how `bing-wallpaper` is organised and how the updater works.

## Repository layout

    macos/
      macOS installer, uninstaller, LaunchAgent template, and updater script

    linux/
      Linux installer, uninstaller, systemd unit templates, and updater script

    windows/
      Windows installer, uninstaller, command launcher, and updater script

    README.md
      User-facing project documentation

    ATTRIBUTION.md
      Attribution and disclaimer notes

## Platform selection

Installation is explicit by platform.

The root shell installer and uninstaller detect macOS or Linux and delegate to the corresponding native script. Windows uses the separate PowerShell installer. The native installers put the updater, shared helper and uninstaller in `~/.bing-wallpaper/bin`, and link a small launcher into `~/.local/bin`. The recommended Git checkout is `~/.bing-wallpaper/source`. They copy the uninstaller alongside the CLI, and the built-in uninstall command executes it. Uninstall preserves the data directory. The shared catalogue module also owns the command reference, argument validation, and numbered catalogue selection.

macOS installation is done from:

    macos/install.sh

Linux installation is done from:

    linux/install.sh

Windows installation is done from:

    windows/install.ps1

## Shared behaviour

All platform implementations follow the same overall workflow.

On each normal run:

1. Check whether updates are disabled.
2. If disabled, exit without changing the wallpaper.
3. Check whether today's image was already successfully set.
4. If today's image is already set as the current wallpaper, exit.
5. If today's image exists but the desktop wallpaper is different, restore it.
6. If today's image is missing, download it again.
7. If today's image has not succeeded yet, download and set it.
8. Record success only after the wallpaper setter verifies the change.

## Managed wallpaper behaviour

When enabled, the updater treats Bing as the managed wallpaper.

That means the updater does not merely download once per day. It also checks that the expected Bing image still exists and is still the active desktop wallpaper.

If the user changes the wallpaper while updates are enabled, the next updater run restores the Bing wallpaper.

If the user deletes the local image file, the next updater run downloads it again.

To temporarily use another wallpaper without automatic restoration, run:

    bing-wallpaper disable

## macOS implementation

The macOS updater is:

    macos/scripts/bing-wallpaper-macos

It is written as a zsh script.

The macOS installer copies the updater to:

    ~/.bing-wallpaper/bin/bing-wallpaper-macos

and creates the user-facing launcher link:

    ~/.local/bin/bing-wallpaper

Automatic runs are handled by launchd through:

    ~/Library/LaunchAgents/com.bing-wallpaper-macos.agent.plist

The LaunchAgent template lives at:

    macos/LaunchAgents/com.bing-wallpaper-macos.agent.plist.template

The script uses Bing's image metadata endpoint, downloads the image, validates it with `sips`, and sets the wallpaper using `desktoppr` when available, with an AppleScript fallback.

## Linux implementation

The Linux updater is:

    linux/scripts/bing-wallpaper-linux

It is written as a bash script and needs only `curl`, `python3` (for JSON and URI handling) and systemd, all present on a default Fedora install.

The Linux installer copies it to:

    ~/.bing-wallpaper/bin/bing-wallpaper-linux

and creates the user-facing command:

    ~/.local/bin/bing-wallpaper

Automatic runs are handled by a systemd user service and timer:

    ~/.config/systemd/user/bing-wallpaper.service
    ~/.config/systemd/user/bing-wallpaper.timer

The templates live in `linux/systemd/`. The service is pulled in by `graphical-session.target` so it runs at login on GNOME and KDE Plasma. The timer runs it 30 seconds after the timer starts, just after midnight (catching up after sleep), and every check interval after the previous run finished.

The desktop is detected from `XDG_CURRENT_DESKTOP`, falling back to looking for the user's desktop shell process, because systemd user services do not always inherit that variable. The wallpaper is set and verified with:

- GNOME / Budgie: `gsettings` (`picture-uri` and `picture-uri-dark`)
- KDE Plasma: `plasma-apply-wallpaperimage`, verified through the Plasma scripting API over D-Bus (`busctl`), falling back to reading `plasma-org.kde.plasma.desktop-appletsrc`
- Cinnamon and MATE: `gsettings`
- Xfce: `xfconf-query`, for every monitor and workspace

Downloaded images are validated by checking their JPEG/PNG signature and size.

Success is recorded only when Bing's `startdate` for the image is today. Just after midnight Bing may still return yesterday's image; the updater keeps it set, leaves the day unmarked, and fetches the metadata again on the next run until today's image appears.

If no supported desktop session is running, the updater exits with code 75, which the service treats as success so the unit is not marked failed; the timer retries later.

## Windows implementation

The Windows updater is:

    windows/scripts/bing-wallpaper-windows.ps1

It is written in PowerShell.

The Windows installer copies it to:

    %LOCALAPPDATA%\Programs\bing-wallpaper

It also creates a command launcher:

    bing-wallpaper.cmd

Automatic runs are handled by Windows Task Scheduler with a task called:

    Bing Wallpaper

The script uses Bing's image metadata endpoint, downloads the image, validates it with .NET image handling, and sets the wallpaper using the Windows registry plus `SystemParametersInfo`.

## Enable and disable behaviour

The updater can be paused without uninstalling the scheduler.

Disable:

    bing-wallpaper disable

This creates a `.disabled` marker file in the wallpaper folder.

Enable:

    bing-wallpaper enable

This removes the marker file and immediately requests a scheduler run.

On macOS, enable requests a LaunchAgent kickstart.

On Linux, enable starts the systemd user service.

On Windows, enable starts the Scheduled Task.

If the scheduler entry is not available, the updater falls back to running directly.

## Local state

The updater stores state in the user's wallpaper folder.

On macOS:

    ~/Pictures/Bing Wallpaper

On Linux:

    ~/Pictures/Bing-Wallpaper
    (or the localised folder from `xdg-user-dir PICTURES`)

The Linux folder has no space in its name because a space in the wallpaper path can make GNOME draw its plain background colour instead of the image. An older `Bing Wallpaper` folder is moved automatically.

On Windows:

    %USERPROFILE%\Pictures\Bing Wallpaper

Important files:

    latest.json
      latest Bing metadata response

    .last-success-date
      date of the last confirmed successful wallpaper update

    .disabled
      marker file used to pause updates

## Cleanup behaviour

The project is designed to keep the current Bing wallpaper, not build a long-term archive.

After a successful update, old `bing-*.jpg` files and old info notes are removed from the wallpaper folder.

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

Invalid markets are rejected. Use:

    bing-wallpaper market list

to see supported values.

## Saved wallpaper catalogue (macOS and Linux)

`common/catalogue.sh` is shared by the two shell implementations and installed
beside the platform updater as `bing-wallpaper-catalogue.sh`. It keeps image
files in `saved/`, notes in `saved/.info/` and a small atomic mode record in
`.wallpaper-catalogue-v1`. A platform-specific advisory lock serialises automatic runs
and catalogue mutations. The existing wallpaper setters and scheduler reload
functions are reused; fixed/rotation runs bypass the daily download/cleanup
path. Timed rotation temporarily uses a 60-second scheduler check. Windows
is unchanged.

Run the simulated native CLI integration tests on macOS or Linux with:

    bash tests/test-catalogue.sh

These tests select the native CLI and use temporary data and mocked desktop/network commands; they do not
replace a real macOS or Linux desktop test.
