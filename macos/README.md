# macOS

macOS support lives in this folder.

## Install

From the repository root:

    cd macos
    ./install.sh

The installer stores program files in `~/.bing-wallpaper/bin` and creates:

    ~/.bing-wallpaper/bin/bing-wallpaper-macos
    ~/.local/bin/bing-wallpaper  (launcher link)

Automatic runs are handled by launchd.

## Commands

After installing:

    bing-wallpaper status
    bing-wallpaper market
    bing-wallpaper info
    bing-wallpaper disable
    bing-wallpaper enable
    bing-wallpaper

## Saved wallpaper catalogue

The catalogue stores permanent copies of managed Bing images and their image
information notes under `saved/` in the existing wallpaper directory. Saving
the same image twice returns its existing ID. IDs are content hashes; use the
short ID shown by `catalogue` (a longer unique prefix also works).

| Command | Action |
| --- | --- |
| `bing-wallpaper save` | Save the currently displayed managed Bing image, without changing mode. |
| `bing-wallpaper catalogue` | List saved image IDs and titles; `*` marks the managed selection. |
| `bing-wallpaper catalogue open` | Open the saved image folder in the file manager. |
| `bing-wallpaper catalogue open ID` | Open an image in the default viewer (`preview ID` also works). |
| `bing-wallpaper catalogue info ID` | Show saved date, title, copyright and source if available. |
| `bing-wallpaper catalogue path` | Print the absolute saved folder path. |
| `bing-wallpaper catalogue remove ID` | Remove a saved copy and note. The selected/current image is protected. |
| `bing-wallpaper use ID` | Set a saved image and keep it selected. |
| `bing-wallpaper rotate daily` | Change saved image once per local calendar day. |
| `bing-wallpaper rotate 15m` | Rotate every 15 minutes (positive whole minutes/hours, up to 365 days). |
| `bing-wallpaper rotate 2h --shuffle` | Rotate every two hours, choosing a random image other than the current one when possible. |
| `bing-wallpaper rotate shuffle` | Change to random selection without changing an existing rotation interval. |
| `bing-wallpaper rotate sequential` | Switch to stable ID order without changing an existing rotation interval. |
| `bing-wallpaper next` | Advance immediately in rotation mode and restart the timer. |
| `bing-wallpaper daily` | Return to the daily Bing updater without deleting saved images. |
| `bing-wallpaper status` | Report the managed mode, selection, rotation and effective check interval. |

`rotate` without arguments starts daily sequential rotation. When entering
rotation from a fixed selection, the selected image stays until the first
rotation is due. Sequential rotation wraps at the end. Shuffle avoids an
immediate repeat with two or more images, but is not a shuffle bag; other
images may repeat before every image has been shown.

Timed rotation checks once per minute through the existing scheduler, so
changes happen on the first scheduler run after the interval expires. If the
computer is asleep or off when a rotation is due, it advances once on the next
available run rather than rapidly replaying missed images. Daily rotation
advances on the next local calendar day. `interval` retains the normal daily
check preference; `interval effective` prints the actual check in seconds.

`disable` pauses automatic changes in all modes; `enable` resumes them.
Manual `use`, `rotate` and `next` can still set an image while paused. `daily`
selects daily mode but waits until updates are enabled if paused. Market changes
are remembered and applied when returning to daily mode. `info` reads the
metadata for the currently displayed saved wallpaper instead of today's Bing
image. If original metadata was unavailable when saving, the note says so.

The catalogue and mode survive reinstalling. Uninstalling always preserves
wallpapers, saved metadata and settings. Older files in the saved
folder with non-catalogue names are left untouched and not indexed automatically.

## Behaviour

When enabled, the macOS version keeps Bing as the managed wallpaper.

If today's image has not been set successfully, it keeps trying.

If the wallpaper image is deleted, it downloads it again.

If the desktop wallpaper is changed, it restores the Bing wallpaper.

If updates are disabled, scheduled runs exit immediately and leave the wallpaper unchanged.

## Uninstall

From any terminal location:

    bing-wallpaper uninstall

This removes the installed command and background scheduler, keeping all
wallpapers, settings and the source checkout. The standalone `./uninstall.sh` in this directory
also works if the command is missing.

## Interactive catalogue and help

    bing-wallpaper use
    bing-wallpaper catalogue preview
    bing-wallpaper catalogue info
    bing-wallpaper catalogue remove
    bing-wallpaper rotate --help
    bing-wallpaper help catalogue

The first four commands let you choose a saved wallpaper by number in an
interactive terminal. Interactive removal asks for confirmation. Explicit IDs
still work for scripting; an explicit removal ID deletes without prompting.
`catalogue open` without an ID opens the whole saved folder as before.
Every command supports `--help` and `-h`.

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
