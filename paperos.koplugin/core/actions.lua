local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local Hardware = require("core/hardware")
local Refresh = require("core/refresh")

local Actions = {}

-- Ordered catalog of built-in AeraOS, hardware, and KOReader/.koplugin actions.
-- `nav = true` means usable in the Bottom Nav Bar.
-- `qc = true` means usable in the Quick Controls tile grid.
Actions.CATALOG = {
    -- Core AeraOS Navigation
    {
        id = "home",
        label = "Home",
        qc_label = "Home",
        subtitle = "Dashboard",
        kind = "tab",
        nav = true,
        qc = true,
    },
    {
        id = "library",
        label = "Library",
        qc_label = "Library",
        subtitle = "Bookshelf",
        kind = "tab",
        nav = true,
        qc = true,
    },
    {
        id = "controls",
        label = "Controls",
        qc_label = "Controls",
        subtitle = "Quick Drawer",
        kind = "controls",
        nav = true,
        qc = false,
    },
    {
        id = "settings",
        label = "Settings",
        qc_label = "Settings",
        subtitle = "AeraOS Config",
        kind = "tab",
        nav = true,
        qc = true,
    },
    {
        id = "device_info",
        label = "Device",
        qc_label = "Device Info",
        subtitle = "Hardware Specs",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "ko_builtins",
        label = "KOReader",
        qc_label = "KOReader Tools",
        subtitle = "Built-in Options",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "appearance",
        label = "Theme",
        qc_label = "Fonts & Paper",
        subtitle = "Appearance",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "aera_opds",
        label = "OPDS",
        qc_label = "OPDS Catalog",
        subtitle = "Download EPUBs",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "bt_menu",
        label = "BT Audio",
        qc_label = "BT & Audio",
        subtitle = "Turners & TTS",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "resume",
        label = "Resume",
        qc_label = "Resume",
        subtitle = "Last Book",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "classic",
        label = "Classic",
        qc_label = "Classic UI",
        subtitle = "KOReader Files",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "return_kindle",
        label = "Kindle UI",
        qc_label = "Kindle UI",
        subtitle = "Exit KOReader",
        kind = "paperos",
        nav = true,
        qc = true,
    },

    -- Hardware & AeraOS Quick Toggles
    {
        id = "wifi",
        label = "Wi-Fi",
        qc_label = "Wi-Fi",
        subtitle = "Toggle Radio",
        kind = "hardware",
        nav = true,
        qc = true,
    },
    {
        id = "night",
        label = "Night",
        qc_label = "Night Mode",
        subtitle = "Invert Ink",
        kind = "hardware",
        nav = true,
        qc = true,
    },
    {
        id = "frontlight",
        label = "Light",
        qc_label = "Frontlight",
        subtitle = "Toggle Light",
        kind = "hardware",
        nav = false,
        qc = true,
    },
    {
        id = "rotation",
        label = "Rotate",
        qc_label = "Rotation",
        subtitle = "Portrait/Land",
        kind = "hardware",
        nav = true,
        qc = true,
    },
    {
        id = "zenlock",
        label = "Zen Lock",
        qc_label = "Zen Lock",
        subtitle = "Lock Library",
        kind = "paperos",
        nav = false,
        qc = true,
    },
    {
        id = "deghost",
        label = "De-Ghost",
        qc_label = "De-Ghost",
        subtitle = "Full Clear",
        kind = "hardware",
        nav = false,
        qc = true,
    },
    {
        id = "sleep",
        label = "Sleep",
        qc_label = "Sleep",
        subtitle = "Suspend Device",
        kind = "koreader",
        event = "Suspend",
        nav = false,
        qc = true,
    },
    {
        id = "classic_menu",
        label = "Menu",
        qc_label = "Classic Menu",
        subtitle = "KOReader Menu",
        kind = "paperos",
        nav = false,
        qc = true,
    },
    {
        id = "auto_warmth",
        label = "Warmth",
        qc_label = "Auto-Warmth",
        subtitle = "Cycle Preset",
        kind = "hardware",
        requires_warmth = true,
        nav = false,
        qc = true,
    },
    {
        id = "cover_fit",
        label = "Covers",
        qc_label = "Cover Fit",
        subtitle = "Fit / Fill",
        kind = "paperos",
        nav = false,
        qc = true,
    },
    {
        id = "bluetooth",
        label = "BT",
        qc_label = "Bluetooth",
        subtitle = "Toggle BT",
        kind = "hardware",
        nav = false,
        qc = true,
    },
    {
        id = "incognito",
        label = "Incognito",
        qc_label = "Incognito",
        subtitle = "Pause History",
        kind = "paperos",
        nav = true,
        qc = true,
    },
    {
        id = "lockdown",
        label = "Lockdown",
        qc_label = "Lockdown",
        subtitle = "Focus Lock",
        kind = "paperos",
        nav = false,
        qc = true,
    },

    -- KOReader & .koplugin Actions
    {
        id = "ko_history",
        label = "History",
        qc_label = "History",
        subtitle = "KOReader",
        kind = "koplugin",
        event = "ShowHist",
        dispatcher_id = "history",
        nav = true,
        qc = true,
    },
    {
        id = "ko_favorites",
        label = "Favorites",
        qc_label = "Favorites",
        subtitle = "KOReader",
        kind = "koplugin",
        event = "ShowFavorites",
        dispatcher_id = "favorites",
        nav = true,
        qc = true,
    },
    {
        id = "ko_collections",
        label = "Collections",
        qc_label = "Collections",
        subtitle = "KOReader",
        kind = "koplugin",
        event = "ShowCollections",
        dispatcher_id = "collections",
        nav = true,
        qc = true,
    },
    {
        id = "ko_stats",
        label = "Stats",
        qc_label = "Statistics",
        subtitle = ".koplugin",
        kind = "koplugin",
        event = "ShowStatistics",
        dispatcher_id = "statistics",
        nav = true,
        qc = true,
    },
    {
        id = "ko_vocab",
        label = "Vocab",
        qc_label = "Vocab Builder",
        subtitle = ".koplugin",
        kind = "koplugin",
        event = "ShowVocabBuilder",
        dispatcher_id = "vocabbuilder",
        nav = true,
        qc = true,
    },
    {
        id = "ko_kosync",
        label = "KOSync",
        qc_label = "KOSync",
        subtitle = ".koplugin",
        kind = "koplugin",
        event = "SyncProgress",
        dispatcher_id = "kosync",
        nav = true,
        qc = true,
    },
    {
        id = "ko_search",
        label = "Search",
        qc_label = "File Search",
        subtitle = "KOReader",
        kind = "koplugin",
        event = "ShowBookSearch",
        dispatcher_id = "file_searcher",
        nav = true,
        qc = true,
    },
    {
        id = "ko_opds",
        label = "OPDS",
        qc_label = "OPDS Catalog",
        subtitle = "Online Books",
        kind = "koplugin",
        event = "ShowOPDS",
        dispatcher_id = "opds",
        nav = true,
        qc = true,
    },
    {
        id = "ko_calibre",
        label = "Calibre",
        qc_label = "Calibre Sync",
        subtitle = "Wireless Device",
        kind = "koplugin",
        event = "ShowCalibre",
        dispatcher_id = "calibre",
        nav = false,
        qc = true,
    },
    {
        id = "ko_network",
        label = "Net Menu",
        qc_label = "Network Info",
        subtitle = "Wi-Fi Settings",
        kind = "koplugin",
        event = "ShowNetworkSettings",
        dispatcher_id = "network",
        nav = false,
        qc = true,
    },
    {
        id = "ko_restart",
        label = "Restart",
        qc_label = "Restart",
        subtitle = "Restart KOReader",
        kind = "koplugin",
        event = "RestartKOReader",
        nav = false,
        qc = true,
    },
}

