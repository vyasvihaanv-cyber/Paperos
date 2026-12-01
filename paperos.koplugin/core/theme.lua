local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local Size = require("ui/size")

local Screen = Device.screen

local Theme = {
    -- Quantized monochrome E-Ink Carta palette
    ink = Blitbuffer.COLOR_BLACK,
    paper = Blitbuffer.COLOR_WHITE,
    ink_secondary = Blitbuffer.COLOR_DARK_GRAY or Blitbuffer.gray(0.28),
    ink_muted = Blitbuffer.COLOR_GRAY or Blitbuffer.gray(0.5),
    surface_subtle = Blitbuffer.COLOR_GRAY_E or Blitbuffer.gray(0.93),
    border_light = Blitbuffer.COLOR_GRAY_D or Blitbuffer.gray(0.86),
    border_strong = Blitbuffer.COLOR_BLACK,
    ui_font = "sans", -- "sans" | "serif" | "compact"
}

function Theme:applySettings(settings)
    if settings and settings.ui_font then
        self.ui_font = settings.ui_font
    else
        self.ui_font = "sans"
    end
end

--- Scale a logical pixel value using KOReader's live screen DPI helper.
function Theme:s(px)
    return Screen:scaleBySize(px)
end

--- Return current screen dimensions dynamically (safe across rotations).
function Theme:screenSize()
    return Screen:getWidth(), Screen:getHeight()
end

--- Guaranteed KOReader virtual font aliases honoring active AeraOS ui_font preference.
function Theme:serifBold(size)
    local delta = (self.ui_font == "compact") and -1 or 0
    return Font:getFace("tfont", math.max(9, (size or 18) + delta))
end

function Theme:serif(size)
    local delta = (self.ui_font == "compact") and -1 or 0
    return Font:getFace("cfont", math.max(9, (size or 15) + delta))
end

function Theme:sansBold(size)
    local delta = (self.ui_font == "compact") and -1 or 0
    local face = (self.ui_font == "serif") and "cfont" or "tfont"
    return Font:getFace(face, math.max(9, (size or 16) + delta))
end

function Theme:sans(size)
    local delta = (self.ui_font == "compact") and -1 or 0
    local face = (self.ui_font == "serif") and "cfont" or "ffont"
    return Font:getFace(face, math.max(9, (size or 14) + delta))
end

function Theme:small(size)
    local delta = (self.ui_font == "compact") and -1 or 0
    local face = (self.ui_font == "serif") and "cfont" or "smallinfofont"
    return Font:getFace(face, math.max(8, (size or 12) + delta))
end

function Theme:radiusCard()
    return Size.radius and Size.radius.window or self:s(10)
end

function Theme:radiusPill()
    return self:s(12)
end

return Theme
