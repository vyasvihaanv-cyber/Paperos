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
local TopContainer = require("ui/widget/container/topcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local Components = require("ui/components")
local Hardware = require("core/hardware")
local Refresh = require("core/refresh")
local Theme = require("core/theme")

local QuickControls = InputContainer:extend{
    name = "paperos_quick_controls",
    plugin = nil,
    on_close = nil,
}

function QuickControls:init()
    self.ges_events = {
        TapClose = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        },
        SwipeUpClose = {
            GestureRange:new{
                ges = "swipe",
                range = function() return self.dimen end,
            },
        },
    }
    self:buildUI()
end

function QuickControls:buildUI()
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local drawer_w = math.min(sw - Theme:s(24), Theme:s(520))
    local inner_w = drawer_w - Theme:s(28)

    local fl = Hardware:getFrontlight()
    local warmth = Hardware:getWarmth()
    local wifi_on = Hardware:isWifiOn()
    local night_on = Hardware:isNightMode()
    local is_land = Hardware:isLandscape()
    local zen_locked = self.plugin and self.plugin.settings and self.plugin.settings.zen_lock_root

    local header = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.65), h = Theme:s(28) },
            TextWidget:new{
                text = "Quick Controls",
                face = Theme:sansBold(16),
                fgcolor = Theme.ink,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.65), h = Theme:s(28) },
            Components.PillBadge{
                text = "Close",
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    self:closeDrawer()
                end,
            },
        },
    }

    -- 2x3 Toggle Tile Grid
    local tile_gap = Theme:s(10)
    local tile_w = math.floor((inner_w - tile_gap * 2) / 3)
    local tile_h = Theme:s(54)

    local function toggle_tile(title, state_str, active, on_tap)
        local bg = active and Theme.ink or Theme.paper
        local fg = active and Theme.paper or Theme.ink
        local sub_fg = active and Theme.paper or Theme.ink_secondary
        return Components.Tapable:new{
            on_tap = on_tap,
            FrameContainer:new{
                radius = Theme:s(10),
                bordersize = Theme:s(1),
                color = Theme.ink,
                background = bg,
                padding = 0,
                CenterContainer:new{
                    dimen = Geom:new{ w = tile_w - Theme:s(2), h = tile_h - Theme:s(2) },
                    VerticalGroup:new{
                        align = "center",
                        TextWidget:new{
                            text = title,
                            face = Theme:sansBold(12),
                            fgcolor = fg,
                        },
                        VerticalSpan:new{ width = Theme:s(2) },
                        TextWidget:new{
                            text = state_str,
                            face = Theme:small(10),
                            fgcolor = sub_fg,
                        },
                    },
                },
            },
        }
    end

    local row1 = HorizontalGroup:new{
        toggle_tile("Wi-Fi", wifi_on and "Connected" or "Off", wifi_on, function()
            Hardware:toggleWifi(function()
                self:refreshDrawer("fast")
            end)
            self:refreshDrawer("fast")
        end),
        HorizontalSpan:new{ width = tile_gap },
        toggle_tile("Night Mode", night_on and "Dark" or "Light", night_on, function()
            Hardware:toggleNightMode()
            self:refreshDrawer("full")
        end),
        HorizontalSpan:new{ width = tile_gap },
        toggle_tile("Frontlight", fl.on and string.format("%d%%", fl.pct) or "Off", fl.on, function()
            Hardware:toggleFrontlight()
            self:refreshDrawer("fast")
        end),
    }

    local row2 = HorizontalGroup:new{
        toggle_tile("Rotation", is_land and "Landscape" or "Portrait", is_land, function()
            Hardware:toggleRotation()
            self:refreshDrawer("ui")
        end),
        HorizontalSpan:new{ width = tile_gap },
        toggle_tile("Zen Lock", zen_locked and "Locked" or "Unlocked", zen_locked, function()
            if self.plugin then
                self.plugin:toggleSetting("zen_lock_root")
            end
            self:refreshDrawer("fast")
        end),
        HorizontalSpan:new{ width = tile_gap },
        toggle_tile("De-Ghost", "Full Clear", false, function()
            Refresh:full("all")
        end),
    }

    local sliders = VerticalGroup:new{ align = "left" }
    table.insert(sliders, Components.StepSlider{
        label = "Frontlight Brightness",
        width = inner_w,
        value_pct = fl.on and fl.pct or 0,
        readout = fl.supported and string.format("%d%%", fl.on and fl.pct or 0) or "N/A",
        on_change = function(new_pct)
            Hardware:setBrightnessPct(new_pct)
            self:refreshDrawer("fast")
        end,
    })

    table.insert(sliders, VerticalSpan:new{ width = Theme:s(10) })
    table.insert(sliders, Components.StepSlider{
        label = "Color Warmth",
        width = inner_w,
        value_pct = warmth.pct,
        readout = warmth.supported and string.format("%d%%", warmth.pct) or "N/A",
        on_change = function(new_pct)
            Hardware:setWarmthPct(new_pct)
            self:refreshDrawer("fast")
        end,
    })

    local presets = HorizontalGroup:new{
        align = "center",
        TextWidget:new{
            text = "Presets:",
            face = Theme:small(11),
            fgcolor = Theme.ink_secondary,
        },
        HorizontalSpan:new{ width = Theme:s(8) },
    }
    local preset_list = {
        { id = "daylight", label = "Daylight" },
        { id = "indoor", label = "Indoor" },
        { id = "bedtime", label = "Bedtime" },
        { id = "off", label = "Off" },
    }
    for i, p in ipairs(preset_list) do
        table.insert(presets, Components.PillBadge{
            text = p.label,
            font_size = 11,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                Hardware:applyLightingPreset(p.id)
                self:refreshDrawer("fast")
            end,
        })
        if i < #preset_list then
            table.insert(presets, HorizontalSpan:new{ width = Theme:s(6) })
        end
    end

    self.drawer_frame = FrameContainer:new{
        radius = Theme:s(14),
        bordersize = Theme:s(2),
        color = Theme.ink,
        background = Theme.paper,
        padding = Theme:s(14),
        VerticalGroup:new{
            align = "left",
            header,
            VerticalSpan:new{ width = Theme:s(8) },
            LineWidget:new{
                dimen = Geom:new{ w = inner_w, h = Theme:s(1) },
                background = Theme.border_light,
            },
            VerticalSpan:new{ width = Theme:s(10) },
            row1,
            VerticalSpan:new{ width = Theme:s(10) },
            row2,
            VerticalSpan:new{ width = Theme:s(12) },
            sliders,
            VerticalSpan:new{ width = Theme:s(12) },
            presets,
        },
    }

    self[1] = TopContainer:new{
        dimen = Geom:new{ w = sw, h = sh },
        FrameContainer:new{
            bordersize = 0,
            padding_top = Theme:s(14),
            padding_left = 0,
            padding_right = 0,
            padding_bottom = 0,
            background = nil,
            self.drawer_frame,
        },
    }