Actions.KOREADER_BUILTINS = {
    { id = "classic", title = "Classic File Browser", sub = "Open standard KOReader folder view", pill = "Open" },
    { id = "classic_menu", title = "KOReader Top Menu", sub = "Open classic KOReader menu bar", pill = "Menu" },
    { id = "ko_history", title = "Reading History", sub = "Recently opened books & timestamps", pill = "Open" },
    { id = "ko_favorites", title = "Favorites", sub = "Starred books and quick bookmarks", pill = "Open" },
    { id = "ko_collections", title = "Collections", sub = "Manage book shelves & tags", pill = "Open" },
    { id = "ko_search", title = "File Search", sub = "Search library titles & authors", pill = "Search" },
    { id = "ko_stats", title = "Reading Statistics", sub = "Daily calendar, time & book totals", pill = "Stats" },
    { id = "ko_vocab", title = "Vocabulary Builder", sub = "Saved word lookups & flashcards", pill = "Open" },
    { id = "ko_kosync", title = "KOSync Progress Sync", sub = "Sync reading position over cloud", pill = "Sync" },
    { id = "ko_opds", title = "OPDS Catalog", sub = "Browse & download online EPUB catalogs", pill = "Open" },
    { id = "ko_calibre", title = "Calibre Wireless", sub = "Connect to Calibre library over Wi-Fi", pill = "Connect" },
    { id = "ko_network", title = "Network & Wi-Fi", sub = "Manage saved networks & proxy", pill = "Open" },
    { id = "sleep", title = "Sleep / Suspend", sub = "Put e-reader into low-power sleep", pill = "Sleep" },
    { id = "ko_restart", title = "Restart KOReader", sub = "Reload KOReader & active plugins", pill = "Restart" },
}

