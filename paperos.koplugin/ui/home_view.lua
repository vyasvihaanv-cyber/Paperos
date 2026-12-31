local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local Components = require("ui/components")
local Data = require("core/data")
local Refresh = require("core/refresh")
local Theme = require("core/theme")

local HomeView = {}

local STRIP_SOURCES = { "recent", "favorites", "tbr", "reading", "finished" }
local STRIP_LABELS = {
    recent = "Recent",
    favorites = "Favorites",
    tbr = "To Be Read",
    reading = "Reading",
    finished = "Finished",
}

local function next_strip_source(cur)
    for i, s in ipairs(STRIP_SOURCES) do
        if s == cur then
            return STRIP_SOURCES[(i % #STRIP_SOURCES) + 1]
        end
    end
    return "recent"
end

local function greeting_for_hour()
    local hour = tonumber(os.date("%H")) or 12
    if hour < 12 then
        return "Good Morning"
    elseif hour < 17 then
        return "Good Afternoon"
    else
        return "Good Evening"
    end
end

local function build_sparkline(week_mins, max_h)
    local days = { "M", "T", "W", "T", "F", "S", "S" }
    local peak = 1
    for _, m in ipairs(week_mins) do
        if m > peak then
            peak = m
        end
    end

    local cols = HorizontalGroup:new{ align = "bottom" }
    local bar_w = Theme:s(12)
    local col_gap = Theme:s(7)

    for i = 1, 7 do
        local mins = week_mins[i] or 0
        local bar_h = math.max(Theme:s(3), math.floor((mins / peak) * max_h))
        local pad_top = math.max(0, max_h - bar_h)
        local is_today = (i == 7)
        local col = VerticalGroup:new{
            align = "center",
            VerticalSpan:new{ width = pad_top },
            LineWidget:new{
                dimen = Geom:new{ w = bar_w, h = bar_h },
                background = is_today and Theme.ink or (mins > 0 and Theme.ink_secondary or Theme.border_light),
            },
            VerticalSpan:new{ width = Theme:s(3) },
            TextWidget:new{
                text = days[i],
                face = Theme:small(9),
                fgcolor = is_today and Theme.ink or Theme.ink_muted,
            },
        }
        table.insert(cols, col)
        if i < 7 then
            table.insert(cols, HorizontalSpan:new{ width = col_gap })
        end
    end
    return cols
end

function HomeView.build(shell, content_w, content_h)
    local plugin = shell.plugin
    local settings = plugin.settings
    local is_landscape = (content_w > content_h)
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local gap_v = is_landscape and Theme:s(8) or Theme:s(10)

    local preset = settings.home_preset or "balanced"
    local show_datetime = (settings.show_datetime ~= false)
    local show_goal = (settings.show_goal ~= false) and (preset ~= "editorial")
    local show_stats = (settings.show_stats ~= false) and (preset == "balanced" or preset == "focus")
    local show_strip = (settings.show_strip ~= false) and (preset == "balanced" or preset == "editorial")
    local show_quote = (settings.show_quote ~= false) and (preset == "balanced" or preset == "editorial")

    local recent = Data:getRecentBooks(6)
    local current_book = recent[1]
    local strip_src = settings.strip_source or "recent"
    local strip_books = Data:getBooksBySource(strip_src, 4, settings)
    if strip_src == "recent" and current_book then
        local filtered = {}
        for _, b in ipairs(strip_books) do
            if b.filepath ~= current_book.filepath then
                table.insert(filtered, b)
            end
        end
        strip_books = filtered
    end

    local stats = Data:getReadingStats(settings.daily_goal_mins or 30)
    local sections = VerticalGroup:new{ align = "left" }

    -- 1. Date & Time Greeting + Optional Daily Reading Goal Card
    if show_datetime or show_goal then
        local greet_pad = is_landscape and Theme:s(9) or Theme:s(11)
        local greet_inner_w = inner_w - greet_pad * 2 - Theme:s(4)
        local greet_left = show_datetime
            and (greeting_for_hour() .. " · " .. os.date("%a, %b %d"))
            or greeting_for_hour()
        local right_lbl = settings.incognito_mode
            and "Incognito"
            or (show_goal and string.format("%d / %d min", stats.today_mins, stats.goal_mins) or os.date("%H:%M"))

        local card_body = VerticalGroup:new{
            align = "left",
            HorizontalGroup:new{
                LeftContainer:new{
                    dimen = Geom:new{ w = math.floor(greet_inner_w * 0.64), h = Theme:s(22) },
                    TextWidget:new{
                        text = greet_left,
                        face = Theme:sansBold(15),
                        fgcolor = Theme.ink,
                        max_width = math.floor(greet_inner_w * 0.62),
                    },
                },
                RightContainer:new{
                    dimen = Geom:new{ w = greet_inner_w - math.floor(greet_inner_w * 0.64), h = Theme:s(22) },
                    TextWidget:new{
                        text = right_lbl,
                        face = Theme:small(11),
                        fgcolor = Theme.ink_secondary,
                    },
                },
            },
        }
        if show_goal then
            table.insert(card_body, VerticalSpan:new{ width = Theme:s(6) })
            table.insert(card_body, Components.MinimalProgressBar{
                width = greet_inner_w,
                height = Theme:s(6),
                percent = stats.goal_pct,
            })
        end

        table.insert(sections, Components.CardFrame{
            padding = greet_pad,
            child = card_body,
        })
        table.insert(sections, VerticalSpan:new{ width = gap_v })
    end

    local function build_hero_card(target_w)
        local card_pad = is_landscape and Theme:s(11) or Theme:s(13)
        local cover_w = is_landscape and Theme:s(76) or Theme:s(86)
        local cover_h = is_landscape and Theme:s(108) or Theme:s(122)
        local hero_inner_w = target_w - card_pad * 2 - Theme:s(4)
        local meta_w = math.max(Theme:s(110), hero_inner_w - cover_w - Theme:s(14))

        local hero_child
        if current_book then
            local pct_int = math.floor((current_book.percent or 0) * 100 + 0.5)
            local page_info = (current_book.pages and current_book.pages > 0)
                and string.format("Page %d of %d  ·  %d%%", current_book.current_page, current_book.pages, pct_int)
                or string.format("%d%% complete", pct_int)

            hero_child = HorizontalGroup:new{
                align = "center",
                Components.BookCoverWidget(current_book, cover_w, cover_h, { cover_fit = settings.cover_fit }),
                HorizontalSpan:new{ width = Theme:s(12) },
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{
                        text = "CONTINUE READING",
                        face = Theme:small(10),
                        fgcolor = Theme.ink_muted,
                    },
                    VerticalSpan:new{ width = Theme:s(4) },
                    TextBoxWidget:new{
                        text = current_book.title,
                        face = Theme:serifBold(is_landscape and 15 or 17),
                        width = meta_w,
                        fgcolor = Theme.ink,
                    },
                    VerticalSpan:new{ width = Theme:s(3) },
                    TextWidget:new{
                        text = current_book.authors,
                        face = Theme:sans(12),
                        fgcolor = Theme.ink_secondary,
                        max_width = meta_w,
                    },
                    VerticalSpan:new{ width = Theme:s(8) },
                    Components.MinimalProgressBar{
                        width = meta_w,
                        height = Theme:s(6),
                        percent = current_book.percent,
                    },
                    VerticalSpan:new{ width = Theme:s(4) },
                    TextWidget:new{
                        text = page_info,
                        face = Theme:small(11),
                        fgcolor = Theme.ink_secondary,
                        max_width = meta_w,
                    },
                    VerticalSpan:new{ width = Theme:s(8) },
                    Components.PillBadge{
                        text = "Continue Reading ->",
                        filled = true,
                        font_size = 11,
                        pad_v = 4,
                        pad_h = 12,
                        on_tap = function()
                            plugin:openBook(current_book.filepath)
                        end,
                    },
                },
            }
        else
            hero_child = CenterContainer:new{
                dimen = Geom:new{ w = hero_inner_w, h = cover_h },
                VerticalGroup:new{
                    align = "center",
                    TextWidget:new{
                        text = "No recent book yet",
                        face = Theme:serifBold(17),
                        fgcolor = Theme.ink,
                    },
                    VerticalSpan:new{ width = Theme:s(8) },
                    Components.PillBadge{
                        text = "Open Library ->",
                        filled = true,
                        font_size = 12,
                        pad_v = 5,
                        pad_h = 14,
                        on_tap = function()
                            shell:switchTab("library")
                        end,
                    },
                },
            }
        end

        return Components.CardFrame{
            strong = true,
            padding = card_pad,
            on_tap = current_book and function()
                plugin:openBook(current_book.filepath)
            end or nil,
            on_hold = current_book and function()
                plugin:showBookMenu(current_book, function()
                    shell:rebuild()
                end)
            end or nil,
            child = hero_child,
        }
    end

    local function build_stats_card(target_w)
        local pad = Theme:s(10)
        local stats_inner_w = target_w - pad * 2 - Theme:s(4)
        local left_stats_w = math.floor(stats_inner_w * 0.54)
        local stat_col_w = math.floor(left_stats_w / 3)

        local function stat_block(num_str, label_str)
            return LeftContainer:new{
                dimen = Geom:new{ w = stat_col_w, h = Theme:s(38) },
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{
                        text = num_str,
                        face = Theme:sansBold(is_landscape and 15 or 16),
                        fgcolor = Theme.ink,
                        max_width = stat_col_w - Theme:s(4),
                    },
                    VerticalSpan:new{ width = Theme:s(2) },
                    TextWidget:new{
                        text = label_str,
                        face = Theme:small(10),
                        fgcolor = Theme.ink_secondary,
                        max_width = stat_col_w - Theme:s(4),
                    },
                },
            }
        end

        return Components.CardFrame{
            padding = pad,
            child = HorizontalGroup:new{
                align = "center",
                HorizontalGroup:new{
                    stat_block(string.format("%dd", stats.streak_days), "Streak"),
                    stat_block(string.format("%dm", stats.today_mins), "Today"),
                    stat_block(tostring(stats.finished_count), "Finished"),
                },
                RightContainer:new{
                    dimen = Geom:new{ w = stats_inner_w - left_stats_w, h = Theme:s(40) },
                    build_sparkline(stats.week_mins, Theme:s(24)),
                },
            },
        }
    end

    local function build_strip_block(target_w, max_slots)
        local header_row = HorizontalGroup:new{
            align = "center",
            LeftContainer:new{
                dimen = Geom:new{ w = math.floor(target_w * 0.45), h = Theme:s(20) },
                TextWidget:new{
                    text = "BOOK STRIP",
                    face = Theme:small(10),
                    fgcolor = Theme.ink_secondary,
                },
            },
            RightContainer:new{
                dimen = Geom:new{ w = target_w - math.floor(target_w * 0.45), h = Theme:s(20) },
                Components.PillBadge{
                    text = "Source: " .. (STRIP_LABELS[strip_src] or "Recent") .. " >",
                    subtle = true,
                    font_size = 10,
                    pad_v = 2,
                    pad_h = 8,
                    on_tap = function()
                        plugin:setSetting("strip_source", next_strip_source(strip_src))
                        shell:rebuild()
                    end,
                },
            },
        }

        local strip = HorizontalGroup:new{ align = "top" }
        local max_up = math.min(max_slots, #strip_books)
        local slot_gap = Theme:s(8)
        local slot_w = math.floor((target_w - slot_gap * math.max(0, max_up - 1)) / math.max(1, max_up))
        local mini_h = is_landscape and Theme:s(74) or Theme:s(80)
        local cover_w = math.min(slot_w - Theme:s(16), math.floor(mini_h * 0.72))

        for i = 1, max_up do
            local b = strip_books[i]
            local card = Components.CardFrame{
                padding = Theme:s(7),
                on_tap = function()
                    plugin:openBook(b.filepath)
                end,
                on_hold = function()
                    plugin:showBookMenu(b, function()
                        shell:rebuild()
                    end)
                end,
                child = VerticalGroup:new{
                    align = "center",
                    CenterContainer:new{
                        dimen = Geom:new{ w = slot_w - Theme:s(16), h = mini_h },
                        Components.BookCoverWidget(b, cover_w, mini_h, { cover_fit = settings.cover_fit }),
                    },
                    VerticalSpan:new{ width = Theme:s(4) },
                    TextWidget:new{
                        text = b.title,
                        face = Theme:sansBold(11),
                        fgcolor = Theme.ink,
                        max_width = slot_w - Theme:s(16),
                    },
                },
            }
            table.insert(strip, card)
            if i < max_up then
                table.insert(strip, HorizontalSpan:new{ width = slot_gap })
            end
        end

        return VerticalGroup:new{
            align = "left",
            header_row,
            VerticalSpan:new{ width = Theme:s(6) },
            strip,
        }
    end

    local function build_quote_card(target_w)
        local quote = Data:getQuote(shell.quote_index)
        local quote_card
        quote_card = Components.CardFrame{
            padding = is_landscape and Theme:s(9) or Theme:s(10),
            background = Theme.surface_subtle,
            on_tap = function()
                shell.quote_index = Data:nextQuoteIndex(shell.quote_index)
                shell:rebuild(true)
                Refresh:fast(shell, quote_card.dimen)
            end,
            child = VerticalGroup:new{
                align = "left",
                TextBoxWidget:new{
                    text = '"' .. quote.text .. '"',
                    face = Theme:serif(12),
                    width = target_w - Theme:s(24),
                    fgcolor = Theme.ink,
                },
                VerticalSpan:new{ width = Theme:s(4) },
                TextWidget:new{
                    text = "— " .. quote.author .. "  (tap for next)",
                    face = Theme:small(10),
                    fgcolor = Theme.ink_secondary,
                    max_width = target_w - Theme:s(24),
                },
            },
        }
        return quote_card
    end

    local has_right_pane = is_landscape and (show_stats or (show_strip and #strip_books > 0))
    if has_right_pane then
        local col_gap = Theme:s(12)
        local left_w = math.floor((inner_w - col_gap) * 0.53)
        local right_w = inner_w - col_gap - left_w

        local left_col = VerticalGroup:new{ align = "left", build_hero_card(left_w) }
        if show_quote then
            table.insert(left_col, VerticalSpan:new{ width = gap_v })
            table.insert(left_col, build_quote_card(left_w))
        end

        local right_col = VerticalGroup:new{ align = "left" }
        if show_stats then
            table.insert(right_col, build_stats_card(right_w))
        end
        if show_strip and #strip_books > 0 then
            if show_stats then
                table.insert(right_col, VerticalSpan:new{ width = gap_v })
            end
            local slots = (right_w >= Theme:s(330)) and 3 or 2
            table.insert(right_col, build_strip_block(right_w, slots))
        end

        table.insert(sections, HorizontalGroup:new{
            align = "top",
            left_col,
            HorizontalSpan:new{ width = col_gap },
            right_col,
        })
    else
        table.insert(sections, build_hero_card(inner_w))
        if show_stats then
            table.insert(sections, VerticalSpan:new{ width = gap_v })
            table.insert(sections, build_stats_card(inner_w))
        end
        if show_strip and #strip_books > 0 and content_h >= Theme:s(480) then
            table.insert(sections, VerticalSpan:new{ width = gap_v })
            table.insert(sections, build_strip_block(inner_w, 3))
        end
        if show_quote then
            table.insert(sections, VerticalSpan:new{ width = gap_v })
            table.insert(sections, build_quote_card(inner_w))
        end
    end

    local fg_content = FrameContainer:new{
        bordersize = 0,
        padding_top = is_landscape and Theme:s(8) or Theme:s(10),
        padding_left = pad_x,
        padding_right = pad_x,
        padding_bottom = is_landscape and Theme:s(6) or Theme:s(8),
        background = (not settings.wallpaper or settings.wallpaper == "none") and Theme.paper or nil,
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = content_h - Theme:s(is_landscape and 14 or 18) },
            sections,
        },
    }

    if not settings.wallpaper or settings.wallpaper == "none" then
        return fg_content
    end

    return FrameContainer:new{
        bordersize = 0,
        padding = 0,
        background = Theme.paper,
        OverlapGroup:new{
            dimen = Geom:new{ w = content_w, h = content_h },
            Components.WallpaperLayer(settings.wallpaper, content_w, content_h),
            fg_content,
        },
    }
end

return HomeView
