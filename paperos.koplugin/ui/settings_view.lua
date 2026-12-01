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

local Actions = require("core/actions")
local Components = require("ui/components")
local Hardware = require("core/hardware")
local Refresh = require("core/refresh")
local Theme = require("core/theme")

local SettingsView = {}

local GOAL_STEPS = { 15, 30, 45, 60 }
local FLASH_STEPS = { 8, 12, 20, 0 } -- 0 = Manual Only
local UI_FONTS = { "sans", "serif", "compact" }
local UI_FONT_LABELS = { sans = "Clean Sans", serif = "Book Serif", compact = "Compact" }
local WALLPAPERS = { "none", "dots", "grid", "waves" }
local WALLPAPER_LABELS = { none = "Pure Paper", dots = "Dot Matrix", grid = "Notebook Grid", waves = "Ink Waves" }
local SLEEP_WALLPAPERS = { "cover", "random_image", "message", "disable" }
local SLEEP_LABELS = { cover = "Book Cover", random_image = "Custom Image", message = "Sleep Message", disable = "Off" }

local function next_in_cycle(list, current)
    for i, val in ipairs(list) do
        if val == current then
            return list[(i % #list) + 1]
        end
    end
    return list[1]
end

local function is_in_list(list, id)
    if type(list) ~= "table" then
        return false, nil
    end
    for idx, v in ipairs(list) do
        if v == id then
            return true, idx
        end
    end
    return false, nil
end

local function build_ordered_catalog(active_ids, catalog)
    local by_id = {}
    for _, item in ipairs(catalog) do
        by_id[item.id] = item
    end
    local ordered = {}
    local seen = {}
    for _, id in ipairs(active_ids or {}) do
        if by_id[id] and not seen[id] then
            table.insert(ordered, { item = by_id[id], enabled = true })
            seen[id] = true
        end
    end
    for _, item in ipairs(catalog) do
        if not seen[item.id] then
            table.insert(ordered, { item = item, enabled = false })
            seen[item.id] = true
        end
    end
    return ordered
end

local function subview_header(shell, inner_w, title, right_widget)
    local header_h = Theme:s(34)
    return HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.25), h = header_h },
            Components.PillBadge{
                text = "<- Back",
                font_size = 11,
                pad_v = 3,
                pad_h = 9,
                on_tap = function()
                    shell.settings_subview = nil
                    shell.customizer_page = 1
                    shell:rebuild()
                end,
            },
        },
        CenterContainer:new{
            dimen = Geom:new{ w = math.floor(inner_w * 0.50), h = header_h },
            TextWidget:new{
                text = title,
                face = Theme:sansBold(14),
                fgcolor = Theme.ink,
                max_width = math.floor(inner_w * 0.48),
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.75), h = header_h },
            right_widget or HorizontalSpan:new{ width = Theme:s(1) },
        },
    }
end

local function make_setting_row(row_inner_w, title, subtitle, pill_text, is_filled, on_tap, subtle_pill)
    local left_w = math.floor(row_inner_w * 0.65)
    local right_w = row_inner_w - left_w
    return Components.Tapable:new{
        on_tap = on_tap,
        FrameContainer:new{
            bordersize = 0,
            padding_top = Theme:s(7),
            padding_bottom = Theme:s(7),
            padding_left = Theme:s(12),
            padding_right = Theme:s(12),
            background = Theme.paper,
            HorizontalGroup:new{
                align = "center",
                LeftContainer:new{
                    dimen = Geom:new{ w = left_w, h = Theme:s(30) },
                    VerticalGroup:new{
                        align = "left",
                        TextWidget:new{
                            text = title,
                            face = Theme:sansBold(13),
                            fgcolor = Theme.ink,
                            max_width = left_w,
                        },
                        TextWidget:new{
                            text = subtitle,
                            face = Theme:small(10),
                            fgcolor = Theme.ink_secondary,
                            max_width = left_w,
                        },
                    },
                },
                RightContainer:new{
                    dimen = Geom:new{ w = right_w, h = Theme:s(30) },
                    Components.PillBadge{
                        text = pill_text,
                        filled = is_filled,
                        subtle = subtle_pill,
                        font_size = 11,
                        pad_v = 2,
                        pad_h = 10,
                    },
                },
            },
        },
    }
