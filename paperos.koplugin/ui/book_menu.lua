local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local Components = require("ui/components")
local Data = require("core/data")
local Refresh = require("core/refresh")
local Theme = require("core/theme")

local BookMenu = InputContainer:extend{
    name = "aeraos_book_menu",
    plugin = nil,
    book = nil,
    on_updated = nil,
}

function BookMenu:init()
    self.ges_events = {
        TapClose = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        },
    }
    self:buildUI()
end

function BookMenu:buildUI()
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local book = self.book or {}
    local card_w = math.min(sw - Theme:s(36), Theme:s(420))
    local inner_w = card_w - Theme:s(28)

    local is_fav = Data:isFavorite(book.filepath, self.plugin and self.plugin.settings)
    local is_tbr = Data:isTBR(book.filepath, self.plugin and self.plugin.settings)
    local pct_int = math.floor((book.percent or 0) * 100 + 0.5)
    local status = book.status or "unread"

    local header = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.72), h = Theme:s(36) },
            VerticalGroup:new{
                align = "left",
                TextWidget:new{
                    text = book.title or "Book Options",
                    face = Theme:serifBold(15),
                    fgcolor = Theme.ink,
                    max_width = math.floor(inner_w * 0.70),
                },
                TextWidget:new{
                    text = string.format("%s · %d%%", book.authors or "Unknown", pct_int),
                    face = Theme:small(11),
                    fgcolor = Theme.ink_secondary,
                    max_width = math.floor(inner_w * 0.70),
                },
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.72), h = Theme:s(36) },
            Components.PillBadge{
                text = "Close",
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    self:closeMenu()
                end,
            },
        },
    }

    local function action_row(title, pill_text, filled, on_tap)
        local left_w = math.floor(inner_w * 0.64)
        local right_w = inner_w - left_w
        return Components.Tapable:new{
            on_tap = on_tap,
            FrameContainer:new{
                bordersize = 0,
                padding_top = Theme:s(7),
                padding_bottom = Theme:s(7),
                padding_left = 0,
                padding_right = 0,
                background = Theme.paper,
                HorizontalGroup:new{
                    align = "center",
                    LeftContainer:new{
                        dimen = Geom:new{ w = left_w, h = Theme:s(24) },
                        TextWidget:new{
                            text = title,
                            face = Theme:sansBold(13),
                            fgcolor = Theme.ink,
                            max_width = left_w,
                        },
                    },
                    RightContainer:new{
                        dimen = Geom:new{ w = right_w, h = Theme:s(24) },
                        Components.PillBadge{
                            text = pill_text,
                            filled = filled,
                            font_size = 10,
                            pad_v = 2,
                            pad_h = 10,
                        },
                    },
                },
            },
        }
    end

    local function divider()
        return LineWidget:new{
            dimen = Geom:new{ w = inner_w, h = Theme:s(1) },
            background = Theme.border_light,
        }
    end

    local status_row = HorizontalGroup:new{
        align = "center",
        TextWidget:new{
            text = "Status:",
            face = Theme:small(11),
            fgcolor = Theme.ink_secondary,
        },
        HorizontalSpan:new{ width = Theme:s(8) },
        Components.PillBadge{
            text = "Unread",
            filled = (status == "unread" or status == ""),
            font_size = 11,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                Data:setBookStatus(book.filepath, "unread", 0)
                book.status = "unread"
                book.percent = 0
                self:refreshMenu()
            end,
        },
        HorizontalSpan:new{ width = Theme:s(6) },
        Components.PillBadge{
            text = "Reading",
            filled = (status == "reading"),
            font_size = 11,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                local next_p = (book.percent and book.percent > 0 and book.percent < 0.99) and book.percent or 0.1
                Data:setBookStatus(book.filepath, "reading", next_p)
                book.status = "reading"
                book.percent = next_p
                self:refreshMenu()
            end,
        },
        HorizontalSpan:new{ width = Theme:s(6) },
        Components.PillBadge{
            text = "Done",
            filled = (status == "complete" or pct_int >= 100),
            font_size = 11,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                Data:setBookStatus(book.filepath, "complete", 1.0)
                book.status = "complete"
                book.percent = 1.0
                self:refreshMenu()
            end,
        },
    }

    self.card_frame = FrameContainer:new{
        radius = Theme:s(14),
        bordersize = Theme:s(2),
        color = Theme.ink,
        background = Theme.paper,
        padding = Theme:s(14),
        VerticalGroup:new{
            align = "left",
            header,
            VerticalSpan:new{ width = Theme:s(8) },
            divider(),
            action_row("Open Book", "Read ->", true, function()
                self:closeMenu()
                if self.plugin then
                    self.plugin:openBook(book.filepath)
                end
            end),
            divider(),
            action_row("Favorite", is_fav and "Starred" or "Add", is_fav, function()
                if self.plugin then
                    Data:toggleFavorite(book.filepath, self.plugin.settings)
                    self.plugin:saveSettings()
                end
                self:refreshMenu()
            end),
            divider(),
            action_row("To Be Read (TBR)", is_tbr and "In TBR" or "Add", is_tbr, function()
                if self.plugin then
                    Data:toggleTBR(book.filepath, self.plugin.settings)
                    self.plugin:saveSettings()
                end
                self:refreshMenu()
            end),
            divider(),
            VerticalSpan:new{ width = Theme:s(8) },
            status_row,
        },
    }

    self[1] = CenterContainer:new{
        dimen = Geom:new{ w = sw, h = sh },
        self.card_frame,
    }
end

function BookMenu:refreshMenu()
    self:buildUI()
    Refresh:fast(self, self.card_frame.dimen)
    if self.on_updated then
        self.on_updated()
    end
end

function BookMenu:onTapClose(_, ges)
    if self.card_frame and self.card_frame.dimen and ges and ges.pos then
        if not ges.pos:inRect(self.card_frame.dimen) then
            self:closeMenu()
            return true
        end
    end
    return true
end

function BookMenu:closeMenu()
    UIManager:close(self)
end

function BookMenu:onShow()
    Refresh:ui(self, function() return self.card_frame and self.card_frame.dimen or self.dimen end,
        self.plugin and self.plugin.settings)
end

function BookMenu:onScreenResize()
    self:buildUI()
    Refresh:full("all")
    return false
end

function BookMenu:onCloseWidget()
    Refresh:ui(nil, function() return self.card_frame and self.card_frame.dimen or self.dimen end,
        self.plugin and self.plugin.settings)
end

return BookMenu
