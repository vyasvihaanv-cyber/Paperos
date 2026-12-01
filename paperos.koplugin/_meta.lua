local source = (debug.getinfo(1, "S").source or ""):gsub("\\", "/")
local plugin_dir = source:match("([^/]+%.koplugin)/_meta%.lua$")

return {
    name = "paperos",
    version = "2.0.0",
    fullname = "AeraOS",
    description = "AeraOS — Minimalist paper-and-ink UI for KOReader (based on ZenOS, GPL-3.0)",
}
