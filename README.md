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

## Quick install from GitHub

On macOS or Linux, open a terminal and run:

```sh
mkdir -p ~/.bing-wallpaper
git clone https://github.com/olliehockey/bing-wallpaper.git ~/.bing-wallpaper/source
cd ~/.bing-wallpaper/source
./install.sh
```

The root installer detects your platform and installs the native updater for
your user account. The program files live in `~/.bing-wallpaper/bin`, and
the checkout can live in `~/.bing-wallpaper/source`. Only a launcher link
is placed in `~/.local/bin`. Existing wallpaper storage is unchanged.
No `sudo` is needed. If `bing-wallpaper` is not on your PATH,
run this in the current terminal and add it to your shell configuration
(`~/.zshrc` on macOS, typically `~/.bashrc` on Linux):

```sh
export PATH="$HOME/.local/bin:$PATH"
```

Then run `bing-wallpaper --help` or `bing-wallpaper status`. To update an existing
checkout, run `git pull --ff-only` and `./install.sh` from its root. To uninstall:

```sh
bing-wallpaper uninstall
```

Uninstalling removes the command and scheduler, but retains your wallpaper
images, catalogue, settings and source checkout. You can reinstall without losing your collection.
Windows continues to use its separate PowerShell installer below.

## macOS install

From the repository root:

    cd macos
    ./install.sh

The macOS installer creates:

    ~/.bing-wallpaper/bin/bing-wallpaper-macos
    ~/.local/bin/bing-wallpaper  (launcher link)

It also installs a LaunchAgent:

    ~/Library/LaunchAgents/com.bing-wallpaper-macos.agent.plist

## Linux install

From the repository root, as your normal user (not with sudo):

    cd linux
    ./install.sh

The Linux installer creates:

    ~/.bing-wallpaper/bin/bing-wallpaper-linux
    ~/.local/bin/bing-wallpaper  (launcher link)

It also installs a systemd user service and timer:

    ~/.config/systemd/user/bing-wallpaper.service
    ~/.config/systemd/user/bing-wallpaper.timer

See `linux/README.md` for supported desktops and details.

## Windows install

From PowerShell:

    cd windows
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

## Saved wallpaper catalogue (macOS and Linux)

Save a Bing wallpaper before the next daily download removes it:

    bing-wallpaper save
    bing-wallpaper catalogue
    bing-wallpaper catalogue open
    bing-wallpaper use ID
    bing-wallpaper rotate 15m --shuffle
    bing-wallpaper daily

Use the ID shown by `catalogue`, or run `bing-wallpaper use` to choose by number.
`catalogue preview`, `catalogue info` and `catalogue remove` also offer numbered
selection when called without an ID in a terminal. Saved images and their original information
notes are kept separately from daily downloads. See the platform README for
all catalogue commands, timing, and removal behaviour. Windows currently
continues to support the original daily updater.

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

On macOS and Linux, every command has its own help, including `about`, `save`,
`catalogue`, `use`, `rotate`, `next`, `daily`, `logs` and `uninstall`. Both
`bing-wallpaper COMMAND --help` and `bing-wallpaper help COMMAND` work.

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

The default interval is 600 seconds. The minimum supported interval is 60 seconds. A shorter interval can help if the system occasionally restores an old wallpaper (for example after display, Space, or AirPlay changes on macOS).
