# PaperOS (`paperos.koplugin`) — ZenOS-Style Minimalist E-Ink UI for KOReader

**PaperOS** is a clean, minimalist, e-ink-optimized UI overhaul for **KOReader**, paired with a 1:1 interactive browser simulator.

## Features

- **Home Dashboard (`ui/home_view.lua`):** Time-of-day greeting, daily reading goal bar, Continue Reading hero card, 7-day reading streak & activity sparkline, Up Next book strip, and tap-to-cycle literary quotes.
- **Library / Bookshelf (`ui/library_view.lua`):** Clean 3×2 rounded-cover Grid mode and detailed List mode, floating progress pill badges, `All / Reading / Unread / Done` filters, `Recent / Title / Author / Progress` sorting, physical page-turn button navigation, and optional **Zen Root Lock** to keep you inside your books directory.
- **Swipe-Down Quick Controls (`ui/quick_controls.lua`):** Pull down from the top edge anywhere (both on Home/Library and inside a book) for `Wi-Fi`, `Night Mode`, `Frontlight`, `Rotation`, `Zen Lock`, `De-Ghost`, 10-step `Brightness` & `Warmth` tap-sliders, and `Daylight / Indoor / Bedtime / Off` lighting presets.
- **Minimalist Reader Overlay (`ui/reader_overlay.lua`):** Tap the top-center zone while reading for a clean Zen HUD (`<- Home`, `Controls`, `Classic Menu` escape hatch, `A-`/`A+` font controls, and 10-step page scrubber).
- **Unified Settings (`ui/settings_view.lua`):** Configure startup mode, Zen Root Lock, Daily Goal, Quote/Stats visibility, Default Library View, and Anti-Ghost Full Flash cadence.
- **Smart E-Ink Refresh Governor (`core/refresh.lua`):** Uses zero-flash `"fast"` updates for sliders and pills, scoped `"ui"` updates for navigation, and automatic `"flashui"` / `"full"` waveform clears to prevent ghosting.

---

## Installation on KOReader

> **Note:** Disable conflicting full-UI plugins such as *ZenOS* or *Project: Title* in KOReader's **Plugin management** before enabling PaperOS.

1. Download or locate **`dist/paperos.koplugin.zip`** and extract it so you have a folder named **`paperos.koplugin`**.
2. Copy the **`paperos.koplugin`** folder into your device's KOReader `plugins` directory:
   - **Kobo:** `/mnt/onboard/.adds/koreader/plugins/`
   - **Kindle:** `/mnt/base-us/koreader/plugins/`
   - **PocketBook:** `/mnt/ext1/applications/koreader/plugins/`
   - **Android:** `/sdcard/koreader/plugins/`
   - **Desktop (Linux/macOS/Windows):** `<koreader-config>/plugins/`
3. Restart KOReader. PaperOS launches automatically on startup (or open it via **Tools → More tools → PaperOS Home**).

---

## Running the Interactive E-Ink Simulator

Open **`simulator/index.html`** directly in any modern browser to preview and test:
- Kobo Clara 6", Kindle Paperwhite 6.8", and Kobo Libra 7" (with clickable physical Page buttons)
- Portrait & Landscape rotation
- Live KOReader E-Ink refresh telemetry (`Refresh:fast`, `Refresh:ui`, `Refresh:flashui`, `Refresh:full`)

## Running Tests & Packaging

```powershell
python tests/run_lua_tests.py
python scripts/package_plugin.py
```
