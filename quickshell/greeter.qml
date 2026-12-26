//@ pragma UseQApplication
//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
// Login screen entry point (not the desktop shell, which is shell.qml):
//   quickshell -p <cinder root>/quickshell/greeter.qml
// started by greeter/hyprland.lua under greetd; see bin/install-greeter.
import Quickshell
import qs.greeter

ShellRoot {
    Greeter {}
}
