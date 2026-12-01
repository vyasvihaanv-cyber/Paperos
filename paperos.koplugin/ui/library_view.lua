local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextWidget = require("ui/widget/textwidget")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local Components = require("ui/components")
local Data = require("core/data")
local Theme = require("core/theme")

local LibraryView = {}

local FILTERS = {
    { id = "all", label = "All" },
    { id = "reading", label = "Reading" },
    { id = "unread", label = "Unread" },
    { id = "finished", label = "Done" },
    { id = "favorites", label = "Fav" },
    { id = "tbr", label = "TBR" },
}

local SORTS = { "recent", "title", "author", "progress" }
local SORT_LABELS = {
    recent = "Recent",
    title = "Title",
    author = "Author",
    progress = "Progress",
}

local function next_sort(current)
    for i, s in ipairs(SORTS) do
        if s == current then
            return SORTS[(i % #SORTS) + 1]
        end
    end
    return "recent"
end

local function resolve_grid_dims(settings, is_landscape)
    local preset = (settings and settings.lockdown_mode) and "2x2" or (settings and settings.grid_preset or "3x2")
    if preset == "2x2" then
        return 2, 2, 4
    elseif preset == "3x3" then
        if is_landscape then
            return 5, 2, 10
        end
        return 3, 3, 9
    end
    if is_landscape then
        return 4, 2, 8
    end
    return 3, 2, 6
end
LibraryView.resolve_grid_dims = resolve_grid_dims

function LibraryView.build(shell, content_w, content_h)
    local plugin = shell.plugin
    local settings = plugin.settings
    local state = shell.library_state
    local is_landscape = (content_w > content_h)
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2

    if not state.view_mode then
        state.view_mode = settings.default_library_view or "grid"
    end

    local has_query = (state.search_query and state.search_query ~= "")
    local scan = has_query
        and Data:searchLibraryRecursive(state.current_dir, state.search_query, settings)
        or Data:scanLibrary(state.current_dir, {
            filter = state.filter,
            sort = state.sort,
        }, settings)
    state.current_dir = scan.dir

    local cols, rows, grid_per_page = resolve_grid_dims(settings, is_landscape)
    local list_per_page = (settings and settings.lockdown_mode) and 3
        or (is_landscape and math.max(4, math.min(6, math.floor(math.max(Theme:s(180), content_h - Theme:s(120)) / Theme:s(46)))) or 6)
    local per_page = (state.view_mode == "grid") and grid_per_page or list_per_page
    local total_items = #scan.items
    local total_pages = math.max(1, math.ceil(total_items / per_page))
    state.page = math.max(1, math.min(total_pages, state.page or 1))
    state.total_pages = total_pages

    -- 1. Top Filter + Sort + View Mode Bar
    local filter_row = HorizontalGroup:new{ align = "center" }
    for _, f in ipairs(FILTERS) do
        table.insert(filter_row, Components.PillBadge{
            text = f.label,
            filled = (not has_query and state.filter == f.id),
            font_size = 10,
            pad_v = 3,
            pad_h = 6,
            on_tap = function()
                state.search_query = ""
                state.filter = f.id
                state.page = 1
                shell:rebuild()
            end,
        })
        table.insert(filter_row, HorizontalSpan:new{ width = Theme:s(3) })
    end

    local actions_row = HorizontalGroup:new{
        align = "center",
        Components.PillBadge{
            text = has_query and ("Find: " .. state.search_query:sub(1, 6)) or "Search",
            filled = has_query,
            subtle = not has_query,
            font_size = 10,
            pad_v = 3,
            pad_h = 6,
            on_tap = function()
                if plugin and plugin.showKeyboardSearch then
                    plugin:showKeyboardSearch(state.search_query, function(q)
                        state.search_query = q or ""
                        state.page = 1
                        shell:rebuild()
                    end)
                end
            end,
        },
        HorizontalSpan:new{ width = Theme:s(4) },
        not settings.lockdown_mode and Components.PillBadge{
            text = "OPDS",
            subtle = true,
            font_size = 10,
            pad_v = 3,
            pad_h = 6,
            on_tap = function()
                shell:openSettingsSubview("opds")
            end,
        } or HorizontalSpan:new{ width = Theme:s(1) },
        HorizontalSpan:new{ width = Theme:s(4) },
        Components.PillBadge{
            text = SORT_LABELS[state.sort] or "Recent",
            subtle = true,
            font_size = 10,
            pad_v = 3,
            pad_h = 6,
            on_tap = function()
                state.sort = next_sort(state.sort)
                state.page = 1
                shell:rebuild()
            end,
        },
        HorizontalSpan:new{ width = Theme:s(4) },
        Components.PillBadge{
            text = (state.view_mode == "grid") and "List" or "Grid",
            font_size = 10,
            pad_v = 3,
            pad_h = 6,
            on_tap = function()
                state.view_mode = (state.view_mode == "grid") and "list" or "grid"
                state.page = 1
                shell:rebuild()
            end,
        },
    }

    local toolbar_h = Theme:s(32)
    local left_bar_w = math.floor(inner_w * 0.56)
    local toolbar = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = left_bar_w, h = toolbar_h },
            filter_row,
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - left_bar_w, h = toolbar_h },
            actions_row,
        },
    }

    -- 2. Folder / Search / Zen Root Lock Strip
    local path_strip_h = Theme:s(24)
    local dir_label = has_query
        and string.format("Search: \"%s\" (%d)", state.search_query, scan.book_count)
        or (scan.at_root and "Library Root" or (scan.dir:match("([^/]+)$") or scan.dir))
    local path_left = HorizontalGroup:new{
        align = "center",
    }
    if has_query then
        table.insert(path_left, Components.PillBadge{
            text = "Clear Search",
            font_size = 10,
            pad_v = 2,
            pad_h = 8,
            on_tap = function()
                state.search_query = ""
                state.page = 1
                shell:rebuild()
            end,
        })
        table.insert(path_left, HorizontalSpan:new{ width = Theme:s(8) })
    elseif scan.can_go_up then
        table.insert(path_left, Components.PillBadge{
            text = "<- Up",
            font_size = 10,
            pad_v = 2,
            pad_h = 8,
            on_tap = function()
                if shell.enterLibraryFolder then
                    shell:enterLibraryFolder(scan.parent_dir)
                else
                    state.current_dir = scan.parent_dir
                    state.page = 1
                    shell:rebuild()
                end
            end,
        })
        table.insert(path_left, HorizontalSpan:new{ width = Theme:s(8) })
    end
    table.insert(path_left, TextWidget:new{
        text = dir_label,
        face = Theme:small(11),
        fgcolor = Theme.ink_secondary,
        max_width = math.floor(inner_w * 0.55),
    })

    local lock_text = settings.lockdown_mode
        and "Lockdown (2x2)"
        or ((settings.zen_lock_root and scan.at_root) and "Zen Locked" or string.format("%d books", scan.total_books))
    local path_strip = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.64), h = path_strip_h },
            path_left,
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.64), h = path_strip_h },
            TextWidget:new{
                text = lock_text,
                face = Theme:small(10),
                fgcolor = Theme.ink_muted,
            },
        },
    }

    -- 3. Grid or List Content Area
    local footer_h = Theme:s(36)
    local body_h = math.max(Theme:s(200), content_h - toolbar_h - path_strip_h - footer_h - Theme:s(26))
    local start_idx = (state.page - 1) * per_page + 1
    local end_idx = math.min(total_items, start_idx + per_page - 1)

    local body_widget
    if total_items == 0 then
        body_widget = CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = body_h },
            VerticalGroup:new{
                align = "center",
                TextWidget:new{
                    text = "No matching books in this folder",
                    face = Theme:sansBold(15),
                    fgcolor = Theme.ink,
                },
                VerticalSpan:new{ width = Theme:s(8) },
                Components.PillBadge{
                    text = "Show All",
                    on_tap = function()
                        state.filter = "all"
                        state.page = 1
                        shell:rebuild()
                    end,
                },
            },
        }
    elseif state.view_mode == "grid" then
        local gap_x = Theme:s(12)
        local gap_y = is_landscape and Theme:s(8) or Theme:s(10)
        local card_w = math.floor((inner_w - gap_x * (cols - 1)) / cols)
        local card_h = math.floor((body_h - gap_y * (rows - 1)) / rows)
        local cover_h = math.max(Theme:s(60), card_h - Theme:s(40))
        local cover_w = is_landscape
            and math.min(card_w, math.max(Theme:s(46), math.floor(cover_h * 0.72)))
            or card_w

        local grid = VerticalGroup:new{ align = "left" }
        for r = 0, rows - 1 do
            local row_group = HorizontalGroup:new{ align = "top" }
            for c = 0, cols - 1 do
                local idx = start_idx + (r * cols) + c
                local item = (idx <= end_idx) and scan.items[idx] or nil
                if item then
                    local is_fav = (not item.is_folder) and Data:isFavorite(item.filepath, settings)
                    local title_str = is_fav and ("* " .. item.title) or item.title
                    local cover_box = (cover_w < card_w)
                        and CenterContainer:new{
                            dimen = Geom:new{ w = card_w, h = cover_h },
                            Components.BookCoverWidget(item, cover_w, cover_h, { cover_fit = settings.cover_fit }),
                        }
                        or Components.BookCoverWidget(item, cover_w, cover_h, { cover_fit = settings.cover_fit })
                    local tile = Components.Tapable:new{
                        on_tap = function()
                            if item.is_folder then
                                if shell.enterLibraryFolder then
                                    shell:enterLibraryFolder(item.filepath)
                                else
                                    state.current_dir = item.filepath
                                    state.page = 1
                                    shell:rebuild()
                                end
                            else
                                plugin:openBook(item.filepath)
                            end
                        end,
                        on_hold = (not item.is_folder) and function()
                            plugin:showBookMenu(item, function()
                                shell:rebuild()
                            end)
                        end or nil,
                        VerticalGroup:new{
                            align = is_landscape and "center" or "left",
                            cover_box,
                            VerticalSpan:new{ width = Theme:s(4) },
                            TextWidget:new{
                                text = title_str,
                                face = Theme:sansBold(rows >= 3 and 11 or 12),
                                fgcolor = Theme.ink,
                                max_width = card_w,
                            },
                            TextWidget:new{
                                text = item.authors or "",
                                face = Theme:small(10),
                                fgcolor = Theme.ink_secondary,
                                max_width = card_w,
                            },
                        },
                    }
                    table.insert(row_group, tile)
                else
                    table.insert(row_group, HorizontalSpan:new{ width = card_w })
                end
                if c < cols - 1 then
                    table.insert(row_group, HorizontalSpan:new{ width = gap_x })
                end
            end
            table.insert(grid, row_group)
            if r < rows - 1 then
                table.insert(grid, VerticalSpan:new{ width = gap_y })
            end
        end
        body_widget = grid
    else
        -- List Mode
        local row_h = math.floor((body_h - Theme:s(10)) / per_page)
        local list = VerticalGroup:new{ align = "left" }
        for idx = start_idx, end_idx do
            local item = scan.items[idx]
            local pct_int = math.floor((item.percent or 0) * 100 + 0.5)
            local badge_str = item.is_folder and "FOLDER" or (pct_int > 0 and string.format("%d%%", pct_int) or "NEW")
            local is_fav = (not item.is_folder) and Data:isFavorite(item.filepath, settings)
            local title_str = is_fav and ("* " .. item.title) or item.title
            local title_w = math.floor(inner_w * 0.62)
            local right_w = inner_w - title_w - Theme:s(12)

            local row_widget = Components.Tapable:new{
                on_tap = function()
                    if item.is_folder then
                        if shell.enterLibraryFolder then
                            shell:enterLibraryFolder(item.filepath)
                        else
                            state.current_dir = item.filepath
                            state.page = 1
                            shell:rebuild()
                        end
                    else
                        plugin:openBook(item.filepath)
                    end
                end,
                on_hold = (not item.is_folder) and function()
                    plugin:showBookMenu(item, function()
                        shell:rebuild()
                    end)
                end or nil,
                FrameContainer:new{
                    bordersize = 0,
                    padding_top = Theme:s(6),
                    padding_bottom = Theme:s(6),
                    padding_left = 0,
                    padding_right = 0,
                    background = Theme.paper,
                    HorizontalGroup:new{
                        align = "center",
                        LeftContainer:new{
                            dimen = Geom:new{ w = title_w, h = math.max(Theme:s(34), row_h - Theme:s(14)) },
                            VerticalGroup:new{
                                align = "left",
                                TextWidget:new{
                                    text = title_str,
                                    face = Theme:sansBold(14),
                                    fgcolor = Theme.ink,
                                    max_width = title_w,
                                },
                                VerticalSpan:new{ width = Theme:s(2) },
                                TextWidget:new{
                                    text = item.is_folder and "Folder" or (item.authors or ""),
                                    face = Theme:small(11),
                                    fgcolor = Theme.ink_secondary,
                                    max_width = title_w,
                                },
                            },
                        },
                        RightContainer:new{
                            dimen = Geom:new{ w = right_w, h = math.max(Theme:s(34), row_h - Theme:s(14)) },
                            HorizontalGroup:new{
                                align = "center",
                                (not item.is_folder) and Components.MinimalProgressBar{
                                    width = Theme:s(70),
                                    height = Theme:s(5),
                                    percent = item.percent,
                                } or HorizontalSpan:new{ width = Theme:s(1) },
                                HorizontalSpan:new{ width = Theme:s(10) },
                                Components.PillBadge{
                                    text = badge_str,
                                    filled = (not item.is_folder and pct_int > 0),
                                    subtle = item.is_folder,
                                    font_size = 10,
                                    pad_v = 2,
                                    pad_h = 8,
                                },
                            },
                        },
                    },
                },
            }
            table.insert(list, row_widget)
            if idx < end_idx then
                table.insert(list, LineWidget:new{
                    dimen = Geom:new{ w = inner_w, h = Theme:s(1) },
                    background = Theme.border_light,
                })
            end
        end
        body_widget = list
    end

    -- 4. Pagination Footer
    local prev_btn = Components.PillBadge{
        text = "< Prev",
        muted = (state.page <= 1),
        font_size = 11,
        pad_v = 4,
        pad_h = 12,
        on_tap = function()
            shell:onLibraryPrevPage()
        end,
    }
    local next_btn = Components.PillBadge{
        text = "Next >",
        muted = (state.page >= total_pages),
        font_size = 11,
        pad_v = 4,
        pad_h = 12,
        on_tap = function()
            shell:onLibraryNextPage()
        end,
    }
    local page_label = TextWidget:new{
        text = string.format("Page %d of %d", state.page, total_pages),
        face = Theme:small(11),
        fgcolor = Theme.ink_secondary,
    }

    local side_w = math.floor(inner_w * 0.28)
    local pagination = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            prev_btn,
        },
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w - side_w * 2, h = footer_h },
            page_label,
        },
        RightContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            next_btn,
        },
    }

    return FrameContainer:new{
        bordersize = 0,
        padding_top = Theme:s(8),
        padding_left = pad_x,
        padding_right = pad_x,
        padding_bottom = Theme:s(6),
        background = Theme.paper,
        VerticalGroup:new{
            align = "left",
            toolbar,
            VerticalSpan:new{ width = Theme:s(4) },
            path_strip,
            VerticalSpan:new{ width = Theme:s(6) },
            body_widget,
            VerticalSpan:new{ width = Theme:s(6) },
            pagination,
        },
    }
end

return LibraryView
