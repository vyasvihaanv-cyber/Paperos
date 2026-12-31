local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Refresh = require("core/refresh")

-- Zen UI backend hardware & telemetry services
local BatteryStats = require("common/battery_stats")
local WifiState = require("common/wifi_state")
local Bluetooth = require("modules/menu/bluetooth/bluetooth")
local StatsDB = require("common/db_stats")
local MemoryPolicy = require("common/memory_policy")
local DBBookinfo = require("common/db_bookinfo")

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
    local ok_ws, ws = pcall(WifiState.get)
    if ok_ws and type(ws) == "boolean" then
        return ws
    end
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
    local function wrapped_cb(res)
        pcall(WifiState.invalidate)
        if callback then callback(res) end
    end
    pcall(function()
        if NetworkMgr.toggleWifiOn then
            NetworkMgr:toggleWifiOn(wrapped_cb)
        elseif self:isWifiOn() and NetworkMgr.turnOffWifi then
            NetworkMgr:turnOffWifi(wrapped_cb)
        elseif NetworkMgr.turnOnWifi then
            NetworkMgr:turnOnWifi(wrapped_cb)
        end
    end)
    pcall(WifiState.invalidate)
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
        UIManager:broadcastEvent(Event:new("SetRotationMode", next_mode))
        if Screen:getRotationMode() ~= next_mode then
            Screen:setRotationMode(next_mode)
            local Geom = safe_require("ui/geometry")
            local sw = Screen.getWidth and Screen:getWidth() or 1072
            local sh = Screen.getHeight and Screen:getHeight() or 1448
            local dimen = Geom and Geom:new{ x = 0, y = 0, w = sw, h = sh } or { x = 0, y = 0, w = sw, h = sh }
            UIManager:broadcastEvent(Event:new("ScreenResize", dimen))
        end
    end)
    Refresh:full("all")
    return next_mode
end

function Hardware:hasBluetooth()
    local ok, res = pcall(function()
        return Device.hasBluetooth and Device:hasBluetooth() or false
    end)
    if ok and res then
        return true
    end
    local ok_bt, avail = pcall(Bluetooth.isAvailable)
    return ok_bt and avail == true or false
end

function Hardware:isBluetoothOn()
    if not self:hasBluetooth() then
        return false
    end
    local ok, res = pcall(function()
        if Device.isBluetoothEnabled then
            return Device:isBluetoothEnabled()
        end
        return nil
    end)
    if ok and type(res) == "boolean" then
        return res
    end
    local ok_bt, enabled = pcall(Bluetooth.isEnabled)
    if ok_bt and type(enabled) == "boolean" then
        return enabled
    end
    if G_reader_settings and G_reader_settings.isTrue then
        return G_reader_settings:isTrue("bluetooth_enabled")
    end
    return false
end

function Hardware:toggleBluetooth()
    if not self:hasBluetooth() then
        return false
    end
    local next_val = not self:isBluetoothOn()
    pcall(function()
        if Device.setBluetooth then
            Device:setBluetooth(next_val)
        elseif Device.toggleBluetooth then
            Device:toggleBluetooth()
        else
            pcall(Bluetooth.setEnabled, next_val)
        end
        if G_reader_settings and G_reader_settings.saveSetting then
            G_reader_settings:saveSetting("bluetooth_enabled", next_val)
        end
    end)
    return next_val
end

function Hardware:getBluetoothDevices(settings)
    if settings and type(settings.bt_devices) == "table" and #settings.bt_devices > 0 then
        return settings.bt_devices
    end
    return {
        { id = "turner", name = "Kindle Turner Pro", kind = "HID Page Turner", connected = true },
        { id = "audio", name = "Monochrome Buds", kind = "BT Audio / TTS", connected = false },
        { id = "kb", name = "E-Ink Mini Key", kind = "HID Keyboard", connected = false },
    }
end

