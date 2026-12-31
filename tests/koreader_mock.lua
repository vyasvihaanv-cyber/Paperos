-- Strict KOReader Lua 5.1 runtime mock and widget invariant verifier
local M = {}

local installed = {}
local dirty_calls = {}
local shown_widgets = {}
local sent_events = {}
local saved_settings = {}
local opened_book_path = nil

-- Helper to build simple class-like tables matching KOReader WidgetContainer:extend
local function make_class(base)
    local cls = {}
    for k, v in pairs(base or {}) do
        cls[k] = v
    end
    cls.__index = cls
    function cls:extend(sub)
        sub = sub or {}
        for k, v in pairs(self) do
            if sub[k] == nil and k ~= "__index" then
                sub[k] = v
            end
        end
        sub.super = self
        sub.__index = sub
        return sub
    end
    function cls:new(obj)
        obj = obj or {}
        setmetatable(obj, self)
        if obj.init then
            obj:init()
        end
        return obj
    end
    return cls
end

local Geom = make_class()
function Geom:init()
    self.x = self.x or 0
    self.y = self.y or 0
    self.w = self.w or 0
    self.h = self.h or 0
end
function Geom:inRect(rect)
    return self.x >= rect.x and self.x <= (rect.x + rect.w)
       and self.y >= rect.y and self.y <= (rect.y + rect.h)
end

local Widget = make_class()
function Widget:getSize()
    return { w = self.width or (self.dimen and self.dimen.w) or 40, h = self.height or (self.dimen and self.dimen.h) or 20 }
end
function Widget:paintTo(bb, x, y)
    if self[1] and self[1].paintTo then
        self[1]:paintTo(bb, x, y)
    end
end

local InputContainer = Widget:extend{}
local WidgetContainer = Widget:extend{}

