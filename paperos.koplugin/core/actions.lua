local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local Hardware = require("core/hardware")
local Refresh = require("core/refresh")

-- Zen UI backend launcher & lifecycle helpers
local PluginScan = require("modules/menu/app_launcher/plugin_scan")
local NativeMenu = require("modules/menu/app_launcher/native_menu")
local Restart = require("common/restart")
local Shutdown = require("common/shutdown")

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
        id = "plugins",
        label = "Plugins",
        qc_label = "All Plugins",
        subtitle = ".koplugin Hub",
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

local KNOWN_KOPLUGIN_KEYS = {
    storefront = true,
    statistics = true,
    opds = true,
    kosync = true,
    vocabbuilder = true,
    calibre = true,
    wallabag = true,
    rakuyomi = true,
    zlibrary = true,
    terminal = true,
    ssh = true,
    anki = true,
    hardcover = true,
    exporter = true,
    newsdownloader = true,
    coverbrowser = true,
    projecttitle = true,
    readtimer = true,
    autosuspend = true,
    autodim = true,
    batterystats = true,
    gestures = true,
    movetoarchive = true,
    keepalive = true,
    systemstat = true,
    perceptionexpander = true,
    hotcorner = true,
    externalkeyboard = true,
    texteditor = true,
    evernote = true,
    docsettings = true,
}

local INTERNAL_MENU_SKIP = {
    paperos_home = true,
    paperos_quick_controls = true,
    paperos_reader_hud = true,
}

local function build_lookup()
    local map = {}
    for _, item in ipairs(Actions.CATALOG) do
        map[item.id] = item
    end
    return map
end

Actions._by_id = build_lookup()
Actions._discovered_plugins = nil
Actions._last_plugin = nil

local function resolve_ui(plugin)
    if plugin and plugin.ui then
        return plugin.ui
    end
    if Actions._last_plugin and Actions._last_plugin.ui then
        return Actions._last_plugin.ui
    end
    local ok_fm, FM = pcall(require, "apps/filemanager/filemanager")
    if ok_fm and FM and FM.instance then
        return FM.instance
    end
    local ok_ru, RU = pcall(require, "apps/reader/readerui")
    if ok_ru and RU and RU.instance then
        return RU.instance
    end
    return nil
end