end

local function build_appearance_subview(shell, content_w)
    local plugin = shell.plugin
    local settings = plugin.settings
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local row_inner_w = inner_w - Theme:s(24)

    local function divider()
        return LineWidget:new{
            dimen = Geom:new{ w = inner_w - Theme:s(2), h = Theme:s(1) },
            background = Theme.border_light,
        }
    end

    local sleep_wp = Hardware:getSleepWallpaper()
    local card = Components.CardFrame{
        padding = 0,
        child = VerticalGroup:new{
            align = "left",
            make_setting_row(
                row_inner_w,
                "UI System Font",
                "Typography style across AeraOS menus & cards",
                UI_FONT_LABELS[settings.ui_font or "sans"] or "Clean Sans",
                false,
                function()
                    local next_f = next_in_cycle(UI_FONTS, settings.ui_font or "sans")
                    plugin:setSetting("ui_font", next_f)
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Reader Default Font",
                "Primary typeface inside the book reader HUD",
                (settings.reader_font_family == "sans") and "Sans" or "Serif",
                false,
                function()
                    local next_rf = (settings.reader_font_family == "sans") and "serif" or "sans"
                    plugin:setSetting("reader_font_family", next_rf)
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Home Paper Wallpaper",
                "Monochrome e-ink background behind dashboard",
                WALLPAPER_LABELS[settings.wallpaper or "dots"] or "Dot Matrix",
                (settings.wallpaper ~= nil and settings.wallpaper ~= "none"),
                function()
                    local next_wp = next_in_cycle(WALLPAPERS, settings.wallpaper or "dots")
                    plugin:setSetting("wallpaper", next_wp)
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Sleep Screen Wallpaper",
                "KOReader screensaver shown while device sleeps",
                SLEEP_LABELS[sleep_wp] or "Book Cover",
                (sleep_wp ~= "disable"),
                function()
                    local next_sw = next_in_cycle(SLEEP_WALLPAPERS, sleep_wp)
                    Hardware:setSleepWallpaper(next_sw)
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Book Cover Image Fit",
                "Fit whole cover inside frame or Fill & crop",
                (settings.cover_fit == "fill") and "Fill" or "Fit",
                (settings.cover_fit == "fill"),
                function()
                    local next_fit = (settings.cover_fit == "fill") and "fit" or "fill"
                    plugin:setSetting("cover_fit", next_fit)
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Default Library View",
                "Choose rounded cover Grid or compact List",
                (settings.default_library_view == "list") and "List" or "Grid",
                false,
                function()
                    local next_v = (settings.default_library_view == "list") and "grid" or "list"
                    plugin:setSetting("default_library_view", next_v)
                    shell.library_state.view_mode = next_v
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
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
            subview_header(shell, inner_w, "Fonts & Wallpapers"),
            VerticalSpan:new{ width = Theme:s(10) },
            card,
        },
    }
end

local function build_device_subview(shell, content_w, content_h)
    local plugin = shell.plugin
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local props = Hardware:getDeviceProperties(plugin.settings)

    local header_h = Theme:s(34)
    local footer_h = Theme:s(36)
    local actions_h = Theme:s(38)
    local row_h = Theme:s(34)
    local avail_h = math.max(Theme:s(140), content_h - header_h - footer_h - actions_h - Theme:s(36))
    local per_page = math.max(4, math.floor(avail_h / row_h))
    local total_pages = math.max(1, math.ceil(#props / per_page))
    local cur_page = math.max(1, math.min(total_pages, shell.customizer_page or 1))
    shell.customizer_page = cur_page

    local start_idx = (cur_page - 1) * per_page + 1
    local end_idx = math.min(#props, start_idx + per_page - 1)
    local row_inner_w = inner_w - Theme:s(24)
    local left_w = math.floor(row_inner_w * 0.40)
    local right_w = row_inner_w - left_w

    local list_group = VerticalGroup:new{ align = "left" }
    for idx = start_idx, end_idx do
        local p = props[idx]
        table.insert(list_group, FrameContainer:new{
            bordersize = 0,
            padding_top = Theme:s(6),
            padding_bottom = Theme:s(6),
            padding_left = Theme:s(12),
            padding_right = Theme:s(12),
            background = Theme.paper,
            HorizontalGroup:new{
                align = "center",
                LeftContainer:new{
                    dimen = Geom:new{ w = left_w, h = Theme:s(20) },
                    TextWidget:new{
                        text = p.label,
                        face = Theme:small(11),
                        fgcolor = Theme.ink_secondary,
                        max_width = left_w,
                    },
                },
                RightContainer:new{
                    dimen = Geom:new{ w = right_w, h = Theme:s(20) },
                    TextWidget:new{
                        text = p.value,
                        face = Theme:sansBold(12),
                        fgcolor = Theme.ink,
                        max_width = right_w,
                    },
                },
            },
        })
        if idx < end_idx then
            table.insert(list_group, LineWidget:new{
                dimen = Geom:new{ w = inner_w - Theme:s(2), h = Theme:s(1) },
                background = Theme.border_light,
            })
        end
    end

    local side_w = math.floor(inner_w * 0.28)
    local pager = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            Components.PillBadge{
                text = "< Prev",
                muted = (cur_page <= 1),
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    if cur_page > 1 then
                        shell.customizer_page = cur_page - 1
                        shell:rebuild()
                    end
                end,
            },
        },
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w - side_w * 2, h = footer_h },
            TextWidget:new{
                text = string.format("Page %d of %d", cur_page, total_pages),
                face = Theme:small(11),
                fgcolor = Theme.ink_secondary,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            Components.PillBadge{
                text = "Next >",
                muted = (cur_page >= total_pages),
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    if cur_page < total_pages then
                        shell.customizer_page = cur_page + 1
                        shell:rebuild()
                    end
                end,
            },
        },
    }

    local quick_row = HorizontalGroup:new{
        align = "center",
        Components.PillBadge{
            text = "Full E-Ink Refresh",
            filled = true,
            font_size = 11,
            pad_v = 5,
            pad_h = 12,
            on_tap = function()
                Refresh:full("all")
            end,
        },
        HorizontalSpan:new{ width = Theme:s(10) },
        Components.PillBadge{
            text = "Sleep Device",
            font_size = 11,
            pad_v = 5,
            pad_h = 12,
            on_tap = function()
                Actions:execute("sleep", { plugin = plugin, shell = shell })
            end,
        },
    }

    local header_right = Components.PillBadge{
        text = "Refresh",
        subtle = true,
        font_size = 11,
        pad_v = 3,
        pad_h = 9,
        on_tap = function()
            shell:rebuild()
        end,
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
            subview_header(shell, inner_w, "Device Properties", header_right),
            VerticalSpan:new{ width = Theme:s(8) },
            Components.CardFrame{ padding = 0, child = list_group },
            VerticalSpan:new{ width = Theme:s(6) },
            pager,
            VerticalSpan:new{ width = Theme:s(4) },
            CenterContainer:new{
                dimen = Geom:new{ w = inner_w, h = actions_h },
                quick_row,
            },
        },
    }
