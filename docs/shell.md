# The Cinder shell

The shell is everything on screen that isn't an app window: the bar, the panels, the notifications, the desktop widgets and the lock screen. It's written for [Quickshell](https://quickshell.org), which lets you build desktop parts in QML, a small language for describing interfaces. All of it lives in `quickshell/`.

## How it's organised

One Quickshell process runs the whole desktop shell. It starts at `quickshell/shell.qml`, which is a short list of the parts. Remove a line there and that part is gone. The login screen is the one exception and has its own entry point, `quickshell/greeter.qml`.

`~/.config/quickshell` is a link to `quickshell/`. Hyprland starts it from `hypr/modules/autostart.lua`, after `bin/build-shaders` has compiled the shaders.

Quickshell reloads by itself when you save a file in `quickshell/`. If something stops answering after an edit, `qs log` shows why, and restarting Quickshell usually fixes a stuck reload.

A few things assume this exact setup:

- The repo has to be at `~/dotfiles`. Many paths are written that way.
- Hyprland needs the Lua config. The shell sends commands to Hyprland in Lua syntax.
- The largest screen is the main one, unless `"mainMonitor"` in `quickshell/background/config.json` names another.

### Shared state

Files marked `pragma Singleton` exist once, and every part reads the same copy. That's how the bar, the control center and the toasts always agree.

| File | Holds |
|---|---|
| `quickshell/theme/Theme.qml` | Colours and fonts, from `theme/current.json` and `theme/fonts.json` |
| `quickshell/theme/NotifStore.qml` | Notification history and Do Not Disturb |
| `quickshell/theme/Privacy.qml` | Whether privacy mode is on |
| `quickshell/bar/Style.qml` | Bar height, spacing, bar fonts |
| `quickshell/widgets/WStyle.qml` | Widget text sizes and padding |
| `quickshell/bar/Popup.qml` | Which popup is open |

The `...State.qml` files in `quickshell/bar/` do the same job for data such as the Discord call or the LED strip.

The theme files are watched, so a new colour scheme shows up at once. Colours also follow the sky a little: the accent and border colours take the hue of the current sky, and the accents dim slightly toward night. The shell sends the same border colours to Hyprland, and it runs `bin/apply-theme --discord-tint=...` so a themed Discord matches. If you want your scheme's colours exactly as written, set `tinted` in `Theme.qml` to an empty list.

### Popups

The control center, side panel, calendar and the small bar popups are coordinated by `Popup.qml`. Only one can be open at a time, and it closes on Esc or a click outside. Notifications ask it where the open popup is, so they can move out of the way. The launcher, Alt-Tab switcher and screenshot tool manage their own windows.

### Talking to it

You can drive most parts from a terminal or a script with `qs ipc call <target> <function>`. `qs ipc show` lists every target. Many also have a `status` function for debugging and a `snapshot` function that saves that part to a PNG.

## Bar

A bar along the top of every monitor (`quickshell/bar/Bar.qml`).

| Where | What | Click |
|---|---|---|
| Left | This monitor's workspaces, with an icon for each window | A number goes there, an icon focuses that window |
| Left | The focused app and its window title | |
| Middle | Date and time | Calendar |
| Right | One "live" item, plus Discord | Its popup |
| Right | System tray | Right click for the app's menu |
| Right | Keyboard layout flag | Switches layout |
| Right | Bell with the count of unread notifications | Side panel |
| Right | Control center button | Control center |

The bar changes its look with what's on the workspace. With no windows it's almost clear and the clock hides, leaving the desktop to your widgets. With windows below it, it's frosted glass. When a window touches it, it turns solid. The blur itself comes from the layer rules in `hypr/modules/windows.lua`.

### The live item

There's only room for one thing, so `Bar.qml` picks in this order: Discord voice call, food delivery, remote desktop session, then whatever is playing. Change the `live` property to reorder it.

- **Media** reads any MPRIS player, the standard Linux way apps report what's playing. Click the cover to play or pause, scroll to skip, click the title for seek and player controls.
- **Discord** (optional) shows mute, deafen, channel name, ping, stream viewers and unread DMs. It listens on a socket made by a modded client, and hides when the socket isn't there.
- **Food** (optional) shows an active Pyszne.pl order. It runs `bin/pyszne status` every minute during an order and every three minutes otherwise, and hides with no order.
- **Remote desktop** (optional) shows while a `bin/vnc` session runs. It reads that script's state file every three seconds.

[integrations.md](integrations.md) explains where each optional one gets its data.

Window positions come from Hyprland, refreshed on window events and once a second. If `bin/foreign-user` reports that a window belongs to another Linux user, its icon turns red and the title gets a red name tag.

Height and spacing are in `quickshell/bar/Style.qml`. Fonts are in `theme/fonts.json`. The two keyboard layouts are set in `hypr/modules/input.lua`, and the flags in `quickshell/bar/KeyboardState.qml` (English uses the Canadian flag on purpose). Super+Space switches layout.

## Calendar

Click the clock or press Super+C. You get a month grid, the picked day's agenda and the seven days after it (`quickshell/bar/CalendarPopup.qml`).

It reads two files and reloads them when they change:

- `~/.cache/calendar.json` for events, written by the optional iCloud sync.
- `~/.cache/school.json` for lessons, exams and homework, written by the optional school sync.

Without them it's a plain month calendar that says "Nothing planned".

`quickshell/bar/CalendarAlerts.qml` checks those events every 30 seconds. It notifies you 15 minutes before a timed event, and at 8:00 for an all-day one. Change `lead` and `morning` at the top of that file. It remembers what it already sent in `~/.local/state/calendar-alerts.json`.

IPC: `calendar toggle`, `calendarAlerts test`.

## Control center

Press Super+A or use the bar button. It's a grid of tiles (`quickshell/controlcenter/ControlCenter.qml`).

| Tile | What it does |
|---|---|
| Toggles | Do Not Disturb, microphone, night light, privacy mode |
| Keyboard | Switches layout |
| Screenshot | Starts a region capture |
| LED strip | Scroll for brightness, click for colours |
| Sound | Volume slider. The page has outputs, inputs and per-app volume |
| Brightness | One slider for all external monitors |
| Live cards | Media, Discord call, food, remote desktop, Claude usage |

Live cards only appear while they have something to show. Clicking one opens its page inside the panel.

Sound talks to PipeWire directly. Brightness runs `bin/brightness`, which sets your monitors over DDC/CI, a control channel in the display cable. Laptop panels usually don't support it. The slider reads `~/.cache/brightness/level`, and per-monitor curves are in `config/brightness.json`.

The **LED strip** tile (optional, a Yeelight) does not hide itself. Without a strip it stays there saying "Looking", and the shell keeps asking `bin/light` every 20 seconds. If you don't have one, remove the `light` entry from `modules` in `ControlCenter.qml` and the widget from the side panel. With a strip, "sky" mode makes it follow the colour of the sky, updating at most once a minute. Its settings are in `config/light.json`.

The **Claude usage** card (optional) asks a private tool called wisp once a minute, by running `bun ~/Projects/wisp/src/main.ts limits --json`. You almost certainly don't have it, and the card stays hidden. The command is in `quickshell/bar/WispState.qml`.

To rearrange the grid, edit the `modules` list. Each entry has a width and height in cells.

Keys: Super+M mutes the mic, Super+F5 and F6 change brightness. IPC: `controlcenter toggle`, `controlcenter open sound`.

## Side panel

Press Super+N or click the bell. It slides in from the right (`quickshell/sidepanel/SidePanel.qml`). From top to bottom:

- The same Discord, food and remote desktop cards as the control center.
- Notifications grouped by app, newest first. Click a group's name to open it. "Clear" and "Clear all" do what they say.
- Widgets, four cells wide.

"Edit Widgets" at the bottom lets you move, resize, restyle, remove and add them. The result is saved to `config/sidepanel.json`. The shell reads that file when it starts, so restart it if you edit by hand. The default set includes the LED strip widget.

IPC: `sidepanel toggle`.

## Notifications

Cinder is its own notification daemon (`quickshell/notifications/Notifications.qml`). Don't run mako or dunst next to it.

Cards appear at the top right of the focused monitor. Older ones peek out underneath, and hovering spreads them out and pauses their timers. Left click runs the app's default action and dismisses. Right click only dismisses. A card that times out stays in the side panel. Critical ones don't time out.

The newest card with buttons gets keyboard shortcuts, which also work over a fullscreen game:

| Keys | Action |
|---|---|
| Super+Alt+1 to 4 | Press that button |
| Super+Alt+R | Type a reply, if the app allows it |
| Super+Alt+X | Dismiss |
| Super+D | Do Not Disturb on or off |

**Do Not Disturb** sends new notifications straight to history with no popup or sound. Critical ones still show. It survives shell reloads but not a reboot.

**Sounds** are off unless `config/notifications.json` turns them on, per app name or for critical notifications, or the app asks for one. The files are in `sounds/` and are played with `pw-play`.

The history holds 50 entries in memory. `width`, `maxPopups` and `historySize` are at the top of `Notifications.qml`.

IPC: `notifications list`, `notifications clear`, `notifications dnd true`.

## Privacy mode

Press Super+Shift+P, or use the control center toggle. While it's on, notification text shows as "Message hidden" and notification pictures are dropped, including on the lock screen. Titles and app names still show.

It also switches on by itself while someone is connected over remote desktop. `bin/privacy` keeps a list of reasons in `$XDG_RUNTIME_DIR/cinder/privacy`, and privacy stays on while the list has anything in it. Your own scripts can use `bin/privacy on <reason>` and `bin/privacy off <reason>`.

## Toasts

When you switch something, a small bar near the bottom of the focused screen says so for a moment (`quickshell/notifications/Toasts.qml`). It watches the state itself, so it doesn't matter whether you used a key, a click or a script.

It covers Do Not Disturb, mic mute, keyboard layout, night light, privacy mode, the LED strip, remote desktop connections and Discord mute or deafen. There's no toast for volume or brightness.

Show your own with `qs ipc call toasts say <icon> <text>`.

## Desktop widgets

Widgets sit on the wallpaper, below your windows (`quickshell/widgets/`). One fades out when windows cover much of it.

Press Super+W to edit. Drag to move, use the corner buttons to resize, restyle or remove, and add new ones from the row at the top. Press Esc or "Done" to finish. The layout is saved to `config/widgets.json`.

**Delete that file before your first start.** It holds positions for the author's monitors, and widgets for a monitor you don't have are invisible. Without the file you get a default set on your widest screen.

| Widget | Sizes | Data |
|---|---|---|
| Clock | m, l | System time, sunrise and sunset. Styles: big, light, stacked, words |
| Now playing | s, m, l | MPRIS |
| Sun | s, m | Next sunrise or sunset, calculated locally |
| System | s, m | CPU, GPU, memory, temperatures, read every 2 seconds |
| Weather | s, m, l | Open-Meteo |
| Tomorrow | s, m | Open-Meteo |
| Light | s, m | The LED strip |
| School | w, m, l | `~/.cache/school.json` |

The system widget reads GPU use and GPU temperature the AMD way, so other cards will show 0.

**Weather** needs no account. Your coordinates are sent to Open-Meteo, every 15 minutes while a weather widget exists. The last answer is cached in `~/.cache/qs-weather.json`. Units are the service's defaults (Celsius and km/h), and the request is in `quickshell/widgets/WeatherData.qml`.

**School** (optional) doesn't disappear without data. It says "No school data yet", so just don't add it, or remove it from the side panel. See [integrations.md](integrations.md).

Grid size is `cell`, `gap` and `margin` in `quickshell/widgets/Widgets.qml`. To add your own widget type, write its QML file and list it in `WidgetTypes.qml`, in the loader in `WidgetWindow.qml` and in the component map in `SidePanel.qml`.

IPC: `widgets edit`, `widgets list`.

## Launcher

Press Super+R (`quickshell/launcher/Launcher.qml`). Type to find apps and open windows. Apps you use often rank higher, based on counts in `~/.local/state/launcher.json`.

Start with a symbol for other modes:

| Prefix | Mode |
|---|---|
| `%` | Move the focused window: halves, quarters, maximise, centre, other monitor |
| `!` | Tools: colour picker, copy text from screen, QR scan, screenshots, night light, Discord mute |
| `!clip` | Clipboard history, from `cliphist` |
| `=` | Calculator. Plain sums like `12*7` work without the `=`, and Enter copies the result |
| `>` | Run a command in kitty |

Arrows or Tab move, Enter runs, Esc closes. The tools are the `tools` list in the file and the window moves are `winActions`. `maxRows` and `panelW` set its size. The terminal for `>` is written as `kitty` in the `launch` function.

IPC: `launcher toggle`.

## Alt-Tab switcher

Hold Alt, press Tab to step through recent windows on all workspaces, and let go to switch. Alt+Shift+Tab goes back, Esc cancels, and you can click a card.

The work is split. Hyprland tracks the key presses and the order of windows (`hypr/modules/binds.lua`), then tells the shell what to draw. `quickshell/launcher/Switcher.qml` only shows the cards with live previews. It appears on the main monitor (see "mainMonitor" above).

## Screenshots and drawing

Print captures an area, Shift+Print the current monitor, Ctrl+Print all of them. The screen freezes, so menus and video hold still while you choose (`quickshell/capture/Capture.qml`).

- Click a highlighted window, or drag an area. Shift makes it square, Ctrl moves it as you drag.
- A magnifier shows the pixel and colour under the cursor. Scroll resizes it, Ctrl+scroll zooms.
- Enter takes the hovered window, Space everything, the backtick key this monitor.
- Esc or right click cancels.

In area mode there's also a drawing toolbar, so you can mark up the frozen screen before taking the shot. Press V to go back to selecting.

| Key | Tool | Key | Tool |
|---|---|---|---|
| A | Arrow | N | Numbered step |
| R | Rectangle | H | Highlight |
| E | Ellipse | B | Blur |
| P | Pen | X | Pixelate |
| T | Text | S | Smart eraser |

1 to 3 set the line thickness, Ctrl+Z undoes. The smart eraser fills with the colour where you started.

Shots are saved to `~/Pictures/Screenshots` and copied to the clipboard. A thumbnail appears in the corner for seven seconds. Drag it into an app, or click it to open the editor (`Editor.qml`), which adds select and crop tools. The editor saves over the original file.

The freeze uses `grim`, cropping uses ImageMagick, and colours are read by `capture/pixels.py`. The editor also needs `ffmpeg` for colours, text copying needs `tesseract`, and QR scanning needs `zbarimg` from the `zbar` package.

To change the save folder, edit `saveDir` in `Capture.qml`. Drawing colours are the `colours` list in `Ink.qml`.

IPC: `capture start shot` (also `screen`, `all`, `pick`, `ocr`, `qr`), `capture edit <file>`.

## Lock screen

Press Super+L. It also locks before sleep and after 10 idle minutes, and the screens turn off after 15 (`hypr/hypridle.conf`).

The lock screen checks your password with the PAM rules in `/etc/pam.d/hyprlock`, which the `hyprlock` package provides. Cinder never runs hyprlock itself, but the installer adds the package for that file. Without it your password won't be accepted.

Type and press Enter. Esc or Ctrl+U clears. Every monitor shows the sky and a clock. The main monitor also shows music controls, unread Discord DMs and notifications that arrived since you locked, with their text. Turn on privacy mode to hide the text.

The main monitor is `home` in `quickshell/lock/Lock.qml`. Change it, or you won't see that part.

This is a real Wayland session lock. If Quickshell crashes while locked, the screen stays locked. Once it's started again it takes over the lock, using a marker file in `$XDG_RUNTIME_DIR`. `qs ipc call lock unlock` unlocks without a password. That's handy from a text console if you get stuck, and it also means any program running as you can do it.

To see the design without locking: `qs ipc call lock preview true`.

## Login screen

This is optional and needs root. It looks like the lock screen and logs you in through greetd (`quickshell/greeter/Greeter.qml`).

Run `bin/install-greeter` to install it. It replaces the Ly login manager on tty2 from the next boot. `bin/install-greeter --undo` switches back to Ly. If the screen misbehaves, Ctrl+Alt+F1 gives you a text login.

The greeter can't read your home folder, so it runs from a copy in `/usr/local/share/cinder`. Run the installer again after changing the shell or theme. `config/` isn't copied, so its sky uses the location in `quickshell/background/config.json`.

Change `home` in `Greeter.qml` to your main monitor. With several monitors and no match, there are no restart and shut down buttons. The session it starts is `start-hyprland`, unless `CINDER_SESSION` says otherwise.

## Background sky

The wallpaper is a shader, a small program on the graphics card that draws slowly flowing colour (`quickshell/background/`). The colours depend on where the sun is. The shell calculates that from your coordinates once a minute, with no internet needed.

Each colour scheme in `theme/schemes/` has a `skyKeys` list: four colours for each of several sun heights. The shell blends between the two nearest.

It also reacts to sound. `cava` listens to your audio output, and the flow speeds up and brightens a little with music.

To save power it stops entirely while the focused workspace has a fullscreen window, and the covered monitor fades to black. Remote desktop monitors get a flat colour.

### Settings

Your location goes in `config/local.json`. Copy `config/local.example.json` and fill in `location`. Without it, `quickshell/background/config.json` is used, which points at Greenwich. The sun widgets, weather and night light all use the same value.

The rest is in `config.json`:

| Key | Meaning |
|---|---|
| `fps` | Frames per second |
| `renderScale` | Draw at this fraction of full resolution |
| `waveScaleMm` | Size of the waves. Bigger is calmer |
| `nightLight` | See below |

The sky is laid out in millimetres, so it continues across monitors of different sizes. Run `bin/calibrate-bg` to line up the gap, which saves to `calibration.json`.

If you edit `shaders/flow.frag`, run `bin/build-shaders`.

Preview another time of day with `qs ipc call background setHour 17.5`, and go back with `setHour -1`.

## Night light

The screen gets warmer as the sun sets (`quickshell/background/NightLight.qml`). It drives `hyprsunset`, which runs as a systemd user service.

| Key under `nightLight` | Meaning |
|---|---|
| `enabled` | On at start |
| `day`, `sunset`, `night` | Colour temperature in kelvin. Lower is warmer |
| `dayElev`, `nightElev` | Sun heights in degrees where warming starts and ends |
| `warmUi` | Dim the accent colours in the evening |

It won't change while a fullscreen window has focus, so colours don't shift in the middle of a game. The control center switch lasts until the shell reloads.

IPC: `nightlight status`, `nightlight set 4500` to hold a value, `nightlight set 0` to follow the sun again.

## Make it yours

A short checklist after cloning:

1. Put your monitors in `hypr/modules/monitors.lua`.
2. If your main monitor isn't your largest, set `"mainMonitor"` in `quickshell/background/config.json`.
3. Create `config/local.json` with your location.
4. Use "Edit Widgets" in the side panel to drop widgets you can't use.

For looks, start with `theme/`. For layout, the numbers at the top of each QML file are usually the ones you want.
