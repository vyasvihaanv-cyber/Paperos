local BottomContainer = require("ui/widget/container/bottomcontainer")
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
local Refresh = require("core/refresh")
local Theme = require("core/theme")

local KeyboardModal = InputContainer:extend{
    name = "paperos_keyboard_modal",
    plugin = nil,
    query = "",
    on_submit = nil,
}

local KEY_ROWS = {
    { "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P" },
    { "A", "S", "D", "F", "G", "H", "J", "K", "L" },
    { "Z", "X", "C", "V", "B", "N", "M", "<-" },
}

function KeyboardModal:init()
    self.query = self.query or ""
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

function KeyboardModal:buildUI()
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local is_landscape = (sw > sh)
    local panel_w = is_landscape and math.min(sw, Theme:s(620)) or sw
    local inner_w = panel_w - Theme:s(24)

    -- Top Header: Title + Close
    local header = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.65), h = Theme:s(26) },
            TextWidget:new{
                text = "Search Library",
                face = Theme:sansBold(14),
                fgcolor = Theme.ink,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.65), h = Theme:s(26) },
            Components.PillBadge{
                text = "Cancel",
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    self:closeModal()
                end,
            },
        },
    }

    -- Input preview bar
    local display_q = (#self.query > 0) and (self.query .. "_") or "Type title or author..."
    local input_box = FrameContainer:new{
        radius = Theme:s(10),
        bordersize = Theme:s(1),
        color = Theme.ink,
        background = Theme.surface_subtle,
        padding_top = Theme:s(8),
        padding_bottom = Theme:s(8),
        padding_left = Theme:s(10),
        padding_right = Theme:s(10),
        HorizontalGroup:new{
            align = "center",
            LeftContainer:new{
                dimen = Geom:new{ w = math.floor(inner_w * 0.72), h = Theme:s(20) },
                TextWidget:new{
                    text = display_q,
                    face = Theme:sansBold(13),
                    fgcolor = (#self.query > 0) and Theme.ink or Theme.ink_muted,
                    max_width = math.floor(inner_w * 0.70),
                },
            },
            RightContainer:new{
                dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.72) - Theme:s(22), h = Theme:s(20) },
                Components.PillBadge{
                    text = "Clear",
                    font_size = 10,
                    pad_v = 2,
                    pad_h = 8,
                    on_tap = function()
                        self.query = ""
                        self:buildUI()
                        Refresh:fast(self, self.panel.dimen)
                    end,
                },
            },
        },
    }

    local kb_rows = VerticalGroup:new{ align = "center" }
    local gap = Theme:s(4)
    local key_h = Theme:s(is_landscape and 28 or 34)
    for _, row in ipairs(KEY_ROWS) do
        local n = #row
        local key_w = math.floor((inner_w - gap * (n - 1)) / n)
        local hgroup = HorizontalGroup:new{ align = "center" }
        for idx, k in ipairs(row) do
            table.insert(hgroup, Components.Tapable:new{
                on_tap = function()
                    if k == "<-" then
                        if #self.query > 0 then
                            self.query = self.query:sub(1, #self.query - 1)
                        end
                    else
                        local ch = (#self.query == 0) and k or k:lower()
                        self.query = self.query .. ch
                    end
                    self:buildUI()
                    Refresh:fast(self, self.panel.dimen)
                end,
                FrameContainer:new{
                    radius = Theme:s(6),
                    bordersize = Theme:s(1),
                    color = Theme.ink,
                    background = (k == "<-") and Theme.surface_subtle or Theme.paper,
                    padding = 0,
                    CenterContainer:new{
                        dimen = Geom:new{ w = key_w - Theme:s(2), h = key_h },
                        TextWidget:new{
                            text = k,
                            face = Theme:sansBold(12),
                            fgcolor = Theme.ink,
                        },
                    },
                },
            })
            if idx < n then
                table.insert(hgroup, HorizontalSpan:new{ width = gap })
            end
        end
        table.insert(kb_rows, hgroup)
        table.insert(kb_rows, VerticalSpan:new{ width = Theme:s(5) })
    end

    -- Bottom row: Space + Search
    local space_w = math.floor(inner_w * 0.62)
    local go_w = inner_w - space_w - Theme:s(8)
    local action_row = HorizontalGroup:new{
        align = "center",
        Components.Tapable:new{
            on_tap = function()
                self.query = self.query .. " "
                self:buildUI()
                Refresh:fast(self, self.panel.dimen)
            end,
            FrameContainer:new{
                radius = Theme:s(6),
                bordersize = Theme:s(1),
                color = Theme.ink,
                background = Theme.surface_subtle,
                padding = 0,
                CenterContainer:new{
                    dimen = Geom:new{ w = space_w - Theme:s(2), h = Theme:s(34) },
                    TextWidget:new{
                        text = "Space",
                        face = Theme:sans(12),
                        fgcolor = Theme.ink,
                    },
                },
            },
        },
        HorizontalSpan:new{ width = Theme:s(8) },
        Components.Tapable:new{
            on_tap = function()
                local q = self.query
                local cb = self.on_submit
                self:closeModal()
                if cb then
                    cb(q)
                end
            end,
            FrameContainer:new{
                radius = Theme:s(6),
                bordersize = Theme:s(1),
                color = Theme.ink,
                background = Theme.ink,
                padding = 0,
                CenterContainer:new{
                    dimen = Geom:new{ w = go_w - Theme:s(2), h = Theme:s(34) },
                    TextWidget:new{
                        text = "Search",
                        face = Theme:sansBold(12),
                        fgcolor = Theme.paper,
                    },
                },
            },
        },
    }

    local body = VerticalGroup:new{
        align = "left",
        header,
        VerticalSpan:new{ width = Theme:s(8) },
        input_box,
        VerticalSpan:new{ width = Theme:s(10) },
        kb_rows,
        action_row,
    }

    self.panel = FrameContainer:new{
        radius = is_landscape and Theme:s(10) or 0,
        bordersize = is_landscape and Theme:s(1) or 0,
        color = Theme.ink,
        padding = 0,
        background = Theme.paper,
        VerticalGroup:new{
            align = "left",
            LineWidget:new{
                dimen = Geom:new{ w = panel_w, h = Theme:s(2) },
                background = Theme.ink,
            },
            FrameContainer:new{
                bordersize = 0,
                padding = Theme:s(12),
                background = Theme.paper,
                body,
            },
        },
    }

    self[1] = BottomContainer:new{
        dimen = Geom:new{ w = sw, h = sh },
        self.panel,
    }
end

function KeyboardModal:onTapDismiss(_, ges)
    if self.panel and self.panel.dimen and ges and ges.pos then
        if not ges.pos:inRect(self.panel.dimen) then
            self:closeModal()
            return true
        end
    end
    return true
end

function KeyboardModal:closeModal()
    UIManager:close(self)
end

function KeyboardModal:onScreenResize()
    self:buildUI()
    Refresh:full("all")
    return false
end

function KeyboardModal:onShow()
    Refresh:ui(self, function() return self.panel and self.panel.dimen or self.dimen end,
        self.plugin and self.plugin.settings)
end

return KeyboardModal