local FrameContainer = Widget:extend{}
function FrameContainer:init()
    assert(#self <= 1, "INVARIANT VIOLATION: FrameContainer has " .. tostring(#self) .. " positional children (must be <= 1)")
end
function FrameContainer:getSize()
    local pad_h = (self.padding_left or self.padding or 0) + (self.padding_right or self.padding or 0)
    local pad_v = (self.padding_top or self.padding or 0) + (self.padding_bottom or self.padding or 0)
    local csz = self[1] and self[1].getSize and self[1]:getSize() or { w = 0, h = 0 }
    return { w = csz.w + pad_h, h = csz.h + pad_v }
end
function FrameContainer:paintTo(bb, x, y)
    local sz = self:getSize()
    self.dimen = Geom:new{ x = x, y = y, w = sz.w, h = sz.h }
    if self[1] and self[1].paintTo then
        self[1]:paintTo(bb, x + (self.padding_left or self.padding or 0), y + (self.padding_top or self.padding or 0))
    end
end

local function make_aligned_container(name)
    local C = Widget:extend{}
    function C:init()
        assert(self.dimen ~= nil, "INVARIANT VIOLATION: " .. name .. " missing dimen")
        assert(#self <= 1, "INVARIANT VIOLATION: " .. name .. " has " .. tostring(#self) .. " positional children (must be <= 1)")
    end
    function C:getSize()
        return { w = self.dimen.w, h = self.dimen.h }
    end
    function C:paintTo(bb, x, y)
        if self[1] and self[1].paintTo then
            self[1]:paintTo(bb, x, y)
        end
    end
    return C
end

local CenterContainer = make_aligned_container("CenterContainer")
local LeftContainer = make_aligned_container("LeftContainer")
local RightContainer = make_aligned_container("RightContainer")
local TopContainer = make_aligned_container("TopContainer")
local BottomContainer = make_aligned_container("BottomContainer")

local VerticalGroup = Widget:extend{}
function VerticalGroup:getSize()
    local max_w, sum_h = 0, 0
    for _, child in ipairs(self) do
        local sz = child:getSize()
        if sz.w > max_w then max_w = sz.w end
        sum_h = sum_h + sz.h
    end
    return { w = max_w, h = sum_h }
end
function VerticalGroup:paintTo(bb, x, y)
    local cur_y = y
    for _, child in ipairs(self) do
        local sz = child:getSize()
        if child.paintTo then child:paintTo(bb, x, cur_y) end
        cur_y = cur_y + sz.h
    end
end

local HorizontalGroup = Widget:extend{}
function HorizontalGroup:getSize()
    local sum_w, max_h = 0, 0
    for _, child in ipairs(self) do
        local sz = child:getSize()
        sum_w = sum_w + sz.w
        if sz.h > max_h then max_h = sz.h end
    end
    return { w = sum_w, h = max_h }
end
function HorizontalGroup:paintTo(bb, x, y)
    local cur_x = x
    for _, child in ipairs(self) do
        local sz = child:getSize()
        if child.paintTo then child:paintTo(bb, cur_x, y) end
        cur_x = cur_x + sz.w
    end
end

local OverlapGroup = Widget:extend{}
function OverlapGroup:init()
    assert(self.dimen ~= nil, "INVARIANT VIOLATION: OverlapGroup missing dimen")
end
function OverlapGroup:getSize()
    return { w = self.dimen.w, h = self.dimen.h }
end
function OverlapGroup:paintTo(bb, x, y)
    for _, child in ipairs(self) do
        if child.paintTo then child:paintTo(bb, x, y) end
    end
end

local VerticalSpan = Widget:extend{}
function VerticalSpan:getSize() return { w = 0, h = self.width or 0 } end

local HorizontalSpan = Widget:extend{}
function HorizontalSpan:getSize() return { w = self.width or 0, h = 0 } end

local LineWidget = Widget:extend{}
function LineWidget:getSize() return { w = self.dimen and self.dimen.w or 1, h = self.dimen and self.dimen.h or 1 } end

local TextWidget = Widget:extend{}
function TextWidget:getSize()
    local txt = self.text or ""
    local w = math.min(self.max_width or 9999, math.max(8, #txt * 7))
    return { w = w, h = 18 }
end

local TextBoxWidget = Widget:extend{}
function TextBoxWidget:getSize()
    local txt = self.text or ""
    local w = self.width or 200
    local lines = math.max(1, math.ceil((#txt * 7) / math.max(20, w)))
    return { w = w, h = lines * 18 }
end

local ImageWidget = Widget:extend{}
local ProgressWidget = Widget:extend{}
function ProgressWidget:init()
    assert(type(self.percentage) == "number", "INVARIANT VIOLATION: ProgressWidget percentage must be number")
end

local InfoMessage = Widget:extend{}
local GestureRange = make_class()
local Event = make_class()
function Event:new(name, arg)
    return { name = name, arg = arg }
end

-- Hardware & Environment State
local mock_fl_on = true
local mock_fl_raw = 12
local mock_warmth_raw = 25
local mock_wifi_on = true
local mock_rot_mode = 0
local mock_has_natural_light = true

local powerd = {
    fl_min = 0,
    fl_max = 24,
    fl_warmth_min = 0,
    fl_warmth_max = 100,
    getCapacity = function() return 88 end,
    isCharging = function() return false end,
    isFrontlightOn = function() return mock_fl_on end,
    frontlightIntensity = function() return mock_fl_raw end,
    setIntensity = function(_, v) mock_fl_raw = v; mock_fl_on = v > 0 end,
    turnOffFrontlight = function() mock_fl_on = false end,
    turnOnFrontlight = function() mock_fl_on = true end,
    toggleFrontlight = function() mock_fl_on = not mock_fl_on end,
    frontlightWarmth = function() return mock_warmth_raw end,
    setWarmth = function(_, v) mock_warmth_raw = v end,
}

local Screen = {
    DEVICE_ROTATED_UPRIGHT = 0,
    DEVICE_ROTATED_CLOCKWISE = 1,
    DEVICE_ROTATED_COUNTER_CLOCKWISE = 3,
    scaleBySize = function(_, px) return px end,
    getWidth = function() return (mock_rot_mode == 1) and 1448 or 1072 end,
    getHeight = function() return (mock_rot_mode == 1) and 1072 or 1448 end,
    getRotationMode = function() return mock_rot_mode end,
    setRotationMode = function(_, m) mock_rot_mode = m end,
    toggleNightMode = function() end,
}

local mock_bt_on = false
local Device = {
    screen = Screen,
    home_dir = "/books",
    getPowerDevice = function() return powerd end,
    hasFrontlight = function() return true end,
    hasNaturalLight = function() return mock_has_natural_light end,
    hasBluetooth = function() return true end,
    isBluetoothEnabled = function() return mock_bt_on end,
    setBluetooth = function(_, v) mock_bt_on = v end,
}

local quit_called = false
local UIManager = {
    setDirty = function(_, widget, mode_or_fn)
        local mode = mode_or_fn
        local dimen = nil
        if type(mode_or_fn) == "function" then
            mode, dimen = mode_or_fn()
        end
        table.insert(dirty_calls, { widget = widget, mode = mode, dimen = dimen })
    end,
    show = function(_, w)
        table.insert(shown_widgets, w)
        if w.onShow then w:onShow() end
    end,
    close = function(_, w)
        if w and w.onCloseWidget then w:onCloseWidget() end
    end,
    quit = function()
        quit_called = true
    end,
    nextTick = function(_, fn) fn() end,
    scheduleIn = function() end,
    unschedule = function() end,
    tickAfterNext = function(_, fn) if fn then fn() end end,
    forceRePaint = function() end,
    broadcastEvent = function(_, ev) table.insert(sent_events, ev) end,
    sendEvent = function(_, ev) table.insert(sent_events, ev) end,
}

_G.G_reader_settings = {
    _data = { night_mode = false, home_dir = "/books" },
    isTrue = function(self, k) return self._data[k] == true end,
    readSetting = function(self, k) return self._data[k] end,
    saveSetting = function(self, k, v) self._data[k] = v end,
}

-- Mock library & history data (10 books + 1 folder)
local mock_books = {}
for i = 1, 10 do
    local p = (i <= 7) and ("/books/book" .. i .. ".epub") or ("/books/scifi/book" .. i .. ".epub")
    mock_books[p] = {
        doc_props = { title = "Book Title " .. i, authors = "Author " .. ((i % 3) + 1) },
        percent_finished = (i % 4 == 0) and 1.0 or ((i % 3 == 0) and 0 or (i * 0.08)),
        doc_pages = 200 + i * 25,
        summary = { status = (i % 4 == 0) and "complete" or ((i % 3 == 0) and "" or "reading") },
    }
end

local mock_lfs = {
    currentdir = function() return "/books" end,
    mkdir = function() return true end,
    rmdir = function() return true end,
    attributes = function(path, field)
        if path == "/books" or path == "/books/scifi" then
            return field == "mode" and "directory" or (field == "modification" and 1000 or { mode = "directory", modification = 1000 })
        end
        if mock_books[path] then
            return field == "mode" and "file" or (field == "modification" and 2000 or { mode = "file", modification = 2000, size = 1024 })
        end
        local bp = type(path) == "string" and path:match("^(.-)%.sdr/metadata%.epub%.lua$")
        if bp and mock_books[bp] then
            if field == "mode" then return "file" end
            if field == "modification" then return 2000 end
            if field == "size" then return 128 end
            return { mode = "file", modification = 2000, size = 128 }
        end
        return nil
    end,
    symlinkattributes = function(path, field)
        if path == "/books" or path == "/books/scifi" then
            return field == "mode" and "directory" or (field == "modification" and 1000 or { mode = "directory", modification = 1000 })
        end
        if mock_books[path] then
            return field == "mode" and "file" or (field == "modification" and 2000 or { mode = "file", modification = 2000, size = 1024 })
        end
        local bp = type(path) == "string" and path:match("^(.-)%.sdr/metadata%.epub%.lua$")
        if bp and mock_books[bp] then
            if field == "mode" then return "file" end
            if field == "modification" then return 2000 end
            if field == "size" then return 128 end
            return { mode = "file", modification = 2000, size = 128 }
        end
        return nil
    end,
    dir = function(path)
        local list
        if path == "/books" then
            list = { ".", "..", ".sdr", "scifi", "book1.epub", "book2.epub", "book3.epub", "book4.epub", "book5.epub", "book6.epub", "book7.epub" }
        elseif path == "/books/scifi" then
            list = { ".", "..", "book8.epub", "book9.epub", "book10.epub" }
        else
            list = {}
        end
        local idx = 0
        return function()
            idx = idx + 1
            return list[idx]
        end, nil
    end,
}

local function make_mock_bb(w, h)
    return {
        _w = w or 200,
        _h = h or 300,
        _freed = false,
        _rects = 0,
        getWidth = function(self) return self._w end,
        getHeight = function(self) return self._h end,
        getType = function() return 1 end,
        copy = function(self) return make_mock_bb(self._w, self._h) end,
        blitFrom = function() end,
        paintRect = function(self) self._rects = (self._rects or 0) + 1 end,
        free = function(self) self._freed = true end,
    }
end

local executed_dispatcher_actions = {}

-- Install mocked KOReader modules into package.preload
local mods = {
    ["gettext"] = function(s) return s end,
    ["logger"] = { info = function() end, dbg = function() end, warn = function() end, err = function() end },
    ["ffi/util"] = {
        realpath = function(p) return p end,
        getTime = function() return os.time(), 0 end,
        joinPath = function(a, b) return tostring(a):gsub("/+$", "") .. "/" .. tostring(b):gsub("^/+", "") end,
        splitFilePathName = function(p)
            local d, f = tostring(p):match("^(.*)/([^/]*)$")
            return (d and (d .. "/") or ""), (f or p)
        end,
        template = function(s, ...) return s end,
    },
    ["util"] = {
        pathExists = function(p) return mock_lfs.attributes(p) ~= nil end,
        makePath = function() return true end,
        splitFilePathName = function(p)
            local d, f = tostring(p):match("^(.*)/([^/]*)$")
            return (d and (d .. "/") or ""), (f or p)
        end,
        stringStartsWith = function(s, pre) return tostring(s):sub(1, #pre) == pre end,
        tableDeepCopy = function(t)
            local function cp(x)
                if type(x) ~= "table" then return x end
                local r = {}
                for k, v in pairs(x) do r[k] = cp(v) end
                return r
            end
            return cp(t)
        end,
    },
    ["json"] = { decode = function() return nil end, encode = function() return "{}" end },
    ["dump"] = function(v) return tostring(v) end,
    ["datetime"] = { secondsToClock = function(s) return tostring(s or 0) end },
    ["ui/time"] = {
        now = function() return os.time() end,
        to_ms = function(t) return (t or 0) * 1000 end,
        s = function(v) return v end,
        ms = function(v) return (v or 0) / 1000 end,
    },
    ["readcollection"] = {
        coll = {},
        coll_settings = {},
        addCollection = function(self, name)
            self.coll[name] = self.coll[name] or {}
            self.coll_settings[name] = self.coll_settings[name] or {}
        end,
        isFileInCollection = function(self, path, name)
            return self.coll[name] ~= nil and self.coll[name][path] ~= nil
        end,
        addItem = function(self, path, name, attr)
            self.coll[name] = self.coll[name] or {}
            self.coll[name][path] = { file = path, attr = attr }
        end,
        removeItem = function(self, path, name)
            if self.coll[name] then self.coll[name][path] = nil end
        end,
        write = function() end,
    },
    ["ffi/blitbuffer"] = {
        COLOR_BLACK = 0x00,
        COLOR_WHITE = 0xFF,
        COLOR_DARK_GRAY = 0x44,
        COLOR_GRAY = 0x88,
        COLOR_GRAY_D = 0xDD,
        COLOR_GRAY_E = 0xEE,
        gray = function(v) return math.floor(v * 255) end,
        new = function(w, h) return make_mock_bb(w, h) end,
    },
    ["device"] = Device,
    ["datastorage"] = {
        getSettingsDir = function() return "/tmp/koreader" end,
        getDataDir = function() return "/tmp/koreader" end,
        getFullDataDir = function() return "/tmp/koreader" end,
    },
    ["dispatcher"] = {
        registerAction = function() end,
        getActionList = function()
            return {
                newsdownloader = { title = "News DL", event = "RunNewsDownloader" },
            }
        end,
        execute = function(_, tbl)
            for k, v in pairs(tbl) do
                if v then
                    table.insert(executed_dispatcher_actions, k)
                    return true
                end
            end
            return false
        end,
    },
    ["luasettings"] = {
        open = function(_, path)
            saved_settings[path] = saved_settings[path] or {}
            local store = saved_settings[path]
            return {
                data = store,
                file = path,
                readSetting = function(_, k) return store[k] end,
                saveSetting = function(_, k, v) store[k] = v end,
                delSetting = function(_, k) store[k] = nil end,
                has = function(_, k) return store[k] ~= nil end,
                isTrue = function(_, k) return store[k] == true end,
                isNilOrTrue = function(_, k) return store[k] == nil or store[k] == true end,
                flush = function() end,
            }
        end,
    },
    ["ui/font"] = { getFace = function(_, name, size) return { name = name, size = size } end },
    ["ui/size"] = { radius = { window = 10 } },
    ["ui/geometry"] = Geom,
    ["ui/gesturerange"] = GestureRange,
    ["ui/event"] = Event,
    ["ui/uimanager"] = UIManager,
    ["ui/network/manager"] = {
        isWifiOn = function() return mock_wifi_on end,
        toggleWifiOn = function(_, cb) mock_wifi_on = not mock_wifi_on; if cb then cb(mock_wifi_on) end end,
    },
    ["ui/widget/container/widgetcontainer"] = WidgetContainer,
    ["ui/widget/container/inputcontainer"] = InputContainer,
    ["ui/widget/container/framecontainer"] = FrameContainer,
    ["ui/widget/container/centercontainer"] = CenterContainer,
    ["ui/widget/container/leftcontainer"] = LeftContainer,
    ["ui/widget/container/rightcontainer"] = RightContainer,
    ["ui/widget/container/topcontainer"] = TopContainer,
    ["ui/widget/container/bottomcontainer"] = BottomContainer,
    ["ui/widget/horizontalgroup"] = HorizontalGroup,
    ["ui/widget/verticalgroup"] = VerticalGroup,
    ["ui/widget/horizontalspan"] = HorizontalSpan,
    ["ui/widget/verticalspan"] = VerticalSpan,
    ["ui/widget/overlapgroup"] = OverlapGroup,
    ["ui/widget/linewidget"] = LineWidget,
    ["ui/widget/textwidget"] = TextWidget,
    ["ui/widget/textboxwidget"] = TextBoxWidget,
    ["ui/widget/imagewidget"] = ImageWidget,
    ["ui/widget/progresswidget"] = ProgressWidget,
    ["ui/widget/infomessage"] = InfoMessage,
    ["ui/widget/filechooser"] = { show_hidden = false },
    ["ui/widget/booklist"] = { getBookStatus = function() return "reading" end },
    ["ui/widget/iconwidget"] = Widget:extend{},
    ["ui/widget/inputdialog"] = Widget:extend{},
    ["ui/widget/spinwidget"] = Widget:extend{},
    ["apps/filemanager/filemanager"] = { instance = nil },
    ["apps/filemanager/filemanagerutil"] = {},
    ["apps/filemanager/filemanagerbookinfo"] = {},
    ["apps/cloudstorage/cloudstorage"] = { init = function() end },
    ["docsettings"] = {
        open = function(_, path)
            mock_books[path] = mock_books[path] or {}
            local data = mock_books[path]
            return {
                data = data,
                readSetting = function(_, k) return data[k] end,
                saveSetting = function(_, k, v) data[k] = v end,
                delSetting = function(_, k) data[k] = nil end,
                flush = function() end,
            }
        end,
        hasSidecarFile = function(_, path) return mock_books[path] ~= nil end,
        findSidecarFile = function(_, path)
            return mock_books[path] and (path .. ".sdr/metadata.epub.lua") or nil
        end,
        openSettingsFile = function(sdr_path)
            local bp = tostring(sdr_path):match("^(.-)%.sdr/")
            local d = (bp and mock_books[bp]) or {}
            return {
                data = d,
                readSetting = function(_, k) return d[k] end,
            }
        end,
    },
    ["document/documentregistry"] = {
        hasProvider = function(_, path) return path:match("%.epub$") ~= nil end,
        openDocument = function(_, path)
            if path == "/books/book1.epub" then
                return {
                    getCoverPageImage = function() return make_mock_bb(300, 450) end,
                    close = function() end,
                }
            end
            return nil
        end,
    },
    ["readhistory"] = {
        hist = {
            { file = "/books/book1.epub", time = 500 },
            { file = "/books/book2.epub", time = 400 },
            { file = "/books/book4.epub", time = 300 },
            { file = "/books/book5.epub", time = 200 },
        },
        reload = function() end,
        addItem = function() end,
    },
    ["libs/libkoreader-lfs"] = mock_lfs,
    ["ui/screensaver"] = { setup = function() end },
    ["ui/renderimage"] = {
        scaleBlitBuffer = function(_, _, w, h)
            return make_mock_bb(w, h)
        end,
    },
    ["apps/reader/readerui"] = {
        showReader = function(_, path) opened_book_path = path end,
    },
}

for k, v in pairs(mods) do
    package.preload[k] = function() return v end
end

local function find_tapables(widget, list)
    list = list or {}
    if type(widget) ~= "table" then return list end
    if widget.on_tap then
        table.insert(list, widget)
    end
    for _, child in ipairs(widget) do
        find_tapables(child, list)
    end
    return list
end

local function collect_texts(widget, list)
    list = list or {}
    if type(widget) ~= "table" then return list end
    if type(widget.text) == "string" then
        table.insert(list, widget.text)
    end
    for _, child in ipairs(widget) do
        collect_texts(child, list)
    end
    return list
end

local function has_text(widget, target)
    for _, t in ipairs(collect_texts(widget)) do
        if t == target then
            return true
        end
    end
    return false
end

function M.run(plugin_root)
    package.path = plugin_root .. "/?.lua;" .. package.path

    local meta = dofile(plugin_root .. "/_meta.lua")
    assert(meta.name == "paperos", "Unexpected plugin name")

    local PaperOS = dofile(plugin_root .. "/main.lua")
    local plugin = PaperOS:new{
        ui = {
            menu = { registerToMainMenu = function() end },
            document = nil,
        },
    }

    -- 1. Verify startup shell launched and rendered HomeView cleanly without HeaderBar Controls pill
    assert(plugin.shell ~= nil, "PaperOS shell should launch on startup")
    plugin.shell:paintTo({}, 0, 0)
    assert(plugin.shell.dimen.w == 1072 and plugin.shell.dimen.h == 1448, "Shell dimensions mismatch")
    assert(not has_text(plugin.shell[1][1][1], "≡ Controls"), "HeaderBar must not contain ≡ Controls pill")

    -- Verify real cover extraction fallback (DocumentRegistry) & cover_fit = "fill"
    local Data = require("core/data")
    local cover_bb = Data:getCoverBlitBuffer("/books/book1.epub")
    assert(cover_bb ~= nil, "Cover extraction fallback via DocumentRegistry should succeed")
    plugin:setSetting("cover_fit", "fill")
    plugin.shell:rebuild()
    plugin.shell:paintTo({}, 0, 0)

    -- Verify menu registration
    local menu_items = {}
    plugin:addToMainMenu(menu_items)
    assert(menu_items.paperos_home ~= nil and menu_items.paperos_quick_controls ~= nil, "Missing menu items")

    -- 2. Verify horizontal swipe turns tabs and Library pages
    assert(plugin.shell:onShellSwipe(nil, { direction = "west", pos = { x = 500, y = 600 } }) == true, "Swipe west from Home should move to Library")
    assert(plugin.shell.active_tab == "library", "Expected active_tab == library after swipe")
    plugin.shell:paintTo({}, 0, 0)
    assert(plugin.shell.library_state.total_pages >= 2, "Expected >= 2 library pages for 8 items")

    -- Next page via swipe west inside Library
    assert(plugin.shell:onShellSwipe(nil, { direction = "west", pos = { x = 500, y = 600 } }) == true, "Library swipe west should advance page")
    assert(plugin.shell.library_state.page == 2, "Library page should be 2")
    assert(plugin.shell:onPrevPage() == true, "Library prev page should succeed")
    assert(plugin.shell.library_state.page == 1, "Library page should be 1")

    -- Switch to list mode and test all filters & sorts
    plugin.shell.library_state.view_mode = "list"
    for _, flt in ipairs({ "all", "reading", "unread", "finished" }) do
        plugin.shell.library_state.filter = flt
        plugin.shell:rebuild()
        plugin.shell:paintTo({}, 0, 0)
    end
    for _, srt in ipairs({ "recent", "title", "author", "progress" }) do
        plugin.shell.library_state.sort = srt
        plugin.shell:rebuild()
        plugin.shell:paintTo({}, 0, 0)
    end
    -- Zen Root Lock check
    local locked_scan = Data:scanLibrary("/etc", {}, plugin.settings)
    assert(locked_scan.dir == "/books", "Zen root lock failed to clamp directory")

    -- 3. Test customizable QuickControls, warmth visibility, and .koplugin actions
    local Hardware = require("core/hardware")
    local Refresh = require("core/refresh")
    local Actions = require("core/actions")
    dirty_calls = {}
    mock_has_natural_light = true
    local qc = plugin:showQuickControls()
    qc:paintTo({}, 0, 0)
    assert(has_text(qc[1], "Color Warmth"), "Color Warmth slider should appear when device supports natural light")
    local tapables = find_tapables(qc[1])
    assert(#tapables >= 20, "Expected interactive tiles + slider segments inside QuickControls")
    qc:closeDrawer()

    -- Verify Warmth slider and Auto-Warmth hide when device does NOT support warmth
    mock_has_natural_light = false
    plugin:toggleQcTile("auto_warmth")
    local qc_no_warm = plugin:showQuickControls()
    qc_no_warm:paintTo({}, 0, 0)
    assert(not has_text(qc_no_warm[1], "Color Warmth"), "Color Warmth slider must be hidden when device lacks natural light")
    assert(not has_text(qc_no_warm[1], "Auto-Warmth"), "Auto-Warmth tile must be hidden when device lacks natural light")
    qc_no_warm:closeDrawer()
    mock_has_natural_light = true
    plugin:resetQuickControls()

    -- Test hardware controls & refresh modes
    local pre_fl = Hardware:getFrontlight()
    assert(pre_fl.supported and pre_fl.pct == 50, "Frontlight readback mismatch")
    Hardware:setBrightnessPct(80)
    assert(Hardware:getFrontlight().pct == 79 or Hardware:getFrontlight().pct == 80, "Brightness set mismatch")
    Hardware:applyLightingPreset("bedtime")
    assert(Hardware:getWarmth().pct == 85, "Bedtime warmth preset mismatch")
    Hardware:toggleNightMode()
    assert(Hardware:isNightMode() == true, "Night mode toggle failed")
    assert(dirty_calls[#dirty_calls].mode == "full", "Night mode must trigger full refresh")

    -- Test customizable Nav Bar & .koplugin Dispatcher execution
    plugin:toggleNavItem("ko_stats")
    plugin:toggleNavItem("disp:newsdownloader")
    plugin:moveNavItem("ko_stats", -1)
    plugin.shell:rebuild()
    plugin.shell:paintTo({}, 0, 0)
    assert(has_text(plugin.shell[1], "Stats"), "Custom nav bar should render Stats .koplugin item")
    assert(has_text(plugin.shell[1], "News DL"), "Custom nav bar should render discovered Dispatcher plugin item")
    Actions:execute("ko_stats", { plugin = plugin, shell = plugin.shell })
    assert(executed_dispatcher_actions[#executed_dispatcher_actions] == "statistics", "ko_stats should execute via Dispatcher")
    plugin:resetNavItems()

    -- Test anti-ghost flashui governor
    Refresh.ui_transition_count = 11
    local m = Refresh:ui(plugin.shell, plugin.shell.dimen, plugin.settings)
    assert(m == "flashui", "Refresh governor should emit flashui on 12th transition")

    -- 4. Test SettingsView hiding Nav Bar, Back History Stack, and all ZenOS subviews
    assert(meta.fullname == "AeraOS", "OS fullname should be AeraOS")
    plugin.shell:switchTab("home")
    assert(has_text(plugin.shell[1], "AeraOS"), "HeaderBar should show AeraOS title")

    for _, wp in ipairs({ "none", "dots", "grid", "waves" }) do
        plugin:setSetting("wallpaper", wp)
        plugin.shell:rebuild()
        plugin.shell:paintTo({}, 0, 0)
    end
    for _, uf in ipairs({ "sans", "serif", "compact" }) do
        plugin:setSetting("ui_font", uf)
        plugin.shell:rebuild()
        plugin.shell:paintTo({}, 0, 0)
    end
    Hardware:setSleepWallpaper("random_image")
    assert(Hardware:getSleepWallpaper() == "random_image", "Sleep wallpaper setting mismatch")
    local props = Hardware:getDeviceProperties(plugin.settings)
    assert(#props >= 12 and props[1].value:match("AeraOS"), "Device properties should include AeraOS & battery drain info")

    -- Verify Settings hides bottom nav bar, shows "Done" when opened from nav bar,
    -- shows "<- Back" inside submenus, and NEVER shows Back when nav bar is visible
    plugin.shell:switchTab("home", { from_nav = true })
    plugin.shell:switchTab("library", { from_nav = true })
    plugin.shell:paintTo({}, 0, 0)
    assert(not has_text(plugin.shell[1][1][1], "<- Back"), "HeaderBar must NOT show <- Back when nav bar is visible")

    plugin.shell:switchTab("settings", { from_nav = true })
    plugin.shell:paintTo({}, 0, 0)
    assert(#plugin.shell[1][1] == 2, "Settings shell must hide bottom nav bar (header + body only)")
    assert(has_text(plugin.shell[1][1][1], "Done"), "Settings root opened from nav bar should show Done instead of <- Back")
    assert(not has_text(plugin.shell[1][1][1], "<- Back"), "Settings root opened from nav bar must NOT show <- Back")

    -- Nav bar shortcut opened directly from nav bar (Device Info) must also show Done, not <- Back
    Actions:execute("device_info", { plugin = plugin, shell = plugin.shell, from_nav = true })
    plugin.shell:paintTo({}, 0, 0)
    assert(has_text(plugin.shell[1][1][1], "Done"), "Settings subview opened from nav bar should show Done instead of <- Back")
    assert(not has_text(plugin.shell[1][1][1], "<- Back"), "Settings subview opened from nav bar must NOT show <- Back")

    -- Exit via Done returns to Library
    plugin.shell:exitSettings()
    assert(plugin.shell.active_tab == "library", "Done should return to return_tab (library)")

    -- Opening Settings root then drilling into subviews shows <- Back inside subviews
    plugin.shell:switchTab("settings", { from_nav = true })
    plugin.shell.settings_hub_page = 2
    plugin.shell:rebuild()
    plugin.shell:paintTo({}, 0, 0)
    plugin.shell.settings_hub_page = 1
    for _, sv in ipairs({ "home_cfg", "library_cfg", "opds", "appearance", "focus_cfg", "bluetooth_cfg", "gestures_cfg", "backup_cfg", "device", "koreader", "nav", "qc" }) do
        plugin.shell:openSettingsSubview(sv)
        plugin.shell:paintTo({}, 0, 0)
        assert(#plugin.shell[1][1] == 2, "Settings subview must hide bottom nav bar")
        assert(has_text(plugin.shell[1][1][1], "<- Back"), "Settings submenu opened from inside Settings must show <- Back")
    end
    assert(plugin.shell:goBack() == true, "goBack from subview should succeed")
    assert(plugin.shell.settings_subview == "nav", "goBack should restore previous subview")
    while plugin.shell:goBack() do end
    assert(plugin.shell.active_tab == "settings" and plugin.shell.settings_subview == nil, "Unwinding submenu history returns to Settings root")
    plugin.shell:exitSettings()
    assert(plugin.shell.active_tab == "library", "exitSettings returns cleanly from Settings root")
    plugin:setSetting("daily_goal_mins", 45)
    assert(plugin.settings.daily_goal_mins == 45, "Setting update failed")

    -- Test BookMenu (Favorite, TBR, Status) & Home presets / strip sources / grid density
    Data:toggleFavorite("/books/book1.epub", plugin.settings)
    Data:toggleTBR("/books/book2.epub", plugin.settings)
    Data:setBookStatus("/books/book2.epub", "reading", 0.42)
    assert(Data:isFavorite("/books/book1.epub", plugin.settings) == true, "Favorite toggle failed")
    assert(Data:isTBR("/books/book2.epub", plugin.settings) == true, "TBR toggle failed")

    local bm = plugin:showBookMenu(Data:getBookMetadata("/books/book1.epub"))
    assert(bm ~= nil, "BookMenu should open when not locked down")
    bm:paintTo({}, 0, 0)
    bm:closeMenu()

    for _, hp in ipairs({ "balanced", "minimal", "focus", "editorial" }) do
        plugin:setSetting("home_preset", hp)
        plugin.shell:switchTab("home")
        plugin.shell:paintTo({}, 0, 0)
    end
    plugin:setSetting("home_preset", "balanced")
    plugin:setSetting("strip_source", "favorites")
    plugin.shell:rebuild()
    plugin.shell:paintTo({}, 0, 0)

    plugin.shell:switchTab("library")
    for _, gp in ipairs({ "2x2", "3x2", "3x3" }) do
        plugin:setSetting("grid_preset", gp)
        plugin.shell:rebuild()
        plugin.shell:paintTo({}, 0, 0)
    end
    plugin.shell.library_state.filter = "favorites"
    plugin.shell:rebuild()
    plugin.shell:paintTo({}, 0, 0)
    plugin.shell.library_state.filter = "all"

    -- Test Bluetooth, Incognito, Lockdown, and Lighting Schedules
    Actions:execute("bluetooth", { plugin = plugin, shell = plugin.shell })
    assert(Hardware:isBluetoothOn() == true, "Bluetooth toggle failed")
    Actions:execute("incognito", { plugin = plugin, shell = plugin.shell })
    assert(plugin.settings.incognito_mode == true, "Incognito toggle failed")
    plugin:setSetting("lighting_schedule", "night_sync")
    Hardware:applyLightingSchedule("night_sync")

    -- 5. Test ReaderOverlay Page Browser tabs, Bookmarks, and returnFromReader to Library subfolder
    plugin.shell:enterLibraryFolder("/books/scifi")
    plugin:openBook("/books/scifi/book8.epub")
    assert(opened_book_path == "/books/scifi/book8.epub", "openBook did not launch ReaderUI")
    assert(plugin.shell == nil, "AeraOS shell should close when opening a book")
    plugin:returnFromReader()
    assert(plugin.shell ~= nil and plugin.shell.active_tab == "library", "returnFromReader should restore Library tab")
    assert(plugin.shell.library_state.current_dir == "/books/scifi", "returnFromReader should restore exact subfolder")
    plugin:closeHome()

    local reader_plugin = PaperOS:new{
        ui = {
            menu = { registerToMainMenu = function() end },
            document = {
                file = "/books/book1.epub",
                getPageCount = function() return 400 end,
                getProps = function() return { title = "Dune", authors = "Frank Herbert" } end,
                getToc = function() return { { title = "Book I: Dune", page = 1 }, { title = "Book II: Muad'Dib", page = 180 } } end,
            },
            getCurrentPage = function() return 160 end,
        },
    }
    local overlay = reader_plugin:showReaderOverlay()
    overlay:paintTo({}, 0, 0)
    assert(not has_text(overlay[1], "Controls"), "ReaderOverlay must NOT show Controls button inside book")
    assert(has_text(overlay[1], "<- Back"), "ReaderOverlay should show <- Back button")
    assert(has_text(overlay[1], "TOC"), "ReaderOverlay should include Page Browser TOC tab")
    overlay:toggleBookmark("/books/book1.epub", 160)
    for _, htab in ipairs({ "tune", "toc", "marks", "info", "endbook", "browse" }) do
        overlay.hud_tab = htab
        overlay:buildUI()
        overlay:paintTo({}, 0, 0)
    end
    local ov_taps = find_tapables(overlay[1])
    assert(#ov_taps >= 12, "ReaderOverlay should have interactive scrubber & font controls")
    overlay:closeOverlay()

    -- 6. Verify Keyboard Search, OPDS, Power Timers, Sleep Verification, Bluetooth Suite & Backup/Restore
    local test_plugin = PaperOS:new{ ui = { menu = { registerToMainMenu = function() end } } }
    local kb = test_plugin:showKeyboardSearch("Title 2", function() end)
    kb:paintTo({}, 0, 0)
    assert(has_text(kb[1], "Search Library"), "KeyboardModal should render Search Library header")
    kb:closeModal()

    local search_res = Data:searchLibraryRecursive("/books", "Book Title 8", test_plugin.settings)
    assert(#search_res.items >= 1, "Recursive search should find nested subfolder book")

    local dl_ok, dl_path = Data:downloadOpdsEntry(Data:getOpdsEntries("standard")[1], test_plugin.settings)
    assert(dl_ok and dl_path:match("Downloads/Frankenstein%.epub$"), "OPDS download should target Library/Downloads")

    local ss_ver = Hardware:verifyScreensaver()
    assert(ss_ver.ok and ss_ver.koreader_module, "KOReader screensaver verification should succeed")
    assert(test_plugin:onSuspend() == false and test_plugin.shell:onSuspend() == false, "Suspend must pass through to KOReader Screensaver")

    Hardware:setPowerTimer(test_plugin.settings, "wifi", 2)
    Hardware:setPowerTimer(test_plugin.settings, "sleep", 5)
    mock_wifi_on = true
    local triggered = Hardware:checkPowerTimers(test_plugin.settings, 600)
    assert(#triggered >= 2 and mock_wifi_on == false, "Power timers must turn off Wi-Fi and trigger sleep when idle exceeds thresholds")

    local devs = Hardware:getBluetoothDevices(test_plugin.settings)
    assert(#devs >= 2, "Bluetooth device list should be populated")
    Hardware:toggleBluetoothDevice(test_plugin.settings, "audio")
    assert(Hardware:speakText("Testing audio") == true, "VoiceOver/BT Audio speakText should succeed")

    test_plugin:setSetting("daily_goal_mins", 60)
    assert(Data:exportBackup(test_plugin) == true, "Export backup must succeed")
    test_plugin:setSetting("daily_goal_mins", 15)
    assert(Data:importBackup(test_plugin) == true and test_plugin.settings.daily_goal_mins == 60, "Import backup must restore exported settings")
    test_plugin:closeHome()

    -- Verify Settings hub shows Return to Kindle UI (and not Open Classic KOReader) and exits to stock UI
    local exit_plugin = PaperOS:new{ ui = { menu = { registerToMainMenu = function() end } } }
    exit_plugin.shell:switchTab("settings", { from_nav = true })
    exit_plugin.shell:paintTo({}, 0, 0)
    assert(has_text(exit_plugin.shell[1], "Return to Kindle UI"), "Settings must show Return to Kindle UI button")
    assert(not has_text(exit_plugin.shell[1], "Open Classic KOReader"), "Settings must NOT show Open Classic KOReader button")
    quit_called = false
    sent_events = {}
    Actions:execute("return_kindle", { plugin = exit_plugin, shell = exit_plugin.shell })
    assert(quit_called == true, "return_kindle / exitToStockUI must invoke UIManager:quit()")
    assert(#sent_events > 0 and sent_events[#sent_events].name == "Exit", "exitToStockUI must broadcast Exit event")

    -- 7. Test Live .koplugin Discovery (Storefront + submenu plugin) & Pinning
    local storefront_opened = false
    local wallabag_auto_sync = false
    local wallabag_sync_ran = false
    local mock_storefront = {
        name = "storefront",
        addToMainMenu = function(_, menu_items)
            menu_items.storefront = {
                text = "Storefront",
                sorting_hint = "more_tools",
                callback = function()
                    storefront_opened = true
                end,
            }
        end,
    }
    local mock_wallabag = {
        name = "wallabag",
        addToMainMenu = function(_, menu_items)
            menu_items.wallabag = {
                text = "Wallabag",
                sorting_hint = "more_tools",
                sub_item_table_func = function()
                    return {
                        {
                            text = "Auto Sync on Wi-Fi",
                            checked_func = function() return wallabag_auto_sync end,
                            callback = function() wallabag_auto_sync = not wallabag_auto_sync end,
                        },
                        {
                            text = "Account & Server",
                            sub_item_table = {
                                {
                                    text = "Sync Articles Now",
                                    callback = function() wallabag_sync_ran = true end,
                                },
                            },
                        },
                    }
                end,
            }
        end,
    }
    local plugin_host = PaperOS:new{
        ui = {
            menu = {
                registerToMainMenu = function() end,
                registered_widgets = { mock_storefront, mock_wallabag },
                menu_items = {},
            },
        },
    }
    local discovered = Actions:discoverInstalledPlugins(plugin_host, true)
    assert(#discovered >= 2, "Should discover Storefront and Wallabag .koplugin entries")
    local nav_cat = Actions:getCatalog("nav", nil, plugin_host)
    local has_sf_in_cat = false
    for _, item in ipairs(nav_cat) do
        if item.id == "ko_menu:storefront" then has_sf_in_cat = true end
    end
    assert(has_sf_in_cat, "Discovered Storefront .koplugin must appear in Nav Bar / Quick Controls customizer catalog")

    plugin_host.shell:switchTab("settings", { from_nav = true })
    plugin_host.shell:paintTo({}, 0, 0)
    assert(has_text(plugin_host.shell[1], "Installed Plugins (.koplugin)"), "Settings Hub should list Installed Plugins (.koplugin)")
    plugin_host.shell:openSettingsSubview("plugins")
    plugin_host.shell:paintTo({}, 0, 0)
    assert(has_text(plugin_host.shell[1], "Storefront"), "Installed Plugins subview must render Storefront")
    assert(has_text(plugin_host.shell[1], "Wallabag"), "Installed Plugins subview must render Wallabag")

    Actions:execute("ko_menu:storefront", { plugin = plugin_host, shell = plugin_host.shell })
    assert(storefront_opened == true, "Executing ko_menu:storefront should run Storefront callback")

    Actions:execute("ko_menu:wallabag", { plugin = plugin_host, shell = plugin_host.shell })
    plugin_host.shell:paintTo({}, 0, 0)
    assert(plugin_host.shell.settings_subview == "plugin_detail", "Submenu plugin should open AeraOS plugin_detail view")
    assert(has_text(plugin_host.shell[1], "Auto Sync on Wi-Fi"), "plugin_detail should show dynamic submenu items")
    assert(has_text(plugin_host.shell[1][1][1], "<- Back"), "plugin_detail opened from Plugins should show <- Back")

    local resolved_wb = Actions:resolveMenuItems(plugin_host.shell.plugin_detail_node)
    resolved_wb[1].callback()
    assert(wallabag_auto_sync == true, "Plugin submenu toggle callback should work")
    plugin_host.shell:openPluginDetail(resolved_wb[2])
    plugin_host.shell:paintTo({}, 0, 0)
    assert(has_text(plugin_host.shell[1], "Sync Articles Now"), "Nested plugin submenu should render cleanly")
    local nested_items = Actions:resolveMenuItems(plugin_host.shell.plugin_detail_node)
    nested_items[1].callback()
    assert(wallabag_sync_ran == true, "Nested plugin leaf callback should execute")
    assert(plugin_host.shell:goBack() == true, "goBack from nested plugin submenu should return to parent plugin menu")
    assert(plugin_host.shell:goBack() == true and plugin_host.shell.settings_subview == "plugins", "goBack from plugin menu should return to Installed Plugins")

    -- Pin Storefront directly to Bottom Nav Bar and execute from Home
    plugin_host:toggleNavItem("ko_menu:storefront")
    plugin_host.shell:exitSettings()
    plugin_host.shell:paintTo({}, 0, 0)
    assert(has_text(plugin_host.shell[1], "Storefront"), "Pinned Storefront .koplugin should appear in Bottom Nav Bar")
    plugin_host:closeHome()

    -- 8. Test Screen Rotation triggers SetRotationMode/ScreenResize, resizes widgets, and forces Full Refresh
    local rot_plugin = PaperOS:new{ ui = { menu = { registerToMainMenu = function() end } } }
    local rot_qc = rot_plugin:showQuickControls()
    dirty_calls = {}
    sent_events = {}
    local _, rot_mode = Actions:execute("rotation", { plugin = rot_plugin, shell = rot_plugin.shell })
    assert(rot_mode == "full", "Rotation action must return 'full' refresh mode")
    assert(Hardware:isLandscape() == true, "Rotation toggle should switch Screen into Landscape")
    assert(rot_plugin.shell.dimen.w == 1448 and rot_plugin.shell.dimen.h == 1072, "Shell dimen must resize immediately on rotation")
    local saw_full_all = false
    for _, dc in ipairs(dirty_calls) do
        if dc.mode == "full" and dc.widget == "all" then
            saw_full_all = true
        end
    end
    assert(saw_full_all == true, "Rotation must emit UIManager:setDirty('all', 'full') to refresh screen")
    local saw_set_rot = false
    for _, ev in ipairs(sent_events) do
        if ev.name == "SetRotationMode" then saw_set_rot = true end
    end
    assert(saw_set_rot == true, "Rotation must broadcast SetRotationMode event")
    assert(rot_qc:onScreenResize() == false and rot_qc.dimen.w == 1448, "QuickControls:onScreenResize should rebuild drawer at rotated width")
    rot_qc:paintTo({}, 0, 0)
    assert(rot_qc.drawer_frame.dimen ~= nil and rot_qc.drawer_frame.dimen.w == 1448, "QuickControls drawer must paint full rotated width")
    rot_qc:closeDrawer()
    -- Toggle back to portrait cleanly
    Actions:execute("rotation", { plugin = rot_plugin, shell = rot_plugin.shell })
    assert(Hardware:isLandscape() == false and rot_plugin.shell.dimen.w == 1072, "Second rotation should restore portrait")
    rot_plugin:closeHome()

    -- 9. Test 200MB RAM Optimizations & Crash-Safe Settings Hub
    Data:clearCache()
    local thumb = Data:getCoverBlitBuffer("/books/book1.epub", 90, 130, "fit")
    assert(thumb ~= nil and thumb:getWidth() <= 90 and thumb:getHeight() <= 135, "Cover cache must store downscaled thumbnail BlitBuffer")
    Data:clearCache()
    assert(thumb._freed == true, "Data:clearCache must free owned BlitBuffers to prevent C heap leak")

    local Components = require("ui/components")
    local wp = Components.WallpaperLayer("dots", 600, 800)
    assert(#wp == 0, "WallpaperLayer must use single zero-allocation canvas widget")
    local mock_screen_bb = make_mock_bb(600, 800)
    wp:paintTo(mock_screen_bb, 0, 0)
    assert(mock_screen_bb._rects > 0, "WallpaperCanvas must draw pattern via bb:paintRect")

    -- Verify Settings Hub clears cover cache & opens safely without eager addToMainMenu scan
    local eager_called = false
    local mem_plugin = PaperOS:new{
        ui = {
            menu = {
                registerToMainMenu = function() end,
                registered_widgets = {
                    { name = "dangerous_dummy", addToMainMenu = function() eager_called = true end },
                },
            },
        },
    }
    Actions._discovered_plugins = nil
    Actions._last_ui = nil
    Data:getCoverBlitBuffer("/books/book2.epub", 90, 130, "fit")
    mem_plugin.shell:switchTab("settings", { from_nav = true })
    mem_plugin.shell:paintTo(mock_screen_bb, 0, 0)
    assert(eager_called == false, "Opening Settings Hub must NOT eagerly invoke plugin addToMainMenu")
    assert(#Data._cover_order == 0, "Switching to Settings must clear cover BlitBuffer cache")
    local dprops = Hardware:getDeviceProperties(mem_plugin.settings)
    local has_mem_row = false
    for _, r in ipairs(dprops) do
        if r.label == "Memory (Lua)" then has_mem_row = true end
    end
    assert(has_mem_row == true, "Device Properties must report Lua RAM telemetry")
    mem_plugin:closeHome()

    -- 10. Test Landscape Layout Polish (1448x1072) across all screens & modals
    local LibraryView = require("ui/library_view")
    local KeyboardModal = require("ui/keyboard_modal")
    local ReaderOverlay = require("ui/reader_overlay")
    local ls_plugin = PaperOS:new{ ui = { menu = { registerToMainMenu = function() end } } }
    Actions:execute("rotation", { plugin = ls_plugin, shell = ls_plugin.shell })
    assert(Hardware:isLandscape() == true, "Test 10 requires Landscape screen (1448x1072)")
    local ls_bb = make_mock_bb(1448, 1072)

    -- 10a. Home 2-column landscape layout builds & paints cleanly
    ls_plugin.shell:switchTab("home", { from_nav = true })
    ls_plugin.shell:paintTo(ls_bb, 0, 0)
    assert(ls_plugin.shell.dimen.w == 1448 and ls_plugin.shell.dimen.h == 1072, "Landscape shell dimensions must match 1448x1072")

    -- 10b. Library landscape grid dimensions (3x2 -> 4x2=8, 3x3 -> 5x2=10) & build
    local cols_32, rows_32, per_32 = LibraryView.resolve_grid_dims({ grid_preset = "3x2" }, true)
    assert(cols_32 == 4 and rows_32 == 2 and per_32 == 8, "Landscape 3x2 preset should adapt to 4x2 (8 items)")
    local cols_33, rows_33, per_33 = LibraryView.resolve_grid_dims({ grid_preset = "3x3" }, true)
    assert(cols_33 == 5 and rows_33 == 2 and per_33 == 10, "Landscape 3x3 preset should adapt to 5x2 (10 items)")
    ls_plugin.shell:switchTab("library", { from_nav = true })
    ls_plugin.shell:paintTo(ls_bb, 0, 0)

    -- 10c. Settings Hub (2-col) and Device Properties (2-col + v1.2.4) in landscape
    ls_plugin.shell:switchTab("settings", { from_nav = true })
    ls_plugin.shell:paintTo(ls_bb, 0, 0)
    ls_plugin.shell:openSettingsSubview("device")
    ls_plugin.shell:paintTo(ls_bb, 0, 0)
    local dprops_ls = Hardware:getDeviceProperties(ls_plugin.settings)
    assert(dprops_ls[1].value == "AeraOS v2.1.0", "OS Shell property must reflect v2.1.0")
    assert(dprops_ls[2].value == "Zen UI Core", "Backend Engine property must reflect Zen UI Core")

    -- 10d. QuickControls 2-pane landscape layout
    local ls_qc = ls_plugin:showQuickControls()
    ls_qc:paintTo(ls_bb, 0, 0)
    assert(ls_qc.drawer_frame.dimen.w == 1448, "Landscape QuickControls drawer must span 1448px cleanly")
    ls_qc:closeDrawer()

    -- 10e. KeyboardModal compact landscape panel
    local kb = KeyboardModal:new{
        title = "Search Library",
        initial_text = "dune",
        on_submit = function() end,
        on_cancel = function() end,
    }
    kb:paintTo(ls_bb, 0, 0)
    assert(kb.dimen.w == 1448 and kb.dimen.h == 1072, "Landscape KeyboardModal must span 1448x1072")
    kb:closeModal()

    -- 10f. ReaderOverlay HUD in landscape
    local ro = ReaderOverlay:new{
        plugin = ls_plugin,
        hud_tab = "browse",
    }
    ro:paintTo(ls_bb, 0, 0)
    assert(ro.dimen.w == 1448 and ro.dimen.h == 1072, "Landscape ReaderOverlay must span 1448x1072")
    ro:closeOverlay()

    -- Restore portrait cleanly
    Actions:execute("rotation", { plugin = ls_plugin, shell = ls_plugin.shell })
    assert(Hardware:isLandscape() == false, "Landscape test must restore portrait cleanly")
    ls_plugin:closeHome()

    -- 11. Test Full-Screen Refresh on every menu open, close, and change
    local function assert_last_dirty_full(label)
        local last = dirty_calls[#dirty_calls]
        assert(last ~= nil and last.mode == "full" and last.widget == "all",
            label .. " must trigger full screen refresh ('all', 'full'), got " .. tostring(last and last.mode))
    end

    dirty_calls = {}
    local rf_plugin = PaperOS:new{ ui = { menu = { registerToMainMenu = function() end } } }
    rf_plugin:showHome("home")
    assert_last_dirty_full("Opening AeraOS Home")

    dirty_calls = {}
    rf_plugin.shell:switchTab("library", { from_nav = true })
    assert_last_dirty_full("Switching to Library tab")

    dirty_calls = {}
    rf_plugin.shell:switchTab("settings", { from_nav = true })
    assert_last_dirty_full("Opening Settings menu")

    dirty_calls = {}
    rf_plugin.shell:openSettingsSubview("appearance")
    assert_last_dirty_full("Opening Settings subview")

    dirty_calls = {}
    rf_plugin.shell:goBack()
    assert_last_dirty_full("Stepping back between menus")

    dirty_calls = {}
    rf_plugin.shell:exitSettings()
    assert_last_dirty_full("Exiting Settings menu")

    dirty_calls = {}
    local rf_qc = rf_plugin:showQuickControls()
    assert_last_dirty_full("Opening Quick Controls menu")
    dirty_calls = {}
    rf_qc:closeDrawer()
    assert_last_dirty_full("Closing Quick Controls menu")

    dirty_calls = {}
    local rf_bm = rf_plugin:showBookMenu({ title = "Test Book", author = "Author", path = "/books/book1.epub", pct = 20 })
    assert_last_dirty_full("Opening Book Menu")
    dirty_calls = {}
    rf_bm:closeMenu()
    assert_last_dirty_full("Closing Book Menu")

    dirty_calls = {}
    local rf_kb = rf_plugin:showKeyboardSearch("", function() end)
    assert_last_dirty_full("Opening Keyboard Modal")
    dirty_calls = {}
    rf_kb:closeModal()
    assert_last_dirty_full("Closing Keyboard Modal")

    dirty_calls = {}
    local rf_ro = rf_plugin:showReaderOverlay()
    assert_last_dirty_full("Opening Reader Overlay HUD")
    dirty_calls = {}
    rf_ro:closeOverlay()
    assert_last_dirty_full("Closing Reader Overlay HUD")

    dirty_calls = {}
    rf_plugin:closeHome()
    assert_last_dirty_full("Closing AeraOS Home shell")

    -- 12. Test Zen UI Backend Integration with Custom AeraOS Frontend
    assert(meta.version == "2.1.0", "Plugin _meta.lua version must be 2.1.0")
    assert(pcall(require, "common/ui/zen_button") == false, "Zen UI frontend widget zen_button must not exist")
    assert(pcall(require, "modules/filebrowser/patches/navbar") == false, "Zen UI frontend navbar patch must not exist")
    assert(pcall(require, "modules/menu/patches/quick_settings") == false, "Zen UI frontend quick_settings patch must not exist")
    assert(pcall(require, "modules/settings/zen_settings") == false, "Zen UI frontend zen_settings must not exist")

    local zen_test_plugin = PaperOS:new{ ui = { menu = { registerToMainMenu = function() end } } }
    zen_test_plugin:setSetting("incognito_mode", true)
    assert(zen_test_plugin.config and zen_test_plugin.config.features and zen_test_plugin.config.features.incognito_mode == true,
        "ConfigManager must sync incognito_mode to plugin.config")
    zen_test_plugin:setSetting("zen_lock_root", false)
    assert(zen_test_plugin.config.browser_hide_up_folder.lock_home_folder == "off",
        "ConfigManager must sync zen_lock_root to lock_home_folder")

    local BookStatus = require("common/book_status")
    local bs4 = BookStatus.getFileStatusData("/books/book4.epub")
    assert(bs4 and bs4.effective_status == "complete", "BookStatus must report book4.epub as complete")
    local LibraryDB = require("common/db_library")
    LibraryDB.invalidateCache()
    local counts = LibraryDB.getBookCounts(false)
    assert(counts and (counts.finished or 0) >= 1, "LibraryDB must count finished books from ReadHistory sidecars")
    local rstats = Data:getReadingStats(30)
    assert(rstats and rstats.finished_count >= 1, "Data:getReadingStats must reflect LibraryDB finished_count")

    local TBRIndex = require("common/tbr_index")
    local tbr_before = Data:isTBR("/books/book3.epub", zen_test_plugin.settings)
    local tbr_after = Data:toggleTBR("/books/book3.epub", zen_test_plugin.settings)
    assert(tbr_after == (not tbr_before), "toggleTBR must flip TBR state")
    assert(TBRIndex.isExplicit("/books/book3.epub") == tbr_after, "TBRIndex.isExplicit must stay synced with Data:toggleTBR")

    local q_text, q_idx, q_total = Data:getQuote(50)
    assert(q_text ~= nil and q_idx == 50 and q_total >= 590, "Data:getQuote must serve from 590+ Zen UI quotes corpus (got " .. tostring(q_total) .. ")")

    Data:clearCache()
    local mp_thumb = Data:getCoverBlitBuffer("/books/book1.epub", 90, 130, "fit")
    assert(mp_thumb ~= nil, "Expected cover thumbnail before MemoryPolicy.releaseForReader")
    local MemoryPolicy = require("common/memory_policy")
    MemoryPolicy.releaseForReader()
    assert(#Data._cover_order == 0 and mp_thumb._freed == true, "MemoryPolicy.releaseForReader must clear and free Data cover cache")

    local BatteryStats = require("common/battery_stats")
    local WifiState = require("common/wifi_state")
    local Bluetooth = require("modules/menu/bluetooth/bluetooth")
    pcall(BatteryStats.snapshot, true, true)
    pcall(WifiState.get)
    assert(type(Hardware:getBatteryStats().drain) == "string", "Hardware:getBatteryStats must run cleanly with BatteryStats")
    assert(type(Hardware:isWifiOn()) == "boolean", "Hardware:isWifiOn must run cleanly with WifiState")
    assert(type(Bluetooth.isAvailable) == "function", "Zen UI Bluetooth module must expose isAvailable")

    local MenuHost = require("modules/menu/app_launcher/menu_host")
    local opened_host = MenuHost.show({
        title = "Storefront Submenu",
        item_table = {
            { text = "Refresh Catalog", callback = function() end },
        },
    })
    assert(opened_host == true, "MenuHost.show must succeed inside AeraOS")
    zen_test_plugin.shell:paintTo({}, 0, 0)
    assert(zen_test_plugin.shell.settings_subview == "plugin_detail", "MenuHost.show must open AeraOS plugin_detail view")
    assert(has_text(zen_test_plugin.shell[1], "Refresh Catalog"), "plugin_detail must render MenuHost item_table")
    zen_test_plugin:closeHome()

    print("ALL LUA INTEGRATION TESTS PASSED")
end

return M