local function shorten_label(text, max_len)
    local s = tostring(text or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #s > max_len then
        return s:sub(1, max_len - 1) .. "."
    end
    return s
end

local function read_meta_file(meta_path)
    if not meta_path or type(loadfile) ~= "function" then
        return nil
    end
    local chunk = loadfile(meta_path)
    if not chunk then
        return nil
    end
    local ok, meta = pcall(chunk)
    if ok and type(meta) == "table" then
        return meta
    end
    return nil
end

local function scan_plugin_metas()
    local metas = {}
    local ok_ds, DataStorage = pcall(require, "datastorage")
    local ok_lfs, lfs = pcall(require, "libs/libkoreader-lfs")
    if not ok_lfs then
        ok_lfs, lfs = pcall(require, "lfs")
    end
    if not ok_lfs or not lfs or not lfs.dir then
        return metas
    end
    local dirs = { "./plugins" }
    if ok_ds and DataStorage and DataStorage.getDataDir then
        table.insert(dirs, 1, DataStorage:getDataDir() .. "/plugins")
    end
    for _, root in ipairs(dirs) do
        local ok_iter, iter, dir_obj = pcall(lfs.dir, root)
        if ok_iter and iter then
            for entry in iter, dir_obj do
                local pname = entry:match("^(.+)%.koplugin$")
                if pname and pname ~= "paperos" then
                    local meta = read_meta_file(root .. "/" .. entry .. "/_meta.lua")
                    if meta then
                        metas[meta.name or pname] = meta
                        metas[pname] = meta
                    else
                        metas[pname] = { name = pname }
                    end
                end
            end
            if dir_obj and dir_obj.close then
                pcall(dir_obj.close, dir_obj)
            end
        end
    end
    return metas
end

local function detect_widget_meta(widget, key, meta_cache)
    local wname = (type(widget) == "table" and widget.name) or key
    if type(wname) ~= "string" then
        wname = tostring(key or "")
    end
    local meta = meta_cache[wname] or meta_cache[key]
    local is_koplugin = (meta ~= nil)
        or (KNOWN_KOPLUGIN_KEYS[wname:lower()] == true)
        or (KNOWN_KOPLUGIN_KEYS[tostring(key):lower()] == true)

    if type(widget) == "table" and widget.addToMainMenu and debug and debug.getinfo then
        local ok_info, info = pcall(debug.getinfo, widget.addToMainMenu, "S")
        local src = ok_info and info and info.source or ""
        if src:sub(1, 1) == "@" then
            src = src:sub(2)
        end
        local ko_dir = src:match("^(.*[/\\][^/\\]+%.koplugin)[/\\]")
        if ko_dir then
            is_koplugin = true
            if not meta then
                meta = read_meta_file(ko_dir .. "/_meta.lua")
                if meta then
                    meta_cache[wname] = meta
                end
            end
        end
    end
    return is_koplugin, meta, wname
end

local function eval_item_text(entry)
    if type(entry) ~= "table" then
        return ""
    end
    local t = entry.text
    if (not t or t == "") and type(entry.text_func) == "function" then
        local ok, res = pcall(entry.text_func)
        if ok and res then
            t = res
        end
    end
    if type(t) ~= "string" then
        return ""
    end
    return t:gsub("\n", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
end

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
                    local full_title = tostring(entry.title or key)
                    local title = shorten_label(full_title, 14)
                    table.insert(discovered, {
                        id = "disp:" .. key,
                        title = full_title,
                        label = title,
                        qc_label = title,
                        subtitle = "Dispatcher",
                        kind = "koplugin",
                        is_koplugin = KNOWN_KOPLUGIN_KEYS[key:lower()] or false,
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

function Actions:discoverInstalledPlugins(plugin, force_refresh)
    if plugin then
        self._last_plugin = plugin
    end
    local ui = resolve_ui(plugin)
    if self._discovered_plugins and not force_refresh and self._last_ui == ui then
        return self._discovered_plugins
    end
    self._last_ui = ui
    local meta_cache = scan_plugin_metas()
    local collected = {}
    local by_key = {}

    local function register_menu_entry(key, entry, widget)
        if type(key) ~= "string" or key == "" or INTERNAL_MENU_SKIP[key] or key:match("^paperos") then
            return
        end
        if type(entry) ~= "table" then
            return
        end
        if entry.separator and not entry.text and not entry.text_func then
            return
        end
        if not entry.callback and not entry.sub_item_table and not entry.sub_item_table_func then
            return
        end

        local title = eval_item_text(entry)
        if title == "" then
            title = key:gsub("_", " ")
        end
        local is_ko, meta, wname = detect_widget_meta(widget, key, meta_cache)
        local has_sub = (type(entry.sub_item_table) == "table" or type(entry.sub_item_table_func) == "function")
        local ver = meta and meta.version and ("v" .. tostring(meta.version)) or nil
        local hint = entry.sorting_hint and tostring(entry.sorting_hint):gsub("_", " ") or nil
        local source_tag = is_ko and ".koplugin" or "KOReader"
        local sub_parts = { source_tag }
        if ver then
            table.insert(sub_parts, ver)
        elseif has_sub and not entry.callback then
            table.insert(sub_parts, "Submenu")
        elseif hint then
            table.insert(sub_parts, hint)
        end

        local action_id = "ko_menu:" .. key
        local existing = by_key[action_id]
        if existing then
            if entry.callback and not existing.callback then
                existing.callback = entry.callback
            end
            if has_sub and not existing.has_submenu then
                existing.has_submenu = true
                existing.sub_item_table = entry.sub_item_table
                existing.sub_item_table_func = entry.sub_item_table_func
            end
            return
        end

        local item = {
            id = action_id,
            menu_key = key,
            plugin_name = wname,
            title = title,
            label = shorten_label(title, 12),
            qc_label = shorten_label(title, 16),
            subtitle = table.concat(sub_parts, " · "),
            description = meta and meta.description or nil,
            version = meta and meta.version or nil,
            is_koplugin = is_ko,
            sorting_hint = entry.sorting_hint,
            has_submenu = has_sub,
            callback = entry.callback,
            sub_item_table = entry.sub_item_table,
            sub_item_table_func = entry.sub_item_table_func,
            hold_callback = entry.hold_callback,
            checked_func = entry.checked_func,
            enabled_func = entry.enabled_func,
            menu_ref = ui and ui.menu or nil,
            kind = "koplugin",
            nav = true,
            qc = true,
        }
        by_key[action_id] = item
        self._by_id[action_id] = item
        table.insert(collected, item)
    end

    if ui and ui.menu then
        local seen_widgets = {}
        local function scan_widget(w)
            if type(w) ~= "table" or seen_widgets[w] or w.name == "paperos" or w.name == "paperos_shell" then
                return
            end
            seen_widgets[w] = true
            if type(w.addToMainMenu) == "function" then
                local temp = {}
                local ok = pcall(w.addToMainMenu, w, temp)
                if ok then
                    for k, entry in pairs(temp) do
                        register_menu_entry(k, entry, w)
                    end
                end
            end
        end

        if type(ui.menu.registered_widgets) == "table" then
            for _, w in ipairs(ui.menu.registered_widgets) do
                scan_widget(w)
            end
        end
        if type(ui) == "table" then
            for _, child in ipairs(ui) do
                scan_widget(child)
            end
        end
        if type(ui.menu.menu_items) == "table" then
            for k, entry in pairs(ui.menu.menu_items) do
                register_menu_entry(k, entry, nil)
            end
        end
    end

    -- Include Dispatcher-registered plugin actions not already represented by a menu item
    local disp_list = discover_dispatcher_actions()
    local covered_keys = {}
    for _, item in ipairs(collected) do
        if item.menu_key then
            covered_keys[item.menu_key:lower()] = true
        end
        if item.plugin_name then
            covered_keys[item.plugin_name:lower()] = true
        end
    end
    for _, d in ipairs(disp_list) do
        local dk = (d.dispatcher_id or ""):lower()
        if not covered_keys[dk] then
            self._by_id[d.id] = d
            table.insert(collected, d)
        end
    end

    -- Cross-reference Zen UI backend PluginScan for plugins exposing direct launch methods
    local ok_ps, ps_items = pcall(PluginScan.scan)
    if ok_ps and type(ps_items) == "table" then
        for _, ps in ipairs(ps_items) do
            local key = tostring(ps.key or ps.id or "")
            if key ~= "" and not covered_keys[key:lower()] and key:lower() ~= "paperos" then
                local action_id = "ko_scan:" .. key
                if not self._by_id[action_id] then
                    local title = ps.title or ps.text or key
                    local launch_fn = (ps.method and PluginScan.resolve) and function()
                        local fn = PluginScan.resolve(key, ps.method)
                        if fn then return fn() end
                    end or nil
                    local item = {
                        id = action_id,
                        menu_key = key,
                        plugin_name = key,
                        title = title,
                        label = shorten_label(title, 12),
                        qc_label = shorten_label(title, 16),
                        subtitle = ".koplugin · Zen Scan",
                        description = ps.description,
                        is_koplugin = true,
                        callback = launch_fn,
                        kind = "koplugin",
                        nav = true,
                        qc = true,
                    }
                    self._by_id[action_id] = item
                    table.insert(collected, item)
                end
            end
        end
    end

    table.sort(collected, function(a, b)
        if (a.is_koplugin and true or false) ~= (b.is_koplugin and true or false) then
            return a.is_koplugin == true
        end
        return (a.title or a.label):lower() < (b.title or b.label):lower()
    end)

    self._discovered_plugins = collected
    return collected
end

function Actions:resolveMenuItems(node)
    local raw = nil
    if type(node) == "table" then
        if type(node.sub_item_table_func) == "function" then
            local ok, res = pcall(node.sub_item_table_func)
            if ok and type(res) == "table" then
                raw = res
            end
        elseif type(node.sub_item_table) == "table" then
            raw = node.sub_item_table
        end
    end

    local resolved = {}
    if type(raw) ~= "table" then
        return resolved
    end

    for _, entry in ipairs(raw) do
        if type(entry) == "table" then
            local title = eval_item_text(entry)
            if title ~= "" and (entry.callback or entry.sub_item_table or entry.sub_item_table_func or entry.checked_func) then
                local checked = nil
                if type(entry.checked_func) == "function" then
                    local ok_c, val_c = pcall(entry.checked_func)
                    if ok_c then
                        checked = val_c and true or false
                    end
                end
                local enabled = true
                if type(entry.enabled_func) == "function" then
                    local ok_e, val_e = pcall(entry.enabled_func)
                    if ok_e and val_e == false then
                        enabled = false
                    end
                end
                local has_sub = (type(entry.sub_item_table) == "table" or type(entry.sub_item_table_func) == "function")
                table.insert(resolved, {
                    title = title,
                    checked = checked,
                    enabled = enabled,
                    has_submenu = has_sub,
                    callback = entry.callback,
                    sub_item_table = entry.sub_item_table,
                    sub_item_table_func = entry.sub_item_table_func,
                    hold_callback = entry.hold_callback,
                    checked_func = entry.checked_func,
                    enabled_func = entry.enabled_func,
                    menu_ref = node.menu_ref,
                    keep_menu_open = entry.keep_menu_open,
                })
            end
        end
    end
    return resolved
end

function Actions:findMatchingMenuPlugin(def, plugin)
    local list = self:discoverInstalledPlugins(plugin)
    local keys = {}
    if def.dispatcher_id then
        keys[def.dispatcher_id:lower()] = true
    end
    if def.id then
        keys[def.id:gsub("^ko_", ""):lower()] = true
    end
    for _, item in ipairs(list) do
        local mk = item.menu_key and item.menu_key:lower()
        local pn = item.plugin_name and item.plugin_name:lower()
        if (mk and keys[mk]) or (pn and keys[pn]) then
            return item
        end
    end
    return nil
end

function Actions:getCatalog(scope, include_custom, plugin)
    local result = {}
    local supports_warmth = Hardware:hasNaturalLight()

    for _, item in ipairs(Actions.CATALOG) do
        local ok_scope = (scope == "nav" and item.nav) or (scope == "qc" and item.qc) or (not scope)
        if ok_scope and (not item.requires_warmth or supports_warmth) then
            table.insert(result, item)
        end
    end

    local plugins_list = self:discoverInstalledPlugins(plugin, false)
    for _, item in ipairs(plugins_list) do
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

function Actions:get(action_id, custom_list, plugin)
    if self._by_id[action_id] then
        return self._by_id[action_id]
    end
    self:getCatalog(nil, custom_list, plugin)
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
    local def = self:get(action_id, settings.custom_koplugin_actions, plugin)
    return (def and def.subtitle) or "Action", false
end

function Actions:execute(action_id, ctx)
    ctx = ctx or {}
    local plugin = ctx.plugin
    local shell = ctx.shell or (plugin and plugin.shell)
    local settings = plugin and plugin.settings or {}
    local def = self:get(action_id, settings.custom_koplugin_actions, plugin)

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
    elseif action_id == "device_info" or action_id == "ko_builtins" or action_id == "plugins"
        or action_id == "appearance" or action_id == "aera_opds" or action_id == "bt_menu" then
        local subview_map = {
            device_info = "device",
            ko_builtins = "koreader",
            plugins = "plugins",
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
        if shell and shell.rebuild then
            shell:rebuild(true)
        end
        Refresh:full("all")
        return true, "full"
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

    -- Direct .koplugin / menu-registered plugin callback or submenu execution
    if def and (def.callback or def.sub_item_table or def.sub_item_table_func) then
        if ctx.close_qc then
            ctx.close_qc()
        end
        if def.enabled_func then
            local ok_en, enabled = pcall(def.enabled_func)
            if ok_en and enabled == false then
                UIManager:show(InfoMessage:new{
                    text = string.format(_("%s is currently unavailable."), def.title or def.label or "Plugin"),
                    timeout = 2,
                })
                return false, "ui"
            end
        end
        if def.callback then
            local ok_cb, err = pcall(def.callback, def.menu_ref)
            if not ok_cb then
                UIManager:show(InfoMessage:new{
                    text = string.format(_("Failed to open %s: %s"), def.title or "plugin", tostring(err)),
                    timeout = 3,
                })
            end
            return ok_cb, "ui"
        end
        if shell and shell.openPluginDetail then
            shell:openPluginDetail(def, { from_nav = ctx.from_nav })
            return true, "ui"
        end
        local ok_m, Menu = pcall(require, "ui/widget/menu")
        local items = self:resolveMenuItems(def)
        if ok_m and Menu and #items > 0 then
            local menu = Menu:new{
                title = def.title or def.label or _("Plugin"),
                item_table = items,
                is_borderless = true,
                is_popout = false,
                title_bar_fm_style = true,
            }
            UIManager:show(menu)
            return true, "ui"
        end
        return false, "ui"
    end

    -- KOReader / .koplugin Dispatcher, matching menu callback, or Event execution
    if action_id == "ko_restart" and Restart and Restart.request then
        if ctx.close_qc then
            ctx.close_qc()
        end
        local ok_r = pcall(Restart.request, { show_notice = true })
        if ok_r then
            return true, "ui"
        end
    end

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
        if not handled then
            local matched = self:findMatchingMenuPlugin(def, plugin)
            if matched then
                return self:execute(matched.id, ctx)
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
