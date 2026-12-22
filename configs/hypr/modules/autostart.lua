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
    -- a second bar / second wallpaper daemon on top of the running ones.
    -- `pgrep -x` matches the process name only; with `-f` the guard's own
    -- shell command line would contain the name and skip the launch.
    -- (udiskie is not started here: services.udiskie ships a systemd user
    -- unit that graphical-session.target already pulls in.)
    hl.exec_cmd("pgrep -x waybar  >/dev/null || waybar")
    hl.exec_cmd("pgrep -x hyprpaper >/dev/null || hyprpaper")
end)
