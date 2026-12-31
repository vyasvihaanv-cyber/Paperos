local M = {}

function M.show(opts)
    opts = opts or {}
    local plugin = rawget(_G, "__AERAOS_PLUGIN") or rawget(_G, "__ZEN_UI_PLUGIN")
    if not plugin or not plugin.showHome then
        return false
    end
    local shell = plugin:showHome()
    if not shell or not shell.openPluginDetail then
        return false
    end
    local title = tostring(opts.title or "Plugin Menu")
    local node = {
        id = "zen_host:" .. title,
        title = title,
        sub_item_table = opts.item_table or {},
        sub_item_table_func = opts.refresh_func,
    }
    shell:openPluginDetail(node)
    return true
end

return M
