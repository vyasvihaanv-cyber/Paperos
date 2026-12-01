local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local OverlapGroup = require("ui/widget/overlapgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local Data = require("core/data")
local Hardware = require("core/hardware")
local Theme = require("core/theme")

local Components = {}

------------------------------------------------------------------------
-- Tapable: wraps any single widget and updates GestureRange at paintTo
------------------------------------------------------------------------
local Tapable = InputContainer:extend{
    on_tap = nil,
    on_hold = nil,
}

function Tapable:init()
    local child = self[1] or self.child
    self[1] = child
    local sz = child and child:getSize() or { w = 0, h = 0 }
    self.dimen = Geom:new{ x = 0, y = 0, w = sz.w, h = sz.h }
    self.ges_events = {}
    if self.on_tap then
        self.ges_events.Tap = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        }
    end
    if self.on_hold then
        self.ges_events.Hold = {
            GestureRange:new{
                ges = "hold",
                range = function() return self.dimen end,
            },
        }
    end
end

function Tapable:getSize()
    if self[1] then
        return self[1]:getSize()
    end
    return { w = 0, h = 0 }
end

function Tapable:paintTo(bb, x, y)
    local sz = self:getSize()
    self.dimen = Geom:new{ x = x, y = y, w = sz.w, h = sz.h }
    if self[1] then
        self[1]:paintTo(bb, x, y)
    end
end

function Tapable:onTap()
    if self.on_tap then
        self.on_tap()
        return true
    end
    return false
end

function Tapable:onHold()
    if self.on_hold then
        self.on_hold()
        return true
    end
    return false
end

Components.Tapable = Tapable

------------------------------------------------------------------------
-- PillBadge: crisp rounded badge or tappable pill button
------------------------------------------------------------------------
function Components.PillBadge(opts)
    opts = opts or {}
    local filled = opts.filled and true or false
    local subtle = opts.subtle and true or false
    local fg = filled and Theme.paper or (opts.muted and Theme.ink_secondary or Theme.ink)
    local bg = filled and Theme.ink or (subtle and Theme.surface_subtle or Theme.paper)
    local border_col = opts.muted and Theme.border_light or Theme.ink
    local border_sz = filled and 0 or (opts.bordersize or Theme:s(1))

    local label = TextWidget:new{
        text = opts.text or "",
        face = opts.face or Theme:small(opts.font_size or 12),
        fgcolor = fg,
        max_width = opts.max_width,
    }

    local inner = label
    if opts.min_width then
        local lsz = label:getSize()
        local w = math.max(opts.min_width, lsz.w)
        inner = CenterContainer:new{
            dimen = Geom:new{ w = w, h = lsz.h },
            label,
        }
    end

    local frame = FrameContainer:new{
        radius = Theme:s(opts.radius or 12),
        bordersize = border_sz,
        color = border_col,
        background = bg,
        padding_top = Theme:s(opts.pad_v or 4),
        padding_bottom = Theme:s(opts.pad_v or 4),
        padding_left = Theme:s(opts.pad_h or 10),
        padding_right = Theme:s(opts.pad_h or 10),
        inner,
    }

    if opts.on_tap or opts.on_hold then
        return Tapable:new{
            on_tap = opts.on_tap,
            on_hold = opts.on_hold,
            frame,
        }
    end
    return frame
end

------------------------------------------------------------------------
-- CardFrame: single-child bordered card container
------------------------------------------------------------------------
function Components.CardFrame(opts)
    opts = opts or {}
    local frame = FrameContainer:new{
        radius = opts.radius or Theme:radiusCard(),
        bordersize = Theme:s(opts.strong and 2 or 1),
        color = opts.strong and Theme.border_strong or Theme.border_light,
        background = opts.background or Theme.paper,
        padding = opts.padding ~= nil and opts.padding or Theme:s(12),
        opts.child or opts[1],
    }
    if opts.on_tap or opts.on_hold then
        return Tapable:new{
            on_tap = opts.on_tap,
            on_hold = opts.on_hold,
            frame,
        }
    end
    return frame