end

local function build_koreader_builtins_subview(shell, content_w, content_h)
    local plugin = shell.plugin
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local items = Actions.KOREADER_BUILTINS

    local header_h = Theme:s(34)
    local footer_h = Theme:s(36)
    local row_h = Theme:s(46)
    local avail_h = math.max(Theme:s(160), content_h - header_h - footer_h - Theme:s(28))
    local per_page = math.max(3, math.floor(avail_h / row_h))
    local total_pages = math.max(1, math.ceil(#items / per_page))
    local cur_page = math.max(1, math.min(total_pages, shell.customizer_page or 1))
    shell.customizer_page = cur_page

    local start_idx = (cur_page - 1) * per_page + 1
    local end_idx = math.min(#items, start_idx + per_page - 1)
    local row_inner_w = inner_w - Theme:s(24)

    local list_group = VerticalGroup:new{ align = "left" }
    for idx = start_idx, end_idx do
        local entry = items[idx]
        table.insert(list_group, make_setting_row(
            row_inner_w,
            entry.title,
            entry.sub,
            entry.pill or "Open",
            false,
            function()
                Actions:execute(entry.id, { plugin = plugin, shell = shell })
            end,
            true
        ))
        if idx < end_idx then
            table.insert(list_group, LineWidget:new{
                dimen = Geom:new{ w = inner_w - Theme:s(2), h = Theme:s(1) },
                background = Theme.border_light,
            })
        end
    end

    local side_w = math.floor(inner_w * 0.28)
    local pager = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            Components.PillBadge{
                text = "< Prev",
                muted = (cur_page <= 1),
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    if cur_page > 1 then
                        shell.customizer_page = cur_page - 1
                        shell:rebuild()
                    end
                end,
            },
        },
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w - side_w * 2, h = footer_h },
            TextWidget:new{
                text = string.format("Page %d of %d", cur_page, total_pages),
                face = Theme:small(11),
                fgcolor = Theme.ink_secondary,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            Components.PillBadge{
                text = "Next >",
                muted = (cur_page >= total_pages),
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    if cur_page < total_pages then
                        shell.customizer_page = cur_page + 1
                        shell:rebuild()
                    end
                end,
            },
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
            subview_header(shell, inner_w, "KOReader Built-ins"),
            VerticalSpan:new{ width = Theme:s(8) },
            Components.CardFrame{ padding = 0, child = list_group },
            VerticalSpan:new{ width = Theme:s(8) },
            pager,
        },
    }
