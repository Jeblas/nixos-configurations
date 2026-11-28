------------------
----  THEME   ----
------------------

-- Flexoki dark/light, hand-copied from settings/theme/flexoki.nix (this module
-- can't interpolate Nix — keep both variants in sync with that palette).
-- Gradients must use the table form ({ colors = ..., angle = ... }) — a raw
-- "rgba() rgba() 45deg" string is rejected by hl.config with "invalid color".
-- Shadow colors use the 0xRRGGBBAA number form, like the example config.
local themes = {
    dark = {
        -- bg black #100F0F; accents cyan-400 / removed:blue-400 rgba(4385beff) and repplaced with base-900
        active_border   = { colors = { "rgba(3aa99fff)", "rgba(282726ff)" }, angle = 45 },
        inactive_border = "rgba(282726aa)", -- base-900
        shadow          = 0x100f0fee,       -- black
    },
    light = {
        -- bg paper #FFFCF0; accents cyan-600 / blue-600
        active_border   = { colors = { "rgba(24837bff)", "rgba(205ea6ff)" }, angle = 45 },
        inactive_border = "rgba(dad8ceaa)", -- base-150
        shadow          = 0xcecdc366,       -- base-200
    },
}

-- The GNOME color-scheme preference is the single source of truth. The
-- flexoki-toggle script (SUPER+SHIFT+T, the waybar module, the wofi entry)
-- flips it and runs `hyprctl reload`, which re-runs this module and re-applies
-- the mode below. Ghostty and GTK/libadwaita apps read the same preference
-- directly, so everyone agrees on one value.
local current_mode = "dark"

local function detect_mode()
    -- Best effort: the session bus may not exist while the config is parsed.
    local pipe = io.popen("timeout 2 gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null")
    if pipe == nil then return current_mode end
    local value = pipe:read("*l")
    pipe:close()
    if value ~= nil and value:find("prefer-light", 1, true) then return "light" end
    if value ~= nil and value:find("prefer-dark", 1, true) then return "dark" end
    return current_mode
end

local function apply_theme(mode)
    current_mode = mode
    local t = themes[mode]

    -- general + decoration live here (not in LOOK AND FEEL in appearance.lua)
    -- so borders and the shadow can change per mode without clobbering the
    -- rest of the look-and-feel config.
    hl.config({
        general = {
            -- No gaps: windows tile edge to edge.
            gaps_in  = 0,
            gaps_out = 0,

            border_size = 2,

            ["col.active_border"]   = t.active_border,
            ["col.inactive_border"] = t.inactive_border,

            -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
            resize_on_border = false,

            -- Please see https://wiki.hypr.land/configuring/extra/tearing/ before you turn this on
            allow_tearing = false,

            layout = "dwindle",
        },

        decoration = {
            -- Square corners (rounding_power dropped: it only matters when
            -- rounding > 0).
            rounding       = 0,

            -- Change transparency of focused and unfocused windows
            active_opacity   = 1.0,
            inactive_opacity = 1.0,

            shadow = {
                enabled      = true,
                range        = 12,
                render_power = 3,
                color        = t.shadow,
            },

            blur = {
                enabled   = true,
                size      = 3,
                passes    = 1,
                vibrancy  = 0.1696,
            },
        },
    })
end

apply_theme(detect_mode())

-- Flip dark/light. The script writes gsettings and reloads Hyprland; this
-- dispatcher form keeps the work off the compositor's event loop (the wiki
-- warns against blocking inside Lua bind callbacks).
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("flexoki-toggle"))

-- autostart.lua uses these to re-read the preference once the session bus is
-- available, without duplicating the mode state.
local M = {}
M.detect_mode = detect_mode
M.apply_theme = apply_theme
function M.get_mode()
    return current_mode
end

return M
