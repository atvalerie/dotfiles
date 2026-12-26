# Scripts, services and app integrations

This page covers every script in `bin/`, every user unit in `systemd/user/`, and the apps they theme or feed.

Everything expects the repo at `~/dotfiles`. `bash/bashrc` puts `bin/` on your `PATH`, so you can run the scripts by name.

- [Your settings](#your-settings)
- [Setup](#setup)
- [Themed and patched apps](#themed-and-patched-apps)
- [School, calendar, food, lights and monitors](#school-calendar-food-lights-and-monitors)
- [Remote desktop and privacy](#remote-desktop-and-privacy)
- [Small tools](#small-tools)
- [All user units](#all-user-units)

## Your settings

Shared settings live in `config/*.json` and are published with the repo. Your own values aren't.

| File | What goes in it | Published | Who makes it |
|---|---|---|---|
| `config/local.json` | Your location, VNC public address and login | No | You |
| `config/light.json` | The LED strip's last known address | No | `bin/light` |
| `config/school.json` | Lessons you're excused from | No | You |
| `bash/local.sh` | Extra shell setup for this machine | No | You |

Start from the example:

```sh
cp ~/dotfiles/config/local.example.json ~/dotfiles/config/local.json
```

`location` takes `lat` and `lon`. The sky, weather, night light and new tab page use it. Without it you get the placeholder in `quickshell/background/config.json`. The weather code sends the coordinates to Open-Meteo, which needs no account.

`vnc.host` is the address you connect to from outside. `vnc.user` is the VNC login name. If it's empty, your Linux user name is used.

Some published files describe the author's hardware, so check them on your machine:

- `config/brightness.json` has brightness curves for two specific monitors
- `hypr/modules/monitors.lua` and `hypr/modules/vnc.lua` name monitor outputs
- `config/widgets.json` and `config/sidepanel.json` hold the widget layout
- `khal/config` sets the time zone

## Setup

### cinder-install

`bin/cinder-install` sets the desktop up on CachyOS or Arch. Run it as yourself. It asks for sudo only to install missing packages.

In order, it:

1. Installs what's missing from `packages.txt`
2. Links config folders into `~/.config`, plus `~/.bashrc`, the fonts and a D-Bus service that makes "Show in folder" open Dolphin
3. Downloads fallback fonts and emoji into `~/.local/share/fonts/cinder-fallback`
4. Links the user units and turns on the ones you're ready for
5. Writes `~/.config/helium-browser-flags.conf` from `helium/flags.conf`
6. Sets up Code - OSS, and Discord Phoenix if `~/src/sunbird` exists
7. Downloads Dark Reader into `helium/darkreader`
8. Creates a gnome-keyring "login" keyring if you don't have one
9. Turns on night light, and patches Discord and Spotify if they're ready
10. Runs `apply-theme`, `build-shaders` and `brightness --detect`

It's safe to run again. Anything already in the way is renamed to `name.bak-<date>`.

The new keyring has **no password**. Apps can save logins without asking, but the file isn't encrypted. Only your user can read it. If you already have a login keyring, it's left alone.

The script stops at the first failing command. `packages.txt` doesn't list everything it needs, so install these first:

| Package | Needed for |
|---|---|
| `code` (Code - OSS) | The installer stops without it |
| `hyprsunset` | The installer stops without it |
| `hyprlock` | The lock screen checks your password with its PAM file |
| `hypridle` | Locking and screens off when idle |
| `easyeffects` | Started at login |
| `zbar` | QR reading |
| `rsync` | `install-greeter` |
| `wayvnc`, `nftables`, `openssh` | Remote desktop |
| `ffmpeg` | Colour picker swatch |

Helium and Discord aren't installed for you either.

To customise, add package names to `packages.txt`. Lines starting with `#` are comments. To skip a part of the setup, delete that block from the script.

There's no uninstall. Remove the links, restore your `.bak-<date>` files and run `systemctl --user disable --now` on the units.

### packages.txt

The list `cinder-install` installs with `pacman`. It only takes packages from the official and CachyOS repos.

### install-greeter

Replaces the text login with a graphical one that looks like the lock screen. It uses greetd with a tiny Hyprland running `quickshell/greeter.qml`.

```sh
~/dotfiles/bin/install-greeter          # install or update
~/dotfiles/bin/install-greeter --undo   # go back to Ly
```

It asks for sudo. The greeter runs as its own `greeter` user and can't read your home, so the shell, theme, monitor layout and fonts are copied to `/usr/local/share/cinder`. Run it again after you change the theme or monitors.

It writes `/etc/greetd/config.toml` and keeps your old one as `config.toml.before-cinder`. It takes over tty2 at the next boot. If it breaks, press Ctrl+Alt+F1, log in and run `--undo`.

It assumes you used **Ly** before. `--undo` turns Ly on, not whatever else you had.

### fredoka-static

Fredoka, the interface font, is a variable font. Some apps draw every weight of it as Light. This script makes fixed Regular, Medium, SemiBold and Bold files in `~/.local/share/fonts/fredoka-static`.

It makes two families. "Fredoka Static" is used by Discord Phoenix. "Fredoka UI" is used by Qt and KDE apps, and its Bold is really Medium because the true Bold is very heavy.

It needs `python-fonttools`. The installer runs it. If you want real bold in Qt apps, change `700: 500` to `700: 700` in the script, run it, then run `fc-cache -f`.

### build-shaders

Compiles the `.frag` files under `quickshell/` into the `.qsb` files Qt loads. Only changed shaders are rebuilt. It runs at every Hyprland start and every `apply-theme`. It needs `qt6-shadertools`.

### make-sounds

Generates the three notification sounds in `sounds/`: `chime`, `alert` and `soft`. The files are already in the repo, so you only run it after editing the notes at the bottom of the script.

Which app plays what is in `config/notifications.json`, along with the volume. Apps not listed there are silent unless the notification is critical. Set `critical` to `""` to silence those too.

### calibrate-bg

The background flows across all monitors as if they were one surface. Bezels and height differences can break the lines. This script shows a test pattern and you nudge it with the arrow keys until the lines join up.

Enter saves to `quickshell/background/calibration.json`. `q` or Esc leaves it as it was. It needs at least two monitors and the shell running, and it adjusts the second one from the left.

### apply-theme

`bin/apply-theme` turns the colour scheme and fonts into config files for nearly everything below.

```sh
apply-theme              # re-apply the current scheme
apply-theme rosewood     # switch scheme
```

Schemes are in `theme/schemes/`, fonts in `theme/fonts.json`, and `theme/current.json` is a link to the active scheme. Files it writes start with a "do not edit" header. Edit the scheme or the generator function in `apply-theme` instead.

Some generated files are tracked by git, so switching schemes shows up in `git status`. It also reloads Hyprland and kitty. Other apps pick the change up when they restart.

## Themed and patched apps

### Helium browser

Helium is a Chromium-based browser. Install it yourself. At every launch it reads `~/.config/helium-browser-flags.conf`, which loads four unpacked extensions from `helium/`.

| Folder | What it does |
|---|---|
| `theme` | Colours tabs, toolbar and address bar |
| `newtab` | The new tab page |
| `sites` | Hand-made styles for GitHub, YouTube and Composer |
| `darkreader` | Recolours every other site |

A scheme switch shows the next time Helium starts. The new tab page updates on the next new tab.

To turn it all off, delete `~/.config/helium-browser-flags.conf`. To drop one part, remove its path from the `--load-extension` line in `helium/flags.conf` and run `cinder-install` again.

#### New tab page

It shows the animated sky, a clock, search, weather, your top sites, sunrise and sunset. Search goes to your browser's default engine. Weather comes from Open-Meteo and is cached for 15 minutes. `apply-theme` writes the colours and your location into `helium/newtab/cinder.js`.

New tabs open `helium/newtab/boot.html` first, which waits for the extension to load and then switches to it. Chromium makes an unpacked extension's ID from its folder path, and `boot.html` works the ID out the same way, so it fits any home folder. Websites can't read the extension's files. Only `newtab.html` is reachable from outside, for that switch.

#### Hand-tuned sites

`helium/sites` points each site's own colour variables at the scheme. `apply-theme` writes `cinder.css`, and `github.css`, `youtube.css` and `composer.css` use it. `remap.js` catches colours on GitHub and YouTube that the fixed lists miss. Greys become scheme surfaces or text and blues become the accent.

GitHub and YouTube keep their own dark themes underneath. Light themes on YouTube and Composer stay light. GitHub is recoloured whichever theme you pick.

To add a site, write a CSS file, add it to `helium/sites/manifest.json`, and add the host to `SITES` in `bin/apply-theme` so Dark Reader leaves it alone. Then run `apply-theme`.

`helium/sites/composer-theme.txt` is a theme code you can import into Composer in other browsers.

#### Dark Reader

The installer downloads a pinned Dark Reader release from GitHub. It isn't in the repo. `apply-theme` patches its defaults: your background and text colours, no news fetching and no help tab. Settings you've saved inside Dark Reader win over these defaults.

To update it, change `drv` in `bin/cinder-install` and run it again. If `apply-theme` prints "not found once, left as is", the new version moved something it patches.

### Code - OSS

VS Code's open build, made see-through and square.

- `vscode/settings.json` is linked as your user settings. **This replaces yours.** The old file is kept as `.bak-<date>`
- `vscode/theme` is a colour theme that `apply-theme` generates
- `vscode/inject` holds the CSS and script for the glass look

`bin/code-build` makes a copy of `/usr/lib/code` in `~/.local/share/cinder/code-oss`. Most of it is links. A few files are real copies and get patched so windows are transparent and load the Cinder CSS. It also updates the checksum, so Code doesn't say the install is corrupt. Nothing under `/usr` changes.

It writes `~/.local/bin/code-oss`, which rebuilds the copy when the `code` package updates. If an update moves what it patches, the build fails with a message and your last build starts instead. Then the script needs updating.

Changes to `vscode/inject` apply within a few seconds. New editor colours need a window reload.

To go back to stock, delete `~/.local/bin/code-oss` and `~/.local/share/applications/code-oss.desktop`. Restore your old settings file.

### Spotify

`bin/spotify-mod` themes the Spotify that `spotify-launcher` keeps in your home. It uses Spicetify, a third-party patcher, downloaded into `~/.local/share/spicetify`. No sudo.

Setup:

1. Start Spotify once and log in
2. Run `spotify-mod`

It adds the Cinder theme, the full-screen now playing view and synced lyrics. Colours are in `spicetify/Themes/Cinder/color.ini`, written by `apply-theme`. Shape and fonts are in `user.css` next to it. After a scheme switch, run `spotify-mod` again.

Spotify updates remove the patch. `spotify-remod.path` watches for that and `spotify-remod.service` runs `spotify-mod --reapply`.

To turn it off:

```sh
systemctl --user disable --now spotify-remod.path
spicetify restore
```

Change the Spicetify version with `ver=` at the top of the script. Modifying Spotify may be against its terms.

### Discord

There are two separate routes. Both modify Discord, which its terms don't allow. Use them at your own risk. Neither is required for the rest of the desktop.

#### Official client with Vencord

`discord/cinder` is a Vencord plugin. It applies the scheme live, squares everything off, hides upsells and unused features, and reshapes the call grid. It also reports your voice state and unread DMs to the bar.

You need Vencord's source in `~/src/vencord` (or set `VENCORD`), plus `pnpm`.

```sh
discord-build            # build with the plugin
discord-build --inject   # build and patch Discord
```

Discord updates itself into a new folder without the patch. `discord-reinject.path` watches `~/.config/discord`, and `discord-reinject.service` patches the newest version. The installer turns it on only if you've already built Vencord.

The bridge is a socket at `$XDG_RUNTIME_DIR/cinder-discord.sock` that only your user can open. To change what gets hidden, edit the CSS and patches in `discord/cinder/index.ts` and rebuild. To turn it off, disable the plugin in Discord and `systemctl --user disable --now discord-reinject.path`.

#### Discord Phoenix with Sunbird

Phoenix is Discord's Rust client. Sunbird is a third-party mod for it. **Sunbird isn't in this repo**, and the author builds a private branch with extra changes. So this route doesn't fully work from these dotfiles alone.

You'd need:

- Discord Phoenix installed under `~/.config/discord`
- Sunbird's source in `~/src/sunbird` (or `SUNBIRD_SRC`), on a branch called `cinder`
- Rust and `cargo`

The author's branch turns off Sunbird's update paths and adds the bar bridge. You won't get either from the upstream source. Read the code you build, since it runs inside your Discord session.

| Script | What it does |
|---|---|
| `sunbird-build` | Builds the loader into `~/.local/share/cinder/sunbird` and packs the plugin in `discord/phoenix` |
| `discord-phoenix` | Starts the newest Phoenix with that loader |
| `discord-dms` | Prints unread DMs and friend requests as JSON |

`discord-dms` reads Phoenix's local cache database, read-only. The bar runs it every 3 seconds while a Phoenix bridge is connected. It includes a short preview of each last message.

`apply-theme` writes the Phoenix theme to `~/.config/discord/phoenix/sunbird/themes`. The shell re-runs that part as the sky's tint changes. Fonts go to `discord/phoenix/fonts.txt`, and a font change needs `sunbird-build` again.

`CINDER_NO_SUNBIRD=1 discord-phoenix` starts without the mod. To remove it for good, delete `~/.local/share/applications/discord.desktop`.

### kitty, fuzzel and KDE, Qt, GTK apps

`apply-theme` writes `kitty/theme.conf` and `fuzzel/fuzzel.ini`, plus the GTK, Qt and KDE colour files, an icon theme and the shell prompt colours.

Put your own kitty options in `kitty/kitty.conf`. It includes the generated theme. `fuzzel.ini` is generated as a whole, so change the launcher list's size and padding in the `fuzzel()` function.

### fastfetch and fetch-logo

fastfetch greets you in new kitty windows. Its config is generated. You can give it your own logo:

```sh
fetch-logo picture.png                        # line art in scheme colours
fetch-logo picture.png --mode image --tint    # the real picture, recoloured
```

Other modes are `ascii` and `blocks`. `--width` sets the size, and `--detail 1-10` controls how much line art you get. `fetch-logo --show` prints the current one.

It runs locally with `chafa` and ImageMagick. The image and result stay in `~/.local/share/fastfetch`, outside the repo. Delete that folder and run `apply-theme` to remove the logo. To stop the greeting, remove the fastfetch block in `bash/bashrc`.

## School, calendar, food, lights and monitors

### School: vulcan-register and school-sync

For schools that use Vulcan's UONET+ or eduVULCAN gradebook in Poland. It talks to the same API as the mobile app, unofficially.

**Set up**

1. In the gradebook website, open "Dostęp mobilny" and then "Zarejestruj urządzenie". You get a token, symbol and PIN
2. Run `vulcan-register` and enter them
3. Turn on syncing: `systemctl --user enable --now school-sync.timer`

`vulcan-register` creates a Python environment in `~/.local/share/vulcan/venv` and installs `vulcan-api` with `pip`. The device keys are saved in `~/.local/share/vulcan`, mode 600.

**How it works**

`school-sync.timer` runs `school-sync.service` one minute after login and then every 10 minutes. It fetches the timetable and its changes, exams, homework, grades and messages.

The result goes to `~/.cache/school.json`. The calendar popup (click the clock) and the school widget read it. New changes, exams, homework, grades and unread messages also become notifications. The first run stays quiet. What you've already seen is kept in `~/.local/state/school/seen.json`.

`school-sync --quiet` syncs without notifications. If the account has several students, only the first is shown.

**Excused lessons**

Lessons you don't attend can be marked in `config/school.json`:

```json
{ "excused": [ { "subject": "Subject name", "until": "2027-06-30" } ] }
```

The name has to match the gradebook's, ignoring case. Leave out `until` to excuse it for good.

**Turn off:** `systemctl --user disable --now school-sync.timer`. To forget the device, delete `~/.local/share/vulcan` and `~/.cache/school.json`, and remove the device on the gradebook website.

### Calendar: icloud-setup and calendar-sync

Shows your iCloud calendars in the shell and reminds you about events.

**Set up**

1. Make an app-specific password at account.apple.com under Sign-In and Security. Your normal password won't work
2. Run `icloud-setup` and enter your Apple ID and that password

The login is stored in `~/.local/share/icloud`, mode 600. The script finds your calendars, syncs once and turns on the timer.

**How it works**

`calendar-sync.timer` runs `calendar-sync.service` a minute after login and then every 10 minutes. `vdirsyncer` syncs both ways between iCloud and `~/.local/share/calendars/icloud`. If both sides changed, iCloud wins. Then `khal` lists events from a month back to about two months ahead into `~/.cache/calendar.json`.

The calendar popup reads that file. You get a reminder 15 minutes before a timed event and at 8:00 for all-day events. iCloud's own alerts aren't synced.

If you add events locally with `khal`, run `calendar-sync --local` to show them at once.

**Customise**

- Time zone and date formats: `khal/config`. Change the time zone to yours
- Another CalDAV server: the URL and login commands in `vdirsyncer/config`
- Reminder times: `lead` and `morning` in `quickshell/bar/CalendarAlerts.qml`
- Sync interval: `systemd/user/calendar-sync.timer`

**Turn off:** `systemctl --user disable --now calendar-sync.timer`. Delete `~/.local/share/icloud` to log out.

### Food delivery: pyszne

Follows orders from Pyszne.pl, the Polish Just Eat site. It uses the website's own API, unofficially.

**Sign in**

```sh
pyszne login                 # opens the login page
pyszne login 'ADDRESS'       # paste the address you land on, in quotes
```

If that fails, copy your refresh token from the site's local storage and run `pyszne token`. It reads the clipboard. Clear your clipboard history afterwards, since `cliphist` keeps a copy.

The token is saved in `~/.local/state/pyszne/token.json`, mode 600, and renews itself.

**How it works**

There's no systemd unit. The shell runs `pyszne status --json` every 3 minutes, or every minute while an order is active. It also keeps `pyszne watch` open then, a live feed for status changes. If the courier shares their location, you see their distance to your door.

The order appears in the bar and the control center with its time window. Status changes send notifications. "Delivered" stays for ten minutes. An order that just disappears is assumed delivered, even if it was cancelled.

In a terminal, `pyszne status` shows active orders and `pyszne orders` lists recent ones.

**Turn off:** `pyszne logout`. To stop the polling too, comment out the `Food` item in `quickshell/bar/Bar.qml` and remove other uses of `FoodState`.

### LED strip: light

Controls a Yeelight LED strip over your local network. Turn on "LAN control" in the Yeelight app first. No account or password is used.

| Command | Does |
|---|---|
| `light` | Status |
| `light toggle`, `on`, `off` | Power |
| `light bright 40`, `+10`, `-10` | Brightness |
| `light color '#ff8800'` | A colour |
| `light warm 2700` | White, 1700 to 6500 K |
| `light sky` | Follow the sky's colour |
| `light manual` | Stop following |
| `light find` | Search for the strip again |

The address is found automatically and saved in `config/light.json`. Sky or manual mode is kept in `$XDG_RUNTIME_DIR/cinder-light`, so a reboot starts in manual.

The shell reads the status every 20 seconds. It shows in the control center and the light widget. In sky mode it sends a new colour at most once a minute, with a slow fade.

Keys: Super+Alt+L toggles. Super+Alt with `=` or `-` changes brightness.

**No strip?** Set `on: false` on the light tile in `quickshell/controlcenter/ControlCenter.qml`, remove the widget and delete the binds in `hypr/modules/binds.lua`. The shell keeps searching quietly unless you also remove `LightState` from `quickshell/bar/Bar.qml`.

### Monitor brightness: brightness

Changes the real backlight of external monitors over DDC/CI with `ddcutil`. DDC/CI must be on in each monitor's own menu. If `ddcutil detect` finds nothing, check ddcutil's guide on I2C access.

```sh
brightness            # show
brightness +5         # brighter
brightness 40         # set
brightness --detect   # after plugging monitors
brightness --match    # match two monitors by eye
```

Super+F5 and Super+F6 or the brightness keys run it, and so do the bar and control center sliders. The level is kept in `~/.cache/brightness`. A single background worker sends only the newest value, because some monitors misbehave when flooded.

`config/brightness.json` holds:

| Key | Meaning |
|---|---|
| `curves` | What each model needs to look like the reference |
| `unsafeModes` | Picture modes in which a monitor is never written to |
| `manual` | Models that are never written to |

The published file is for the author's monitors. Run `brightness --match` to make yours, and delete `unsafeModes`. Keep the file itself: without it the shell's slider reads 0%.

To turn it off, remove the binds in `hypr/modules/binds.lua`.

### Claude usage tile: wisp

The bar can show Claude plan limits. It asks a private tool called wisp, at `~/Projects/wisp`, by running it with `bun` every minute. **wisp isn't included.** Without it the tile stays hidden and nothing else is affected. To drop the check entirely, edit `quickshell/bar/WispState.qml`.

## Remote desktop and privacy

### vnc

Lets you use this desktop from another computer. You get a separate virtual screen with its own workspaces, 11 to 20. Super+X moves a window between your desk and that screen. The desk monitor name it returns windows to is set in `hypr/modules/vnc.lua`.

#### One-time setup

1. Install `wayvnc` and `nftables`
2. Create wayvnc's RSA key, which `vnc` expects but doesn't make:
   ```sh
   mkdir -p ~/.config/wayvnc
   ssh-keygen -m pem -t rsa -N "" -f ~/.config/wayvnc/rsa_key.pem
   ```
3. Run `sudo ~/dotfiles/bin/vnc-install-gate` at the machine. Do this before your first session
4. Run `vnc totp` and add the printed link to an authenticator that supports **SHA-512 and 8 digits**
5. For access from outside, set `vnc.host` in `config/local.json` and forward ports on your router

| Default | Port | Forward from |
|---|---|---|
| VNC | 5977 | 59772 |
| Knock page | 5978 | 59773 |

#### Connecting

With SSH, run `ssh you@host vnc open`. It opens the firewall for your address and prints a one-time password. Connect to `host:59772`.

Without SSH, turn on the knock page once with `systemctl --user enable --now cinder-vnc-knock.service`. Open `http://host:59773` and type a TOTP code. Then log in over VNC with the **next** code.

Both need Hyprland to be running with you logged in. TigerVNC in full screen fits the size well and passes the Super key through.

#### Who can reach what

**Everyone needs a code by default.** `"trusted"` is empty in `config/vnc.json`. Set it to `["lan"]` (in `config/local.json` under `"vnc"`, or in `config/vnc.json`) and any device on your local network can connect with your VNC user name and any password, and the knock page starts a session for them without a code. Guests and smart devices on your Wi-Fi count too, so only do this on a network you trust.

The router's own address never counts as trusted, because some routers pass outside traffic through it.

**From outside, the VNC port is closed** until you open it for one address. The gate is an nftables table that allows the machine itself, your LAN and the addresses you've opened. An opening lasts 15 minutes. It's renewed while you're connected, and existing connections stay up.

**The knock page isn't behind the gate.** Anyone who can reach the port sees a code box. It's plain HTTP, so someone watching your network could read a code as you type it. A used code can't be used again.

If your router rewrites source addresses on forwarded traffic, every visitor looks like the router. The gate's LAN rule would then let them reach the login, and knock bans would hit everyone together.

The gate only adds its own drop rule. If you also run `ufw` or another firewall, allow these ports there.

#### Logins

| Method | Valid for |
|---|---|
| One-time password from `vnc open` or `vnc password` | Once, within 15 minutes |
| TOTP code | Once |
| Trusted network | Always |

Your Linux password is never used. The installer points wayvnc's PAM file at `vnc pam-check`.

#### Lockouts

| Where | Trigger | Result |
|---|---|---|
| VNC login | 5 wrong passwords in 15 minutes | All password and code logins stop for 30 minutes |
| Knock page, one address | 5 wrong codes in 15 minutes | That address is banned for 30 minutes |
| Knock page, everyone | 30 wrong codes in an hour | Knocking pauses |

The VNC lockout is global, so someone who reaches the login can lock you out for a while. Knock bans are forgotten if the service restarts. Trusted networks skip these limits.

#### During and after

While someone's connected, privacy mode is on. You get a notification and the bar shows the session, with buttons to disconnect or close it. The session closes after 15 idle minutes and windows move back to your desk.

| Command | Does |
|---|---|
| `vnc status` | Session, clients, openings, lockout |
| `vnc password` | Another one-time password |
| `vnc size 1600x900` | Resize the virtual screen |
| `vnc kick` | Disconnect clients |
| `vnc close` | End the session and shut the gate |
| `vnc totp --new` | New TOTP secret |

`vnc knock`, `vnc watch` and `vnc pam-check` are used internally. The bar reads `$XDG_RUNTIME_DIR/cinder-vnc/state.json`.

Secrets and logs are in `~/.local/state/cinder-vnc`: `totp.secret`, hashed one-time passwords in `auth.json`, and `sessions.log` with connecting addresses. All settings are in `config/vnc.json`.

### vnc-install-gate

The only part of remote desktop that needs root. It installs:

| Path | What it is |
|---|---|
| `/etc/cinder/vnc-gate.nft` | The firewall table |
| `cinder-vnc-gate.service` | A system unit that loads it at boot |
| `/usr/local/bin/cinder-vnc-allow` | A root helper that adds and removes addresses |
| `/etc/sudoers.d/cinder-vnc` | Lets you run that helper without a password |
| `/etc/pam.d/wayvnc` | Sends VNC logins to `vnc pam-check` |

Run it again if your LAN subnet changes. It reads the port from `config/vnc.json` only, so don't override `port` in `local.json`.

**Turn off:**

```sh
systemctl --user disable --now cinder-vnc-knock.service
vnc close
sudo ~/dotfiles/bin/vnc-install-gate --uninstall
```

Uninstall restores the old PAM file if there was one. Remove your router's port forwards too.

### privacy

Hides private things while others might see the screen. Notification text and images are hidden in popups, the side panel and the lock screen. New kitty windows skip the logo.

It's on during VNC sessions. Toggle it yourself with Super+Shift+P or in the control center. It doesn't turn on by itself when you share your screen in Discord or elsewhere.

```sh
privacy on streaming
privacy off streaming
privacy status
privacy clear
```

Each reason stacks, so privacy stays on until all of them are gone. They're kept in `$XDG_RUNTIME_DIR/cinder/privacy`. Your own scripts can check `privacy status`, which exits 0 when on.

### foreign-user

Marks windows that run as a different Linux user than yours, so you don't mistake them for your own. They get a red border and a marker in the bar.

Hyprland starts it at login. It watches windows open and close, checks who owns each process and writes `$XDG_RUNTIME_DIR/cinder-foreign/state.json`. It's a visual warning, not a sandbox.

Colours are in `theme/foreign.json`. To turn it off, remove its line in `hypr/modules/autostart.lua`.

## Small tools

### screenshot

| Key | Command | Takes |
|---|---|---|
| Print | `screenshot` | A region or window |
| Shift+Print | `screenshot screen` | One monitor |
| Ctrl+Print | `screenshot all` | Every monitor |

Normally the shell's capture overlay does the work. It lets you draw on the shot, saves it to `~/Pictures/Screenshots` and copies it. If the shell isn't running, the script falls back to `slurp`, `grim` and `swappy`.

Change the folder with `saveDir` in `quickshell/capture/Capture.qml`. Change keys in `hypr/modules/binds.lua`.

### tools

Type `!` in the launcher to reach these.

| Command | Does | Needs |
|---|---|---|
| `tools pick` | Copies a colour from the screen | `ffmpeg` for the swatch |
| `tools ocr` | Copies the text in an area | `tesseract` and language data |
| `tools qr` | Copies a QR code or barcode | `zbar` |

Everything runs locally and needs the shell running. OCR uses whichever of English, Polish, Russian, Japanese and Korean you have installed. To add another, extend the list in the `grep` line under `ocr-file`.

### keybinds

Super+F1 opens a searchable list of shortcuts. `keybinds` prints it in a terminal.

Hyprland binds are read live, so any bind with a description in `hypr/modules/binds.lua` shows up. Shell and terminal keys are a fixed list called `EXTRA` in the script. Edit it if you change those.

## All user units

| Unit | What it does | Turned on by |
|---|---|---|
| `school-sync.timer`, `.service` | School sync every 10 minutes | Installer if registered, else you |
| `calendar-sync.timer`, `.service` | Calendar sync every 10 minutes | `icloud-setup` or installer |
| `cinder-vnc-knock.service` | The knock page | You |
| `discord-reinject.path`, `.service` | Re-patches Discord after updates | Installer if Vencord is built |
| `spotify-remod.path`, `.service` | Re-patches Spotify after updates | Installer if you've logged in |
| `hyprsunset.service.d/cinder.conf` | Starts hyprsunset with neutral colours | Installer |

The last one adjusts the packaged `hyprsunset.service`. The shell then sets the colour temperature from the sun. Toggle night light in the control center, or set its temperatures under `nightLight` in `quickshell/background/config.json`.

To check on a unit:

```sh
systemctl --user list-timers
journalctl --user -u school-sync.service -e
```