local function build_lookup()
    local map = {}
    for _, item in ipairs(Actions.CATALOG) do
        map[item.id] = item
    end
    return map
end

Actions._by_id = build_lookup()

local function discover_dispatcher_actions()
    local discovered = {}
    local seen = {}
    for _, item in ipairs(Actions.CATALOG) do
        seen[item.id] = true
        if item.dispatcher_id then
            seen[item.dispatcher_id] = true
        end
    end

    local ok, list = pcall(function()
        if Dispatcher and Dispatcher.getActionList then
            return Dispatcher:getActionList()
        elseif Dispatcher and Dispatcher.settings then
            return Dispatcher.settings
        end
        return nil
    end)

    if ok and type(list) == "table" then
        for k, entry in pairs(list) do
            local key = type(entry) == "table" and (entry.id or k) or k
            if type(key) == "string" and key ~= "" and not key:match("^paperos_") and not seen[key] then
                if type(entry) == "table" and (entry.event or entry.title) then
                    local title = tostring(entry.title or key)
                    if #title > 14 then
                        title = title:sub(1, 13) .. "."
                    end
                    table.insert(discovered, {
                        id = "disp:" .. key,
                        label = title,
                        qc_label = title,
                        subtitle = "Dispatcher",
                        kind = "koplugin",
                        event = entry.event,
                        arg = entry.arg,
                        dispatcher_id = key,
                        nav = true,
                        qc = true,
                    })
                    seen[key] = true
                end
            end
        end
    end

    table.sort(discovered, function(a, b)
        return a.label:lower() < b.label:lower()
    end)
    return discovered
end

function Actions:getCatalog(scope, include_custom)
    local result = {}
    local supports_warmth = Hardware:hasNaturalLight()

    for _, item in ipairs(Actions.CATALOG) do
        local ok_scope = (scope == "nav" and item.nav) or (scope == "qc" and item.qc) or (not scope)
        if ok_scope and (not item.requires_warmth or supports_warmth) then
            table.insert(result, item)
        end
    end

    local discovered = discover_dispatcher_actions()
    for _, item in ipairs(discovered) do
        self._by_id[item.id] = item
        table.insert(result, item)
    end

    if type(include_custom) == "table" then
        for _, custom in ipairs(include_custom) do
            if type(custom) == "table" and custom.id and custom.event then
                local entry = {
                    id = custom.id,
                    label = custom.label or custom.id,
                    qc_label = custom.qc_label or custom.label or custom.id,
                    subtitle = custom.subtitle or ".koplugin",
                    kind = "koplugin",
                    event = custom.event,
                    arg = custom.arg,
                    nav = true,
                    qc = true,
                }
                self._by_id[entry.id] = entry
                table.insert(result, entry)
            end
        end
    end

    return result
