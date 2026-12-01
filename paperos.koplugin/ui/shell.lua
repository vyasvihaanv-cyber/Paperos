local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")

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
}

local TAB_TITLES = {
    home = "PaperOS",
    library = "Library",
    settings = "Zen Settings",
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

function PaperOSShell:rebuild(skip_refresh)
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local header_h = Theme:s(44)
    local tabbar_h = Theme:s(52)
    local content_h = math.max(Theme:s(200), sh - header_h - tabbar_h)

    local header = Components.HeaderBar{
        width = sw,
        height = header_h,
        title = TAB_TITLES[self.active_tab] or "PaperOS",
        on_open_controls = function()
            if self.plugin then
                self.plugin:showQuickControls(function()
                    self:rebuild(true)
                    Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
                end)
            end
        end,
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
        on_select = function(tab_id)
            if tab_id == "controls" then
                if self.plugin then
                    self.plugin:showQuickControls(function()
                        self:rebuild(true)
                        Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
                    end)
                end
                return
            end
            self:switchTab(tab_id)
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
        return self:onLibraryNextPage()
    elseif ges.direction == "east" then
        return self:onLibraryPrevPage()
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
