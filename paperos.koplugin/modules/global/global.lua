local WifiState = require("common/wifi_state")

local M = {}
local initialized = false

local PATCH_MODULES = {
    night_mode_schedule          = "modules/global/patches/night_mode_schedule",
    warmth_schedule              = "modules/global/patches/warmth_schedule",
    brightness_schedule          = "modules/global/patches/brightness_schedule",
    cloud_storage_home           = "modules/global/patches/cloud_storage_home",
    kindle_autosuspend_resume    = "modules/global/patches/kindle_autosuspend_resume",
    kindle_battery_capacity      = "modules/global/patches/kindle_battery_capacity",
    kindle_network_profile_guard = "modules/global/patches/kindle_network_profile_guard",
    kindle_wakeup_recovery       = "modules/global/patches/kindle_wakeup_recovery",
    kobo_bluetooth_fix           = "modules/global/patches/kobo_bluetooth_fix",
    incognito_mode               = "modules/global/patches/incognito_mode",
}

local function getFullRefreshMode()
    local g = rawget(_G, "G_reader_settings")
    return (g and type(g.isTrue) == "function" and g:isTrue("avoid_flashing_ui")) and "ui" or "full"
end

local function run_patch(logger, plugin, feature, fn)
    local prev_plugin = rawget(_G, "__ZEN_UI_PLUGIN")
    _G.__ZEN_UI_PLUGIN = plugin
    local ok, err = pcall(fn)
    _G.__ZEN_UI_PLUGIN = prev_plugin
    if not ok and logger then
        logger.warn("global patch failed", feature, err)
    end
    return ok
end

local function load_patch(feature)
    local module_name = PATCH_MODULES[feature]
    if not module_name then return nil end
    local ok, patch_fn = pcall(require, module_name)
    if not ok then return nil end
    -- Patch modules may return a plain function or a table with an `apply` key
    if type(patch_fn) == "table" and type(patch_fn.apply) == "function" then
        return patch_fn.apply
    end
    if type(patch_fn) == "function" then return patch_fn end
    return nil
end

function M.init(logger, plugin)
    if initialized then return true end

    for _, feature in ipairs({
        "night_mode_schedule",
        "warmth_schedule",
        "brightness_schedule",
        "cloud_storage_home",
        "kindle_autosuspend_resume",
        "kindle_battery_capacity",
        "kindle_wakeup_recovery",
        "kindle_network_profile_guard",
        "incognito_mode",
    }) do
        local patch_fn = load_patch(feature)
        if patch_fn then
            run_patch(logger, plugin, feature, patch_fn)
        end
    end

    -- Hook the global Resume broadcast so schedules are independent of the
    -- active widget. This also covers Android, which broadcasts Resume without
    -- going through Device:_afterResume.
    local Device = require("device")
    local UIManager = require("ui/uimanager")
    if Device.isKobo and Device:isKobo() then
        local ok_nm, nm = pcall(require, "ui/network/manager")
        if ok_nm and nm then
            pcall(function()
                require("modules/menu/network_adapters/kobo").install(nm)
            end)
        end
        if Device.isMTK and Device:isMTK() then
            local kobo_bluetooth_fix_fn = load_patch("kobo_bluetooth_fix")
            if kobo_bluetooth_fix_fn then
                run_patch(logger, plugin, "kobo_bluetooth_fix", kobo_bluetooth_fix_fn)
            end
        end
    end
    local NIGHT_SCHEDULE_STATES = { "__ZEN_UI_NIGHT_SCHEDULE" }
    local FRONTLIGHT_SCHEDULE_STATES = {
        "__ZEN_UI_BRIGHTNESS_SCHEDULE",
        "__ZEN_UI_WARMTH_SCHEDULE",
    }
    local SCHEDULE_STATES = {
        "__ZEN_UI_NIGHT_SCHEDULE",
        "__ZEN_UI_BRIGHTNESS_SCHEDULE",
        "__ZEN_UI_WARMTH_SCHEDULE",
    }

    local function reschedule_states(states)
        for _i, name in ipairs(states) do
            local state = rawget(_G, name)
            if type(state) == "table" then
                local fn = state.force_reschedule or state.reschedule
                -- Avoid redundant synchronous LIPC writes while Kindle powerd is waking.
                if name ~= "__ZEN_UI_NIGHT_SCHEDULE" and Device.isKindle and Device:isKindle() then
                    fn = state.reschedule
                end
                if type(fn) == "function" then pcall(fn) end
            end
        end
    end

    local function reschedule_schedules()
        reschedule_states(NIGHT_SCHEDULE_STATES)
    end

    local function reapply_frontlight_schedules()
        reschedule_states(FRONTLIGHT_SCHEDULE_STATES)
    end

    local function schedule_resume_reapply()
        UIManager:unschedule(reschedule_schedules)
        UIManager:unschedule(reapply_frontlight_schedules)
        UIManager:scheduleIn(0.1, reschedule_schedules)
        -- Frontlight waits: some ignore writes immediately after resume.
        UIManager:scheduleIn(1.5, reapply_frontlight_schedules)
    end

    if type(UIManager.broadcastEvent) == "function" then
        local orig_broadcastEvent = UIManager.broadcastEvent
        UIManager.broadcastEvent = function(self, event, ...)
            local handler = event and event.handler
            -- Status bars read cached Wi-Fi state; any network change or wake re-probes it.
            if handler == "onResume" or (type(handler) == "string" and handler:find("^onNetwork")) then
                WifiState.invalidate()
            end
            if handler == "onResume" then
                schedule_resume_reapply()
            elseif event and event.handler == "onSuspend" then
                UIManager:unschedule(reschedule_schedules)
                UIManager:unschedule(reapply_frontlight_schedules)
            end
            return orig_broadcastEvent(self, event, ...)
        end
    end

    if type(Device._beforeSuspend) == "function" then
        local orig_beforeSuspend = Device._beforeSuspend
        Device._beforeSuspend = function(self, ...)
            for _i, name in ipairs(SCHEDULE_STATES) do
                local state = rawget(_G, name)
                if type(state) == "table" and type(state._on_suspend) == "function" then
                    pcall(state._on_suspend)
                end
            end
            return orig_beforeSuspend(self, ...)
        end
    end

    -- Reconcile night mode after a crash. On HW-invert devices (e.g. Kindle) the
    -- framebuffer EPDC inversion flag persists at the OS level across restarts,
    -- but G_reader_settings.night_mode is only flushed on a clean exit. A crash
    -- leaves the real HW flag and the saved setting out of sync, so the screen
    -- can be dark while the toggle reads unchecked (or vice versa) with no way to
    -- recover. Treat the saved setting as the source of truth and re-write the HW
    -- flag to match.
    if Device.canHWInvert and Device:canHWInvert() then
        local Screen = Device.screen
        if type(Screen.getHWNightmode) == "function"
            and type(Screen.setHWNightmode) == "function" then
            local want = G_reader_settings:isTrue("night_mode")
            local ok_hw, hw = pcall(Screen.getHWNightmode, Screen)
            if ok_hw and hw ~= want then
                Screen.night_mode = want
                pcall(Screen.setHWNightmode, Screen, want)
                require("ui/uimanager"):setDirty("all", getFullRefreshMode())
            end
        end
    end

    initialized = true
    return true
end

return M