end

function Actions:get(action_id, custom_list)
    if self._by_id[action_id] then
        return self._by_id[action_id]
    end
    self:getCatalog(nil, custom_list)
    if self._by_id[action_id] then
        return self._by_id[action_id]
    end
    if type(action_id) == "string" and action_id:sub(1, 6) == "event:" then
        local ev = action_id:sub(7)
        return {
            id = action_id,
            label = ev,
            qc_label = ev,
            subtitle = "Custom Event",
            kind = "koplugin",
            event = ev,
            nav = true,
            qc = true,
        }
    end
    return nil
end

function Actions:getTileStatus(action_id, plugin)
    local settings = plugin and plugin.settings or {}
    if action_id == "wifi" then
        local on = Hardware:isWifiOn()
        return on and "Connected" or "Off", on
    elseif action_id == "night" then
        local on = Hardware:isNightMode()
        return on and "Dark" or "Light", on
    elseif action_id == "frontlight" then
        local fl = Hardware:getFrontlight()
        if not fl.supported then
            return "N/A", false
        end
        return fl.on and string.format("%d%%", fl.pct) or "Off", fl.on
    elseif action_id == "rotation" then
        local land = Hardware:isLandscape()
        return land and "Landscape" or "Portrait", land
    elseif action_id == "zenlock" then
        local locked = settings.zen_lock_root and true or false
        return locked and "Locked" or "Unlocked", locked
    elseif action_id == "deghost" then
        return "Full Clear", false
    elseif action_id == "cover_fit" then
        local fill = (settings.cover_fit == "fill")
        return fill and "Fill / Crop" or "Fit Frame", fill
    elseif action_id == "auto_warmth" then
        local w = Hardware:getWarmth()
        return w.supported and string.format("%d%%", w.pct) or "N/A", (w.supported and w.pct > 0)
    elseif action_id == "bluetooth" then
        if not Hardware:hasBluetooth() then
            return "N/A", false
        end
        local on = Hardware:isBluetoothOn()
        return on and "On" or "Off", on
    elseif action_id == "incognito" then
        local on = settings.incognito_mode and true or false
        return on and "Paused" or "Off", on
    elseif action_id == "lockdown" then
        local on = settings.lockdown_mode and true or false
        return on and "Locked" or "Off", on
    end
    local def = self:get(action_id, settings.custom_koplugin_actions)
    return (def and def.subtitle) or "Action", false
end

