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

local Actions = require("core/actions")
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

    local settings = (self.plugin and self.plugin.settings) or {}
    local drawer_w = sw
    local inner_w = drawer_w - Theme:s(28)

    local fl = Hardware:getFrontlight()
    local supports_warmth = Hardware:hasNaturalLight()
    local warmth = Hardware:getWarmth()

    local header_btns = HorizontalGroup:new{
        align = "center",
    }
    if not settings.lockdown_mode then
        table.insert(header_btns, Components.PillBadge{
            text = "Customize",
            subtle = true,
            font_size = 11,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                self:closeDrawer()
                if self.plugin then
                    local shell = self.plugin:showHome()
                    if shell and shell.openSettingsSubview then
                        shell:openSettingsSubview("qc")
                    end
                end
            end,
        })
        table.insert(header_btns, HorizontalSpan:new{ width = Theme:s(6) })
    end
    table.insert(header_btns, Components.PillBadge{
        text = "Close",
        font_size = 11,
        pad_v = 3,
        pad_h = 10,
        on_tap = function()
            self:closeDrawer()
        end,
    })

    local header = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.50), h = Theme:s(28) },
            TextWidget:new{
                text = "Quick Controls",
                face = Theme:sansBold(16),
                fgcolor = Theme.ink,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.50), h = Theme:s(28) },
            header_btns,
        },
    }

    local is_landscape = (sw > sh)
    local show_brightness = (settings.qc_show_brightness ~= false) and fl.supported
    local show_warmth = (settings.qc_show_warmth ~= false) and supports_warmth
    local show_presets = (settings.qc_show_presets ~= false) and fl.supported
    local has_right_pane = (show_brightness or show_warmth or show_presets)

    local tile_ids = settings.qc_tiles or { "wifi", "night", "frontlight", "rotation", "zenlock", "deghost" }
    local tile_gap = Theme:s(is_landscape and 8 or 10)
    local pane_gap = Theme:s(16)
    local tiles_area_w = (is_landscape and has_right_pane)
        and math.floor((inner_w - pane_gap) * 0.54)
        or inner_w
    local right_area_w = (is_landscape and has_right_pane)
        and (inner_w - tiles_area_w - pane_gap)
        or inner_w

    local cols = (is_landscape and not has_right_pane) and 4 or 3
    local tile_w = math.floor((tiles_area_w - tile_gap * (cols - 1)) / cols)
    local tile_h = Theme:s(is_landscape and 44 or 54)

    local function build_tile(action_id)
        local def = Actions:get(action_id, settings.custom_koplugin_actions)
        if not def or (def.requires_warmth and not supports_warmth) then
            return nil
        end
        local state_str, active = Actions:getTileStatus(action_id, self.plugin)
        local bg = active and Theme.ink or Theme.paper
        local fg = active and Theme.paper or Theme.ink
        local sub_fg = active and Theme.paper or Theme.ink_secondary
        return Components.Tapable:new{
            on_tap = function()
                local closed = false
                local _, refresh_mode = Actions:execute(action_id, {
                    plugin = self.plugin,
                    shell = self.plugin and self.plugin.shell,
                    close_qc = function()
                        closed = true
                        self:closeDrawer()
                    end,
                    on_async_done = function()
                        if not closed then
                            self:refreshDrawer("fast")
                        end
                    end,
                })
                if not closed then
                    self:refreshDrawer(refresh_mode or "fast")
                end
            end,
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
                            text = def.qc_label or def.label or action_id,
                            face = Theme:sansBold(is_landscape and 11 or 12),
                            fgcolor = fg,
                            max_width = tile_w - Theme:s(10),
                        },
                        VerticalSpan:new{ width = Theme:s(2) },
                        TextWidget:new{
                            text = state_str,
                            face = Theme:small(10),
                            fgcolor = sub_fg,
                            max_width = tile_w - Theme:s(10),
                        },
                    },
                },
            },
        }
    end

    local built_tiles = {}
    for _, tid in ipairs(tile_ids) do
        local w = build_tile(tid)
        if w then
            table.insert(built_tiles, w)
        end
    end

    local tiles_col = nil
    if #built_tiles > 0 then
        tiles_col = VerticalGroup:new{ align = "left" }
        local num_rows = math.ceil(#built_tiles / cols)
        for r = 0, num_rows - 1 do
            local row_group = HorizontalGroup:new{ align = "center" }
            for c = 0, cols - 1 do
                local idx = r * cols + c + 1
                local tile_wgt = built_tiles[idx]
                if tile_wgt then
                    table.insert(row_group, tile_wgt)
                else
                    table.insert(row_group, HorizontalSpan:new{ width = tile_w })
                end
                if c < cols - 1 then
                    table.insert(row_group, HorizontalSpan:new{ width = tile_gap })
                end
            end
            table.insert(tiles_col, row_group)
            if r < num_rows - 1 then
                table.insert(tiles_col, VerticalSpan:new{ width = tile_gap })
            end
        end
    end

    local controls_col = nil
    if has_right_pane then
        controls_col = VerticalGroup:new{ align = "left" }
        if show_brightness then
            table.insert(controls_col, Components.StepSlider{
                label = "Frontlight Brightness",
                width = right_area_w,
                value_pct = fl.on and fl.pct or 0,
                readout = string.format("%d%%", fl.on and fl.pct or 0),
                on_change = function(new_pct)
                    Hardware:setBrightnessPct(new_pct)
                    self:refreshDrawer("fast")
                end,
            })
        end
        if show_brightness and show_warmth then
            table.insert(controls_col, VerticalSpan:new{ width = Theme:s(is_landscape and 8 or 10) })
        end
        if show_warmth then
            table.insert(controls_col, Components.StepSlider{
                label = "Color Warmth",
                width = right_area_w,
                value_pct = warmth.pct,
                readout = string.format("%d%%", warmth.pct),
                on_change = function(new_pct)
                    Hardware:setWarmthPct(new_pct)
                    self:refreshDrawer("fast")
                end,
            })
        end
        if show_presets then
            if show_brightness or show_warmth then
                table.insert(controls_col, VerticalSpan:new{ width = Theme:s(is_landscape and 8 or 12) })
            end
            local presets = HorizontalGroup:new{
                align = "center",
                TextWidget:new{
                    text = "Presets:",
                    face = Theme:small(11),
                    fgcolor = Theme.ink_secondary,
                },
                HorizontalSpan:new{ width = Theme:s(6) },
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
                    pad_h = is_landscape and 7 or 9,
                    on_tap = function()
                        Hardware:applyLightingPreset(p.id)
                        self:refreshDrawer("fast")
                    end,
                })
                if i < #preset_list then
                    table.insert(presets, HorizontalSpan:new{ width = Theme:s(5) })
                end
            end
            table.insert(controls_col, presets)
        end
    end

    local content = VerticalGroup:new{
        align = "left",
        header,
        VerticalSpan:new{ width = Theme:s(8) },
        LineWidget:new{
            dimen = Geom:new{ w = inner_w, h = Theme:s(1) },
            background = Theme.border_light,
        },
    }

    if is_landscape and tiles_col and controls_col then
        table.insert(content, VerticalSpan:new{ width = Theme:s(10) })
        table.insert(content, HorizontalGroup:new{
            align = "top",
            tiles_col,
            HorizontalSpan:new{ width = pane_gap },
            controls_col,
        })
    else
        if tiles_col then
            table.insert(content, VerticalSpan:new{ width = Theme:s(10) })
            table.insert(content, tiles_col)
        end
        if controls_col then
            table.insert(content, VerticalSpan:new{ width = Theme:s(12) })
            table.insert(content, controls_col)
        end
    end

    if not tiles_col and not controls_col then
        table.insert(content, VerticalSpan:new{ width = Theme:s(16) })
        table.insert(content, CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = Theme:s(36) },
            TextWidget:new{
                text = "No Quick Controls enabled — tap Customize above.",
                face = Theme:small(12),
                fgcolor = Theme.ink_secondary,
            },
        })
    end

    self.drawer_frame = FrameContainer:new{
        radius = 0,
        bordersize = 0,
        padding = 0,
        background = Theme.paper,
        VerticalGroup:new{
            align = "left",
            FrameContainer:new{
                bordersize = 0,
                padding = Theme:s(14),
                background = Theme.paper,
                content,
            },
            LineWidget:new{
                dimen = Geom:new{ w = drawer_w, h = Theme:s(2) },
                background = Theme.ink,
            },
        },
    }

    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self[1] = TopContainer:new{
        dimen = Geom:new{ w = sw, h = sh },
        self.drawer_frame,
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

function QuickControls:onScreenResize()
    self:refreshDrawer("full")
    return false
end

function QuickControls:onCloseWidget()
    Refresh:ui(nil, function() return self.drawer_frame and self.drawer_frame.dimen or self.dimen end,
        self.plugin and self.plugin.settings)
end

return QuickControls
