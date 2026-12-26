# Theming

Cinder keeps its colours in one scheme file and its fonts in another. `bin/apply-theme` turns
them into config for every app. You change the source, run one command, and the desktop follows.

| File | What it is |
|---|---|
| `theme/schemes/*.json` | The colour schemes |
| `theme/current.json` | A link to the active scheme |
| `theme/fonts.json` | Fonts and sizes |
| `theme/foreign.json` | Border reds for windows owned by another Linux user |

The repo has to live at `~/dotfiles`. The scripts and the shell look for it there.

## Switching schemes

```
apply-theme rosewood     # switch and apply
apply-theme              # re-apply the current one
```

`apply-theme` is on your PATH once `bash/bashrc` is linked. Otherwise run
`~/dotfiles/bin/apply-theme`.

| Scheme | Look |
|---|---|
| `cinder` | Deep orange-brown with an orange accent |
| `rosewood` | Built on `#7a3c3e`, with a rose accent |

## Colour roles

These live under `colors` in a scheme.

| Role | What it paints |
|---|---|
| `bg` | Deepest background: terminal, app content, input fields |
| `surface` | Panels, popups, cards, app headers and sidebars |
| `overlay` | Hover and selected rows, slider tracks, buttons in KDE apps |
| `bar` | The top bar. Also the VS Code status bar |
| `barBorder` | The line under the bar, some outlines, text selection in web pages and VS Code |
| `titleActive`, `titleInactive` | KDE window title colours |
| `titleText`, `titleTextDim` | Text on titles |
| `titleBar` | KDE header areas and the VS Code title bar |
| `border` | Unfocused window borders and card outlines |
| `borderActive` | Focused window border |
| `text` | Main text |
| `textDim` | Secondary text |
| `textMute` | Hints, placeholders, disabled text |
| `accent` | Highlights, selections, links, the active thing |
| `accentDim` | Quiet accent fill, like a hovered button |
| `accent2` | Second accent: the text cursor, visited links, extra highlights |
| `onAccent` | Text on top of `accent` |
| `success`, `warn`, `error` | Status colours |
| `info` | The terminal's blue, type names in code |

Two optional extras sit next to `colors`:

- `ansi.magenta` and `ansi.cyan` set those two terminal colours.
- `dark: false` tells GTK to prefer a light look.

## Glass levels

`glass` holds opacity values from 0 to 1. Hyprland blurs whatever is behind.

| Key | Used by |
|---|---|
| `bar` | The top bar when windows are open but not touching it |
| `popup` | Popups, widgets, notifications, launcher, lock screen, fuzzel |
| `window` | Kitty and VS Code |
| `title` | The VS Code title bar |
| `code` | Optional. VS Code only, instead of `window` |
| `discord` | Optional. Discord's frame, 0.55 if unset |

The bar turns solid when a window touches it. On an empty workspace it's almost invisible.

## The sky

`skyKeys` colours the animated background. It's a list of moments, ordered by the sun's height.

```json
{ "elev": 0, "name": "sunset", "c0": "#180d09", "c1": "#3f1f12", "c2": "#b84a1c", "c3": "#f0883e" }
```

`elev` is degrees above the horizon. `c0` to `c3` go from darkest to brightest. The shell works
out where the sun is at your location and blends the two nearest entries.

The shipped schemes also have a `sky` block (`top`, `bottom`, `glow1`, `glow2`). Nothing reads
it at the moment.

## Live sky tint

`quickshell/theme/Theme.qml` shifts some colours through the day:

- `accent`, `accent2`, `accentDim`, `borderActive`, `border` and `barBorder` take the hue of
  the sky's brightest colour (`c3`). Saturation and lightness stay as you wrote them.
- `accent`, `accent2` and `borderActive` also dim a little at night. Set
  `nightLight.warmUi` to `false` in `quickshell/background/config.json` to stop the dimming.

The tint reaches the shell, Hyprland's window borders and Discord. Other apps keep the
colours from the scheme file.

## Fonts

```json
"ui":    { "family": "Fredoka", "size": 11, "weight": 500 },
"mono":  { "family": "GoogleSansCode Nerd Font", "size": 11, "weight": 400 },
"title": { "family": "Fredoka", "size": 13, "weight": 500 }
```

`fallback` lists fonts for scripts Fredoka doesn't cover. `emoji` picks the emoji font. After
editing, run `apply-theme`.

The variable Fredoka is in `fonts/fredoka/`. `bin/fredoka-static` makes two more families from
it, in `~/.local/share/fonts/fredoka-static`:

