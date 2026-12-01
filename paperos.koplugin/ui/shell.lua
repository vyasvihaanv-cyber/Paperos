local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local Actions = require("core/actions")
local Components = require("ui/components")
local Data = require("core/data")
local HomeView = require("ui/home_view")
local LibraryView = require("ui/library_view")
local Refresh = require("core/refresh")
local SettingsView = require("ui/settings_view")
local Theme = require("core/theme")

local PaperOSShell = InputContainer:extend{
    name = "paperos_shell",
    covers_fullscreen = true,
    is_always_active = true,
    plugin = nil,
    active_tab = "home",
    quote_index = 1,
    settings_subview = nil,
    settings_page = 1,
    customizer_page = 1,
    restore_state = nil,
}

local TAB_TITLES = {
    home = "AeraOS",
    library = "Library",
    settings = "AeraOS Settings",
}

local SUBVIEW_TITLES = {
    home_cfg = "Home & Widgets",
    library_cfg = "Library & Covers",
    opds = "OPDS Book Catalog",
    appearance = "Fonts & Wallpapers",
    focus_cfg = "Focus, Power & Sleep",
    bluetooth_cfg = "Bluetooth & Audio",
    gestures_cfg = "Gestures & Keys",
    backup_cfg = "Backup & Restore",
    device = "Device Properties",
    koreader = "KOReader Built-ins",
    plugins = "Installed Plugins",
    plugin_detail = "Plugin Options",
    nav = "Customize Nav Bar",
    qc = "Customize Controls",
    general = "General & E-Ink",
}

local function is_shell_topmost(self)
    if UIManager and UIManager.getTopmostVisibleWidget then
        local top = UIManager:getTopmostVisibleWidget()
        return top == nil or top == self
    end
    return true
end

function PaperOSShell:init()
    self.library_state = {
        current_dir = nil,
        filter = "all",
        sort = "recent",
        search_query = "",
        view_mode = self.plugin and self.plugin.settings and self.plugin.settings.default_library_view or "grid",
        page = 1,
        total_pages = 1,
    }
    self.opds_catalog_id = "standard"
    self.opds_page = 1
    self.plugins_filter = "all"
    self.plugins_page = 1
    self.plugin_detail_node = nil
    self.nav_history = {}
    self.return_tab = "home"

    if self.restore_state then
        self.active_tab = self.restore_state.active_tab or self.active_tab
        self.settings_subview = self.restore_state.settings_subview
        self.customizer_page = self.restore_state.customizer_page or 1
        self.plugin_detail_node = self.restore_state.plugin_detail_node
        self.return_tab = self.restore_state.return_tab or self.return_tab
        self.library_state.current_dir = self.restore_state.library_dir
        self.library_state.page = self.restore_state.library_page or 1
        if type(self.restore_state.nav_history) == "table" then
            for _, snap in ipairs(self.restore_state.nav_history) do
                table.insert(self.nav_history, snap)
            end
        end
        self.restore_state = nil
    end

    self.ges_events = {
        ShellSwipe = {
            GestureRange:new{
                ges = "swipe",
                range = function() return self.dimen end,
            },
        },
    }

    self.key_events = {
        NextPage = { { "LPgFwd" }, { "RPgFwd" }, { "Right" } },
        PrevPage = { { "LPgBack" }, { "RPgBack" }, { "Left" } },
        CloseShell = { { "Back" }, { "Home" } },
    }

    self:rebuild(true)
end

function PaperOSShell:captureSnapshot()
    local hist_copy = {}
    for _, s in ipairs(self.nav_history or {}) do
        table.insert(hist_copy, {
            active_tab = s.active_tab,
            settings_subview = s.settings_subview,
            customizer_page = s.customizer_page,
            plugin_detail_node = s.plugin_detail_node,
            library_dir = s.library_dir,
            library_page = s.library_page,
        })
    end
    return {
        active_tab = self.active_tab,
        settings_subview = self.settings_subview,
        customizer_page = self.customizer_page,
        plugin_detail_node = self.plugin_detail_node,
        return_tab = self.return_tab,
        library_dir = self.library_state and self.library_state.current_dir or nil,
        library_page = self.library_state and self.library_state.page or 1,
        nav_history = hist_copy,
    }
end

