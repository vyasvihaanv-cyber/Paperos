local BottomContainer = require("ui/widget/container/bottomcontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Event = require("ui/event")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextWidget = require("ui/widget/textwidget")
local TopContainer = require("ui/widget/container/topcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local Components = require("ui/components")
local Refresh = require("core/refresh")
local Theme = require("core/theme")

local ReaderOverlay = InputContainer:extend{
    name = "paperos_reader_overlay",
    plugin = nil,
    reader_ui = nil,
}

function ReaderOverlay:init()
    self.ges_events = {
        TapDismiss = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        },
    }
    self:buildUI()
end

function ReaderOverlay:getBookProgress()
    local title = "Reading"
    local page = 1
    local total = 1
    local pct = 0

    local ui = self.reader_ui or (self.plugin and self.plugin.ui)
    if ui and ui.document then
        local props = ui.doc_props or (ui.document.getProps and ui.document:getProps()) or {}
        if props.title and props.title ~= "" then
            title = props.title
        end
        if ui.document.getPageCount then
            total = math.max(1, ui.document:getPageCount() or 1)
        end
        if ui.getCurrentPage then
            page = math.max(1, ui.getCurrentPage() or 1)
        elseif ui.paging and ui.paging.current_page then
            page = math.max(1, ui.paging.current_page)
        end
        pct = math.max(0, math.min(100, math.floor((page / total) * 100 + 0.5)))
    end

    return {
        title = title,
        page = page,
        total = total,
        pct = pct,
    }
end

function ReaderOverlay:buildUI()
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local info = self:getBookProgress()
    local bar_w = math.min(sw - Theme:s(24), Theme:s(560))
    local inner_w = bar_w - Theme:s(24)

    -- Top Floating Zen Bar
    local home_btn = Components.PillBadge{
        text = "<- Home",
        filled = true,
        font_size = 11,
        pad_v = 4,
        pad_h = 10,
        on_tap = function()
            self:closeOverlay()
            if self.plugin then
                self.plugin:showHome()
            end
        end,
    }

    local classic_btn = Components.PillBadge{
        text = "Classic Menu",
        subtle = true,
        font_size = 11,
        pad_v = 4,
        pad_h = 10,
        on_tap = function()
            self:closeOverlay()
            if self.reader_ui and self.reader_ui.menu and self.reader_ui.menu.onShowMenu then
                self.reader_ui.menu:onShowMenu()
            else
                UIManager:sendEvent(Event:new("ShowMenu"))
            end
        end,
    }

    local top_left_w = math.floor(inner_w * 0.68)
    self.top_bar = FrameContainer:new{
        radius = Theme:s(12),
        bordersize = Theme:s(2),
        color = Theme.ink,
        background = Theme.paper,
        padding = Theme:s(10),
        HorizontalGroup:new{
            align = "center",
            LeftContainer:new{
                dimen = Geom:new{ w = top_left_w, h = Theme:s(30) },
                HorizontalGroup:new{
                    align = "center",
                    home_btn,
                    HorizontalSpan:new{ width = Theme:s(10) },
                    TextWidget:new{
                        text = info.title,
                        face = Theme:sansBold(13),
                        fgcolor = Theme.ink,
                        max_width = math.max(Theme:s(60), top_left_w - Theme:s(96)),
                    },
                },
            },
            RightContainer:new{
                dimen = Geom:new{ w = inner_w - top_left_w, h = Theme:s(30) },
                classic_btn,
            },
        },
    }

    -- Bottom Floating Zen Card
    local cur_font = (self.plugin and self.plugin.settings and self.plugin.settings.reader_font_family == "sans") and "Sans" or "Serif"
    local font_row = HorizontalGroup:new{
        align = "center",
        Components.PillBadge{
            text = cur_font,
            font_size = 11,
            pad_v = 3,
            pad_h = 8,
            on_tap = function()
                if self.plugin then
                    local next_f = (cur_font == "Serif") and "sans" or "serif"
                    self.plugin:setSetting("reader_font_family", next_f)
                    UIManager:sendEvent(Event:new("SetFont", next_f == "serif" and "Noto Serif" or "Noto Sans"))
                end
                self:buildUI()
                Refresh:ui(self, self.bottom_bar.dimen, self.plugin and self.plugin.settings)
            end,
        },
        HorizontalSpan:new{ width = Theme:s(6) },
        Components.PillBadge{
            text = "A-",
            font_size = 12,
            pad_v = 3,
            pad_h = 10,
            on_tap = function()
                UIManager:sendEvent(Event:new("DecreaseFontSize", 1))
                Refresh:ui(self, nil, self.plugin and self.plugin.settings)
            end,
        },
        HorizontalSpan:new{ width = Theme:s(6) },
        Components.PillBadge{
            text = "A+",
            font_size = 12,
            pad_v = 3,
            pad_h = 10,
            on_tap = function()
                UIManager:sendEvent(Event:new("IncreaseFontSize", 1))
                Refresh:ui(self, nil, self.plugin and self.plugin.settings)
            end,
        },
    }

    local bottom_header = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.52), h = Theme:s(26) },
            TextWidget:new{
                text = string.format("Page %d of %d  (%d%%)", info.page, info.total, info.pct),
                face = Theme:sansBold(12),
                fgcolor = Theme.ink,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.52), h = Theme:s(26) },
            font_row,
        },
    }

    local scrubber = Components.StepSlider{
        label = "Jump to Position",
        width = inner_w,
        value_pct = info.pct,
        readout = string.format("%d%%", info.pct),
        on_change = function(target_pct)
            local target_page = math.max(1, math.floor((target_pct / 100) * info.total + 0.5))
            UIManager:sendEvent(Event:new("GotoPercent", target_pct))
            UIManager:sendEvent(Event:new("GotoPage", target_page))
            self:buildUI()
            Refresh:fast(self, self.bottom_bar.dimen)
        end,
    }

    self.bottom_bar = FrameContainer:new{
        radius = Theme:s(12),
        bordersize = Theme:s(2),
        color = Theme.ink,
        background = Theme.paper,
        padding = Theme:s(12),
        VerticalGroup:new{
            align = "left",
            bottom_header,
            VerticalSpan:new{ width = Theme:s(10) },
            scrubber,
        },
    }

    local middle_h = math.max(Theme:s(40), sh - Theme:s(220))
    self[1] = FrameContainer:new{
        bordersize = 0,
        padding = 0,
        background = nil,
        VerticalGroup:new{
            align = "center",
            TopContainer:new{
                dimen = Geom:new{ w = sw, h = Theme:s(76) },
                FrameContainer:new{
                    bordersize = 0,
                    padding_top = Theme:s(12),
                    padding_left = 0,
                    padding_right = 0,
                    padding_bottom = 0,
                    background = nil,
                    self.top_bar,
                },
            },
            CenterContainer:new{
                dimen = Geom:new{ w = sw, h = middle_h },
                VerticalSpan:new{ width = Theme:s(1) },
            },
            BottomContainer:new{
                dimen = Geom:new{ w = sw, h = sh - Theme:s(76) - middle_h },
                FrameContainer:new{
                    bordersize = 0,
                    padding_top = 0,
                    padding_left = 0,
                    padding_right = 0,
                    padding_bottom = Theme:s(14),
                    background = nil,
                    self.bottom_bar,
                },
            },
        },
    }
end

function ReaderOverlay:onTapDismiss(_, ges)
    if ges and ges.pos then
        local in_top = self.top_bar and self.top_bar.dimen and ges.pos:inRect(self.top_bar.dimen)
        local in_bot = self.bottom_bar and self.bottom_bar.dimen and ges.pos:inRect(self.bottom_bar.dimen)
        if not in_top and not in_bot then
            self:closeOverlay()
            return true
        end
    end
    return true
end

function ReaderOverlay:closeOverlay()
    UIManager:close(self)
end

function ReaderOverlay:onShow()
    Refresh:ui(self, self.dimen, self.plugin and self.plugin.settings)
end

function ReaderOverlay:onCloseWidget()
    Refresh:ui(nil, self.dimen, self.plugin and self.plugin.settings)
end

return ReaderOverlay