function Actions:execute(action_id, ctx)
    ctx = ctx or {}
    local plugin = ctx.plugin
    local shell = ctx.shell or (plugin and plugin.shell)
    local settings = plugin and plugin.settings or {}
    local def = self:get(action_id, settings.custom_koplugin_actions)

    if action_id == "home" or action_id == "library" or action_id == "settings" then
        if ctx.close_qc then
            ctx.close_qc()
        end
        if shell then
            shell:switchTab(action_id, { from_nav = ctx.from_nav })
        elseif plugin then
            plugin:showHome(action_id)
        end
        return true, "ui"
    elseif action_id == "device_info" or action_id == "ko_builtins" or action_id == "appearance"
        or action_id == "aera_opds" or action_id == "bt_menu" then
        local subview_map = {
            device_info = "device",
            ko_builtins = "koreader",
            appearance = "appearance",
            aera_opds = "opds",
            bt_menu = "bluetooth_cfg",
        }
        if ctx.close_qc then
            ctx.close_qc()
        end
        if not shell and plugin then
            shell = plugin:showHome("settings")
        end
        if shell then
            shell:openSettingsSubview(subview_map[action_id], { from_nav = ctx.from_nav })
        end
        return true, "ui"
    elseif action_id == "controls" then
        if plugin then
            plugin:showQuickControls(ctx.on_qc_close)
        end
        return true, "ui"
    elseif action_id == "resume" then
        if ctx.close_qc then
            ctx.close_qc()
        end
        if plugin then
            local Data = require("core/data")
            local recent = Data:getRecentBooks(1)
            if recent and recent[1] and recent[1].filepath then
                plugin:openBook(recent[1].filepath)
                return true, "ui"
            end
            UIManager:show(InfoMessage:new{
                text = _("No recent book to resume yet."),
                timeout = 2,
            })
        end
        return false, "ui"
    elseif action_id == "classic" then
        if ctx.close_qc then
            ctx.close_qc()
        end
        if plugin then
            plugin:closeHome()
        end
        return true, "ui"
    elseif action_id == "return_kindle" then
        if ctx.close_qc then
            ctx.close_qc()
        end
        if plugin and plugin.exitToStockUI then
            plugin:exitToStockUI()
        end
        return true, "ui"
    elseif action_id == "classic_menu" then
        if ctx.close_qc then
            ctx.close_qc()
        end
        local ui = plugin and plugin.ui
        if ui and ui.menu and ui.menu.onShowMenu then
            ui.menu:onShowMenu()
        else
            UIManager:sendEvent(Event:new("ShowMenu"))
        end
        return true, "ui"
    elseif action_id == "wifi" then
        Hardware:toggleWifi(ctx.on_async_done)
        return true, "fast"
    elseif action_id == "night" then
        Hardware:toggleNightMode()
        if settings.lighting_schedule == "night_sync" then
            Hardware:applyLightingSchedule("night_sync")
        end
        return true, "full"
    elseif action_id == "frontlight" then
        Hardware:toggleFrontlight()
        return true, "fast"
    elseif action_id == "rotation" then
        Hardware:toggleRotation()
        return true, "ui"
    elseif action_id == "zenlock" then
        if plugin then
            plugin:toggleSetting("zen_lock_root")
        end
        return true, "fast"
    elseif action_id == "deghost" then
        Refresh:full("all")
        return true, "full"
    elseif action_id == "cover_fit" then
        if plugin then
            local next_fit = (settings.cover_fit == "fill") and "fit" or "fill"
            plugin:setSetting("cover_fit", next_fit)
        end
        return true, "ui"
    elseif action_id == "auto_warmth" then
        if Hardware:hasNaturalLight() then
            local w = Hardware:getWarmth()
            if w.pct < 25 then
                Hardware:applyLightingPreset("indoor")
            elseif w.pct < 75 then
                Hardware:applyLightingPreset("bedtime")
            else
                Hardware:setWarmthPct(0)
            end
        end
        return true, "fast"
    elseif action_id == "bluetooth" then
        Hardware:toggleBluetooth()
        return true, "fast"
    elseif action_id == "incognito" then
        if plugin then
            plugin:toggleSetting("incognito_mode")
        end
        return true, "fast"
    elseif action_id == "lockdown" then
        if plugin then
            local locked = plugin:toggleSetting("lockdown_mode")
            if locked then
                plugin:setSetting("zen_lock_root", true)
            end
        end
        return true, "ui"
    end

    -- KOReader / .koplugin Dispatcher or Event execution
    if def and (def.dispatcher_id or def.event) then
        if ctx.close_qc then
            ctx.close_qc()
        end
        local handled = false
        if def.dispatcher_id and Dispatcher and Dispatcher.execute then
            local ok, res = pcall(function()
                return Dispatcher:execute({ [def.dispatcher_id] = true })
            end)
            if ok and res then
                handled = true
            end
        end
        if not handled and def.event then
            UIManager:sendEvent(Event:new(def.event, def.arg))
            handled = true
        end
        return handled, "ui"
    end

    return false, "ui"
end

return Actions
