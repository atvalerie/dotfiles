# Customizing

Most settings are plain files in `~/dotfiles`. The repo has to stay at that path. For colours
and fonts, see [theme.md](theme.md). For keys, see [keybinds.md](keybinds.md).

## Monitors

The shipped setup is for two specific screens, so change this first. Run `hyprctl monitors` to
see your output names.

**1. Layout.** Edit `hypr/modules/monitors.lua`. Set each output's name, mode and position. The
last line is a fallback for anything you don't list.

**2. Main monitor.** Your largest screen counts as the main one. To pick another, set
`"mainMonitor"` in `quickshell/background/config.json` to its name (like `"DP-1"`). It decides:

- where the Alt-Tab switcher appears
- which lock screen shows what came in while you were away
- which login screen has keyboard focus and the power buttons

Windows coming back from a VNC session always go to the largest screen.

**3. Widgets.** `config/widgets.json` stores a monitor name for each widget. Widgets for a
monitor you don't have stay hidden. Without the file, you get a default set on your widest screen,
then restart the shell.

**4. Brightness.** `config/brightness.json` is matched to the original monitors by model name.
Delete it, run `brightness --detect`, then `brightness --match` to match yours by eye. Some
monitors misbehave on DDC writes. List a model under `manual` in that file and it's never
written to.

### Lining up the background

The background is drawn in millimetres, so shapes keep the same size across screens. The sizes
come from what each monitor reports. You only need to tune the gap and the height difference.

Run `calibrate-bg` in a terminal. It shows a test pattern across the screens.

| Key | Action |
|---|---|
| Left / Right | Change the gap between screens |
| Up / Down | Move the second screen |
| `[` / `]` | Change the step size |
| `r` | Reset |
| `Enter` | Save |
| `q` or `Esc` | Quit without saving |

The result goes into `quickshell/background/calibration.json`. With three or more monitors the
tool only moves the second from the left. Edit `offsetsMm` by hand for the others.

The same folder's `config.json` has `fps`, `renderScale` and `waveScaleMm` (how big the waves
are). Lower the first two if the background uses too much GPU.

## Your personal values

Copy the template and fill it in. Git ignores `config/local.json`.

```
cp config/local.example.json config/local.json
```

```json
{
  "location": { "lat": 51.48, "lon": 0.0 },
  "vnc": { "host": "your.public.address", "user": "your-login" }
}
```

`location` drives the sky, the live tint, night light and weather. Weather comes from
Open-Meteo, which gets those coordinates. Run `apply-theme` afterwards so Helium's new tab page
gets them too.

`vnc` is only for remote desktop. Any key from `config/vnc.json` can be overridden there. An
empty `user` means your Linux login.

For shell lines that only belong on this machine, like PATH entries, use `bash/local.sh`. It's
ignored by git and loaded at the end of `bash/bashrc`.

Your fastfetch logo stays outside the repo: `fetch-logo <image> --tint`.

The login screen doesn't read `config/local.json`, so its sky uses the default location.

## Default programs

`hypr/modules/programs.lua` sets `terminal`, `fileManager` and `screenshot`. Also update the
bind descriptions in `binds.lua`, since they name kitty and Dolphin.

The `menu` entry isn't used. The launcher is part of the shell.

`bin/cinder-install` also makes Dolphin the handler for folders. Change that line if you use
another file manager.

## Autostart

`hypr/modules/autostart.lua` lists what starts with your session. Comment out what you don't
want. Keep `quickshell`, which is the whole shell, and the first block if you use screen
sharing.

## Window rules

`hypr/modules/windows.lua` has them. The main one makes every window float.

```lua
hl.window_rule({
    name  = "float-by-default",
    match = { class = ".*" },
    float  = true,
    center = true,
})
```

Delete it to tile by default. The `games-tearing` rule lets some games skip vsync. The `blur-...`
rules give the shell its frosted look.

Gaps, borders and animations are in `hypr/modules/look.lua`.

## Keyboard and mouse

`hypr/modules/input.lua` has the layouts (`us,pl`), mouse sensitivity and acceleration. Change
`kb_layout` to your own.

The bar shows a flag for the layout. It only knows English (shown as the Canadian flag, on
purpose) and Polish. Other layouts show two letters. Edit
`quickshell/bar/KeyboardState.qml` to add a flag.