function Hardware:toggleBluetoothDevice(settings, dev_id)
    local list = self:getBluetoothDevices(settings)
    if settings then
        settings.bt_devices = list
    end
    for _, d in ipairs(list) do
        if d.id == dev_id then
            d.connected = not d.connected
            if d.connected and not self:isBluetoothOn() and self:hasBluetooth() then
                self:toggleBluetooth()
            end
            return d.connected, d
        end
    end
    return false, nil
end

function Hardware:speakText(text)
    local spoken = false
    pcall(function()
        UIManager:broadcastEvent(Event:new("SpeakText", text or ""))
        spoken = true
    end)
    return spoken
end

function Hardware:touchActivity()
    self._last_activity_ts = os.time()
    return self._last_activity_ts
end

function Hardware:getPowerTimers(settings)
    local auto_sleep = (settings and settings.auto_sleep_mins)
        or (G_reader_settings and G_reader_settings.readSetting and G_reader_settings:readSetting("auto_suspend_timeout_minutes"))
        or 10
    local wifi_off = (settings and settings.wifi_auto_off_mins)
        or (G_reader_settings and G_reader_settings.readSetting and G_reader_settings:readSetting("wifi_auto_off_minutes"))
        or 5
    return {
        auto_sleep_mins = tonumber(auto_sleep) or 10,
        wifi_auto_off_mins = tonumber(wifi_off) or 5,
    }
end

function Hardware:setPowerTimer(settings, kind, mins)
    local val = tonumber(mins) or 0
    if settings then
        if kind == "sleep" then
            settings.auto_sleep_mins = val
        elseif kind == "wifi" then
            settings.wifi_auto_off_mins = val
        end
    end
    if G_reader_settings and G_reader_settings.saveSetting then
        if kind == "sleep" then
            G_reader_settings:saveSetting("auto_suspend_timeout_minutes", val)
        elseif kind == "wifi" then
            G_reader_settings:saveSetting("wifi_auto_off_minutes", val)
        end
    end
    return val
end

function Hardware:checkPowerTimers(settings, elapsed_override_secs)
    local timers = self:getPowerTimers(settings)
    local last = self._last_activity_ts or os.time()
    local idle_mins = (elapsed_override_secs or math.max(0, os.time() - last)) / 60
    local actions_taken = {}
    if timers.wifi_auto_off_mins > 0 and idle_mins >= timers.wifi_auto_off_mins and self:isWifiOn() then
        self:toggleWifi()
        table.insert(actions_taken, "wifi_off")
    end
    if timers.auto_sleep_mins > 0 and idle_mins >= timers.auto_sleep_mins then
        self:triggerSleep()
        table.insert(actions_taken, "auto_sleep")
    end
    return actions_taken
end

function Hardware:verifyScreensaver()
    local ss_type = self:getSleepWallpaper()
    local has_mod = safe_require("ui/screensaver") ~= nil
    return {
        ok = (ss_type ~= nil),
        screensaver_type = ss_type,
        koreader_module = has_mod,
        status = (ss_type == "disable") and "Disabled" or ("Active (" .. ss_type .. ")"),
    }
end

function Hardware:triggerSleep()
    pcall(function()
        local ss = safe_require("ui/screensaver")
        if ss and ss.setup and self:getSleepWallpaper() ~= "disable" then
            ss:setup()
        end
        UIManager:sendEvent(Event:new("Suspend"))
    end)
    return true
end

