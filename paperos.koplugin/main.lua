-- Ensure plugin-local core/* and ui/* modules resolve cleanly inside KOReader & Lua 5.1
local _src = debug and debug.getinfo and debug.getinfo(1, "S").source or ""
local _plugin_dir = _src:match("^@?(.*)[/\\][^/\\]+$")
if _plugin_dir and _plugin_dir ~= "" then
    local norm_dir = _plugin_dir:gsub("\\", "/")
    local pattern = norm_dir .. "/?.lua"
    if not package.path:find(pattern, 1, true) then
        package.path = pattern .. ";" .. package.path
    end
end

local DataStorage = require("datastorage")
local Dispatcher = require("dispatcher")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local LuaSettings = require("luasettings")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local Data = require("core/data")
local PaperOSShell = require("ui/shell")
local QuickControls = require("ui/quick_controls")
local BookMenu = require("ui/book_menu")
local KeyboardModal = require("ui/keyboard_modal")
local Hardware = require("core/hardware")
local ReaderOverlay = require("ui/reader_overlay")
local Refresh = require("core/refresh")
local Theme = require("core/theme")

-- Zen UI headless backend services (no Zen UI frontend widgets/patches)
local ConfigManager = require("config/manager")
local BatteryStats = require("common/battery_stats")
local MemoryPolicy = require("common/memory_policy")
local Shutdown = require("common/shutdown")
local Bluetooth = require("modules/menu/bluetooth/bluetooth")
local GlobalBackend = require("modules/global/global")
local ZenLogger = require("common/zen_logger")

local DEFAULT_NAV_ITEMS = { "home", "library", "controls", "settings" }
local DEFAULT_QC_TILES = { "wifi", "night", "frontlight", "rotation", "zenlock", "deghost" }

local DEFAULT_SETTINGS = {
    launch_on_start = true,
    zen_lock_root = true,
    minimal_reader = true,
    daily_goal_mins = 30,
    home_preset = "balanced", -- "balanced" | "minimal" | "focus" | "editorial"
    show_datetime = true,
    show_goal = true,
    show_quote = true,
    show_stats = true,
    show_strip = true,
    strip_source = "recent", -- "recent" | "favorites" | "tbr" | "reading" | "finished"
    flash_every_n = 12,
    default_library_view = "grid",
    grid_preset = "3x2", -- "2x2" | "3x2" | "3x3"
    cover_fit = "fit", -- "fit" | "fill"
    ui_font = "sans", -- "sans" | "serif" | "compact"
    wallpaper = "dots", -- "none" | "dots" | "grid" | "waves"
    reader_font_family = "serif", -- "serif" | "sans"
    reader_contrast = 60,
    reader_line_spacing = 40,
    reader_margins = 50,
    incognito_mode = false,
    lockdown_mode = false,
    lighting_schedule = "off", -- "off" | "night_sync" | "evening"
    auto_sleep_mins = 10,
    wifi_auto_off_mins = 5,
    bt_page_turner = true,
    bt_audio_tts = false,
    bt_devices = {
        { id = "turner", name = "Kindle Turner Pro", kind = "HID Page Turner", connected = true },
        { id = "audio", name = "Monochrome Buds", kind = "BT Audio / TTS", connected = false },
        { id = "kb", name = "E-Ink Mini Key", kind = "HID Keyboard", connected = false },
    },
    gesture_top_left = "quick_controls",
    gesture_top_right = "bookmark",
    gesture_bottom_swipe = "reader_hud",
    gesture_hw_keys = "page_turn",
    favorites = {},
    tbr_books = {},
    bookmarks = {},
    nav_items = DEFAULT_NAV_ITEMS,
    qc_tiles = DEFAULT_QC_TILES,
    qc_show_brightness = true,
    qc_show_warmth = true,
    qc_show_presets = true,
    custom_koplugin_actions = {},
}

local function copy_list(src)
    local out = {}
    if type(src) == "table" then
        for k, v in pairs(src) do
            out[k] = (type(v) == "table") and copy_list(v) or v
        end
    end
    return out
end

local PaperOS = InputContainer:extend{
    name = "paperos",
    is_doc_only = false,
}

local function sync_to_zen_config(plugin)
    if type(plugin.config) ~= "table" then
        return
    end
    local s = plugin.settings or {}
    local c = plugin.config
    c.features = type(c.features) == "table" and c.features or {}
    c.features.incognito_mode = (s.incognito_mode == true)
    c.features.lockdown_mode = (s.lockdown_mode == true)
    c.features.zen_mode = (s.zen_lock_root ~= false)
    local sched = s.lighting_schedule or "off"
    c.features.night_mode_schedule = (sched == "night_sync")
    c.features.warmth_schedule = (sched == "evening" or sched == "night_sync")
    c.features.brightness_schedule = (sched == "evening" or sched == "night_sync")
    c.browser_hide_up_folder = type(c.browser_hide_up_folder) == "table" and c.browser_hide_up_folder or {}
    c.browser_hide_up_folder.lock_home_folder = (s.zen_lock_root == false) and "off" or "zen"
    if type(s.home_dir) == "string" and s.home_dir ~= "" then
        c.home_dir = s.home_dir
    end
end

function PaperOS:saveConfig()
    sync_to_zen_config(self)
    if self.config and ConfigManager and ConfigManager.save then
        pcall(ConfigManager.save, self.config)
    end
end

function PaperOS:loadSettings()
    _G.__AERAOS_PLUGIN = self
    _G.__ZEN_UI_PLUGIN = self

    local path = DataStorage:getSettingsDir() .. "/paperos_settings.lua"
    self._settings_store = LuaSettings:open(path)
    self.settings = {}
    for k, default_v in pairs(DEFAULT_SETTINGS) do
        local v = self._settings_store:readSetting(k)
        if v == nil then
            self.settings[k] = (type(default_v) == "table") and copy_list(default_v) or default_v
        else
            self.settings[k] = (type(v) == "table") and copy_list(v) or v
        end
    end
    if type(self.settings.nav_items) ~= "table" or #self.settings.nav_items == 0 then
        self.settings.nav_items = copy_list(DEFAULT_NAV_ITEMS)
    end
    if type(self.settings.qc_tiles) ~= "table" then
        self.settings.qc_tiles = copy_list(DEFAULT_QC_TILES)
    end
    local home_dir = self._settings_store:readSetting("home_dir")
    if home_dir ~= nil then
        self.settings.home_dir = home_dir
    end

    local ok_cfg, cfg = pcall(ConfigManager.load)
    self.config = (ok_cfg and type(cfg) == "table") and cfg or { features = {}, browser_hide_up_folder = {} }
    sync_to_zen_config(self)
end

function PaperOS:saveSettings()
    if self._settings_store then
        for k, v in pairs(self.settings) do
            self._settings_store:saveSetting(k, v)
        end
        self._settings_store:flush()
    end
    self:saveConfig()
end

function PaperOS:setSetting(key, value)
    self.settings[key] = value
    self:saveSettings()
end

function PaperOS:toggleSetting(key)
    self.settings[key] = not self.settings[key]
    self:saveSettings()
    return self.settings[key]
end

local function toggle_in_list(list, id, min_items)
    for i, v in ipairs(list) do
        if v == id then
            if min_items and #list <= min_items then
                return false
            end
            table.remove(list, i)
            return true
        end
    end
    table.insert(list, id)
    return true
end

local function move_in_list(list, id, delta)
    for i, v in ipairs(list) do
        if v == id then
            local target = i + delta
            if target >= 1 and target <= #list then
                list[i], list[target] = list[target], list[i]
                return true
            end
            return false
        end
    end
    return false
end

function PaperOS:toggleNavItem(id)
    self.settings.nav_items = self.settings.nav_items or copy_list(DEFAULT_NAV_ITEMS)
    local ok = toggle_in_list(self.settings.nav_items, id, 1)
    if ok then
        self:saveSettings()
    end
    return ok
end

function PaperOS:moveNavItem(id, delta)
    self.settings.nav_items = self.settings.nav_items or copy_list(DEFAULT_NAV_ITEMS)
    local ok = move_in_list(self.settings.nav_items, id, delta)
    if ok then
        self:saveSettings()
    end
    return ok
end

function PaperOS:resetNavItems()
    self.settings.nav_items = copy_list(DEFAULT_NAV_ITEMS)
    self:saveSettings()
end

function PaperOS:toggleQcTile(id)
    self.settings.qc_tiles = self.settings.qc_tiles or copy_list(DEFAULT_QC_TILES)
    local ok = toggle_in_list(self.settings.qc_tiles, id, 0)
    if ok then
        self:saveSettings()
    end
    return ok
end

function PaperOS:moveQcTile(id, delta)
    self.settings.qc_tiles = self.settings.qc_tiles or copy_list(DEFAULT_QC_TILES)
    local ok = move_in_list(self.settings.qc_tiles, id, delta)
    if ok then
        self:saveSettings()
    end
    return ok
end

function PaperOS:resetQuickControls()
    self.settings.qc_tiles = copy_list(DEFAULT_QC_TILES)
    self.settings.qc_show_brightness = true
    self.settings.qc_show_warmth = true
    self.settings.qc_show_presets = true
    self:saveSettings()
end

function PaperOS:checkPluginConflicts()
    local conflicts = {}
    if package.loaded["plugins/zenos.koplugin/main"] or package.loaded["zenos"] then
        table.insert(conflicts, "ZenOS")
    end
    if package.loaded["plugins/projecttitle.koplugin/main"] or package.loaded["projecttitle"] then
        table.insert(conflicts, "Project: Title")
    end
    if #conflicts > 0 and not self._warned_conflict then
        self._warned_conflict = true
        UIManager:show(InfoMessage:new{
            text = string.format(
                _("AeraOS detected another full-UI plugin (%s). Disable one in Plugin Management to avoid hook conflicts."),
                table.concat(conflicts, ", ")
            ),
            timeout = 5,
        })
    end
end

function PaperOS:onDispatcherRegisterActions()
    Dispatcher:registerAction("paperos_home", {
        category = "none",
        event = "PaperOSShowHome",
        title = _("AeraOS: Open Home"),
        general = true,
    })
    Dispatcher:registerAction("paperos_quick_controls", {
        category = "none",
        event = "PaperOSShowQuickControls",
        title = _("AeraOS: Quick Controls"),
        general = true,
    })
end

function PaperOS:init()
    self:loadSettings()
    pcall(BatteryStats.start)
    pcall(GlobalBackend.init, ZenLogger.new("main"), self)
    Hardware:recordBatterySample()
    Hardware:applyLightingSchedule(self.settings.lighting_schedule)
    self:onDispatcherRegisterActions()

    if self.ui and self.ui.menu and self.ui.menu.registerToMainMenu then
        self.ui.menu:registerToMainMenu(self)
    end

    -- Startup hook inside FileManager (when no document is open)
    if self.ui and not self.ui.document then
        self:checkPluginConflicts()
        if self.settings.launch_on_start then
            UIManager:nextTick(function()
                self:showHome("home")
            end)
        end
    elseif self.ui and self.ui.document then
        self:registerReaderHooks()
    end
end

function PaperOS:addToMainMenu(menu_items)
    menu_items.paperos_home = {
        text = _("AeraOS Home"),
        sorting_hint = "more_tools",
        callback = function()
            self:showHome("home")
        end,
    }
    menu_items.paperos_quick_controls = {
        text = _("AeraOS Quick Controls"),
        sorting_hint = "more_tools",
        callback = function()
            self:showQuickControls()
        end,
    }
    if self.ui and self.ui.document then
        menu_items.paperos_reader_hud = {
            text = _("AeraOS Reader HUD"),
            sorting_hint = "more_tools",
            callback = function()
                self:showReaderOverlay()
            end,
        }
    end
end

function PaperOS:registerReaderHooks()
    if self._reader_hooks_registered then
        return
    end
    self._reader_hooks_registered = true

    local function top_swipe_range()
        local sw, sh = Theme:screenSize()
        return Geom:new{ x = 0, y = 0, w = sw, h = math.floor(sh * 0.14) }
    end

    local function bottom_swipe_range()
        local sw, sh = Theme:screenSize()
        local h = math.floor(sh * 0.14)
        return Geom:new{ x = 0, y = sh - h, w = sw, h = h }
    end

    local function top_center_tap_range()
        local sw, sh = Theme:screenSize()
        local x0 = math.floor(sw * 0.25)
        local w = math.floor(sw * 0.50)
        return Geom:new{ x = x0, y = 0, w = w, h = math.floor(sh * 0.12) }
    end

    self.ges_events = self.ges_events or {}
    self.ges_events.PaperOSReaderSwipeDown = {
        GestureRange:new{
            ges = "swipe",
            range = top_swipe_range,
        },
    }
    self.ges_events.PaperOSReaderSwipeUp = {
        GestureRange:new{
            ges = "swipe",
            range = bottom_swipe_range,
        },
    }
    if self.settings.minimal_reader then
        self.ges_events.PaperOSReaderTopTap = {
            GestureRange:new{
                ges = "tap",
                range = top_center_tap_range,
            },
        }
    end
end

function PaperOS:onReaderReady()
    self:registerReaderHooks()
end

function PaperOS:onPaperOSReaderSwipeDown(_, ges)
    if ges and ges.direction == "south" then
        self:showQuickControls()
        return true
    end
    return false
end

function PaperOS:onPaperOSReaderSwipeUp(_, ges)
    if ges and ges.direction == "north" and self.settings and self.settings.minimal_reader and not self.settings.lockdown_mode then
        self:showReaderOverlay()
        return true
    end
    return false
end

function PaperOS:onPaperOSReaderTopTap()
    if self.settings and self.settings.minimal_reader and not self.settings.lockdown_mode then
        self:showReaderOverlay()
        return true
    end
    return false
end

function PaperOS:onPaperOSShowHome()
    self:showHome("home")
    return true
end

function PaperOS:onPaperOSShowQuickControls()
    self:showQuickControls()
    return true
end

function PaperOS:showHome(tab_id, opts)
    Data:clearCache()
    opts = opts or {}
    if self.shell then
        if tab_id then
            self.shell:switchTab(tab_id)
        else
            self.shell:rebuild()
        end
        return self.shell
    end

    self.shell = PaperOSShell:new{
        plugin = self,
        active_tab = tab_id or "home",
        restore_state = opts.restore_state,
    }
    UIManager:show(self.shell)
    return self.shell
end

function PaperOS:returnFromReader()
    local ret = self.return_state
    self.return_state = nil
    if ret and ret.active_tab then
        return self:showHome(ret.active_tab, { restore_state = ret })
    end
    return self:showHome("home")
end

function PaperOS:closeHome()
    if self.shell then
        self.shell:close()
        self.shell = nil
        Data:clearCache()
        collectgarbage("collect")
        Refresh:full("all")
    end
end

function PaperOS:exitToStockUI()
    pcall(BatteryStats.flush)
    self:saveSettings()
    self:closeHome()
    local ok_sd = pcall(Shutdown.broadcastExit, self)
    if not ok_sd then
        local Event = require("ui/event")
        UIManager:broadcastEvent(Event:new("Exit"))
    end
    if UIManager.quit then
        UIManager:quit()
    end
end

function PaperOS:showQuickControls(on_close)
    local qc = QuickControls:new{
        plugin = self,
        on_close = on_close,
    }
    UIManager:show(qc)
    return qc
end

function PaperOS:showBookMenu(book, on_updated)
    if self.settings and self.settings.lockdown_mode then
        return nil
    end
    local bm = BookMenu:new{
        plugin = self,
        book = book,
        on_updated = on_updated,
    }
    UIManager:show(bm)
    return bm
end

function PaperOS:showKeyboardSearch(initial_query, on_submit)
    local kb = KeyboardModal:new{
        plugin = self,
        query = initial_query or "",
        on_submit = on_submit,
    }
    UIManager:show(kb)
    return kb
end

function PaperOS:onSuspend()
    -- Pass through cleanly so KOReader native Screensaver displays over PaperOSShell
    pcall(BatteryStats.suspend)
    pcall(Bluetooth.onSuspend)
    pcall(MemoryPolicy.releaseForReader)
    self:saveSettings()
    Data:clearCache()
    collectgarbage("collect")
    return false
end

function PaperOS:onResume()
    pcall(BatteryStats.resume)
    Hardware:touchActivity()
    Hardware:recordBatterySample()
    Hardware:applyLightingSchedule(self.settings and self.settings.lighting_schedule)
    return false
end

function PaperOS:onCharging()
    pcall(BatteryStats.chargingChanged)
    return false
end

function PaperOS:onNotCharging()
    pcall(BatteryStats.chargingChanged)
    return false
end

function PaperOS:onScreenResize()
    if self.shell then
        self.shell:rebuild(true)
        Refresh:full("all")
    end
    return false
end

function PaperOS:showReaderOverlay()
    local overlay = ReaderOverlay:new{
        plugin = self,
        reader_ui = self.ui,
    }
    UIManager:show(overlay)
    return overlay
end

function PaperOS:openBook(filepath)
    if not filepath or filepath == "" then
        return false
    end
    Hardware:touchActivity()
    if self.shell and self.shell.captureSnapshot then
        self.return_state = self.shell:captureSnapshot()
    end
    self:closeHome()
    pcall(MemoryPolicy.releaseForReader)
    local ok, ReaderUI = pcall(require, "apps/reader/readerui")
    if ok and ReaderUI and ReaderUI.showReader then
        ReaderUI:showReader(filepath)
        return true
    end
    return false
end

return PaperOS
