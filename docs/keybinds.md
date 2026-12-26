# Keybinds

Press `SUPER + F1` for a searchable list. It reads the live binds from Hyprland, so it matches
what you actually have. `SUPER` is the Windows key.

In a terminal, `keybinds` prints the same list, including a few shell and Kitty keys. The
script is `bin/keybinds`. The binds themselves are in `hypr/modules/binds.lua`.

## Apps

| Keys | Action |
|---|---|
| `SUPER + F1` | Show this keybind list |
| `SUPER + Enter` | Terminal (kitty) |
| `SUPER + E` | File manager (Dolphin) |
| `SUPER + R` | App launcher |
| `SUPER + C` | Calendar and notifications |
| `SUPER + W` | Edit desktop widgets |
| `SUPER + L` | Lock the screen |
| `Print` | Screenshot a region, then edit or save |
| `SHIFT + Print` | Screenshot this monitor |
| `CTRL + Print` | Screenshot all monitors |

## Shell

| Keys | Action |
|---|---|
| `SUPER + A` | Control center |
| `SUPER + N` | Side panel with notifications and widgets |
| `SUPER + SHIFT + P` | Privacy mode on or off |

Privacy mode hides notification text and images.

## Windows

| Keys | Action |
|---|---|
| `SUPER + Q` | Close |
| `SUPER + V` | Toggle floating or tiled |
| `SUPER + F` | Fullscreen |
| `SUPER + P` | Pseudo-tile (keep size in tile) |
| `SUPER + J` | Flip the tiling split direction |
| `SUPER + X` | Send to the other side (desk or VNC) |
| `ALT + Tab` | Switch to the next recent window |
| `ALT + SHIFT + Tab` | Switch back |

Windows float by default. `SUPER + X` only does something during a VNC session.

## Focus

| Keys | Action |
|---|---|
| `SUPER + Left` | Window to the left |
| `SUPER + Right` | Window to the right |
| `SUPER + Up` | Window above |
| `SUPER + Down` | Window below |

## Workspaces

| Keys | Action |
|---|---|
| `SUPER + 1` to `0` | Go to workspace 1 to 10 |
| `SUPER + SHIFT + 1` to `0` | Move window to workspace 1 to 10 |
| `SUPER + S` | Show or hide the scratchpad |
| `SUPER + SHIFT + S` | Move window to the scratchpad |
| `SUPER + Scroll down` | Next workspace |
| `SUPER + Scroll up` | Previous workspace |

On the VNC screen, the number keys mean workspaces 11 to 20.

## Mouse

| Keys | Action |
|---|---|
| `SUPER + Left drag` | Move a window |
| `SUPER + Right drag` | Resize a window |

## Notifications

| Keys | Action |
|---|---|
| `SUPER + D` | Do Not Disturb on or off |
| `SUPER + ALT + 1` to `4` | Run action 1 to 4 on the newest notification with actions |
| `SUPER + ALT + R` | Type a reply |
| `SUPER + ALT + X` | Dismiss the newest |

The newest card with actions shows these numbers on it. They work over fullscreen games too.

## Media and sound

| Keys | Action |
|---|---|
| `SUPER + M` | Mute the mic |
| Volume up / down keys | Volume, 5% a step, capped at 100% on the way up |
| Mute key | Mute |
| Mic mute key | Mute the mic |
| Play / Pause key | Play or pause |
| Next / Previous keys | Next or previous track |

## Monitors and light

| Keys | Action |
|---|---|
| `SUPER + F6` or brightness up key | Monitor brightness up |
| `SUPER + F5` or brightness down key | Monitor brightness down |
| `SUPER + ALT + L` | LED strip on or off |
| `SUPER + ALT + =` | LED strip brighter |
| `SUPER + ALT + -` | LED strip dimmer |

Monitor brightness needs monitors that support DDC/CI. The LED keys are for a Yeelight strip.

## Keyboard layout

| Keys | Action |
|---|---|
| `SUPER + Space` | Switch layout (US or Polish) |

## How Alt-Tab works

Hold Alt and press Tab to walk through your windows, most recent first, across all workspaces
and monitors. Let go of Alt to switch.

| While switching | Action |
|---|---|
| `Tab` | Next |
| `SHIFT + Tab` | Back |
| `Escape` | Cancel |
| Click a card | Switch to it |

Hyprland runs the switch in `binds.lua`, using a temporary mode called a submap. It watches for
the raw Alt release, because a normal release bind doesn't fire here.
`quickshell/launcher/Switcher.qml` only draws the cards. During a VNC session, picking a window
from the other side brings it to you first.

## Changing a bind

Add or edit a `bind(...)` line in `hypr/modules/binds.lua`. The third argument is the
description, written as `"Category: what it does"`. The cheat sheet picks it up.
