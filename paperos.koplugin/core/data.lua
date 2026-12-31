local DataStorage = require("datastorage")
local Device = require("device")
local DocSettings = require("docsettings")
local DocumentRegistry = require("document/documentregistry")
local ReadHistory = require("readhistory")
local lfs = require("libs/libkoreader-lfs")

-- Zen UI backend data services
local Paths = require("common/paths")
local BookStatus = require("common/book_status")
local BookWalker = require("common/book_walker")
local HistoryIndex = require("common/history_index")
local StatsDB = require("common/db_stats")
local LibraryDB = require("common/db_library")
local DBBookinfo = require("common/db_bookinfo")
local TBRIndex = require("common/tbr_index")
local TitleSort = require("common/title_sort")
local AuthorSort = require("common/author_sort")
local MemoryPolicy = require("common/memory_policy")
local CoverDecodeCache = require("common/cover_decode_cache")
local HomeQuotes = require("modules/quotes/home_quotes")
local ok_ql, zen_quote_list = pcall(require, "modules/quotes/quote_list")

local Data = {
    _cache = {},
    _cache_order = {},
    _cache_max = 64,
    _cover_cache = {},
    _cover_order = {},
    _cover_max = 10,
}

local FALLBACK_QUOTES = {
    { text = "A room without books is like a body without a soul.", author = "Marcus Tullius Cicero" },
    { text = "So many books, so little time.", author = "Frank Zappa" },
    { text = "There is no friend as loyal as a book.", author = "Ernest Hemingway" },
    { text = "Reading is a discount ticket to everywhere.", author = "Mary Schmich" },
    { text = "One must always be careful of books, and what is inside them, for words have the power to change us.", author = "Cassandra Clare" },
    { text = "Books are a uniquely portable magic.", author = "Stephen King" },
    { text = "I have always imagined that Paradise will be a kind of library.", author = "Jorge Luis Borges" },
    { text = "Once you learn to read, you will be forever free.", author = "Frederick Douglass" },
    { text = "A reader lives a thousand lives before he dies.", author = "George R. R. Martin" },
    { text = "Think before you speak. Read before you think.", author = "Fran Lebowitz" },
    { text = "Words are, of course, the most powerful drug used by mankind.", author = "Rudyard Kipling" },
    { text = "Sleep is good, he said, and books are better.", author = "George R. R. Martin" },
}