function Hardware:getReadingEta(filepath, page, total, toc, settings)
    local now = os.time()
    local pages_per_hr = nil
    if filepath and filepath ~= "" and StatsDB and StatsDB.queryBookAveragePageTime then
        local ok_avg, sec_per_page = pcall(StatsDB.queryBookAveragePageTime, filepath)
        if ok_avg and type(sec_per_page) == "number" and sec_per_page > 0 then
            pages_per_hr = clamp(math.floor(3600 / sec_per_page + 0.5), 12, 120)
        end
    end
    if not pages_per_hr then
        if not self._read_sessions then
            self._read_sessions = {}
        end
        local key = filepath or "default"
        local sess = self._read_sessions[key]
        if not sess then
            sess = { start_time = now - 300, start_page = math.max(1, (page or 1) - 3) }
            self._read_sessions[key] = sess
        end
        local mins_elapsed = math.max(1, (now - sess.start_time) / 60)
        local pages_read = math.max(1, (page or 1) - sess.start_page)
        local pages_per_min = pages_read / mins_elapsed
        pages_per_hr = clamp(math.floor(pages_per_min * 60 + 0.5), 12, 120)
    end

    local remaining_pages = math.max(0, (total or 1) - (page or 1))
    local book_mins = math.max(0, math.floor((remaining_pages / (pages_per_hr / 60)) + 0.5))

    local next_ch_page = total or 1
    if type(toc) == "table" then
        for _, ch in ipairs(toc) do
            if ch.page and ch.page > (page or 1) and ch.page < next_ch_page then
                next_ch_page = ch.page
            end
        end
    end
    local ch_pages = math.max(1, next_ch_page - (page or 1))
    local ch_mins = math.max(1, math.floor((ch_pages / (pages_per_hr / 60)) + 0.5))

    return {
        pages_per_hr = pages_per_hr,
        chapter_mins = ch_mins,
        book_mins = book_mins,
    }
end

function Hardware:recordBatterySample()
    local bat = self:getBattery()
    local now = os.time()
    if not self._bat_session then
        self._bat_session = {
            start_time = now,
            start_pct = bat.percent,
            last_time = now,
            last_pct = bat.percent,
        }
    else
        self._bat_session.last_time = now
        self._bat_session.last_pct = bat.percent
    end
    return self._bat_session
end

function Hardware:getBatteryStats()
    local s = self:recordBatterySample()
    local elapsed_secs = math.max(0, (s.last_time or os.time()) - (s.start_time or os.time()))
    local elapsed_hrs = elapsed_secs / 3600
    local delta = (s.start_pct or 100) - (s.last_pct or 100)
    local drain_str = "Calibrating..."
    local est_str = "Est. >24h"
    local used_zen = false
    if BatteryStats and BatteryStats.snapshot then
        local ok_snap, snap = pcall(BatteryStats.snapshot, true, true)
        if ok_snap and type(snap) == "table" then
            local rate = (type(snap.awake) == "number" and snap.awake > 0 and snap.awake)
                or (type(snap.overall) == "number" and snap.overall > 0 and snap.overall)
                or nil
            if rate then
                drain_str = string.format("%.1f%%/hr", rate)
                used_zen = true
            end
            if type(snap.remaining) == "number" and snap.remaining > 0 then
                est_str = string.format("~%dh left", math.max(1, math.floor(snap.remaining / 3600 + 0.5)))
            end
        end
    end
    if not used_zen then
        if elapsed_hrs >= 0.08 and delta > 0 then
            local rate = delta / elapsed_hrs
            drain_str = string.format("%.1f%%/hr", rate)
            local hrs_left = math.max(1, math.floor((s.last_pct or 50) / rate + 0.5))
            est_str = string.format("~%dh left", hrs_left)
        elseif elapsed_secs >= 60 then
            drain_str = string.format("0.0%%/hr (%dm)", math.floor(elapsed_secs / 60))
        end
    end
    return {
        drain = drain_str,
        remaining = est_str,
        session_mins = math.floor(elapsed_secs / 60),
    }
end

function Hardware:applyLightingSchedule(schedule_mode)
    if not schedule_mode or schedule_mode == "off" then
        return false
    end
    if schedule_mode == "night_sync" then
        if self:isNightMode() then
            self:setBrightnessPct(20)
            if self:hasNaturalLight() then
                self:setWarmthPct(80)
            end
        else
            self:setBrightnessPct(45)
            if self:hasNaturalLight() then
                self:setWarmthPct(20)
            end
        end
        return true
    elseif schedule_mode == "evening" then
        local hr = tonumber(os.date("%H")) or 12
        if hr >= 20 or hr < 6 then
            self:setBrightnessPct(25)
            if self:hasNaturalLight() then
                self:setWarmthPct(80)
            end
            return true
        end
    end
    return false
