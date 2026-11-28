---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal = "ghostty"
-- Nautilus is a single-instance GApplication: a plain `nautilus` invocation
-- focuses the existing window. --new-window makes SUPER+E open a fresh one.
local fileManager = "nautilus --new-window"
local menu = "wofi -G --show drun"

-- binds.lua imports this module instead of duplicating the command strings.
return {
    terminal = terminal,
    fileManager = fileManager,
    menu = menu,
}