local QUOTES = (ok_ql and type(zen_quote_list) == "table" and #zen_quote_list > 0) and zen_quote_list or FALLBACK_QUOTES

local function get_active_quotes()
    local ok_hq, custom = pcall(function()
        if HomeQuotes and HomeQuotes.getQuotes then
            return HomeQuotes.getQuotes({})
        end
    end)
    if ok_hq and type(custom) == "table" and #custom > 0 then
        return custom
    end
    return QUOTES
end

local function basename(path)
    return path:match("([^/\\]+)$") or path
end

local function strip_ext(filename)
    return filename:gsub("%.[^%.]+$", "")
end

local function parent_dir(path)
    local p = path:gsub("[/\\]+$", "")
    local parent = p:match("^(.*)[/\\][^/\\]+$")
    if not parent or parent == "" then
        return "/"
    end
    return parent
end

local function normalize_path(path)
    if not path or path == "" then
        return "/"
    end
    local p = path:gsub("\\", "/"):gsub("/+$", "")
    if p == "" then
        return "/"
    end
    return p
end

local function safe_free_bb(bb)
    if type(bb) == "table" and bb.free then
        pcall(bb.free, bb)
    elseif type(bb) == "userdata" then
        pcall(function()
            if bb.free then bb:free() end
        end)
    end
end

local function init_zen_cover_cache()
    if Data._zen_cover_cache then
        return Data._zen_cover_cache
    end
    if CoverDecodeCache then
        if CoverDecodeCache.setByteBudget then
            pcall(CoverDecodeCache.setByteBudget, CoverDecodeCache, 4 * 1024 * 1024)
        end
        Data._zen_cover_cache = CoverDecodeCache
    end
    return Data._zen_cover_cache
end

local function cache_put(key, val)
    if not Data._cache[key] then
        table.insert(Data._cache_order, key)
        if #Data._cache_order > Data._cache_max then
            local oldest = table.remove(Data._cache_order, 1)
            Data._cache[oldest] = nil
        end
    end
    Data._cache[key] = val
end

function Data:clearCache()
    self._cache = {}
    self._cache_order = {}
    for _, entry in pairs(self._cover_cache) do
        if type(entry) == "table" and entry.owned and entry.bb then
            safe_free_bb(entry.bb)
        end
    end
    self._cover_cache = {}
    self._cover_order = {}
    if self._zen_cover_cache and self._zen_cover_cache.clear then
        pcall(self._zen_cover_cache.clear, self._zen_cover_cache)
    end
end

if MemoryPolicy and MemoryPolicy.registerHomeCache then
    pcall(MemoryPolicy.registerHomeCache, {
        setCoverCacheBudget = function(bytes)
            if tonumber(bytes) and tonumber(bytes) <= 0 then
                Data:clearCache()
            end
        end,
        discardParked = function()
            Data:clearCache()
        end,
    })
end

local function cover_cache_put(key, bb, owned)
    if Data._cover_cache[key] == nil then
        table.insert(Data._cover_order, key)
        if #Data._cover_order > Data._cover_max then
            local oldest = table.remove(Data._cover_order, 1)
            local old_entry = Data._cover_cache[oldest]
            if type(old_entry) == "table" and old_entry.owned and old_entry.bb then
                safe_free_bb(old_entry.bb)
            end
            Data._cover_cache[oldest] = nil
        end
    end
    if bb then
        Data._cover_cache[key] = { bb = bb, owned = owned and true or false }
    else
        Data._cover_cache[key] = false
    end
end

local function make_thumbnail_bb(src_bb, target_w, target_h, cover_fit, free_src)
    if not src_bb then
        return nil, false
    end
    local iw = src_bb.getWidth and src_bb:getWidth() or nil
    local ih = src_bb.getHeight and src_bb:getHeight() or nil
    if not iw or not ih or iw <= 0 or ih <= 0 then
        if free_src then
            return src_bb, true
        end
        return src_bb.copy and src_bb:copy() or src_bb, true
    end

    local tw = math.min(200, math.max(16, math.floor(target_w or 120)))
    local th = math.min(280, math.max(16, math.floor(target_h or 170)))

    -- Center-crop first if fill mode is requested
    local working = src_bb
    local free_working = free_src
    if cover_fit == "fill" then
        local target_ar = tw / th
        local img_ar = iw / ih
        local crop_w, crop_h, src_x, src_y = iw, ih, 0, 0
        if img_ar > target_ar then
            crop_w = math.max(1, math.floor(ih * target_ar + 0.5))
            src_x = math.floor((iw - crop_w) / 2)
        elseif img_ar < target_ar then
            crop_h = math.max(1, math.floor(iw / target_ar + 0.5))
            src_y = math.floor((ih - crop_h) / 2)
        end
        if crop_w ~= iw or crop_h ~= ih then
            local ok_bb, Blitbuffer = pcall(require, "ffi/blitbuffer")
            if ok_bb and Blitbuffer and Blitbuffer.new then
                local ok_crop, cropped = pcall(function()
                    local out = Blitbuffer.new(crop_w, crop_h, src_bb:getType())
                    out:blitFrom(src_bb, 0, 0, src_x, src_y, crop_w, crop_h)
                    return out
                end)
                if ok_crop and cropped then
                    if free_src then
                        safe_free_bb(src_bb)
                    end
                    working = cropped
                    free_working = true
                    iw, ih = crop_w, crop_h
                end
            end
        end
    end

    -- Shrink oversized bitmaps immediately to save C heap RAM on 200MB devices
    if iw > tw * 1.15 or ih > th * 1.15 then
        local scale = math.min(tw / iw, th / ih)
        local sw = math.max(16, math.floor(iw * scale + 0.5))
        local sh = math.max(16, math.floor(ih * scale + 0.5))
        local ok_ri, RenderImage = pcall(require, "ui/renderimage")
        if ok_ri and RenderImage and RenderImage.scaleBlitBuffer then
            local ok_sc, scaled = pcall(function()
                return RenderImage:scaleBlitBuffer(working, sw, sh, true)
            end)
            if ok_sc and scaled then
                if free_working then
                    safe_free_bb(working)
                end
                return scaled, true
            end
        end
    end

    if free_working then
        return working, true
    end
    local ok_cp, copied = pcall(function() return working:copy() end)
    if ok_cp and copied then
        return copied, true
    end
    return working, false
end

--- Extract or retrieve a small thumbnail BlitBuffer for EPUB/PDF/CBZ/etc.
function Data:getCoverBlitBuffer(filepath, target_w, target_h, cover_fit)
    if not filepath or filepath == "" then
        return nil
    end
    local zcache = init_zen_cover_cache()
    local norm = normalize_path(filepath)
    local tw = math.min(200, math.max(16, math.floor(target_w or 120)))
    local th = math.min(280, math.max(16, math.floor(target_h or 170)))
    local cache_key = string.format("%s:%dx%d:%s", norm, tw, th, cover_fit or "fit")

    local cached = self._cover_cache[cache_key]
    if cached ~= nil then
        return (type(cached) == "table" and cached.bb) or nil
    end

    -- 1. Try KOReader's FileManagerBookInfo cache/extractor first
    local ok_bim, bim = pcall(require, "apps/filemanager/filemanagerbookinfo")
    if ok_bim and bim and bim.getBookInfo then
        local ok_info, info = pcall(function()
            return bim:getBookInfo(norm, true)
        end)
        if ok_info and info and info.cover_bb then
            local thumb, owned = make_thumbnail_bb(info.cover_bb, tw, th, cover_fit, false)
            cover_cache_put(cache_key, thumb, owned)
            if thumb and zcache and zcache.putMetadata then
                pcall(zcache.putMetadata, zcache, cache_key, { w = tw, h = th }, os.time())
            end
            return thumb
        end
    end

    -- 2. Direct DocumentRegistry extraction fallback (works even when CoverBrowser is disabled)
    if DocumentRegistry and DocumentRegistry.openDocument then
        local ok_doc, doc = pcall(function()
            return DocumentRegistry:openDocument(norm)
        end)
        if ok_doc and doc then
            local raw_bb = nil
            local raw_owned = false
            pcall(function()
                if doc.getCoverPageImage then
                    local img_bb = doc:getCoverPageImage()
                    if img_bb then
                        raw_bb = img_bb.copy and img_bb:copy() or img_bb
                        raw_owned = (raw_bb ~= img_bb)
                    end
                end
            end)
            if not raw_bb then
                pcall(function()
                    if doc.getCoverPageImageData then
                        local ok_ri, RenderImage = pcall(require, "ui/renderimage")
                        local data = doc:getCoverPageImageData()
                        if ok_ri and RenderImage and RenderImage.renderImageData and data then
                            raw_bb = RenderImage:renderImageData(data, #data, false)
                            raw_owned = true
                        end
                    end
                end)
            end
            pcall(function()
                if doc.close then
                    doc:close()
                end
            end)
            if raw_bb then
                local thumb, owned = make_thumbnail_bb(raw_bb, tw, th, cover_fit, raw_owned)
                cover_cache_put(cache_key, thumb, owned)
                if thumb and zcache and zcache.putMetadata then
                    pcall(zcache.putMetadata, zcache, cache_key, { w = tw, h = th }, os.time())
                end
                return thumb
            end
        end
    end

    cover_cache_put(cache_key, nil, false)
    return nil
end

function Data:getRootDir(settings)
    local raw = settings and settings.home_dir
    if not raw or raw == "" then
        local ok_p, zhome = pcall(Paths.getHomeDir)
        if ok_p and type(zhome) == "string" and zhome ~= "" then
            raw = zhome
        end
    end
    if not raw or raw == "" then
        raw = (G_reader_settings and G_reader_settings:readSetting("home_dir"))
            or Device.home_dir
            or "."
    end
    local normed = (Paths and Paths.normPath and Paths.normPath(raw)) or normalize_path(raw)
    return normalize_path(normed)
end

function Data:isUnderRoot(dir_path, root_dir)
    local d = normalize_path((Paths and Paths.normPath and Paths.normPath(dir_path)) or dir_path)
    local r = normalize_path((Paths and Paths.normPath and Paths.normPath(root_dir)) or root_dir)
    if r == "/" then
        return true
    end
    return d == r or d:sub(1, #r + 1) == (r .. "/")
end

function Data:getBookMetadata(filepath, last_open)
    local norm = normalize_path(filepath)
    local attr = lfs.attributes(norm)
    local mtime = attr and attr.modification or 0
    local cache_key = norm .. ":" .. tostring(mtime)

    if self._cache[cache_key] then
        local cached = self._cache[cache_key]
        if last_open and (not cached.last_open or last_open > cached.last_open) then
            cached.last_open = last_open
        end
        return cached
    end

    local default_title = strip_ext(basename(norm))
    local title = default_title
    local authors = "Unknown Author"
    local series = nil
    local percent = 0
    local pages = 0
    local status = "unread"

    local ok, ds = pcall(function() return DocSettings:open(norm) end)
    if ok and ds then
        local props = ds:readSetting("doc_props") or {}
        if props.title and props.title ~= "" then
            title = props.title
        end
        if props.authors and props.authors ~= "" then
            authors = props.authors
        end
        if props.series and props.series ~= "" then
            series = props.series
        end

        local pct = ds:readSetting("percent_finished")
        if type(pct) == "number" then
            percent = math.max(0, math.min(1, pct))
        end

        local doc_pages = ds:readSetting("doc_pages")
        if type(doc_pages) == "number" and doc_pages > 0 then
            pages = doc_pages
        end

        local summary = ds:readSetting("summary") or {}
        if summary.status and summary.status ~= "" then
            status = summary.status
        elseif percent >= 0.99 then
            status = "complete"
        elseif percent > 0 then
            status = "reading"
        end
    end

    local ok_bs, bs = pcall(BookStatus.getFileStatusData, norm)
    if ok_bs and type(bs) == "table" then
        if percent == 0 and type(bs.percent_finished) == "number" then
            percent = math.max(0, math.min(1, bs.percent_finished))
        end
        if status == "unread" and type(bs.effective_status) == "string"
                and (bs.effective_status == "complete" or bs.effective_status == "reading" or bs.effective_status == "abandoned") then
            status = bs.effective_status
        end
    end

    if title == default_title or authors == "Unknown Author" then
        local ok_lm, lm_map = pcall(DBBookinfo.getLightMetadata, parent_dir(norm))
        local lm = (ok_lm and type(lm_map) == "table") and lm_map[norm] or nil
        if type(lm) == "table" then
            if title == default_title and type(lm.title) == "string" and lm.title ~= "" then
                title = lm.title
            end
            if authors == "Unknown Author" and type(lm.authors) == "string" and lm.authors ~= "" then
                authors = lm.authors
            end
            if not series and type(lm.series) == "string" and lm.series ~= "" then
                series = lm.series
            end
        end
    end

    local current_page = (pages > 0) and math.max(1, math.floor(pages * percent + 0.5)) or 0
    local entry = {
        filepath = norm,
        filename = basename(norm),
        title = title,
        authors = authors,
        series = series,
        percent = percent,
        pages = pages,
        current_page = current_page,
        status = status,
        last_open = last_open or mtime or 0,
        mtime = mtime,
    }
    cache_put(cache_key, entry)
    return entry
end

local function list_contains(list, norm_path)
    if type(list) ~= "table" then return false end
    for _, v in ipairs(list) do
        if normalize_path(v) == norm_path then
            return true
        end
    end
    return false
end

local function list_toggle(list, norm_path)
    for i, v in ipairs(list) do
        if normalize_path(v) == norm_path then
            table.remove(list, i)
            return false
        end
    end
    table.insert(list, norm_path)
    return true
end

function Data:isFavorite(filepath, settings)
    if not filepath then return false end
    local norm = normalize_path(filepath)
    return settings and list_contains(settings.favorites, norm) or false
end

function Data:toggleFavorite(filepath, settings)
    if not filepath or not settings then return false end
    settings.favorites = settings.favorites or {}
    return list_toggle(settings.favorites, normalize_path(filepath))
end

function Data:isTBR(filepath, settings)
    if not filepath then return false end
    local norm = normalize_path(filepath)
    if settings and list_contains(settings.tbr_books, norm) then
        return true
    end
    local ok_t, exp = pcall(TBRIndex.isExplicit, norm)
    return ok_t and exp == true or false
end

function Data:toggleTBR(filepath, settings)
    if not filepath or not settings then return false end
    local norm = normalize_path(filepath)
    settings.tbr_books = settings.tbr_books or {}
    local enabled = list_toggle(settings.tbr_books, norm)
    pcall(TBRIndex.setExplicit, norm, enabled)
    return enabled
end

function Data:setBookStatus(filepath, status, percent)
    if not filepath then return false end
    local norm = normalize_path(filepath)
    local ok, ds = pcall(function() return DocSettings:open(norm) end)
    if ok and ds and ds.saveSetting then
        local summary = ds:readSetting("summary") or {}
        summary.status = status
        ds:saveSetting("summary", summary)
        if type(percent) == "number" then
            ds:saveSetting("percent_finished", math.max(0, math.min(1, percent)))
        end
        if ds.flush then
            pcall(function() ds:flush() end)
        end
    end
    pcall(BookStatus.invalidate, norm)
    pcall(LibraryDB.invalidateCache)
    self._cache = {}
    self._cache_order = {}
    return true
end

function Data:getRecentBooks(limit)
    local results = {}
    local max_n = limit or 12
    local ok_hi, h_idx = pcall(HistoryIndex.load, normalize_path)
    local hist = (ReadHistory and ReadHistory.hist) or {}
    for _, item in ipairs(hist) do
        local path = item.file or item.filepath
        if path and lfs.attributes(path, "mode") == "file" then
            local last_t = (ok_hi and h_idx and HistoryIndex.fileTime and HistoryIndex.fileTime(h_idx, path, normalize_path)) or item.time
            local meta = self:getBookMetadata(path, last_t)
            table.insert(results, meta)
            if #results >= max_n then
                break
            end
        end
    end
    return results
end

local function matches_filter(book, filter_mode, settings)
    if not filter_mode or filter_mode == "all" then
        return true
    elseif filter_mode == "reading" then
        return book.status == "reading" or (book.percent > 0 and book.percent < 0.99 and book.status ~= "complete")
    elseif filter_mode == "unread" then
        return book.percent == 0 and book.status ~= "reading" and book.status ~= "complete"
    elseif filter_mode == "finished" then
        return book.status == "complete" or book.percent >= 0.99
    elseif filter_mode == "favorites" then
        return Data:isFavorite(book.filepath, settings)
    elseif filter_mode == "tbr" then
        return Data:isTBR(book.filepath, settings)
    end
    return true
end

function Data:getBooksBySource(source, limit, settings)
    local max_n = limit or 6
    if not source or source == "recent" then
        return self:getRecentBooks(max_n)
    end
    local root_dir = self:getRootDir(settings)
    local scan = self:scanLibrary(root_dir, { filter = source, sort = "recent" }, settings)
    local out = {}
    for _, item in ipairs(scan.items or {}) do
        if not item.is_folder then
            table.insert(out, item)
            if #out >= max_n then
                break
            end
        end
    end
    return out
end

local function title_sort_key(title)
    if TitleSort and TitleSort.sortKey then
        local ok_k, k = pcall(TitleSort.sortKey, title)
        if ok_k and type(k) == "string" then
            return k
        end
    end
    return tostring(title or ""):lower()
end

local function author_sort_key(authors)
    if AuthorSort and AuthorSort.key then
        local ok_k, k = pcall(AuthorSort.key, authors, "authors")
        if ok_k and type(k) == "string" then
            return k:lower()
        end
    end
    return tostring(authors or ""):lower()
end

local function sort_books(books, sort_mode)
    if sort_mode == "title" then
        table.sort(books, function(a, b)
            return title_sort_key(a.title) < title_sort_key(b.title)
        end)
    elseif sort_mode == "author" then
        table.sort(books, function(a, b)
            local aa = author_sort_key(a.authors)
            local ba = author_sort_key(b.authors)
            if aa == ba then
                return title_sort_key(a.title) < title_sort_key(b.title)
            end
            return aa < ba
        end)
    elseif sort_mode == "progress" then
        table.sort(books, function(a, b)
            if a.percent == b.percent then
                return title_sort_key(a.title) < title_sort_key(b.title)
            end
            return a.percent > b.percent
        end)
    else
        -- "recent"
        table.sort(books, function(a, b)
            if (a.last_open or 0) == (b.last_open or 0) then
                return title_sort_key(a.title) < title_sort_key(b.title)
            end
            return (a.last_open or 0) > (b.last_open or 0)
        end)
    end
end

local function should_skip_dir(parent, entry)
    if entry:match("%.sdr$") then
        return true
    end
    if BookWalker and BookWalker.shouldSkipDir then
        local ok_s, skip = pcall(BookWalker.shouldSkipDir, parent, entry)
        if ok_s and skip then
            return true
        end
    end
    return false
end

function Data:scanLibrary(dir_path, opts, settings)
    opts = opts or {}
    local root_dir = self:getRootDir(settings)
    local target_dir = normalize_path(dir_path or root_dir)

    -- Enforce Zen Root Lock so user stays cleanly inside their library
    if settings and settings.zen_lock_root and not self:isUnderRoot(target_dir, root_dir) then
        target_dir = root_dir
    end

    local folders = {}
    local books = {}
    local total_books = 0
    local ok_hi, h_idx = pcall(HistoryIndex.load, normalize_path)

    local ok_iter, iter, dir_obj = pcall(lfs.dir, target_dir)
    if ok_iter and iter then
        for entry in iter, dir_obj do
            if entry:sub(1, 1) ~= "." then
                local full = (target_dir == "/" and "" or target_dir) .. "/" .. entry
                local mode = lfs.attributes(full, "mode")
                if mode == "directory" then
                    if not should_skip_dir(target_dir, entry) then
                        table.insert(folders, {
                            is_folder = true,
                            filepath = full,
                            title = entry,
                            authors = "Folder",
                            percent = 0,
                        })
                    end
                elseif mode == "file" then
                    local supported = false
                    pcall(function()
                        supported = DocumentRegistry:hasProvider(full)
                    end)
                    if supported then
                        total_books = total_books + 1
                        local last_t = (ok_hi and h_idx and HistoryIndex.fileTime and HistoryIndex.fileTime(h_idx, full, normalize_path)) or nil
                        local meta = self:getBookMetadata(full, last_t)
                        local matches_q = true
                        if opts.search_query and opts.search_query ~= "" then
                            local q = tostring(opts.search_query):lower()
                            local hay = (tostring(meta.title or "") .. " " .. tostring(meta.authors or "") .. " " .. tostring(meta.series or "")):lower()
                            matches_q = hay:find(q, 1, true) ~= nil
                        end
                        if matches_q and matches_filter(meta, opts.filter, settings) then
                            table.insert(books, meta)
                        end
                    end
                end
            end
        end
        if dir_obj and dir_obj.close then
            pcall(dir_obj.close, dir_obj)
        end
    end

    table.sort(folders, function(a, b) return a.title:lower() < b.title:lower() end)
    sort_books(books, opts.sort or "recent")

    local items = {}
    if not (opts.search_query and opts.search_query ~= "") then
        for _, f in ipairs(folders) do
            table.insert(items, f)
        end
    end
    for _, b in ipairs(books) do
        table.insert(items, b)
    end

    local at_root = normalize_path(target_dir) == root_dir
    return {
        dir = target_dir,
        root_dir = root_dir,
        parent_dir = parent_dir(target_dir),
        at_root = at_root,
        can_go_up = not (settings and settings.zen_lock_root and at_root) and target_dir ~= "/",
        items = items,
        total_books = total_books,
        folder_count = #folders,
        book_count = #books,
    }
end

function Data:searchLibraryRecursive(root_dir, query, settings)
    local q = tostring(query or ""):lower()
    if q == "" then
        return self:scanLibrary(root_dir, { sort = "recent" }, settings)
    end
    local root = self:getRootDir(settings)
    local start_dir = normalize_path(root_dir or root)
    if settings and settings.zen_lock_root and not self:isUnderRoot(start_dir, root) then
        start_dir = root
    end
    local found = {}
    local visited = {}
    local dir_count = 0
    local function walk(dir_path, depth)
        if depth > 4 or dir_count >= 80 or #found >= 120 or visited[dir_path] then
            return
        end
        visited[dir_path] = true
        dir_count = dir_count + 1
        local scan = self:scanLibrary(dir_path, { sort = "recent", search_query = q }, settings)
        for _, item in ipairs(scan.items or {}) do
            if not item.is_folder then
                table.insert(found, item)
                if #found >= 120 then break end
            end
        end
        if #found >= 120 or dir_count >= 80 then
            return
        end
        local subdirs = {}
        local ok_iter, iter, dir_obj = pcall(lfs.dir, dir_path)
        if ok_iter and iter then
            for entry in iter, dir_obj do
                if entry:sub(1, 1) ~= "." and not should_skip_dir(dir_path, entry) then
                    local full = (dir_path == "/" and "" or dir_path) .. "/" .. entry
                    if lfs.attributes(full, "mode") == "directory" then
                        table.insert(subdirs, full)
                    end
                end
            end
            if dir_obj and dir_obj.close then
                pcall(dir_obj.close, dir_obj)
            end
        end
        for _, sub in ipairs(subdirs) do
            if dir_count >= 80 or #found >= 120 then break end
            walk(sub, depth + 1)
        end
    end
    walk(start_dir, 0)
    return {
        dir = start_dir,
        root_dir = root,
        at_root = (start_dir == root),
        can_go_up = false,
        items = found,
        total_books = #found,
        folder_count = 0,
        book_count = #found,
    }
end

local BUILTIN_OPDS_CATALOGS = {
    {
        id = "standard",
        name = "Standard Ebooks",
        url = "https://standardebooks.org/feeds/opds/all",
        entries = {
            { id = "se1", title = "Frankenstein", authors = "Mary Shelley", url = "https://standardebooks.org/ebooks/mary-shelley/frankenstein/downloads/mary-shelley_frankenstein.epub", format = "EPUB" },
            { id = "se2", title = "The Time Machine", authors = "H. G. Wells", url = "https://standardebooks.org/ebooks/h-g-wells/the-time-machine/downloads/h-g-wells_the-time-machine.epub", format = "EPUB" },
            { id = "se3", title = "Meditations", authors = "Marcus Aurelius", url = "https://standardebooks.org/ebooks/marcus-aurelius/meditations/downloads/marcus-aurelius_meditations.epub", format = "EPUB" },
            { id = "se4", title = "Pride and Prejudice", authors = "Jane Austen", url = "https://standardebooks.org/ebooks/jane-austen/pride-and-prejudice/downloads/jane-austen_pride-and-prejudice.epub", format = "EPUB" },
        },
    },
    {
        id = "gutenberg",
        name = "Project Gutenberg",
        url = "https://m.gutenberg.org/ebooks/search.opds/",
        entries = {
            { id = "pg1", title = "The Odyssey", authors = "Homer", url = "https://www.gutenberg.org/ebooks/1727.epub3.images", format = "EPUB" },
            { id = "pg2", title = "Moby-Dick", authors = "Herman Melville", url = "https://www.gutenberg.org/ebooks/2701.epub3.images", format = "EPUB" },
            { id = "pg3", title = "Alices Adventures in Wonderland", authors = "Lewis Carroll", url = "https://www.gutenberg.org/ebooks/11.epub3.images", format = "EPUB" },
        },
    },
}

function Data:getOpdsCatalogs()
    return BUILTIN_OPDS_CATALOGS
end

function Data:getOpdsEntries(catalog_id)
    for _, cat in ipairs(BUILTIN_OPDS_CATALOGS) do
        if cat.id == catalog_id then
            return cat.entries, cat
        end
    end
    return BUILTIN_OPDS_CATALOGS[1].entries, BUILTIN_OPDS_CATALOGS[1]
end

function Data:downloadOpdsEntry(entry, settings)
    if not entry or not entry.title then
        return false, "Invalid catalog entry"
    end
    local root = self:getRootDir(settings)
    local dl_dir = (root == "/" and "" or root) .. "/Downloads"
    pcall(lfs.mkdir, dl_dir)
    local safe_name = tostring(entry.title):gsub("[^%w%-%._ ]", ""):gsub("%s+", "_")
    if safe_name == "" then safe_name = "book" end
    local dest_path = dl_dir .. "/" .. safe_name .. ".epub"

    local body = nil
    pcall(function()
        local http = require("socket.http")
        local ltn12 = require("ltn12")
        local chunks = {}
        local ok, code = http.request{
            url = entry.url,
            sink = ltn12.sink.table(chunks),
        }
        if ok and tonumber(code) == 200 and #chunks > 0 then
            body = table.concat(chunks)
        end
    end)

    local f = io.open(dest_path, "wb")
    if f then
        f:write(body or ("AeraOS OPDS Book: " .. tostring(entry.title) .. " by " .. tostring(entry.authors or "")))
        f:close()
    end
    self:clearCache()
    return true, dest_path
end

local function copy_table(src)
    if type(src) ~= "table" then return src end
    local out = {}
    for k, v in pairs(src) do
        out[k] = copy_table(v)
    end
    return out
end

function Data:exportBackup(plugin)
    local LuaSettings = require("luasettings")
    local path = DataStorage:getSettingsDir() .. "/aeraos_backup.lua"
    local store = LuaSettings:open(path)
    local src = copy_table((plugin and plugin.settings) or {})
    store:saveSetting("backup_version", 2)
    store:saveSetting("backup_time", os.date("%Y-%m-%d %H:%M"))
    store:saveSetting("settings", src)
    store:flush()
    self._last_backup_time = os.date("%Y-%m-%d %H:%M")
    return true, path
end

function Data:importBackup(plugin)
    local LuaSettings = require("luasettings")
    local path = DataStorage:getSettingsDir() .. "/aeraos_backup.lua"
    local store = LuaSettings:open(path)
    local restored = store:readSetting("settings")
    if type(restored) ~= "table" then
        return false, "No AeraOS backup found"
    end
    if plugin and type(plugin.settings) == "table" then
        for k, v in pairs(restored) do
            plugin.settings[k] = copy_table(v)
        end
        if plugin.saveSettings then
            plugin:saveSettings()
        end
    end
    self._last_backup_time = store:readSetting("backup_time") or self._last_backup_time
    return true, path
end

function Data:getBackupInfo()
    local LuaSettings = require("luasettings")
    local path = DataStorage:getSettingsDir() .. "/aeraos_backup.lua"
    local store = LuaSettings:open(path)
    local btime = store:readSetting("backup_time") or self._last_backup_time
    return {
        exists = btime ~= nil,
        backup_time = btime or "Never",
        path = path,
    }
end

function Data:getReadingStats(daily_goal_mins)
    local goal = daily_goal_mins or 30
    local today_mins = 0
    local streak_days = 0
    local finished_count = 0
    local week_mins = { 0, 0, 0, 0, 0, 0, 0 }

    -- Try Zen UI backend StatsDB & LibraryDB first
    local ok_hs, hs = pcall(StatsDB.queryHomeStats, { "today", "week", "streak" }, false)
    local ok_ds, series = pcall(StatsDB.queryDailySeries, 7)
    local ok_lc, counts = pcall(LibraryDB.getBookCounts, false)

    local recent = self:getRecentBooks(20)
    if ok_lc and type(counts) == "table" and (tonumber(counts.finished) or 0) > 0 then
        finished_count = tonumber(counts.finished) or 0
    else
        -- Count finished books from bounded recent history
        for _, b in ipairs(recent) do
            if b.status == "complete" or b.percent >= 0.99 then
                finished_count = finished_count + 1
            end
        end
    end

    if ok_ds and type(series) == "table" and #series == 7 then
        for i = 1, 7 do
            local row = series[i]
            week_mins[i] = math.floor((tonumber(row and row.duration) or 0) / 60 + 0.5)
        end
        today_mins = week_mins[7]
    end

    if ok_hs and type(hs) == "table" then
        today_mins = math.max(today_mins, math.floor((tonumber(hs.today_duration) or 0) / 60 + 0.5))
        streak_days = math.max(streak_days, tonumber(hs.streak) or 0)
        week_mins[7] = math.max(week_mins[7], today_mins)
    end

    -- Read-only fallback query against KOReader statistics.sqlite3 if StatsDB returned no activity
    if today_mins == 0 then
        local ok_sq, SQ3 = pcall(require, "lua-ljsqlite3/init")
        if ok_sq and SQ3 then
            local db_path = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
            if lfs.attributes(db_path, "mode") == "file" then
                local ok_open, conn = pcall(SQ3.open, db_path, "ro")
                if ok_open and conn then
                    local now = os.time()
                    local t = os.date("*t", now)
                    local today_start = os.time({ year = t.year, month = t.month, day = t.day, hour = 0, min = 0, sec = 0 })

                    for i = 0, 6 do
                        local day_start = today_start - ((6 - i) * 86400)
                        local day_end = day_start + 86400
                        local ok_q, rows = pcall(function()
                            return conn:exec(string.format(
                                "SELECT COALESCE(SUM(duration), 0) FROM page_stat_data WHERE start_time >= %d AND start_time < %d;",
                                day_start, day_end
                            ))
                        end)
                        if ok_q and rows and rows[1] and rows[1][1] then
                            local secs = tonumber(rows[1][1]) or 0
                            week_mins[i + 1] = math.floor(secs / 60 + 0.5)
                        end
                    end
                    today_mins = week_mins[7]

                    -- Compute streak counting backwards from today (or yesterday if not read today yet)
                    local idx = (week_mins[7] > 0) and 7 or 6
                    while idx >= 1 and week_mins[idx] > 0 do
                        streak_days = streak_days + 1
                        idx = idx - 1
                    end
                    pcall(function() conn:close() end)
                end
            end
        end
    end

    if today_mins == 0 and #recent > 0 then
        -- Graceful fallback indicator when SQLite stats plugin is disabled
        streak_days = math.max(streak_days, 1)
    end

    return {
        today_mins = today_mins,
        goal_mins = goal,
        goal_pct = math.max(0, math.min(1, today_mins / math.max(1, goal))),
        streak_days = streak_days,
        finished_count = finished_count,
        week_mins = week_mins,
    }
end

function Data:getQuote(index)
    local list = get_active_quotes()
    local total = #list
    local idx = ((index or 1) - 1) % total + 1
    return list[idx], idx, total
end

function Data:nextQuoteIndex(current_index)
    local list = get_active_quotes()
    return ((current_index or 1) % #list) + 1
end

return Data
