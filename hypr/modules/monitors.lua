-- DP-1: AOC 24G2W, 530x300mm, left, top-aligned.
-- DP-2: Samsung Odyssey G5, 600x340mm, right.
hl.monitor({ output = "DP-1", mode = "1920x1080@165",    position = "0x0",    scale = 1 })
hl.monitor({ output = "DP-2", mode = "2560x1440@164.84", position = "1920x0", scale = 1 })

-- Fallback for anything else plugged in.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