| Family | Why it exists |
|---|---|
| `Fredoka Static` | Discord Phoenix ignores a variable font's weight, so it needs fixed cuts |
| `Fredoka UI` | For Qt, KDE and Hyprland dialogs. Its Bold is drawn at Medium, because real Fredoka Bold is too heavy for labels |

If you change `ui` to another font, that font is used everywhere and these two are skipped. If
the Discord font changes, `apply-theme` tells you to run `bin/sunbird-build`.

## What apply-theme writes

**Don't edit these by hand.** The next run overwrites them. Change the scheme, `fonts.json` or
`bin/apply-theme` instead.

| For | Files |
|---|---|
| Hyprland | `hypr/modules/theme.lua` |
| Hyprland's own dialogs (password prompt) | `hypr/hyprtoolkit.conf` |
| Kitty | `kitty/theme.conf` |
| Shell prompt, `ls`, eza, fzf, grep, man | `bash/theme.sh` |
| Fuzzel | `fuzzel/fuzzel.ini` |
| Fontconfig | `fontconfig/fonts.conf` |
| GTK 3 and 4 | `gtk-3.0/` and `gtk-4.0/` (`settings.ini`, `gtk.css`) |
| Qt 6 | `qt6ct/qt6ct.conf`, `qt6ct/colors/theme.conf` |
| KDE apps | `kde/kdeglobals`, `~/.local/share/color-schemes/<name>.colors` |
| Icons | `~/.local/share/icons/Cinder/` |
| Helium | `helium/theme/manifest.json`, `helium/newtab/cinder.js`, `helium/sites/cinder.css`, `helium/sites/composer-theme.txt` |
| Dark Reader (if the installer fetched it) | `helium/darkreader/background/index.js` |
| VS Code (Code - OSS) | `vscode/theme/themes/cinder-color-theme.json`, `vscode/inject/scheme.css` |
| Spotify | `spicetify/Themes/Cinder/color.ini` |
| Discord | `discord/phoenix/fonts.txt`, `~/.config/discord/phoenix/sunbird/themes/cinder.theme.css` |
| Fastfetch | `fastfetch/config.jsonc` (and re-tints your logo) |

It also sets the GTK theme, fonts, icons and light/dark preference with `gsettings`. It builds
shaders, refreshes the font cache, reloads Hyprland and reloads Kitty. Hyprland is only
reloaded if the config checks out.

## Icons, KDE, Qt and GTK

**Icons.** The `Cinder` icon theme is Adwaita's folder, file type and device icons with the
blues turned to your accent hue. Everything else comes from Adwaita, then Breeze Dark.

**Qt.** `QT_QPA_PLATFORMTHEME=qt6ct` is set in `hypr/modules/env.lua`. Qt apps use the Fusion
style with the scheme's palette.

**KDE.** Apps like Dolphin and EasyEffects take their colours from `kdeglobals` and a matching
`.colors` file, not from qt6ct. `QT_QUICK_CONTROLS_STYLE=org.kde.desktop` makes Kirigami apps
follow it too. `bin/cinder-install` links `kde/kdeglobals` to `~/.config/kdeglobals`.

**GTK.** GTK 3 needs the `adw-gtk3` theme for the colours to apply. All corners are square.

**Password prompt.** `hyprpolkitagent` is built on hyprtoolkit, which reads
`hypr/hyprtoolkit.conf`.

## After switching

| App | What to do |
|---|---|
| Shell, Hyprland, Kitty, Discord | Nothing, they update live |
| New colours in your prompt | Open a new terminal |
| Fuzzel | Nothing, it reads the config each time |
| Dolphin, EasyEffects, other Qt, KDE and GTK apps | Restart the app. EasyEffects keeps running in the background, so quit it fully |
| Password prompt | Log out and back in, or restart `hyprpolkitagent` |
| Helium | Restart it |
| VS Code | Reload the window |
| Spotify | Run `bin/spotify-mod` |
| Login screen | Run `bin/install-greeter` again |

## Making a new scheme

1. Copy a complete one: `cp theme/schemes/cinder.json theme/schemes/moss.json`.
2. Change `name`. KDE uses it as the colour scheme's name.
3. Change the colours. Keep every key in `colors`, since a missing one breaks the run.
4. Change `skyKeys` so the background and the live tint match.
5. Run `apply-theme moss`.

While you tweak, run `apply-theme` again after each save. The shell picks up colour changes on
its own.

To preview the sky at another time of day, run `qs ipc call background setHour 19.5`. Use `-1`
to go back to the real time.