The login screen has its own layout in `greeter/hyprland.lua`.

## Bar and widgets

### Desktop widgets

Press `SUPER + W` to edit. Drag widgets around the grid. The buttons on each one remove it,
change its size or change its style. Add new ones from the row at the top. Press `Escape` or
`Done` to finish. The layout is saved to `config/widgets.json`.

The widgets are Clock, Now playing, Sun, System, Weather, Tomorrow, Light and School.

### Side panel

Open it with `SUPER + N` and click `Edit Widgets` at the bottom. You can reorder, resize,
restyle, remove and add. It saves to `config/sidepanel.json`.

### Bar

The bar's items are listed in `quickshell/bar/Bar.qml`. Its height and spacing are in
`quickshell/bar/Style.qml`. The bar only shows one live item at a time. A Discord call wins,
then a food order, then VNC, then music.

## Notification sounds

Notifications are silent unless `config/notifications.json` says otherwise, or the app asks for
a sound.

```json
{ "sounds": { "apps": { "Calendar": "chime" }, "critical": "alert", "volume": 0.8 } }
```

`apps` maps an app name to a file in `sounds/`, without `.wav`. `critical` is for urgent ones.
To change how they sound, edit the notes at the bottom of `bin/make-sounds` and run it.

## Night light

The screen gets warmer as the sun goes down. Settings are under `nightLight` in
`quickshell/background/config.json`.

| Key | Meaning |
|---|---|
| `enabled` | On or off |
| `day`, `sunset`, `night` | Colour temperature in kelvin |
| `dayElev`, `nightElev` | Sun height where day ends and night begins |
| `warmUi` | Whether accent colours dim at night |

It doesn't change while a fullscreen window has focus. You can also switch it in the control
center, or from a terminal:

```
qs ipc call nightlight status
qs ipc call nightlight set 4000    # hold this temperature
qs ipc call nightlight set 0       # follow the sun again
```

## Integrations you might not use

Most of these stay idle until you set them up. `bin/cinder-install` only enables a sync timer
once its login exists.

| Feature | If you don't want it | What you'll see without it |
|---|---|---|
| iCloud calendar | Don't run `bin/icloud-setup`, or `systemctl --user disable --now calendar-sync.timer` | A calendar with no events |
| School (Vulcan, a Polish gradebook) | Don't run `bin/vulcan-register`, or `systemctl --user disable --now school-sync.timer` | An empty School widget. Remove it from both widget layouts |
| Food orders (Pyszne.pl) | Don't run `pyszne login` | Nothing |
| Yeelight LED strip | Remove the Light widgets | The control center still has an LED Strip tile |
| Discord (Vencord) | `systemctl --user disable --now discord-reinject.path` | Discord updates drop the patch |
| Discord (Phoenix) | Don't set up `~/src/sunbird` | No Discord item in the bar |
| Spotify theme | `systemctl --user disable --now spotify-remod.path` | Stock Spotify after it updates |
| Remote desktop | Don't run `sudo bin/vnc-install-gate` | No VNC access |
| Night light | Set `enabled` to `false` | Neutral colours |
| EasyEffects | Comment it out in `autostart.lua` | No audio effects |
| Idle lock and screen off | Comment out `hypridle` in `autostart.lua` | You lock by hand with `SUPER + L` |
| Cinder login screen | Don't run `bin/install-greeter` (`--undo` goes back to Ly) | Your current login screen |
| Red borders for other users' windows | Comment out `foreign-user` in `autostart.lua` | Normal borders |

Idle times are in `hypr/hypridle.conf`: lock after 10 minutes, screens off after 15.

## Keeping your changes when you update

`config/local.json` and `bash/local.sh` are safe. Git never touches them.

For everything else, work on your own branch and commit your edits.

```
git switch -c mine          # once
git commit -am "my setup"
git pull --rebase origin main
```

Expect conflicts in files that get rewritten:

- **Generated theme files** (the list in [theme.md](theme.md)). Take either side, then run
  `apply-theme`. It writes them fresh.
- **`theme/current.json`**. It records your scheme. Run `apply-theme <name>` to set it again.
- **`config/widgets.json` and `config/sidepanel.json`**. The shell saves your layout there.
  Keep your version.