end

function Hardware:getSleepWallpaper()
    if G_reader_settings and G_reader_settings.readSetting then
        local v = G_reader_settings:readSetting("screensaver_type")
        if v == "cover" or v == "random_image" or v == "message" or v == "disable" then
            return v
        end
    end
    return "cover"
end

function Hardware:setSleepWallpaper(mode)
    if G_reader_settings and G_reader_settings.saveSetting then
        G_reader_settings:saveSetting("screensaver_type", mode)
        return true
    end
    return false
end

function Hardware:getDeviceProperties(settings)
    local bat = self:getBattery()
    local bat_stats = self:getBatteryStats()
    local fl = self:getFrontlight()
    local w = self:getWarmth()

    local model = Device.model or "KOReader Device"
    local platform = "E-Reader / Desktop"
    pcall(function()
        if Device.isKobo and Device:isKobo() then
            platform = "Kobo Linux"
        elseif Device.isKindle and Device:isKindle() then
            platform = "Kindle Linux"
        elseif Device.isPocketBook and Device:isPocketBook() then
            platform = "PocketBook"
        elseif Device.isAndroid and Device:isAndroid() then
            platform = "Android"
        end
    end)

    local dpi = 300
    pcall(function()
        if Screen.getDPI then
            dpi = Screen:getDPI() or 300
        end
    end)

    local sw = Screen.getWidth and Screen:getWidth() or 1072
    local sh = Screen.getHeight and Screen:getHeight() or 1448

    local ko_version = "KOReader"
    local ver_mod = safe_require("version")
    if ver_mod and ver_mod.getCurrentRevision then
        local ok_v, rev = pcall(function() return ver_mod:getCurrentRevision() end)
        if ok_v and rev and rev ~= "" then
            ko_version = tostring(rev)
        end
    end

    local root_dir = (settings and settings.home_dir)
        or (G_reader_settings and G_reader_settings:readSetting("home_dir"))
        or Device.home_dir
        or "/"

    local bt_str = self:hasBluetooth() and (self:isBluetoothOn() and "On" or "Off") or "Not Supported"

    local lua_mb = collectgarbage("count") / 1024
    local ok_mp, mp = pcall(MemoryPolicy.getProfile)
    local pressure_tag = (ok_mp and type(mp) == "table" and mp.pressure) and (" · " .. tostring(mp.pressure)) or ""

    return {
        { label = "OS Shell", value = "AeraOS v2.1.0" },
        { label = "Backend Engine", value = "Zen UI Core" },
        { label = "Device Model", value = tostring(model) },
        { label = "Platform", value = platform },
        { label = "Memory (Lua)", value = string.format("%.1f MB active%s", lua_mb, pressure_tag) },
        { label = "Display", value = string.format("%d x %d px (%d DPI)", sw, sh, dpi) },
        { label = "Orientation", value = self:isLandscape() and "Landscape" or "Portrait" },
        { label = "Battery", value = string.format("%d%%%s · %s", bat.percent, bat.charging and " (Chg)" or "", bat_stats.remaining) },
        { label = "Battery Drain", value = bat_stats.drain },
        { label = "Frontlight", value = fl.supported and string.format("%s (%d%%)", fl.on and "On" or "Off", fl.pct) or "Not Supported" },
        { label = "Color Warmth", value = w.supported and string.format("Supported (%d%%)", w.pct) or "Not Supported" },
        { label = "Wi-Fi Radio", value = self:isWifiOn() and "Connected" or "Off" },
        { label = "Bluetooth", value = bt_str },
        { label = "Display Mode", value = self:isNightMode() and "Night (Inverted)" or "Daylight Ink" },
        { label = "KOReader", value = ko_version },
        { label = "Library Root", value = tostring(root_dir) },
    }
end

return Hardware
