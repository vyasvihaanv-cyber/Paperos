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

local ReaderOverlay = InputContainer:extend{
    name = "paperos_reader_overlay",
    plugin = nil,
    reader_ui = nil,
    hud_tab = "browse", -- "browse" | "toc" | "marks" | "info" | "endbook"
    list_page = 1,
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
    local authors = ""
    local filepath = nil
    local page = 1
    local total = 1
    local pct = 0
    local toc = {}

    local ui = self.reader_ui or (self.plugin and self.plugin.ui)
    if ui and ui.document then
        filepath = ui.document.file
        local props = ui.doc_props or (ui.document.getProps and ui.document:getProps()) or {}
        if props.title and props.title ~= "" then
            title = props.title
        end
        if props.authors and props.authors ~= "" then
            authors = props.authors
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

        if ui.toc and type(ui.toc.toc) == "table" then
            toc = ui.toc.toc
        elseif ui.document.getToc then
            local ok_t, t = pcall(function() return ui.document:getToc() end)
            if ok_t and type(t) == "table" then
                toc = t
            end
        end
        if type(toc) == "table" and #toc > 0 then
            local ok_tree, TocTree = pcall(require, "modules/reader/toc_tree")
            if ok_tree and TocTree and type(TocTree.link) == "function" then
                local positions = {}
                for i, entry in ipairs(toc) do
                    positions[i] = tonumber(entry.page)
                end
                pcall(TocTree.link, toc, positions, total + 1)
            end
        end
    end

    return {
        title = title,
        authors = authors,
        filepath = filepath or title,
        page = page,
        total = total,
        pct = pct,
        toc = toc,
    }
end

function ReaderOverlay:getBookmarks(filepath)
    local settings = self.plugin and self.plugin.settings
    if not settings then return {} end
    settings.bookmarks = settings.bookmarks or {}
    settings.bookmarks[filepath] = settings.bookmarks[filepath] or {}
    return settings.bookmarks[filepath]
end

function ReaderOverlay:hasBookmark(filepath, page)
    for _, p in ipairs(self:getBookmarks(filepath)) do
        if p == page then
            return true
        end
    end
    return false
end

function ReaderOverlay:toggleBookmark(filepath, page)
    local list = self:getBookmarks(filepath)
    for i, p in ipairs(list) do
        if p == page then
            table.remove(list, i)
            if self.plugin then self.plugin:saveSettings() end
            return false
        end
    end
    table.insert(list, page)
    table.sort(list)
    if self.plugin then self.plugin:saveSettings() end
    return true
end

function ReaderOverlay:buildUI()
    local sw, sh = Theme:screenSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }

    local is_landscape = (sw > sh)
    local info = self:getBookProgress()
    local bar_w = is_landscape
        and math.min(sw - Theme:s(40), Theme:s(680))
        or math.min(sw - Theme:s(24), Theme:s(560))
    local inner_w = bar_w - Theme:s(24)

    -- Top Floating Zen Bar (Return goes to previous screen, NO Controls button)
    local back_btn = Components.PillBadge{
        text = "<- Back",
        filled = true,
        font_size = 11,
        pad_v = 4,
        pad_h = 10,
        on_tap = function()
            self:closeOverlay()
            if self.plugin then
                if self.plugin.returnFromReader then
                    self.plugin:returnFromReader()
                else
                    self.plugin:showHome()
                end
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
                    back_btn,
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

    -- HUD Tab Switcher
    local tab_defs = {
        { id = "browse", label = "Browse" },
        { id = "tune", label = "Tune" },
        { id = "toc", label = "TOC" },
        { id = "marks", label = "Bookmarks" },
        { id = "info", label = "Details" },
    }
    local tab_row = HorizontalGroup:new{ align = "center" }
    for idx, t in ipairs(tab_defs) do
        table.insert(tab_row, Components.PillBadge{
            text = t.label,
            filled = (self.hud_tab == t.id),
            font_size = 10,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                self.hud_tab = t.id
                self.list_page = 1
                self:buildUI()
                Refresh:full("all")
            end,
        })
        if idx < #tab_defs then
            table.insert(tab_row, HorizontalSpan:new{ width = Theme:s(6) })
        end
    end

    local bottom_body = VerticalGroup:new{
        align = "left",
        tab_row,
        VerticalSpan:new{ width = Theme:s(10) },
    }

    if self.hud_tab == "toc" then
        local toc = info.toc or {}
        if #toc == 0 then
            table.insert(bottom_body, CenterContainer:new{
                dimen = Geom:new{ w = inner_w, h = Theme:s(64) },
                TextWidget:new{
                    text = "No Table of Contents chapters in this book.",
                    face = Theme:small(11),
                    fgcolor = Theme.ink_secondary,
                },
            })
        else
            local per_page = 4
            local total_pages = math.max(1, math.ceil(#toc / per_page))
            self.list_page = math.max(1, math.min(total_pages, self.list_page))
            local s_idx = (self.list_page - 1) * per_page + 1
            local e_idx = math.min(#toc, s_idx + per_page - 1)
            for i = s_idx, e_idx do
                local ch = toc[i]
                local ch_page = ch.page or 1
                table.insert(bottom_body, Components.Tapable:new{
                    on_tap = function()
                        UIManager:sendEvent(Event:new("GotoPage", ch_page))
                        self:closeOverlay()
                    end,
                    HorizontalGroup:new{
                        align = "center",
                        LeftContainer:new{
                            dimen = Geom:new{ w = math.floor(inner_w * 0.78), h = Theme:s(24) },
                            TextWidget:new{
                                text = ch.title or ("Chapter " .. tostring(i)),
                                face = Theme:sans(12),
                                fgcolor = Theme.ink,
                                max_width = math.floor(inner_w * 0.76),
                            },
                        },
                        RightContainer:new{
                            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.78), h = Theme:s(24) },
                            TextWidget:new{
                                text = "p. " .. tostring(ch_page),
                                face = Theme:small(11),
                                fgcolor = Theme.ink_secondary,
                            },
                        },
                    },
                })
            end
            if total_pages > 1 then
                table.insert(bottom_body, VerticalSpan:new{ width = Theme:s(6) })
                table.insert(bottom_body, HorizontalGroup:new{
                    align = "center",
                    Components.PillBadge{
                        text = "< Prev",
                        muted = (self.list_page <= 1),
                        font_size = 10,
                        pad_v = 2,
                        pad_h = 8,
                        on_tap = function()
                            if self.list_page > 1 then
                                self.list_page = self.list_page - 1
                                self:buildUI()
                                Refresh:full("all")
                            end
                        end,
                    },
                    HorizontalSpan:new{ width = Theme:s(10) },
                    TextWidget:new{
                        text = string.format("%d / %d", self.list_page, total_pages),
                        face = Theme:small(10),
                        fgcolor = Theme.ink_secondary,
                    },
                    HorizontalSpan:new{ width = Theme:s(10) },
                    Components.PillBadge{
                        text = "Next >",
                        muted = (self.list_page >= total_pages),
                        font_size = 10,
                        pad_v = 2,
                        pad_h = 8,
                        on_tap = function()
                            if self.list_page < total_pages then
                                self.list_page = self.list_page + 1
                                self:buildUI()
                                Refresh:full("all")
                            end
                        end,
                    },
                })
            end
        end
    elseif self.hud_tab == "marks" then
        local marks = self:getBookmarks(info.filepath)
        if #marks == 0 then
            table.insert(bottom_body, CenterContainer:new{
                dimen = Geom:new{ w = inner_w, h = Theme:s(64) },
                TextWidget:new{
                    text = "No bookmarks yet. Tap + Bookmark on Browse tab.",
                    face = Theme:small(11),
                    fgcolor = Theme.ink_secondary,
                },
            })
        else
            for i = 1, math.min(4, #marks) do
                local pg = marks[i]
                table.insert(bottom_body, HorizontalGroup:new{
                    align = "center",
                    LeftContainer:new{
                        dimen = Geom:new{ w = math.floor(inner_w * 0.70), h = Theme:s(24) },
                        Components.Tapable:new{
                            on_tap = function()
                                UIManager:sendEvent(Event:new("GotoPage", pg))
                                self:closeOverlay()
                            end,
                            TextWidget:new{
                                text = string.format("Bookmark at Page %d", pg),
                                face = Theme:sansBold(12),
                                fgcolor = Theme.ink,
                            },
                        },
                    },
                    RightContainer:new{
                        dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.70), h = Theme:s(24) },
                        Components.PillBadge{
                            text = "Remove",
                            font_size = 10,
                            pad_v = 2,
                            pad_h = 8,
                            on_tap = function()
                                self:toggleBookmark(info.filepath, pg)
                                self:buildUI()
                                Refresh:fast(self, self.bottom_bar.dimen)
                            end,
                        },
                    },
                })
            end
        end
    elseif self.hud_tab == "tune" then
        local settings = (self.plugin and self.plugin.settings) or {}
        local contrast = settings.reader_contrast or 60
        local spacing = settings.reader_line_spacing or 40
        local margins = settings.reader_margins or 50

        table.insert(bottom_body, Components.StepSlider{
            label = "Ink Contrast",
            width = inner_w,
            value_pct = contrast,
            readout = string.format("%d%%", contrast),
            on_change = function(v)
                if self.plugin then self.plugin:setSetting("reader_contrast", v) end
                UIManager:sendEvent(Event:new("ChangeContrast", math.max(0.2, v / 50)))
                self:buildUI()
                Refresh:fast(self, self.bottom_bar.dimen)
            end,
        })
        table.insert(bottom_body, VerticalSpan:new{ width = Theme:s(8) })
        table.insert(bottom_body, Components.StepSlider{
            label = "Line Spacing",
            width = inner_w,
            value_pct = spacing,
            readout = string.format("%.1fx", 1.0 + (spacing / 100)),
            on_change = function(v)
                if self.plugin then self.plugin:setSetting("reader_line_spacing", v) end
                UIManager:sendEvent(Event:new("SetLineSpace", math.floor(80 + v * 1.2)))
                self:buildUI()
                Refresh:fast(self, self.bottom_bar.dimen)
            end,
        })
        table.insert(bottom_body, VerticalSpan:new{ width = Theme:s(8) })
        table.insert(bottom_body, Components.StepSlider{
            label = "Page Margins",
            width = inner_w,
            value_pct = margins,
            readout = string.format("%dpx", math.floor(margins * 0.8)),
            on_change = function(v)
                if self.plugin then self.plugin:setSetting("reader_margins", v) end
                local m = math.floor(v * 0.8)
                UIManager:sendEvent(Event:new("SetPageMargins", { m, m, m, m }))
                self:buildUI()
                Refresh:fast(self, self.bottom_bar.dimen)
            end,
        })
    elseif self.hud_tab == "info" or self.hud_tab == "endbook" then
        local is_end = (self.hud_tab == "endbook")
        local eta = Hardware:getReadingEta(info.filepath, info.page, info.total, info.toc, self.plugin and self.plugin.settings)
        local book_hrs = math.floor(eta.book_mins / 60)
        local book_rem_m = eta.book_mins % 60
        local book_eta_str = (book_hrs > 0) and string.format("%dh %dm", book_hrs, book_rem_m) or string.format("%dm", book_rem_m)

        table.insert(bottom_body, TextWidget:new{
            text = is_end and "Book Finished!" or info.title,
            face = Theme:serifBold(15),
            fgcolor = Theme.ink,
            max_width = inner_w,
        })
        table.insert(bottom_body, VerticalSpan:new{ width = Theme:s(4) })
        table.insert(bottom_body, TextWidget:new{
            text = is_end
                and string.format("Completed %d pages of %s.", info.total, info.title)
                or string.format("%s · %d pg/hr · Ch ~%dm · Book ~%s left", info.authors ~= "" and info.authors or "Reader", eta.pages_per_hr, eta.chapter_mins, book_eta_str),
            face = Theme:small(11),
            fgcolor = Theme.ink_secondary,
            max_width = inner_w,
        })
        table.insert(bottom_body, VerticalSpan:new{ width = Theme:s(10) })
        table.insert(bottom_body, HorizontalGroup:new{
            align = "center",
            Components.PillBadge{
                text = is_end and "Return to Library" or "Mark Finished",
                filled = true,
                font_size = 11,
                pad_v = 4,
                pad_h = 10,
                on_tap = function()
                    if is_end then
                        self:closeOverlay()
                        if self.plugin and self.plugin.returnFromReader then
                            self.plugin:returnFromReader()
                        end
                    else
                        local Data = require("core/data")
                        Data:setBookStatus(info.filepath, "complete", 1.0)
                        self.hud_tab = "endbook"
                        self:buildUI()
                        Refresh:full("all")
                    end
                end,
            },
            HorizontalSpan:new{ width = Theme:s(6) },
            Components.PillBadge{
                text = "Read Aloud",
                subtle = true,
                font_size = 11,
                pad_v = 4,
                pad_h = 10,
                on_tap = function()
                    Hardware:speakText(info.title .. " page " .. tostring(info.page))
                end,
            },
            HorizontalSpan:new{ width = Theme:s(6) },
            Components.PillBadge{
                text = "Keep Reading",
                font_size = 11,
                pad_v = 4,
                pad_h = 10,
                on_tap = function()
                    self:closeOverlay()
                end,
            },
        })
    else
        -- "browse" tab
        local eta = Hardware:getReadingEta(info.filepath, info.page, info.total, info.toc, self.plugin and self.plugin.settings)
        local cur_font = (self.plugin and self.plugin.settings and self.plugin.settings.reader_font_family == "sans") and "Sans" or "Serif"
        local marked = self:hasBookmark(info.filepath, info.page)
        local font_row = HorizontalGroup:new{
            align = "center",
            Components.PillBadge{
                text = marked and "* Marked" or "+ Mark",
                filled = marked,
                font_size = 10,
                pad_v = 3,
                pad_h = 8,
                on_tap = function()
                    self:toggleBookmark(info.filepath, info.page)
                    self:buildUI()
                    Refresh:fast(self, self.bottom_bar.dimen)
                end,
            },
            HorizontalSpan:new{ width = Theme:s(5) },
            Components.PillBadge{
                text = cur_font,
                font_size = 10,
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
            HorizontalSpan:new{ width = Theme:s(5) },
            Components.PillBadge{
                text = "A-",
                font_size = 11,
                pad_v = 3,
                pad_h = 9,
                on_tap = function()
                    UIManager:sendEvent(Event:new("DecreaseFontSize", 1))
                    Refresh:ui(self, nil, self.plugin and self.plugin.settings)
                end,
            },
            HorizontalSpan:new{ width = Theme:s(5) },
            Components.PillBadge{
                text = "A+",
                font_size = 11,
                pad_v = 3,
                pad_h = 9,
                on_tap = function()
                    UIManager:sendEvent(Event:new("IncreaseFontSize", 1))
                    Refresh:ui(self, nil, self.plugin and self.plugin.settings)
                end,
            },
        }

        local bottom_header = HorizontalGroup:new{
            align = "center",
            LeftContainer:new{
                dimen = Geom:new{ w = math.floor(inner_w * 0.42), h = Theme:s(26) },
                TextWidget:new{
                    text = string.format("p. %d/%d (%d%%) · Ch ~%dm", info.page, info.total, info.pct, eta.chapter_mins),
                    face = Theme:sansBold(11),
                    fgcolor = Theme.ink,
                    max_width = math.floor(inner_w * 0.41),
                },
            },
            RightContainer:new{
                dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.42), h = Theme:s(26) },
                font_row,
            },
        }

        local scrubber = Components.StepSlider{
            label = string.format("Jump to Position (%d pg/hr)", eta.pages_per_hr),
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

        table.insert(bottom_body, bottom_header)
        table.insert(bottom_body, VerticalSpan:new{ width = Theme:s(8) })
        table.insert(bottom_body, scrubber)
    end

    self.bottom_bar = FrameContainer:new{
        radius = Theme:s(12),
        bordersize = Theme:s(2),
        color = Theme.ink,
        background = Theme.paper,
        padding = Theme:s(12),
        bottom_body,
    }

    local middle_h = math.max(Theme:s(40), sh - Theme:s(250))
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
    Refresh:full("all")
end

function ReaderOverlay:onScreenResize()
    self:buildUI()
    Refresh:full("all")
    return false
end

function ReaderOverlay:onCloseWidget()
    Refresh:full("all")
end

return ReaderOverlay