end

------------------------------------------------------------------------
-- MinimalProgressBar: clean monochrome progress track
------------------------------------------------------------------------
function Components.MinimalProgressBar(opts)
    opts = opts or {}
    local pct = math.max(0, math.min(1, opts.percent or 0))
    return ProgressWidget:new{
        width = opts.width or Theme:s(180),
        height = opts.height or Theme:s(6),
        percentage = pct,
        margin_v = 0,
        margin_h = 0,
        radius = Theme:s(3),
        bordersize = Theme:s(1),
        bordercolor = Theme.ink,
        bgcolor = Theme.surface_subtle,
        fillcolor = Theme.ink,
    }
end

------------------------------------------------------------------------
-- BookCoverWidget: real cover thumbnail (fit/fill), else crisp typographic
------------------------------------------------------------------------
function Components.BookCoverWidget(book, w, h, opts)
    book = book or {}
    opts = opts or {}
    local cover_fit = opts.cover_fit or "fit"
    local badge_text
    if book.is_folder then
        badge_text = "DIR"
    elseif (book.percent or 0) >= 0.99 or book.status == "complete" then
        badge_text = "DONE"
    elseif (book.percent or 0) > 0 then
        badge_text = string.format("%d%%", math.floor((book.percent or 0) * 100 + 0.5))
    else
        badge_text = "NEW"
    end

    local badge = Components.PillBadge{
        text = badge_text,
        filled = (badge_text ~= "NEW" and not book.is_folder),
        subtle = book.is_folder,
        font_size = 10,
        pad_v = 2,
        pad_h = 6,
    }

    local pad_px = (cover_fit == "fill") and Theme:s(1) or Theme:s(2)
    local frame_inner_w = math.max(Theme:s(16), w - pad_px * 2 - Theme:s(2))
    local frame_inner_h = math.max(Theme:s(16), h - pad_px * 2 - Theme:s(2))
    local cover_bb = (not book.is_folder and book.filepath)
        and Data:getCoverBlitBuffer(book.filepath, frame_inner_w, frame_inner_h, cover_fit)
        or nil
    local base_surface

    if cover_bb then
        local img = ImageWidget:new{
            image = cover_bb,
            image_disposable = false,
            width = frame_inner_w,
            height = frame_inner_h,
            scale_factor = 0,
            stretch_limit_percentage = (cover_fit == "fill") and 100 or nil,
        }
        base_surface = FrameContainer:new{
            radius = Theme:s(8),
            bordersize = Theme:s(1),
            color = Theme.ink,
            background = Theme.paper,
            padding = pad_px,
            CenterContainer:new{
                dimen = Geom:new{ w = frame_inner_w, h = frame_inner_h },
                img,
            },
        }
    else
        local inner_w = math.max(Theme:s(40), w - Theme:s(18))
        local title_txt = book.title or "Untitled"
        if #title_txt > 42 then
            title_txt = title_txt:sub(1, 39) .. "..."
        end
        local author_txt = book.authors or ""
        if #author_txt > 22 then
            author_txt = author_txt:sub(1, 19) .. "..."
        end

        local spine = LineWidget:new{
            dimen = Geom:new{ w = Theme:s(3), h = h - Theme:s(18) },
            background = book.is_folder and Theme.ink_muted or Theme.ink,
        }

        local text_col = VerticalGroup:new{
            align = "left",
            TextBoxWidget:new{
                text = title_txt,
                face = Theme:serifBold(w < Theme:s(100) and 12 or 14),
                width = inner_w - Theme:s(10),
                fgcolor = Theme.ink,
            },
            VerticalSpan:new{ width = Theme:s(4) },
            TextWidget:new{
                text = author_txt,
                face = Theme:small(10),
                fgcolor = Theme.ink_secondary,
                max_width = inner_w - Theme:s(10),
            },
        }

        local content = HorizontalGroup:new{
            align = "top",
            spine,
            HorizontalSpan:new{ width = Theme:s(8) },
            text_col,
        }

        base_surface = FrameContainer:new{
            radius = Theme:s(8),
            bordersize = Theme:s(book.is_folder and 2 or 1),
            color = Theme.ink,
            background = book.is_folder and Theme.surface_subtle or Theme.paper,
            padding = Theme:s(8),
            CenterContainer:new{
                dimen = Geom:new{ w = w - Theme:s(18), h = h - Theme:s(18) },
                content,
            },
        }
    end

    local b_sz = badge:getSize()
    local pad_edge = Theme:s(6)
    local badge_overlay = RightContainer:new{
        dimen = Geom:new{ w = w - pad_edge, h = h - pad_edge },
        VerticalGroup:new{
            VerticalSpan:new{ width = math.max(0, h - pad_edge - b_sz.h) },
            badge,
        },
    }

    return OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        base_surface,
        badge_overlay,
    }
