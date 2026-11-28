------------------
---- AUTOSTART ----
------------------

-- See https://wiki.hypr.land/configuring/core/autostart/

-- theme.lua owns the dark/light state so this handler can re-read the stored
-- preference without duplicating the palette/toggle logic.
local theme = require("modules.theme")

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
hl.on("hyprland.start", function()
    hl.exec_cmd("systemctl --user start hyprpolkitagent")

    -- The session bus is up now: re-read the stored preference (the
    -- parse-time read may have failed) and publish it for GTK/Ghostty/VS Code —
    -- first login normalizes an unset preference to dark. flexoki-toggle
    -- seeds VS Code's theme too; --no-reload avoids reloading the config from
    -- inside its own startup event.
    local mode = theme.detect_mode()
    if mode ~= theme.get_mode() then theme.apply_theme(mode) end
    local scheme = (theme.get_mode() == "dark") and "dark" or "light"
    hl.exec_cmd("flexoki-toggle " .. scheme .. " --no-reload")

    -- Guarded: if this handler ever runs again (config reload), don't stack
    -- a second bar / second udiskie on top of the running ones.
    hl.exec_cmd("pgrep -f '[u]diskie' >/dev/null || udiskie")
    hl.exec_cmd("pgrep -x waybar  >/dev/null || waybar")
    hl.exec_cmd("pgrep -x hyprpaper >/dev/null || hyprpaper")
end)
