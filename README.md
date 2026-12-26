<p align="center">
  <b>Cinder</b><br>
  <sub>Hyprland and Quickshell desktop for Arch and CachyOS</sub>
</p>

<p align="center">
  <img src="docs/screenshots/desktop.webp" alt="Desktop" width="900">
</p>

## What it is

A Hyprland setup (Lua config) with its own Quickshell shell and a theme generator. One
scheme file sets the colours for the compositor, the shell, the terminal, GTK, Qt, KDE
apps, Helium, Code - OSS, Spotify and Discord. The background is a shader that follows the
sun's position at your location.

## What's in it

| Part | What you get |
| --- | --- |
| Windows | Floating by default, 1px borders, no rounding, blur, Alt-Tab with live previews |
| Bar | Workspaces, title, clock, media, Discord call, tray, layout, notifications |
| Control center | Toggles, sound, brightness, media, LED strip, Discord, food, VNC (Super+A) |
| Side panel | Notifications grouped by app, then widgets you arrange (Super+N) |
| Notifications | Stacked popups, Do Not Disturb, sounds, toasts for state changes |
| Desktop widgets | Clock, weather, tomorrow, now playing, sun, system, LED strip, school |
| Lock and login | PAM lock screen and a greetd greeter, both over the sky |
| Background | Sky shader across all monitors, sized in millimetres, pauses for fullscreen |
| Theme | `bin/apply-theme` writes every app's config from `theme/schemes/*.json` |
| Screenshots | Frozen screen, window picking, annotation, OCR, colour picker |

<p align="center">
  <img src="docs/screenshots/control-center.webp" alt="Control center" width="420">
  <img src="docs/screenshots/media.webp" alt="Media popup" width="420">
</p>

## Integrations

All optional. Each one hides itself when its data isn't there.

| Integration | Needs |
| --- | --- |
| Discord call controls | Discord Phoenix with a Sunbird build carrying the Cinder bridge |
| Spotify theme | `spotify-launcher`, patched with Spicetify by `bin/spotify-mod` |
| Code - OSS theme | `code`, patched copy made by `bin/code-build` |
| Helium theme and new tab | `helium-browser-bin` from the AUR |
| Monitor brightness | Monitors with DDC/CI, `ddcutil` |
| LED strip | A Yeelight strip with LAN control on |
| Calendar | An iCloud account, `bin/icloud-setup` |
| School | A Vulcan (eduVULCAN) account, `bin/vulcan-register` |
| Food delivery | A Pyszne.pl account |
| Remote desktop | `wayvnc`, `bin/vnc-install-gate` once with sudo |

Setup for each is in [docs/integrations.md](docs/integrations.md).

## Install

Arch Linux or CachyOS. The repo has to be at `~/dotfiles`.

```sh
git clone https://github.com/atvalerie/dotfiles ~/dotfiles
~/dotfiles/bin/cinder-install
```

| Step | What the installer does |
| --- | --- |
| Packages | Installs `packages.txt` with pacman |
| Links | Links each config into `~/.config`. Existing files move to `<name>.bak-<date>` |
| Extras | Fetches font fallbacks, Twemoji and Dark Reader |
| Theme | Runs `bin/apply-theme` |

It can be run again. Then log into Hyprland.

## First steps

| | |
| --- | --- |
| Monitors | Outputs and modes in `hypr/modules/monitors.lua`. With more than one screen, run `calibrate-bg` to line the sky up across the gap |
| Location | Copy `config/local.example.json` to `config/local.json` and set `lat` and `lon` |
| Main monitor | The largest screen, or `"mainMonitor"` in `quickshell/background/config.json` |

<p align="center">
  <img src="docs/screenshots/side-panel.webp" alt="Side panel" width="900">
</p>

## How it fits together

| Path | What |
| --- | --- |
| `theme` | Schemes and fonts. Everything else is generated from here |
| `bin` | Installer, `apply-theme`, sync scripts, helpers |
| `hypr` | Hyprland: monitors, binds, rules, look |
| `quickshell` | The shell: bar, panels, notifications, widgets, lock, greeter, sky |
| `config` | Shared settings. `config/local.json` holds yours and stays out of git |
| `systemd/user` | Sync timers and watchers that re-patch apps after updates |
| `helium`, `vscode`, `spicetify`, `discord` | Per-app themes and patches |
| `docs` | Documentation |

Files written by `apply-theme` say so on their first line. Change the scheme, not them.

## Docs

| | |
| --- | --- |
| [shell.md](docs/shell.md) | Every part of the shell and where it gets its data |
| [theme.md](docs/theme.md) | Schemes, colour roles, fonts, the sky tint |
| [integrations.md](docs/integrations.md) | Each script and service, setup, turning it off |
| [keybinds.md](docs/keybinds.md) | All keybinds |
| [customizing.md](docs/customizing.md) | Monitors, settings, widgets, sounds, keeping changes across updates |

<p align="center">
  <img src="docs/screenshots/widget-edit.webp" alt="Widget edit mode" width="900">
</p>

## Privacy

- Logins and keys for iCloud, Vulcan and VNC are kept in your home folder with mode 600,
  outside the repo.
- `config/local.json` and `bash/local.sh` are ignored by git.
- `bin/privacy` hides notification text and pictures. It turns on during VNC sessions.

## License

MIT, see [LICENSE](LICENSE). Fredoka is under the SIL Open Font License
(`fonts/fredoka/OFL.txt`).
