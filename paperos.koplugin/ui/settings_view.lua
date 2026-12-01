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

function SettingsView.build(shell, content_w, content_h)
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
                padding_top = Theme:s(8),
                padding_bottom = Theme:s(8),
                padding_left = Theme:s(12),
                padding_right = Theme:s(12),
                background = Theme.paper,
                HorizontalGroup:new{
                    align = "center",
                    LeftContainer:new{
                        dimen = Geom:new{ w = left_w, h = Theme:s(34) },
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
                        dimen = Geom:new{ w = right_w, h = Theme:s(34) },
                        Components.PillBadge{
                            text = pill_text,
                            filled = is_filled,
                            font_size = 11,
                            pad_v = 3,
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

    -- Startup & Mode Card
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

    -- Home & E-Ink Optimization Card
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
            pad_v = 6,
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
            pad_v = 6,
            pad_h = 12,
            on_tap = function()
                Refresh:full("all")
            end,
        },
    }

    local _ = content_h
    return FrameContainer:new{
        bordersize = 0,
        padding_top = Theme:s(10),
        padding_left = pad_x,
        padding_right = pad_x,
        padding_bottom = Theme:s(8),
        background = Theme.paper,
        VerticalGroup:new{
            align = "left",
            section_label("STARTUP & ZEN MODE"),
            VerticalSpan:new{ width = Theme:s(5) },
            startup_card,
            VerticalSpan:new{ width = Theme:s(10) },
            section_label("DASHBOARD & E-INK OPTIMIZATION"),
            VerticalSpan:new{ width = Theme:s(5) },
            prefs_card,
            VerticalSpan:new{ width = Theme:s(12) },
            action_row,
        },
    }
end

return SettingsView
