local UIManager = require("ui/uimanager")

local Refresh = {
    ui_transition_count = 0,
}

local function resolve_dimen(widget, region_fn_or_dimen)
    if type(region_fn_or_dimen) == "function" then
        return region_fn_or_dimen()
    elseif region_fn_or_dimen ~= nil then
        return region_fn_or_dimen
    elseif type(widget) == "table" and widget.dimen then
        return widget.dimen
    end
    return nil
end

--- Instant zero-flash A2/DU partial update for sliders, steppers, and pills.
function Refresh:fast(widget, region_fn_or_dimen)
    if type(region_fn_or_dimen) == "string" then
        UIManager:setDirty(widget, region_fn_or_dimen)
        return "fast"
    end
    UIManager:setDirty(widget, function()
        return "fast", resolve_dimen(widget, region_fn_or_dimen)
    end)
    return "fast"
end

--- Standard UI partial update with automatic anti-ghosting flashui governor.
function Refresh:ui(widget, region_fn_or_dimen, settings)
    self.ui_transition_count = self.ui_transition_count + 1
    local flash_interval = (settings and settings.flash_every_n)
    if flash_interval == nil then
        flash_interval = 12
    end

    local mode = "ui"
    if flash_interval > 0 and self.ui_transition_count >= flash_interval then
        self.ui_transition_count = 0
        mode = "flashui"
    end

    UIManager:setDirty(widget, function()
        return mode, resolve_dimen(widget, region_fn_or_dimen)
    end)
    return mode
end

--- Full waveform clear to eliminate e-ink ghosting or apply night mode cleanly.
function Refresh:full(widget)
    self.ui_transition_count = 0
    UIManager:setDirty(widget or "all", "full")
    return "full"
end

return Refresh
