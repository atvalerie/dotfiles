-- Hyprland entry point. Each concern lives in its own module under modules/.
-- Managed in ~/dotfiles (symlinked to ~/.config/hypr). See ~/dotfiles/docs.

local dir = os.getenv("HOME") .. "/.config/hypr/"
package.path = dir .. "?.lua;" .. dir .. "?/init.lua;" .. package.path

require("modules.monitors")
require("modules.vnc")
require("modules.env")
require("modules.look")
require("modules.input")
require("modules.windows")
require("modules.foreign")
require("modules.fit")
require("modules.binds")
require("modules.autostart")
