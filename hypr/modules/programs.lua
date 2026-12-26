-- Default programs, shared by binds and autostart.
return {
    terminal    = "kitty",
    fileManager = "dolphin",
    menu        = "fuzzel",
    screenshot  = os.getenv("HOME") .. "/dotfiles/bin/screenshot",
}