end

------------------------------------------------------------------------
-- StepSlider: 10-segment tap slider (zero drag ghosting on E-Ink)
------------------------------------------------------------------------
function Components.StepSlider(opts)
    opts = opts or {}
    local width = opts.width or Theme:s(300)
    local value_pct = math.max(0, math.min(100, opts.value_pct or 0))
    local step = opts.step or 10
    local segments = 10
    local btn_w = Theme:s(34)
    local btn_h = Theme:s(28)
    local gap = Theme:s(4)
    local track_w = math.max(Theme:s(100), width - (btn_w * 2) - (gap * 4))
    local seg_gap = Theme:s(3)
    local seg_w = math.max(Theme:s(6), math.floor((track_w - seg_gap * (segments - 1)) / segments))

    local header = HorizontalGroup:new{
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(width * 0.65), h = Theme:s(20) },
            TextWidget:new{
                text = opts.label or "Level",
                face = Theme:sansBold(13),
                fgcolor = Theme.ink,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = width - math.floor(width * 0.65), h = Theme:s(20) },
            TextWidget:new{
                text = opts.readout or string.format("%d%%", value_pct),
                face = Theme:small(12),
                fgcolor = Theme.ink_secondary,
            },
        },
    }

    local seg_row = HorizontalGroup:new{ align = "center" }
    for i = 1, segments do
        local seg_pct = i * 10
        local active = value_pct >= seg_pct or (value_pct > (i - 1) * 10 and value_pct > 0)
        local seg_box = FrameContainer:new{
            radius = Theme:s(3),
            bordersize = Theme:s(1),
            color = Theme.ink,
            background = active and Theme.ink or Theme.paper,
            padding = 0,
            CenterContainer:new{
                dimen = Geom:new{ w = seg_w - Theme:s(2), h = Theme:s(18) },
                VerticalSpan:new{ width = Theme:s(1) },
            },
        }
        table.insert(seg_row, Tapable:new{
            on_tap = function()
                if opts.on_change then
                    opts.on_change(seg_pct)
                end
            end,
            seg_box,
        })
        if i < segments then
            table.insert(seg_row, HorizontalSpan:new{ width = seg_gap })
        end
    end

    local minus_btn = Components.PillBadge{
        text = "-",
        min_width = btn_w - Theme:s(12),
        pad_v = 3,
        pad_h = 6,
        font_size = 13,
        on_tap = function()
            if opts.on_change then
                opts.on_change(math.max(0, value_pct - step))
            end
        end,
    }

    local plus_btn = Components.PillBadge{
        text = "+",
        min_width = btn_w - Theme:s(12),
        pad_v = 3,
        pad_h = 6,
        font_size = 13,
        on_tap = function()
            if opts.on_change then
                opts.on_change(math.min(100, value_pct + step))
            end
        end,
    }

    local controls = HorizontalGroup:new{
        align = "center",
        minus_btn,
        HorizontalSpan:new{ width = gap * 2 },
        seg_row,
        HorizontalSpan:new{ width = gap * 2 },
        plus_btn,
    }

    local _ = btn_h
    return VerticalGroup:new{
        align = "left",
        header,
        VerticalSpan:new{ width = Theme:s(6) },
        controls,
    }
