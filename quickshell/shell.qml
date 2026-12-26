//@ pragma UseQApplication
// greyscale text: the monitors report an RGB subpixel layout and Qt Quick would
// otherwise give every letter a blue left and orange right edge on the glass
//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
// Quickshell entry point (~/.config/quickshell -> ~/dotfiles/quickshell).
import Quickshell
import qs.background
import qs.bar
import qs.widgets
import qs.notifications
import qs.launcher
import qs.capture
import qs.lock
import qs.controlcenter
import qs.sidepanel

ShellRoot {
    Background {}
    NightLight {}
    Bar {}
    Widgets {}
    Notifications {}
    Toasts {}
    CalendarPopup {}
    DiscordPopup {}
    MediaPopup {}
    VncPopup {}
    FoodPopup {}
    ControlCenter {}
    SidePanel {}
    CalendarAlerts {}
    Launcher {}
    Switcher {}
    Capture {}
    Lock {}
}
