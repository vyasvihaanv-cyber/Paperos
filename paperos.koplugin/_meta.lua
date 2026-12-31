local source = (debug.getinfo(1, "S").source or ""):gsub("\\", "/")
local plugin_dir = source:match("([^/]+%.koplugin)/_meta%.lua$")

return {
    name = "paperos",
    version = "2.1.0",
    fullname = "AeraOS",
    description = "AeraOS — Custom minimalist e-ink frontend powered by the Zen UI backend (GPL-3.0).",
}