end

------------------------------------------------------------------------
-- HeaderBar: clean top status strip (Quick Controls accessed via swipe-down or nav)
------------------------------------------------------------------------
function Components.HeaderBar(opts)
    opts = opts or {}
    local w = opts.width or Theme:s(600)
    local h = opts.height or Theme:s(44)
    local bat = Hardware:getBattery()
    local fl = Hardware:getFrontlight()
    local wifi_on = Hardware:isWifiOn()
    local bt_on = Hardware:isBluetoothOn()
    local settings = opts.settings or {}

    local clock_str = os.date("%H:%M")
    local status_parts = {}
    if settings.incognito_mode then
        table.insert(status_parts, "Incognito")
    end
    if settings.lockdown_mode then
        table.insert(status_parts, "Lockdown")
    end
    if wifi_on then
        table.insert(status_parts, "Wi-Fi")
    end
    if bt_on then
        table.insert(status_parts, "BT")
    end
    if fl.supported and fl.on then
        table.insert(status_parts, string.format("Light %d%%", fl.pct))
    end
    table.insert(status_parts, string.format("%d%%%s", bat.percent, bat.charging and "+" or ""))
    table.insert(status_parts, clock_str)
    local status_text = table.concat(status_parts, "  ·  ")

    local back_label = opts.back_label or "<- Back"
    local left_w = opts.show_back and math.floor(w * 0.52) or math.floor(w * 0.40)
    local right_w = w - left_w

    local left_row = HorizontalGroup:new{
        align = "center",
        HorizontalSpan:new{ width = Theme:s(12) },
    }
    if opts.show_back and opts.on_back then
        table.insert(left_row, Components.PillBadge{
            text = back_label,
            font_size = 11,
            pad_v = 3,
            pad_h = 9,
            on_tap = opts.on_back,
        })
        table.insert(left_row, HorizontalSpan:new{ width = Theme:s(8) })
    end
    table.insert(left_row, TextWidget:new{
        text = opts.title or "AeraOS",
        face = Theme:sansBold(15),
        fgcolor = Theme.ink,
        max_width = left_w - (opts.show_back and Theme:s(92) or Theme:s(24)),
    })

    local title_w = LeftContainer:new{
        dimen = Geom:new{ w = left_w, h = h - Theme:s(2) },
        left_row,
    }

    local right_w_box = RightContainer:new{
        dimen = Geom:new{ w = right_w, h = h - Theme:s(2) },
        HorizontalGroup:new{
            TextWidget:new{
                text = status_text,
                face = Theme:small(11),
                fgcolor = Theme.ink_secondary,
                max_width = right_w - Theme:s(18),
            },
            HorizontalSpan:new{ width = Theme:s(12) },
        },
    }

    return VerticalGroup:new{
        HorizontalGroup:new{
            align = "center",
            title_w,
            right_w_box,
        },
        LineWidget:new{
            dimen = Geom:new{ w = w, h = Theme:s(1) },
            background = Theme.border_light,
        },
    }
end

------------------------------------------------------------------------
-- WallpaperLayer: single zero-allocation monochrome e-ink background
------------------------------------------------------------------------
local WallpaperCanvas = WidgetContainer:extend{
    wallpaper_id = "none",
    width = 100,
    height = 100,
}

function WallpaperCanvas:getSize()
    return { w = self.width, h = self.height }
end

