-- Windows of another Linux user (bin/foreign-user tags them) get a red border.
-- The colours live in ~/dotfiles/theme/foreign.json, shared with the bar.
local f = io.open(os.getenv("HOME") .. "/dotfiles/theme/foreign.json")
local json = f and f:read("*a") or ""
if f then f:close() end
local active   = json:match('"active"%s*:%s*"#(%x+)"')   or "ff2b2b"
local inactive = json:match('"inactive"%s*:%s*"#(%x+)"') or "a31616"

hl.window_rule({
    name  = "foreign-user-border",
    match = { tag = "foreign-user" },
    border_color = { colors = { "rgb(" .. active .. ")" }, inactive = { colors = { "rgb(" .. inactive .. ")" } } },
})
