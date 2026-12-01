local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")

local Actions = require("core/actions")
local Components = require("ui/components")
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
}

local TAB_TITLES = {
    home = "AeraOS",
    library = "Library",
    settings = "AeraOS Settings",
}

function PaperOSShell:init()
    self.library_state = {
        current_dir = nil,
        filter = "all",
        sort = "recent",
        view_mode = self.plugin and self.plugin.settings and self.plugin.settings.default_library_view or "grid",
        page = 1,
        total_pages = 1,
    }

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

function PaperOSShell:getNavItems()
    local settings = (self.plugin and self.plugin.settings) or {}
    local raw_ids = settings.nav_items or { "home", "library", "controls", "settings" }
    local items = {}
    for _, id in ipairs(raw_ids) do
        local def = Actions:get(id, settings.custom_koplugin_actions)
        if def then
            table.insert(items, { id = def.id, label = def.label })
        end
    end
    if #items == 0 then
        return {
            { id = "home", label = "Home" },
            { id = "library", label = "Library" },
            { id = "controls", label = "Controls" },
            { id = "settings", label = "Settings" },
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
        if not seen[fallback] then
            table.insert(tabs, fallback)
        end
    end
    return tabs
end

function PaperOSShell:switchAdjacentTab(delta)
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
    self:switchTab(tabs[next_idx])
    return true
end

function PaperOSShell:rebuild(skip_refresh)
    Theme:applySettings(self.plugin and self.plugin.settings)
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local header_h = Theme:s(44)
    local tabbar_h = Theme:s(52)
    local content_h = math.max(Theme:s(200), sh - header_h - tabbar_h)

    local header = Components.HeaderBar{
        width = sw,
        height = header_h,
        title = TAB_TITLES[self.active_tab] or "AeraOS",
    }

    local body
    if self.active_tab == "library" then
        body = LibraryView.build(self, sw, content_h)
    elseif self.active_tab == "settings" then
        body = SettingsView.build(self, sw, content_h)
    else
        body = HomeView.build(self, sw, content_h)
    end

    local tabbar = Components.BottomTabBar{
        width = sw,
        height = tabbar_h,
        active_tab = self.active_tab,
        items = self:getNavItems(),
        on_select = function(action_id)
            local _, refresh_mode = Actions:execute(action_id, {
                plugin = self.plugin,
                shell = self,
                on_qc_close = function()
                    self:rebuild(true)
                    Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
                end,
            })
            if action_id ~= "home" and action_id ~= "library" and action_id ~= "settings" and action_id ~= "controls" and action_id ~= "resume" and action_id ~= "classic" then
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

    self[1] = FrameContainer:new{
        bordersize = 0,
        padding = 0,
        margin = 0,
        background = Theme.paper,
        VerticalGroup:new{
            align = "left",
            header,
            body,
            tabbar,
        },
    }

    if not skip_refresh then
        Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
    end
end

function PaperOSShell:switchTab(tab_id)
    if self.active_tab ~= tab_id then
        self.active_tab = tab_id
        if tab_id ~= "settings" then
            self.settings_subview = nil
        end
        self:rebuild()
    elseif tab_id == "settings" and self.settings_subview ~= nil then
        self.settings_subview = nil
        self:rebuild()
    end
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
    return self:onLibraryNextPage()
end

function PaperOSShell:onPrevPage()
    return self:onLibraryPrevPage()
end

function PaperOSShell:onCloseShell()
    if self.active_tab == "settings" and self.settings_subview ~= nil then
        self.settings_subview = nil
        self:rebuild()
        return true
    end
    if self.active_tab ~= "home" then
        self:switchTab("home")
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

function PaperOSShell:onScreenResize()
    self:rebuild()
    return true
end

function PaperOSShell:onShow()
    Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
end

function PaperOSShell:onCloseWidget()
    Refresh:ui(nil, self.dimen, self.plugin and self.plugin.settings)
end

function PaperOSShell:close()
    UIManager:close(self)
end

return PaperOSShell
