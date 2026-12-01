local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Refresh = require("core/refresh")

local Screen = Device.screen

local function safe_require(name)
    local ok, mod = pcall(require, name)
    if ok then
        return mod
    end
    return nil
end

local Hardware = {}

local function clamp(val, lo, hi)
    if val < lo then return lo end
    if val > hi then return hi end
    return val
end

function Hardware:getPowerDevice()
    local ok, powerd = pcall(function() return Device:getPowerDevice() end)
    if ok then
        return powerd
    end
    return nil
end

function Hardware:getBattery()
    local powerd = self:getPowerDevice()
    if not powerd then
        return { percent = 100, charging = false }
    end
    local ok_cap, cap = pcall(function() return powerd:getCapacity() end)
    local ok_chg, chg = pcall(function() return powerd:isCharging() end)
    return {
        percent = (ok_cap and type(cap) == "number") and clamp(math.floor(cap + 0.5), 0, 100) or 100,
        charging = (ok_chg and chg) and true or false,
    }
end

function Hardware:hasFrontlight()
    local ok, has_fl = pcall(function() return Device:hasFrontlight() end)
    return ok and has_fl or false
end

function Hardware:hasNaturalLight()
    local ok, has_nl = pcall(function() return Device:hasNaturalLight() end)
    return ok and has_nl or false
end

function Hardware:getFrontlight()
    if not self:hasFrontlight() then
        return { supported = false, on = false, pct = 0, raw = 0, min = 0, max = 24 }
    end
    local powerd = self:getPowerDevice()
    if not powerd then
        return { supported = false, on = false, pct = 0, raw = 0, min = 0, max = 24 }
    end
    local fl_min = powerd.fl_min or 0
    local fl_max = powerd.fl_max or 24
    local ok_on, is_on = pcall(function() return powerd:isFrontlightOn() end)
    local ok_int, raw = pcall(function() return powerd:frontlightIntensity() end)
    raw = (ok_int and type(raw) == "number") and raw or fl_min
    local span = math.max(1, fl_max - fl_min)
    local pct = clamp(math.floor(((raw - fl_min) / span) * 100 + 0.5), 0, 100)
    return {
        supported = true,
        on = (ok_on and is_on) and true or (raw > fl_min),
        pct = pct,
        raw = raw,
        min = fl_min,
        max = fl_max,
    }
end

function Hardware:setBrightnessPct(pct)
    if not self:hasFrontlight() then
        return false
    end
    local powerd = self:getPowerDevice()
    if not powerd then
        return false
    end
    local fl_min = powerd.fl_min or 0
    local fl_max = powerd.fl_max or 24
    local clamped = clamp(pct, 0, 100)
    local raw = fl_min + math.floor((clamped / 100) * (fl_max - fl_min) + 0.5)
    pcall(function()
        if clamped <= 0 and powerd.turnOffFrontlight then
            powerd:turnOffFrontlight()
        else
            if powerd.turnOnFrontlight and not powerd:isFrontlightOn() then
                powerd:turnOnFrontlight()
            end
            powerd:setIntensity(raw)
        end
    end)
    return true
end

function Hardware:toggleFrontlight()
    if not self:hasFrontlight() then
        return false
    end
    local powerd = self:getPowerDevice()
    if not powerd or not powerd.toggleFrontlight then
        return false
    end
    pcall(function() powerd:toggleFrontlight() end)
    return true
end

function Hardware:getWarmth()
    if not self:hasNaturalLight() then
        return { supported = false, pct = 0, raw = 0, min = 0, max = 100 }
    end
    local powerd = self:getPowerDevice()
    if not powerd then
        return { supported = false, pct = 0, raw = 0, min = 0, max = 100 }
    end
    local w_min = powerd.fl_warmth_min or 0
    local w_max = powerd.fl_warmth_max or 100
    local ok_w, raw = pcall(function() return powerd:frontlightWarmth() end)
    raw = (ok_w and type(raw) == "number") and raw or w_min
    local span = math.max(1, w_max - w_min)
    local pct = clamp(math.floor(((raw - w_min) / span) * 100 + 0.5), 0, 100)
    return {
        supported = true,
        pct = pct,
        raw = raw,
        min = w_min,
        max = w_max,
    }
end

function Hardware:setWarmthPct(pct)
    if not self:hasNaturalLight() then
        return false
    end
    local powerd = self:getPowerDevice()
    if not powerd or not powerd.setWarmth then
        return false
    end
    local w_min = powerd.fl_warmth_min or 0
    local w_max = powerd.fl_warmth_max or 100
    local clamped = clamp(pct, 0, 100)
    local raw = w_min + math.floor((clamped / 100) * (w_max - w_min) + 0.5)
    pcall(function() powerd:setWarmth(raw) end)
    return true
end

function Hardware:applyLightingPreset(preset_id)
    if preset_id == "daylight" or preset_id == "off" then
        self:setBrightnessPct(0)
        if self:hasNaturalLight() then
            self:setWarmthPct(0)
        end
        return true
    elseif preset_id == "indoor" then
        self:setBrightnessPct(45)
        if self:hasNaturalLight() then
            self:setWarmthPct(20)
        end
        return true
    elseif preset_id == "bedtime" then
        self:setBrightnessPct(20)
        if self:hasNaturalLight() then
            self:setWarmthPct(85)
        end
        return true
    end
    return false
end

function Hardware:isWifiOn()
    local NetworkMgr = safe_require("ui/network/manager")
    if not NetworkMgr or not NetworkMgr.isWifiOn then
        return false
    end
    local ok, res = pcall(function() return NetworkMgr:isWifiOn() end)
    return ok and res or false
end

function Hardware:toggleWifi(callback)
    local NetworkMgr = safe_require("ui/network/manager")
    if not NetworkMgr then
        if callback then callback(false) end
        return false
    end
    pcall(function()
        if NetworkMgr.toggleWifiOn then
            NetworkMgr:toggleWifiOn(callback)
        elseif self:isWifiOn() and NetworkMgr.turnOffWifi then
            NetworkMgr:turnOffWifi(callback)
        elseif NetworkMgr.turnOnWifi then
            NetworkMgr:turnOnWifi(callback)
        end
    end)
    return true
end

function Hardware:isNightMode()
    if G_reader_settings and G_reader_settings.isTrue then
        return G_reader_settings:isTrue("night_mode")
    end
    return false
end

function Hardware:toggleNightMode()
    local new_val = not self:isNightMode()
    pcall(function()
        if Screen.toggleNightMode then
            Screen:toggleNightMode()
        end
        if G_reader_settings and G_reader_settings.saveSetting then
            G_reader_settings:saveSetting("night_mode", new_val)
        end
        UIManager:broadcastEvent(Event:new("ToggleNightMode", new_val))
    end)
    Refresh:full("all")
    return new_val
end

function Hardware:isLandscape()
    local ok, mode = pcall(function() return Screen:getRotationMode() end)
    if not ok or type(mode) ~= "number" then
        return false
    end
    local landscape_cw = Screen.DEVICE_ROTATED_CLOCKWISE or 1
    local landscape_ccw = Screen.DEVICE_ROTATED_COUNTER_CLOCKWISE or 3
    return mode == landscape_cw or mode == landscape_ccw
end

function Hardware:toggleRotation()
    local upright = Screen.DEVICE_ROTATED_UPRIGHT or 0
    local clockwise = Screen.DEVICE_ROTATED_CLOCKWISE or 1
    local next_mode = self:isLandscape() and upright or clockwise
    pcall(function()
        Screen:setRotationMode(next_mode)
    end)
    return next_mode
end

return Hardware
