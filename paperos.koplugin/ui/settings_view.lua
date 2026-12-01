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

local function build_customizer_subview(shell, content_w, content_h, mode)
    local plugin = shell.plugin
    local settings = plugin.settings
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local is_nav = (mode == "nav")
    local active_list = is_nav and (settings.nav_items or {}) or (settings.qc_tiles or {})
    local catalog = Actions:getCatalog(is_nav and "nav" or "qc", settings.custom_koplugin_actions)
    local entries = build_ordered_catalog(active_list, catalog)

    local header_h = Theme:s(34)
    local top_bar = HorizontalGroup:new{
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
                text = is_nav and "Customize Nav Bar" or "Customize Quick Controls",
                face = Theme:sansBold(14),
                fgcolor = Theme.ink,
            },
        },
        RightContainer:new{
            dimen = Geom:new{ w = inner_w - math.floor(inner_w * 0.75), h = header_h },
            Components.PillBadge{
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
            },
        },
    }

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
    end

    local plugin = shell.plugin
    local settings = plugin.settings
    local pad_x = Theme:s(16)
    local inner_w = content_w - pad_x * 2
    local row_inner_w = inner_w - Theme:s(24)

    local function setting_row(title, subtitle, pill_text, is_filled, on_tap)
        local left_w = math.floor(row_inner_w * 0.68)
        local right_w = row_inner_w - left_w
        return Components.Tapable:new{
            on_tap = on_tap,
            FrameContainer:new{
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
                            font_size = 11,
                            pad_v = 2,
                            pad_h = 10,
                        },
                    },
                },
            },
        }
    end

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

    -- 1. Startup & Mode Card
    local startup_card = Components.CardFrame{
        padding = 0,
        child = VerticalGroup:new{
            align = "left",
            setting_row(
                "Launch PaperOS on Startup",
                "Open Zen Home automatically instead of file list",
                settings.launch_on_start and "ON" or "OFF",
                settings.launch_on_start,
                function()
                    plugin:toggleSetting("launch_on_start")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
            divider(),
            setting_row(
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
            setting_row(
                "Minimalist Reader Overlay",
                "Clean Zen top/bottom HUD when tapping while reading",
                settings.minimal_reader and "ON" or "OFF",
                settings.minimal_reader,
                function()
                    plugin:toggleSetting("minimal_reader")
                    shell:rebuild(true)
                    Refresh:fast(shell, shell.dimen)
                end
            ),
        },
    }

    -- 2. Customize Nav Bar & Quick Controls Card
    local nav_count = type(settings.nav_items) == "table" and #settings.nav_items or 4
    local qc_count = type(settings.qc_tiles) == "table" and #settings.qc_tiles or 6
    local customize_card = Components.CardFrame{
        padding = 0,
        child = VerticalGroup:new{
            align = "left",
            setting_row(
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
            setting_row(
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
        },
    }

    -- 3. Dashboard, Covers & E-Ink Optimization Card
    local flash_label = (settings.flash_every_n == 0)
        and "Manual"
        or string.format("Every %d", settings.flash_every_n or 12)

    local prefs_card = Components.CardFrame{
        padding = 0,
        child = VerticalGroup:new{
            align = "left",
            setting_row(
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
            setting_row(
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
            setting_row(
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
            setting_row(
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
            divider(),
            setting_row(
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
            setting_row(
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

    -- System Escape Hatch Buttons
    local action_row = HorizontalGroup:new{
        align = "center",
        Components.PillBadge{
            text = "Open Classic KOReader Browser",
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

    -- If vertical space is tight (e.g. landscape or low-res screens), paginate cleanly
    local compact_layout = content_h < Theme:s(660)
    local root_group = VerticalGroup:new{ align = "left" }
    if compact_layout then
        local page = (shell.settings_page == 2) and 2 or 1
        shell.settings_page = page
        if page == 1 then
            table.insert(root_group, section_label("STARTUP & ZEN MODE"))
            table.insert(root_group, VerticalSpan:new{ width = Theme:s(4) })
            table.insert(root_group, startup_card)
            table.insert(root_group, VerticalSpan:new{ width = Theme:s(8) })
            table.insert(root_group, section_label("CUSTOMIZE INTERFACE"))
            table.insert(root_group, VerticalSpan:new{ width = Theme:s(4) })
            table.insert(root_group, customize_card)
        else
            table.insert(root_group, section_label("DASHBOARD, COVERS & E-INK"))
            table.insert(root_group, VerticalSpan:new{ width = Theme:s(4) })
            table.insert(root_group, prefs_card)
            table.insert(root_group, VerticalSpan:new{ width = Theme:s(10) })
            table.insert(root_group, action_row)
        end
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(8) })
        table.insert(root_group, HorizontalGroup:new{
            align = "center",
            Components.PillBadge{
                text = (page == 1) and "More Settings >" or "< Back to General",
                subtle = true,
                font_size = 11,
                pad_v = 4,
                pad_h = 12,
                on_tap = function()
                    shell.settings_page = (page == 1) and 2 or 1
                    shell:rebuild()
                end,
            },
        })
    else
        table.insert(root_group, section_label("STARTUP & ZEN MODE"))
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(4) })
        table.insert(root_group, startup_card)
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(8) })
        table.insert(root_group, section_label("CUSTOMIZE INTERFACE"))
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(4) })
        table.insert(root_group, customize_card)
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(8) })
        table.insert(root_group, section_label("DASHBOARD, COVERS & E-INK"))
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(4) })
        table.insert(root_group, prefs_card)
        table.insert(root_group, VerticalSpan:new{ width = Theme:s(10) })
        table.insert(root_group, action_row)
    end

    return FrameContainer:new{
        bordersize = 0,
        padding_top = Theme:s(8),
        padding_left = pad_x,
        padding_right = pad_x,
        padding_bottom = Theme:s(6),
        background = Theme.paper,
        root_group,
    }
end

return SettingsView
