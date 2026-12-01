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
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local gap_v = Theme:s(10)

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
                    dimen = Geom:new{ w = math.floor((inner_w - Theme:s(28)) * 0.64), h = Theme:s(22) },
                    TextWidget:new{
                        text = greet_left,
                        face = Theme:sansBold(15),
                        fgcolor = Theme.ink,
                        max_width = math.floor((inner_w - Theme:s(28)) * 0.62),
                    },
                },
                RightContainer:new{
                    dimen = Geom:new{ w = (inner_w - Theme:s(28)) - math.floor((inner_w - Theme:s(28)) * 0.64), h = Theme:s(22) },
                    TextWidget:new{
                        text = right_lbl,
                        face = Theme:small(11),
                        fgcolor = Theme.ink_secondary,
                    },
                },
            },
        }
        if show_goal then
            table.insert(card_body, VerticalSpan:new{ width = Theme:s(7) })
            table.insert(card_body, Components.MinimalProgressBar{
                width = inner_w - Theme:s(28),
                height = Theme:s(6),
                percent = stats.goal_pct,
            })
        end

        table.insert(sections, Components.CardFrame{
            padding = Theme:s(11),
            child = card_body,
        })
        table.insert(sections, VerticalSpan:new{ width = gap_v })
    end

    -- 2. Continue Reading Hero Card
    local cover_w = Theme:s(86)
    local cover_h = Theme:s(122)
    local hero_inner_w = inner_w - Theme:s(30)
    local meta_w = math.max(Theme:s(120), hero_inner_w - cover_w - Theme:s(16))

    local hero_child
    if current_book then
        local pct_int = math.floor((current_book.percent or 0) * 100 + 0.5)
        local page_info = (current_book.pages and current_book.pages > 0)
            and string.format("Page %d of %d  ·  %d%%", current_book.current_page, current_book.pages, pct_int)
            or string.format("%d%% complete", pct_int)

        hero_child = HorizontalGroup:new{
            align = "center",
            Components.BookCoverWidget(current_book, cover_w, cover_h, { cover_fit = settings.cover_fit }),
            HorizontalSpan:new{ width = Theme:s(14) },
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
                    face = Theme:serifBold(17),
                    width = meta_w,
                    fgcolor = Theme.ink,
                },
                VerticalSpan:new{ width = Theme:s(3) },
                TextWidget:new{
                    text = current_book.authors,
                    face = Theme:sans(13),
                    fgcolor = Theme.ink_secondary,
                    max_width = meta_w,
                },
                VerticalSpan:new{ width = Theme:s(10) },
                Components.MinimalProgressBar{
                    width = meta_w,
                    height = Theme:s(6),
                    percent = current_book.percent,
                },
                VerticalSpan:new{ width = Theme:s(5) },
                TextWidget:new{
                    text = page_info,
                    face = Theme:small(11),
                    fgcolor = Theme.ink_secondary,
                    max_width = meta_w,
                },
                VerticalSpan:new{ width = Theme:s(10) },
                Components.PillBadge{
                    text = "Continue Reading ->",
                    filled = true,
                    font_size = 12,
                    pad_v = 5,
                    pad_h = 14,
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

    local hero_card = Components.CardFrame{
        strong = true,
        padding = Theme:s(13),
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
    table.insert(sections, hero_card)

    -- 3. Reading Stats & 7-Day Streak Card
    if show_stats then
        table.insert(sections, VerticalSpan:new{ width = gap_v })
        local stats_inner_w = inner_w - Theme:s(26)
        local left_stats_w = math.floor(stats_inner_w * 0.56)
        local stat_col_w = math.floor(left_stats_w / 3)

        local function stat_block(num_str, label_str)
            return LeftContainer:new{
                dimen = Geom:new{ w = stat_col_w, h = Theme:s(40) },
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{
                        text = num_str,
                        face = Theme:sansBold(16),
                        fgcolor = Theme.ink,
                    },
                    VerticalSpan:new{ width = Theme:s(2) },
                    TextWidget:new{
                        text = label_str,
                        face = Theme:small(10),
                        fgcolor = Theme.ink_secondary,
                    },
                },
            }
        end

        local stats_card = Components.CardFrame{
            padding = Theme:s(10),
            child = HorizontalGroup:new{
                align = "center",
                HorizontalGroup:new{
                    stat_block(string.format("%dd", stats.streak_days), "Streak"),
                    stat_block(string.format("%dm", stats.today_mins), "Today"),
                    stat_block(tostring(stats.finished_count), "Finished"),
                },
                RightContainer:new{
                    dimen = Geom:new{ w = stats_inner_w - left_stats_w, h = Theme:s(42) },
                    build_sparkline(stats.week_mins, Theme:s(26)),
                },
            },
        }
        table.insert(sections, stats_card)
    end

    -- 4. Book Strip with Tappable Source Switcher
    if show_strip and #strip_books > 0 and content_h >= Theme:s(480) then
        table.insert(sections, VerticalSpan:new{ width = gap_v })
        table.insert(sections, HorizontalGroup:new{
            align = "center",
            LeftContainer:new{
                dimen = Geom:new{ w = math.floor(inner_w * 0.55), h = Theme:s(20) },
                TextWidget:new{
                    text = "BOOK STRIP",
                    face = Theme:small(10),
                    fgcolor = Theme.ink_secondary,
                },
            },
            RightContainer:new{
                dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.55), h = Theme:s(20) },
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
        })
        table.insert(sections, VerticalSpan:new{ width = Theme:s(6) })

        local strip = HorizontalGroup:new{ align = "top" }
        local max_up = math.min(3, #strip_books)
        local slot_gap = Theme:s(10)
        local slot_w = math.floor((inner_w - slot_gap * 2) / 3)
        local mini_h = Theme:s(80)

        for i = 1, max_up do
            local b = strip_books[i]
            local card = Components.CardFrame{
                padding = Theme:s(8),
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
                    Components.BookCoverWidget(b, slot_w - Theme:s(18), mini_h, { cover_fit = settings.cover_fit }),
                    VerticalSpan:new{ width = Theme:s(5) },
                    TextWidget:new{
                        text = b.title,
                        face = Theme:sansBold(11),
                        fgcolor = Theme.ink,
                        max_width = slot_w - Theme:s(18),
                    },
                },
            }
            table.insert(strip, card)
            if i < max_up then
                table.insert(strip, HorizontalSpan:new{ width = slot_gap })
            end
        end
        table.insert(sections, strip)
    end

    -- 5. Daily Literary Quote Footer (tap cycles quote with scoped Refresh:fast)
    if show_quote then
        table.insert(sections, VerticalSpan:new{ width = gap_v })
        local quote = Data:getQuote(shell.quote_index)
        local quote_card
        quote_card = Components.CardFrame{
            padding = Theme:s(10),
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
                    width = inner_w - Theme:s(24),
                    fgcolor = Theme.ink,
                },
                VerticalSpan:new{ width = Theme:s(4) },
                TextWidget:new{
                    text = "— " .. quote.author .. "  (tap for next)",
                    face = Theme:small(10),
                    fgcolor = Theme.ink_secondary,
                    max_width = inner_w - Theme:s(24),
                },
            },
        }
        table.insert(sections, quote_card)
    end

    local fg_content = FrameContainer:new{
        bordersize = 0,
        padding_top = Theme:s(10),
        padding_left = pad_x,
        padding_right = pad_x,
        padding_bottom = Theme:s(8),
        background = (not settings.wallpaper or settings.wallpaper == "none") and Theme.paper or nil,
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = content_h - Theme:s(18) },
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
