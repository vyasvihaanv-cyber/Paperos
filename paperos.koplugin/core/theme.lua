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
}

--- Scale a logical pixel value using KOReader's live screen DPI helper.
function Theme:s(px)
    return Screen:scaleBySize(px)
end

--- Return current screen dimensions dynamically (safe across rotations).
function Theme:screenSize()
    return Screen:getWidth(), Screen:getHeight()
end

--- Guaranteed KOReader virtual font aliases (Point sizes are scaled by Font:getFace).
function Theme:serifBold(size)
    return Font:getFace("tfont", size or 18)
end

function Theme:serif(size)
    return Font:getFace("cfont", size or 15)
end

function Theme:sansBold(size)
    return Font:getFace("tfont", size or 16)
end

function Theme:sans(size)
    return Font:getFace("cfont", size or 14)
end

function Theme:small(size)
    return Font:getFace("smallinfofont", size or 12)
end

function Theme:radiusCard()
    return Size.radius and Size.radius.window or self:s(10)
end

function Theme:radiusPill()
    return self:s(12)
end

return Theme