end

local function build_general_subview(shell, content_w)
    local plugin = shell.plugin
    local settings = plugin.settings
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local row_inner_w = inner_w - Theme:s(24)

    local function divider()
        return LineWidget:new{
            dimen = Geom:new{ w = inner_w - Theme:s(2), h = Theme:s(1) },
            background = Theme.border_light,
        }
    end

    local flash_label = (settings.flash_every_n == 0)
        and "Manual"
        or string.format("Every %d", settings.flash_every_n or 12)

    local card = Components.CardFrame{
        padding = 0,
        child = VerticalGroup:new{
            align = "left",
            make_setting_row(
                row_inner_w,
                "Launch AeraOS on Startup",
                "Open AeraOS Home automatically instead of file list",
                settings.launch_on_start and "ON" or "OFF",
                settings.launch_on_start,
                function()
                    plugin:toggleSetting("launch_on_start")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Zen Lock Library Root",
                "Prevent navigating above your books folder",
                settings.zen_lock_root and "LOCKED" or "OPEN",
                settings.zen_lock_root,
                function()
                    plugin:toggleSetting("zen_lock_root")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Minimalist Reader Overlay",
                "Clean top/bottom HUD when tapping while reading",
                settings.minimal_reader and "ON" or "OFF",
                settings.minimal_reader,
                function()
                    plugin:toggleSetting("minimal_reader")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Daily Reading Goal",
                "Target daily reading minutes on Home Dashboard",
                string.format("%d min", settings.daily_goal_mins or 30),
                true,
                function()
                    local next_val = next_in_cycle(GOAL_STEPS, settings.daily_goal_mins or 30)
                    plugin:setSetting("daily_goal_mins", next_val)
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Show Daily Quote",
                "Display tap-to-cycle literary quote on Home",
                settings.show_quote ~= false and "ON" or "OFF",
                settings.show_quote ~= false,
                function()
                    plugin:toggleSetting("show_quote")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Show 7-Day Stats Strip",
                "Display streak & weekly reading sparkline on Home",
                settings.show_stats ~= false and "ON" or "OFF",
                settings.show_stats ~= false,
                function()
                    plugin:toggleSetting("show_stats")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Anti-Ghost Full Flash",
                "Automatic full screen clear cadence",
                flash_label,
                false,
                function()
                    local next_f = next_in_cycle(FLASH_STEPS, settings.flash_every_n or 12)
                    plugin:setSetting("flash_every_n", next_f)
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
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
            subview_header(shell, inner_w, "General & E-Ink"),
            VerticalSpan:new{ width = Theme:s(10) },
            card,
        },
    }
end

local function build_customizer_subview(shell, content_w, content_h, mode)
    local plugin = shell.plugin
    local settings = plugin.settings
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local is_nav = (mode == "nav")
    local active_list = is_nav and (settings.nav_items or {}) or (settings.qc_tiles or {})
    local catalog = Actions:getCatalog(is_nav and "nav" or "qc", settings.custom_koplugin_actions)
    local entries = build_ordered_catalog(active_list, catalog)

    local reset_btn = Components.PillBadge{
        text = "Reset",
        subtle = true,
        font_size = 11,
        pad_v = 3,
        pad_h = 9,
        on_tap = function()
            if is_nav then
                plugin:resetNavItems()
            else
                plugin:resetQuickControls()
            end
            shell:rebuild(true)
            Refresh:fast(shell, shell.dimen)
        end,
    }

    local top_bar = subview_header(shell, inner_w, is_nav and "Customize Nav Bar" or "Customize Quick Controls", reset_btn)
    local header_h = Theme:s(34)

    local extra_top = VerticalGroup:new{ align = "left" }
    local extra_h = 0
    if not is_nav then
        local supports_warmth = Hardware:hasNaturalLight()
        local function toggle_pill(label, on, disabled, on_tap)
            return Components.PillBadge{
                text = label .. ": " .. (disabled and "N/A" or (on and "ON" or "OFF")),
                filled = (on and not disabled),
                muted = disabled,
                font_size = 10,
                pad_v = 3,
                pad_h = 8,
                on_tap = (not disabled) and on_tap or nil,
            }
        end
        local toggles_row = HorizontalGroup:new{
            align = "center",
            toggle_pill("Brightness", settings.qc_show_brightness ~= false, false, function()
                plugin:toggleSetting("qc_show_brightness")
                shell:rebuild(true)
                Refresh:fast(shell, shell.dimen)
            end),
            HorizontalSpan:new{ width = Theme:s(6) },
            toggle_pill("Warmth", settings.qc_show_warmth ~= false, not supports_warmth, function()
                plugin:toggleSetting("qc_show_warmth")
                shell:rebuild(true)
                Refresh:fast(shell, shell.dimen)
            end),
            HorizontalSpan:new{ width = Theme:s(6) },
            toggle_pill("Presets", settings.qc_show_presets ~= false, false, function()
                plugin:toggleSetting("qc_show_presets")
                shell:rebuild(true)
                Refresh:fast(shell, shell.dimen)
            end),
        }
        table.insert(extra_top, VerticalSpan:new{ width = Theme:s(6) })
        table.insert(extra_top, toggles_row)
        extra_h = Theme:s(34)
    end

    local footer_h = Theme:s(36)
    local row_h = Theme:s(46)
    local avail_h = math.max(Theme:s(160), content_h - header_h - extra_h - footer_h - Theme:s(38))
    local per_page = math.max(3, math.floor(avail_h / row_h))
    local total_pages = math.max(1, math.ceil(#entries / per_page))
    local cur_page = math.max(1, math.min(total_pages, shell.customizer_page or 1))
    shell.customizer_page = cur_page

    local start_idx = (cur_page - 1) * per_page + 1
    local end_idx = math.min(#entries, start_idx + per_page - 1)

    local list_group = VerticalGroup:new{ align = "left" }
    local row_inner_w = inner_w - Theme:s(24)

    for idx = start_idx, end_idx do
        local entry = entries[idx]
        local item = entry.item
        local enabled, pos_idx = is_in_list(active_list, item.id)
        local left_w = math.floor(row_inner_w * 0.56)
        local right_w = row_inner_w - left_w

        local controls = HorizontalGroup:new{ align = "center" }
        if enabled then
            if pos_idx and pos_idx > 1 then
                table.insert(controls, Components.PillBadge{
                    text = "^",
                    subtle = true,
                    font_size = 11,
                    pad_v = 2,
                    pad_h = 8,
                    on_tap = function()
                        if is_nav then
                            plugin:moveNavItem(item.id, -1)
                        else
                            plugin:moveQcTile(item.id, -1)
                        end
                        shell:rebuild(true)
                        Refresh:fast(shell, shell.dimen)
                    end,
                })
                table.insert(controls, HorizontalSpan:new{ width = Theme:s(4) })
            end
            if pos_idx and pos_idx < #active_list then
                table.insert(controls, Components.PillBadge{
                    text = "v",
                    subtle = true,
                    font_size = 11,
                    pad_v = 2,
                    pad_h = 8,
                    on_tap = function()
                        if is_nav then
                            plugin:moveNavItem(item.id, 1)
                        else
                            plugin:moveQcTile(item.id, 1)
                        end
                        shell:rebuild(true)
                        Refresh:fast(shell, shell.dimen)
                    end,
                })
                table.insert(controls, HorizontalSpan:new{ width = Theme:s(6) })
            end
        end

        table.insert(controls, Components.PillBadge{
            text = enabled and "ON" or "ADD",
            filled = enabled,
            font_size = 10,
            pad_v = 3,
            pad_h = 9,
            on_tap = function()
                if is_nav then
                    plugin:toggleNavItem(item.id)
                else
                    plugin:toggleQcTile(item.id)
                end
                shell:rebuild(true)
                Refresh:fast(shell, shell.dimen)
            end,
        })

        local row = FrameContainer:new{
            bordersize = 0,
            padding_top = Theme:s(6),
            padding_bottom = Theme:s(6),
            padding_left = Theme:s(12),
            padding_right = Theme:s(12),
            background = Theme.paper,
            HorizontalGroup:new{
                align = "center",
                LeftContainer:new{
                    dimen = Geom:new{ w = left_w, h = Theme:s(30) },
                    VerticalGroup:new{
                        align = "left",
                        TextWidget:new{
                            text = (is_nav and item.label or (item.qc_label or item.label)),
                            face = Theme:sansBold(13),
                            fgcolor = Theme.ink,
                            max_width = left_w,
                        },
                        TextWidget:new{
                            text = item.subtitle or item.kind or "Action",
                            face = Theme:small(10),
                            fgcolor = Theme.ink_secondary,
                            max_width = left_w,
                        },
                    },
                },
                RightContainer:new{
                    dimen = Geom:new{ w = right_w, h = Theme:s(30) },
                    controls,
                },
            },
        }
        table.insert(list_group, row)
        if idx < end_idx then
            table.insert(list_group, LineWidget:new{
                dimen = Geom:new{ w = inner_w - Theme:s(2), h = Theme:s(1) },
                background = Theme.border_light,
            })
        end
    end

    local side_w = math.floor(inner_w * 0.28)
    local pager = HorizontalGroup:new{
        align = "center",
        LeftContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            Components.PillBadge{
                text = "< Prev",
                muted = (cur_page <= 1),
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    if cur_page > 1 then
                        shell.customizer_page = cur_page - 1
                        shell:rebuild()
                    end
                end,
            },
        },
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w - side_w * 2, h = footer_h },
            TextWidget:new{
                text = string.format("Page %d of %d  (%d active)", cur_page, total_pages, #active_list),
                face = Theme:small(11),
                fgcolor = Theme.ink_secondary,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = side_w, h = footer_h },
            Components.PillBadge{
                text = "Next >",
                muted = (cur_page >= total_pages),
                font_size = 11,
                pad_v = 3,
                pad_h = 10,
                on_tap = function()
                    if cur_page < total_pages then
                        shell.customizer_page = cur_page + 1
                        shell:rebuild()
                    end
                end,
            },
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
            top_bar,
            extra_top,
            VerticalSpan:new{ width = Theme:s(8) },
            Components.CardFrame{
                padding = 0,
                child = list_group,
            },
            VerticalSpan:new{ width = Theme:s(8) },
            pager,
        },
    }
end

function SettingsView.build(shell, content_w, content_h)
    if shell.settings_subview == "nav" or shell.settings_subview == "qc" then
        return build_customizer_subview(shell, content_w, content_h, shell.settings_subview)
    elseif shell.settings_subview == "appearance" then
        return build_appearance_subview(shell, content_w)
    elseif shell.settings_subview == "device" then
        return build_device_subview(shell, content_w, content_h)
    elseif shell.settings_subview == "koreader" then
        return build_koreader_builtins_subview(shell, content_w, content_h)
    elseif shell.settings_subview == "general" then
        return build_general_subview(shell, content_w)
    end

    local plugin = shell.plugin
    local settings = plugin.settings
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local row_inner_w = inner_w - Theme:s(24)

    local function section_label(text)
        return TextWidget:new{
            text = text,
            face = Theme:small(10),
            fgcolor = Theme.ink_muted,
        }
    end

    local function divider()
        return LineWidget:new{
            dimen = Geom:new{ w = inner_w - Theme:s(2), h = Theme:s(1) },
            background = Theme.border_light,
        }
    end

    local nav_count = type(settings.nav_items) == "table" and #settings.nav_items or 4
    local qc_count = type(settings.qc_tiles) == "table" and #settings.qc_tiles or 6

    -- Clean zero-scroll Settings Hub
    local menus_card = Components.CardFrame{
        padding = 0,
        child = VerticalGroup:new{
            align = "left",
            make_setting_row(
                row_inner_w,
                "Appearance: Fonts & Wallpapers",
                string.format("%s · %s", UI_FONT_LABELS[settings.ui_font or "sans"] or "Sans", WALLPAPER_LABELS[settings.wallpaper or "dots"] or "Dots"),
                "Open >",
                false,
                function()
                    shell.settings_subview = "appearance"
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Device Properties",
                "Hardware model, screen DPI, battery & capabilities",
                "Inspect >",
                false,
                function()
                    shell.settings_subview = "device"
                    shell.customizer_page = 1
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "KOReader Built-in Options",
                "History, Collections, OPDS, Calibre, Stats & Menu",
                "14 tools >",
                false,
                function()
                    shell.settings_subview = "koreader"
                    shell.customizer_page = 1
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Customize Bottom Nav Bar",
                "Toggle, reorder tabs & add .koplugin actions",
                string.format("%d items >", nav_count),
                false,
                function()
                    shell.settings_subview = "nav"
                    shell.customizer_page = 1
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "Customize Quick Controls",
                "Choose tiles, .koplugin actions, sliders & presets",
                string.format("%d tiles >", qc_count),
                false,
                function()
                    shell.settings_subview = "qc"
                    shell.customizer_page = 1
                    shell:rebuild()
                end
            ),
            divider(),
            make_setting_row(
                row_inner_w,
                "General & E-Ink Preferences",
                "Startup, Zen Lock, reading goal & flash cadence",
                "Configure >",
                false,
                function()
                    shell.settings_subview = "general"
                    shell:rebuild()
                end
            ),
        },
    }

    local action_row = HorizontalGroup:new{
        align = "center",
        Components.PillBadge{
            text = "Open Classic KOReader",
            font_size = 11,
            pad_v = 5,
            pad_h = 12,
            on_tap = function()
                plugin:closeHome()
            end,
        },
        HorizontalSpan:new{ width = Theme:s(10) },
        Components.PillBadge{
            text = "Full E-Ink Refresh",
            filled = true,
            font_size = 11,
            pad_v = 5,
            pad_h = 12,
            on_tap = function()
                Refresh:full("all")
            end,
        },
    }

    return FrameContainer:new{
        bordersize = 0,
        padding_top = Theme:s(10),
        padding_left = pad_x,
        padding_right = pad_x,
        padding_bottom = Theme:s(8),
        background = Theme.paper,
        VerticalGroup:new{
            align = "left",
            section_label("AERAOS SETTINGS"),
            VerticalSpan:new{ width = Theme:s(6) },
            menus_card,
            VerticalSpan:new{ width = Theme:s(14) },
            CenterContainer:new{
                dimen = Geom:new{ w = inner_w, h = Theme:s(36) },
                action_row,
            },
        },
    }
end

return SettingsView