function PaperOSShell:pushHistory()
    local snap = {
        active_tab = self.active_tab,
        settings_subview = self.settings_subview,
        customizer_page = self.customizer_page,
        plugin_detail_node = self.plugin_detail_node,
        library_dir = self.library_state and self.library_state.current_dir or nil,
        library_page = self.library_state and self.library_state.page or 1,
    }
    local top = self.nav_history[#self.nav_history]
    if top and top.active_tab == snap.active_tab
        and top.settings_subview == snap.settings_subview
        and top.plugin_detail_node == snap.plugin_detail_node
        and top.library_dir == snap.library_dir
        and top.library_page == snap.library_page then
        return
    end
    table.insert(self.nav_history, snap)
    if #self.nav_history > 24 then
        table.remove(self.nav_history, 1)
    end
end

function PaperOSShell:goBack()
    local prev = table.remove(self.nav_history)
    if not prev then
        return false
    end
    self.active_tab = prev.active_tab or "home"
    self.settings_subview = prev.settings_subview
    self.customizer_page = prev.customizer_page or 1
    self.plugin_detail_node = prev.plugin_detail_node
    if self.library_state then
        self.library_state.current_dir = prev.library_dir
        self.library_state.page = prev.library_page or 1
    end
    self:rebuild()
    return true
end

function PaperOSShell:exitSettings()
    local target = self.return_tab or "home"
    if target == "settings" then
        target = "home"
    end
    self.active_tab = target
    self.settings_subview = nil
    self.plugin_detail_node = nil
    self.nav_history = {}
    self:rebuild()
end

function PaperOSShell:getNavItems()
    local settings = (self.plugin and self.plugin.settings) or {}
    local raw_ids = settings.nav_items or { "home", "library", "controls", "settings" }
    local items = {}
    for _, id in ipairs(raw_ids) do
        if not (settings.lockdown_mode and id == "settings") then
            local def = Actions:get(id, settings.custom_koplugin_actions, self.plugin)
            if def then
                table.insert(items, { id = def.id, label = def.label })
            end
        end
    end
    if #items == 0 then
        return {
            { id = "home", label = "Home" },
            { id = "library", label = "Library" },
            { id = "controls", label = "Controls" },
        }
    end
    return items
end

function PaperOSShell:getSwipeableScreenTabs()
    local nav_items = self:getNavItems()
    local tabs = {}
    local seen = {}
    for _, item in ipairs(nav_items) do
        if item.id == "home" or item.id == "library" or item.id == "settings" then
            table.insert(tabs, item.id)
            seen[item.id] = true
        end
    end
    for _, fallback in ipairs({ "home", "library", "settings" }) do
        if not seen[fallback] and not (self.plugin and self.plugin.settings and self.plugin.settings.lockdown_mode and fallback == "settings") then
            table.insert(tabs, fallback)
        end
    end
    return tabs
end

function PaperOSShell:switchAdjacentTab(delta)
    if self.active_tab == "settings" then
        return false
    end
    local tabs = self:getSwipeableScreenTabs()
    if #tabs <= 1 then
        return false
    end
    local cur_idx = 1
    for i, id in ipairs(tabs) do
        if id == self.active_tab then
            cur_idx = i
            break
        end
    end
    local next_idx = cur_idx + delta
    if next_idx < 1 or next_idx > #tabs then
        return false
    end
    self:switchTab(tabs[next_idx], { from_nav = true })
    return true
end

function PaperOSShell:rebuild(skip_refresh)
    local settings = (self.plugin and self.plugin.settings) or {}
    Theme:applySettings(settings)
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    -- Hide bottom nav bar inside Settings and all Settings subviews
    local show_tabbar = (self.active_tab ~= "settings")
    local header_h = Theme:s(44)
    local tabbar_h = show_tabbar and Theme:s(52) or 0
    local content_h = math.max(Theme:s(200), sh - header_h - tabbar_h)

    local header_title = TAB_TITLES[self.active_tab] or "AeraOS"
    if self.active_tab == "settings" and self.settings_subview then
        if self.settings_subview == "plugin_detail" and self.plugin_detail_node and self.plugin_detail_node.title then
            header_title = self.plugin_detail_node.title
        elseif SUBVIEW_TITLES[self.settings_subview] then
            header_title = SUBVIEW_TITLES[self.settings_subview]
        end
    end

    local has_history = (#self.nav_history > 0)
    local show_header_btn = (not show_tabbar)
    local header = Components.HeaderBar{
        width = sw,
        height = header_h,
        title = header_title,
        settings = settings,
        show_back = show_header_btn,
        back_label = has_history and "<- Back" or "Done",
        on_back = function()
            if has_history then
                self:goBack()
            else
                self:exitSettings()
            end
        end,
    }

    local prev_root = self[1]
    if self.active_tab == "settings" then
        Data:clearCache()
    end

    local ok_body, body_or_err = pcall(function()
        if self.active_tab == "library" then
            return LibraryView.build(self, sw, content_h)
        elseif self.active_tab == "settings" then
            return SettingsView.build(self, sw, content_h)
        else
            return HomeView.build(self, sw, content_h)
        end
    end)

    local body = body_or_err
    if not ok_body or not body then
        local err_msg = tostring(body_or_err or "Failed to render view")
        body = CenterContainer:new{
            dimen = Geom:new{ w = sw, h = content_h },
            Components.CardFrame{
                padding = Theme:s(16),
                child = VerticalGroup:new{
                    align = "center",
                    TextBoxWidget:new{
                        text = "AeraOS recovered from a view error:\n" .. err_msg,
                        face = Theme:small(12),
                        width = math.max(Theme:s(160), sw - Theme:s(80)),
                        fgcolor = Theme.ink,
                    },
                    VerticalSpan:new{ width = Theme:s(12) },
                    Components.PillBadge{
                        text = "Return Home",
                        filled = true,
                        on_tap = function()
                            self:switchTab("home", { from_nav = true })
                        end,
                    },
                },
            },
        }
    end

    local root_col = VerticalGroup:new{
        align = "left",
        header,
        body,
    }

    if show_tabbar then
        local tabbar = Components.BottomTabBar{
            width = sw,
            height = tabbar_h,
            active_tab = self.active_tab,
            items = self:getNavItems(),
            on_select = function(action_id)
                local _, refresh_mode = Actions:execute(action_id, {
                    plugin = self.plugin,
                    shell = self,
                    from_nav = true,
                    on_qc_close = function()
                        self:rebuild(true)
                        Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
                    end,
                })
                if self.active_tab ~= "settings"
                    and action_id ~= "home" and action_id ~= "library" and action_id ~= "settings"
                    and action_id ~= "controls" and action_id ~= "resume" and action_id ~= "classic"
                    and action_id ~= "return_kindle" and action_id ~= "plugins"
                    and action_id ~= "device_info" and action_id ~= "ko_builtins" and action_id ~= "appearance"
                    and action_id ~= "aera_opds" and action_id ~= "bt_menu" then
                    if refresh_mode == "full" then
                        Refresh:full("all")
                    elseif refresh_mode == "fast" then
                        self:rebuild(true)
                        Refresh:fast(self, self.dimen)
                    else
                        self:rebuild()
                    end
                end
            end,
        }
        table.insert(root_col, tabbar)
    end

    self[1] = FrameContainer:new{
        bordersize = 0,
        padding = 0,
        margin = 0,
        background = Theme.paper,
        root_col,
    }

    if prev_root and prev_root ~= self[1] and prev_root.free then
        pcall(prev_root.free, prev_root)
    end
    prev_root = nil
    if self.active_tab == "settings" then
        collectgarbage("collect")
    else
        collectgarbage("step", 256)
    end

    if not skip_refresh then
        Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
    end
end

function PaperOSShell:switchTab(tab_id, opts)
    opts = opts or {}
    if self.active_tab ~= tab_id or (tab_id == "settings" and self.settings_subview ~= nil) then
        if tab_id == "settings" and self.active_tab ~= "settings" then
            self.return_tab = self.active_tab
        end
        if opts.from_nav or opts.no_history or tab_id ~= "settings" then
            self.nav_history = {}
        else
            self:pushHistory()
        end
        self.active_tab = tab_id
        self.settings_subview = nil
        self.plugin_detail_node = nil
        self:rebuild()
    end
end

function PaperOSShell:openSettingsSubview(subview_id, opts)
    opts = opts or {}
    if opts.from_nav then
        if self.active_tab ~= "settings" then
            self.return_tab = self.active_tab
        end
        self.nav_history = {}
    else
        self:pushHistory()
    end
    self.active_tab = "settings"
    self.settings_subview = subview_id
    if subview_id ~= "plugin_detail" then
        self.plugin_detail_node = nil
    end
    self.customizer_page = 1
    self:rebuild()
end

function PaperOSShell:openPluginDetail(node, opts)
    opts = opts or {}
    if opts.from_nav then
        if self.active_tab ~= "settings" then
            self.return_tab = self.active_tab
        end
        self.nav_history = {}
    else
        self:pushHistory()
    end
    self.active_tab = "settings"
    self.settings_subview = "plugin_detail"
    self.plugin_detail_node = node
    self.customizer_page = 1
    self:rebuild()
end

function PaperOSShell:enterLibraryFolder(dir_path)
    self:pushHistory()
    self.library_state.current_dir = dir_path
    self.library_state.page = 1
    self:rebuild()
end

function PaperOSShell:onLibraryNextPage()
    if self.active_tab == "library" and self.library_state.page < self.library_state.total_pages then
        self.library_state.page = self.library_state.page + 1
        self:rebuild()
        return true
    end
    return false
end

function PaperOSShell:onLibraryPrevPage()
    if self.active_tab == "library" and self.library_state.page > 1 then
        self.library_state.page = self.library_state.page - 1
        self:rebuild()
        return true
    end
    return false
end

function PaperOSShell:onNextPage()
    if not is_shell_topmost(self) then
        return false
    end
    local mode = self.plugin and self.plugin.settings and self.plugin.settings.gesture_hw_keys or "page_turn"
    if mode == "inverted" then
        return self:onLibraryPrevPage()
    elseif mode == "frontlight" then
        local Hardware = require("core/hardware")
        local fl = Hardware:getFrontlight()
        Hardware:setBrightnessPct(math.min(100, (fl.pct or 0) + 10))
        self:rebuild(true)
        Refresh:fast(self, self.dimen)
        return true
    end
    return self:onLibraryNextPage()
end

function PaperOSShell:onPrevPage()
    if not is_shell_topmost(self) then
        return false
    end
    local mode = self.plugin and self.plugin.settings and self.plugin.settings.gesture_hw_keys or "page_turn"
    if mode == "inverted" then
        return self:onLibraryNextPage()
    elseif mode == "frontlight" then
        local Hardware = require("core/hardware")
        local fl = Hardware:getFrontlight()
        Hardware:setBrightnessPct(math.max(0, (fl.pct or 0) - 10))
        self:rebuild(true)
        Refresh:fast(self, self.dimen)
        return true
    end
    return self:onLibraryPrevPage()
end

function PaperOSShell:onCloseShell()
    if not is_shell_topmost(self) then
        return false
    end
    if self:goBack() then
        return true
    end
    if self.active_tab == "settings" then
        self:exitSettings()
        return true
    end
    if self.active_tab ~= "home" then
        self:switchTab("home", { no_history = true })
        return true
    end
    if self.plugin then
        self.plugin:closeHome()
    end
    return true
end

function PaperOSShell:onShellSwipe(_, ges)
    if not ges then
        return false
    end
    local _, sh = Theme:screenSize()
    if ges.direction == "south" and ges.pos and ges.pos.y <= math.floor(sh * 0.22) then
        if self.plugin then
            self.plugin:showQuickControls(function()
                self:rebuild(true)
                Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
            end)
        end
        return true
    elseif ges.direction == "north" and ges.pos and ges.pos.y >= math.floor(sh * 0.78) then
        local action = self.plugin and self.plugin.settings and self.plugin.settings.gesture_bottom_swipe or "reader_hud"
        if action == "controls" and self.plugin then
            self.plugin:showQuickControls()
            return true
        elseif action == "library" then
            self:switchTab("library", { from_nav = true })
            return true
        end
    elseif ges.direction == "west" then
        if self:onLibraryNextPage() then
            return true
        end
        return self:switchAdjacentTab(1)
    elseif ges.direction == "east" then
        if self:onLibraryPrevPage() then
            return true
        end
        return self:switchAdjacentTab(-1)
    end
    return false
end

function PaperOSShell:onSuspend()
    return false
end

function PaperOSShell:onScreenResize()
    self:rebuild(true)
    Refresh:full("all")
    return false
end

function PaperOSShell:onSetRotationMode()
    local sw, sh = Theme:screenSize()
    if not self.dimen or self.dimen.w ~= sw or self.dimen.h ~= sh then
        self:rebuild(true)
        Refresh:full("all")
    end
    return false
end

function PaperOSShell:onShow()
    Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
end

function PaperOSShell:onCloseWidget()
    Refresh:ui(nil, self.dimen, self.plugin and self.plugin.settings)
end

function PaperOSShell:close()
    local root = self[1]
    self[1] = nil
    if root and root.free then
        pcall(root.free, root)
    end
    Data:clearCache()
    UIManager:close(self)
    collectgarbage("collect")
end

return PaperOSShell
