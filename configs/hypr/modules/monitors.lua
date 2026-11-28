------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/configuring/core/monitors/
-- hl.monitor({
--     output   = "",
--     mode     = "preferred",
--     position = "auto",
--     scale    = "auto",
-- })

hl.monitor({ output = "DP-1", mode = "preferred", position = "auto", scale = "auto" })
hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = "auto" })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto", mirror = "DP-1" })