function WallpaperCanvas:paintTo(bb, x, y)
    if not bb or not bb.paintRect then
        return
    end
    local w, h = self.width, self.height
    local id = self.wallpaper_id
    if id == "grid" then
        local step = math.max(16, Theme:s(36))
        local stroke = math.max(1, Theme:s(1))
        for dy = step, h - stroke, step do
            bb:paintRect(x, y + dy, w, stroke, Theme.border_light)
        end
        for dx = step, w - stroke, step do
            bb:paintRect(x + dx, y, stroke, h, Theme.border_light)
        end
    elseif id == "waves" then
        local base_y = math.max(0, h - Theme:s(64))
        local gap = Theme:s(12)
        for i = 1, 4 do
            local thickness = math.max(1, Theme:s(i))
            local col = (i >= 3) and Theme.ink_muted or Theme.border_light
            local py = y + base_y + (i - 1) * gap
            if py + thickness <= y + h then
                bb:paintRect(x, py, w, thickness, col)
            end
        end
    elseif id == "dots" then
        local step = math.max(16, Theme:s(32))
        local dot_sz = math.max(2, Theme:s(2))
        for dy = step, h - dot_sz, step do
            for dx = step, w - dot_sz, step do
                bb:paintRect(x + dx, y + dy, dot_sz, dot_sz, Theme.border_light)
            end
        end
    end
end

function Components.WallpaperLayer(wallpaper_id, w, h)
    if not wallpaper_id or wallpaper_id == "none" then
        return VerticalSpan:new{ width = h }
    end
    return WallpaperCanvas:new{
        wallpaper_id = wallpaper_id,
        width = w,
        height = h,
    }
end

------------------------------------------------------------------------
-- BottomTabBar: customizable navigation & koplugin action bar
------------------------------------------------------------------------
function Components.BottomTabBar(opts)
    opts = opts or {}
    local w = opts.width or Theme:s(600)
    local h = opts.height or Theme:s(52)
    local active_tab = opts.active_tab or "home"
    local tabs = (opts.items and #opts.items > 0) and opts.items or {
        { id = "home", label = "Home" },
        { id = "library", label = "Library" },
        { id = "controls", label = "Controls" },
        { id = "settings", label = "Settings" },
    }
    local count = #tabs
    local bar_w = math.min(w, Theme:s(680))
    local tab_w = math.floor(bar_w / count)
    local font_sz = (count >= 6) and 11 or ((count == 5) and 12 or 13)
    local pad_h = (count >= 6) and 8 or ((count == 5) and 10 or 14)

    local row = HorizontalGroup:new{ align = "center" }
    for idx, tab in ipairs(tabs) do
        local this_w = (idx == count) and (bar_w - tab_w * (count - 1)) or tab_w
        local is_active = (tab.id == active_tab)
        local pill = FrameContainer:new{
            radius = Theme:s(14),
            bordersize = 0,
            background = is_active and Theme.ink or Theme.paper,
            padding_top = Theme:s(5),
            padding_bottom = Theme:s(5),
            padding_left = Theme:s(pad_h),
            padding_right = Theme:s(pad_h),
            TextWidget:new{
                text = tab.label or tab.id,
                face = is_active and Theme:sansBold(font_sz) or Theme:sans(font_sz),
                fgcolor = is_active and Theme.paper or Theme.ink_secondary,
                max_width = math.max(Theme:s(24), this_w - Theme:s(pad_h * 2 + 4)),
            },
        }
        table.insert(row, Tapable:new{
            on_tap = function()
                if opts.on_select then
                    opts.on_select(tab.id)
                end
            end,
            CenterContainer:new{
                dimen = Geom:new{ w = this_w, h = h - Theme:s(2) },
                pill,
            },
        })
    end

    local bar_inner = (bar_w < w)
        and CenterContainer:new{
            dimen = Geom:new{ w = w, h = h - Theme:s(2) },
            row,
        }
        or row

    return VerticalGroup:new{
        LineWidget:new{
            dimen = Geom:new{ w = w, h = Theme:s(1) },
            background = Theme.border_light,
        },
        FrameContainer:new{
            bordersize = 0,
            padding = 0,
            background = Theme.paper,
            bar_inner,
        },
    }
end

return Components
