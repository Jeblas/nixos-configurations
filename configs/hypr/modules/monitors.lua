------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/configuring/core/monitors/
--
-- Device-agnostic layout:
--   * one fallback rule covers every output (DP, eDP, HDMI, ...), so no
--     connector names are hardcoded and ordinary monitors stay extended;
--   * hyprpaper's empty-monitor fallback gives every output the same image;
--   * outputs that look like a TV (HDMI connector, or "TV" in the EDID
--     description) mirror the primary display at runtime. If the TV is the
--     only output -- e.g. a Pi plugged straight into one -- it stays a
--     normal desktop instead of mirroring itself.

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- Detection is intentionally broad: HDMI connector name OR "TV" in the EDID
-- description (exposed here as monitor.description). If a regular monitor on
-- HDMI should stay extended, drop the name match and filter on EDID only:
--
--     return description:find("tv", 1, true) ~= nil
--
-- Some TVs only report a brand in EDID (e.g. "Samsung"), so EDID-only may
-- need a small allowlist of descriptions or serial numbers added here.
local function looks_like_tv(monitor)
    local name = (monitor.name or ""):lower()
    local description = (monitor.description or ""):lower()
    return name:match("^hdmi") ~= nil or description:find("tv", 1, true) ~= nil
end

local function is_internal(monitor)
    local name = (monitor.name or ""):lower()
    return name:match("^edp") ~= nil
        or name:match("^lvds") ~= nil
        or name:match("^dsi") ~= nil
end

-- Prefer an internal laptop panel; otherwise use the lowest-ID non-TV output.
local function is_better_primary(candidate, current)
    if current == nil then return true end
    if is_internal(candidate) ~= is_internal(current) then
        return is_internal(candidate)
    end
    return (candidate.id or 0) < (current.id or 0)
end

local applying = false

local function mirror_tvs_to_primary()
    -- hl.monitor() triggers monitor.layout_changed; avoid re-entering.
    if applying then return end

    local monitors = hl.get_monitors()
    local primary = nil
    for _, monitor in ipairs(monitors) do
        if not looks_like_tv(monitor) and is_better_primary(monitor, primary) then
            primary = monitor
        end
    end

    -- A TV on its own (Pi -> TV) is the desktop; there is nothing to mirror.
    if primary == nil then return end

    applying = true
    for _, monitor in ipairs(monitors) do
        if looks_like_tv(monitor)
            and monitor.name ~= primary.name
            and not monitor.is_mirror
        then
            hl.monitor({
                output   = monitor.name,
                mode     = "preferred",
                position = "auto",
                scale    = "auto",
                mirror   = primary.name,
            })
        end
    end
    applying = false
end

hl.on("hyprland.start", mirror_tvs_to_primary)
hl.on("config.reloaded", mirror_tvs_to_primary)
hl.on("monitor.added", mirror_tvs_to_primary)
hl.on("monitor.removed", mirror_tvs_to_primary)
hl.on("monitor.layout_changed", mirror_tvs_to_primary)