end

function QuickControls:refreshDrawer(mode)
    self:buildUI()
    if mode == "fast" then
        Refresh:fast(self, self.drawer_frame.dimen)
    elseif mode == "full" then
        Refresh:full("all")
    else
        Refresh:ui(self, self.drawer_frame.dimen, self.plugin and self.plugin.settings)
    end
end

function QuickControls:onTapClose(_, ges)
    if self.drawer_frame and self.drawer_frame.dimen and ges and ges.pos then
        if not ges.pos:inRect(self.drawer_frame.dimen) then
            self:closeDrawer()
            return true
        end
    end
    return true
end

function QuickControls:onSwipeUpClose(_, ges)
    if ges and ges.direction == "north" then
        self:closeDrawer()
        return true
    end
    return true
end

function QuickControls:closeDrawer()
    UIManager:close(self)
    if self.on_close then
        self.on_close()
    end
end

function QuickControls:onShow()
    Refresh:ui(self, function() return self.drawer_frame and self.drawer_frame.dimen or self.dimen end,
        self.plugin and self.plugin.settings)
end

function QuickControls:onCloseWidget()
    Refresh:ui(nil, function() return self.drawer_frame and self.drawer_frame.dimen or self.dimen end,
        self.plugin and self.plugin.settings)
end

return QuickControls
