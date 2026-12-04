# bing-wallpaper

Cross-platform Bing wallpaper updater for macOS, Linux (Fedora) and Windows.

The project downloads Bing's daily image of the day, saves it locally, and sets it as the desktop wallpaper.

When enabled, it behaves like a small wallpaper manager: it retries until today's image has been set successfully, restores the wallpaper if it is changed, and re-downloads the image if the local file is deleted.

## Supported platforms

- macOS
- Linux (built for Fedora: GNOME, KDE Plasma, Cinnamon, MATE, Xfce)
- Windows

The macOS version has been tested locally.

The Linux version has been linted with ShellCheck and tested against simulated GNOME, KDE Plasma, Cinnamon, MATE and Xfce desktops, but still needs end-to-end testing on a real Fedora install.

The Windows version has been syntax-checked with PowerShell, but still needs end-to-end testing on a real Windows machine.

## Download the source

Clone the source into `~/.bing-wallpaper/source` from your terminal or PowerShell.
The installer puts its own scripts in `~/.bing-wallpaper/bin`.

```sh
git clone https://github.com/olliehockey/bing-wallpaper.git "$HOME/.bing-wallpaper/source"
```

The commands below use that location. If you already have a copy of the
repository, use its existing path. GitHub names the folder in its
**Code → Download ZIP** archive after the repository and selected branch or tag.
Open the extracted folder and run the installer for your platform.

## macOS install

    cd "$HOME/.bing-wallpaper/source/macos"
    ./install.sh

The macOS installer creates:

    ~/.local/bin/bing-wallpaper

It also installs a LaunchAgent:

    ~/Library/LaunchAgents/com.bing-wallpaper-macos.agent.plist

## Linux install

Run the installer as your normal user:

    cd "$HOME/.bing-wallpaper/source/linux"
    ./install.sh

The Linux installer creates:

    ~/.local/bin/bing-wallpaper

It also installs a systemd user service and timer:

    ~/.config/systemd/user/bing-wallpaper.service
    ~/.config/systemd/user/bing-wallpaper.timer

See `linux/README.md` for supported desktops and details.

## Windows install

From PowerShell:

    Set-Location "$HOME/.bing-wallpaper/source/windows"
    powershell -ExecutionPolicy Bypass -File .\install.ps1

`-ExecutionPolicy Bypass` is needed because Windows blocks unsigned scripts by default.

The Windows installer creates a user-level Scheduled Task called:

    Bing Wallpaper

It also installs a command called:

    bing-wallpaper

## Commands

After installation, all platforms support:

    bing-wallpaper
    bing-wallpaper status
    bing-wallpaper market
    bing-wallpaper disable
    bing-wallpaper enable

## Uninstall

From any directory, run:

    bing-wallpaper uninstall

This removes the installed command, updater, and schedule. Your source files,
downloaded wallpapers, and saved catalogue stay in place.

## Saved wallpaper catalogue

Run these commands from the terminal on macOS, Linux, or Windows.

| Command | What it does |
| --- | --- |
| `bing-wallpaper save` | Copies the latest downloaded Bing image into your catalogue. |
| `bing-wallpaper catalogue` | Lists saved images by ID, with titles when available, and shows the active mode. |
| `bing-wallpaper catalogue info ID` | Shows the Bing date, title, download URL, source page, and attribution saved with the image. |
| `bing-wallpaper catalogue path` | Prints the folder path. |
| `bing-wallpaper catalogue open` | Opens the folder in your file manager so you can browse thumbnails. |
| `bing-wallpaper catalogue open ID` | Previews one saved image in your default image viewer. |
| `bing-wallpaper catalogue remove ID` | Permanently deletes one saved copy. |
| `bing-wallpaper use ID` | Applies a saved image and keeps it selected across scheduled runs. |
| `bing-wallpaper rotate` | Starts daily rotation or continues the current rotation setting. |
| `bing-wallpaper rotate 15m` | Rotates every 15 minutes. |
| `bing-wallpaper rotate 2h` | Rotates every 2 hours. |
| `bing-wallpaper rotate daily` | Rotates once per local calendar day. |
| `bing-wallpaper daily` | Switches back to Bing's daily wallpaper. |

Run `bing-wallpaper` once before your first save if you haven't downloaded an
image yet. Copy an ID from the catalogue to see its details, preview it, set
it, or remove it.
To delete the selected image, first use another saved image or switch to
Bing's daily wallpaper.

Saved images are kept in the `Saved` folder inside the updater's picture
directory. They survive daily image cleanup, and saving the same image again
reuses its ID. Details are saved locally alongside the image and can be read
offline. Older entries show their saved title and date. If the image is still
the latest cached Bing wallpaper, running `save` again adds its available
Bing details. On macOS and Linux, choose to keep downloaded wallpapers if the
uninstaller asks whether to delete the picture directory.

Rotation follows catalogue order, starting with the currently selected image
or the first saved image. Timed rotation accepts whole minutes or hours and
uses the first scheduled check after the interval has elapsed. It checks once
per minute during timed rotation. Daily rotation advances on the first check
of a new local day. After sleep or a pause, it advances one image and continues
from there. Pinned and rotating wallpapers work offline. Use
`bing-wallpaper disable` to pause scheduled changes and `bing-wallpaper enable`
to resume them.

## Behaviour

When enabled in daily mode:

- the updater runs automatically
- it downloads today's Bing wallpaper if needed
- it sets the wallpaper
- it records success only after the wallpaper has been set
- it restores the Bing wallpaper if the desktop wallpaper is changed
- it re-downloads the image if the local image file is deleted

When disabled:

- scheduled runs exit immediately
- the current wallpaper is left unchanged
- the LaunchAgent, systemd timer or Scheduled Task can remain installed

Re-enable with:

    bing-wallpaper enable

On re-enable, the updater immediately requests a scheduler run.

## Repository layout

    macos/      macOS implementation
    linux/      Linux implementation
    windows/    Windows implementation

## Attribution

This project is inspired by the general idea of daily Bing wallpaper tools, including the GNOME Bing Wallpaper extension.

It is not a port of that extension and does not reuse its codebase.

## Disclaimer

This project is unofficial and is not affiliated with Microsoft, Bing, GNOME, KDE, Fedora, Red Hat, Apple, or Microsoft Windows.

Bing images are subject to their own copyright and usage terms. They should be used as wallpapers only.

## License

MIT — see `LICENSE`.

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

Show saved wallpaper and rotation help:

    bing-wallpaper catalogue --help
    bing-wallpaper rotate --help
    bing-wallpaper save --help
    bing-wallpaper use --help
    bing-wallpaper daily --help
    bing-wallpaper uninstall --help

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

The default interval is 600 seconds. The minimum supported interval is 60 seconds. A shorter interval can help if the system occasionally restores an old wallpaper (for example after display, Space, or AirPlay changes on macOS).
