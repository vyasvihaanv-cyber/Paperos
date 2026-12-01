# AeraOS (`paperos.koplugin`) — Minimalist E-Ink UI for KOReader

**AeraOS** is a clean, minimalist, zero-scroll e-ink UI overhaul for **KOReader**, paired with a 1:1 interactive browser simulator.

## Features

- **Home Dashboard (`ui/home_view.lua`):** Time-of-day greeting, daily reading goal bar, Continue Reading hero card, 7-day reading streak & activity sparkline, Up Next book strip, tap-to-cycle literary quotes, and monochrome Home paper wallpapers.
- **Library / Bookshelf (`ui/library_view.lua`):** Clean 3×2 rounded-cover Grid mode and detailed List mode, floating progress pill badges, `All / Reading / Unread / Done` filters, `Recent / Title / Author / Progress` sorting, horizontal swipe & physical page-turn button navigation, and optional **Zen Root Lock**.
- **Book Cover Extraction & Fit Modes (`core/data.lua`, `ui/components.lua`):** Extracts real EPUB/PDF/CBZ covers via `FileManagerBookInfo` with direct `DocumentRegistry` fallback, and supports both `Fit` and `Fill` (center-cropped) cover display.
- **Customizable Bottom Nav Bar (`ui/components.lua`, `core/actions.lua`):** Toggle, reorder, and add built-in AeraOS shortcuts or KOReader / `.koplugin` actions (`History`, `Favorites`, `Collections`, `Statistics`, `Vocab Builder`, `KOSync`, `OPDS`, `Device`, `KOReader`, `Theme`, plus auto-discovered `Dispatcher` actions).
- **Customizable Swipe-Down Quick Controls (`ui/quick_controls.lua`):** Pull down from the top edge anywhere for customizable tiles (`Wi-Fi`, `Night Mode`, `Frontlight`, `Rotation`, `Zen Lock`, `De-Ghost`, `Sleep`, `Classic Menu`, `Auto-Warmth`, `Cover Fit`, plus `.koplugin` actions), toggleable `Brightness` & `Warmth` step-sliders (Warmth automatically hidden on devices without natural light), and lighting presets.
- **Fonts & Wallpapers (`ui/settings_view.lua`, `core/theme.lua`):** Switch UI system fonts (`Clean Sans`, `Book Serif`, `Compact`), reader font family (`Serif` / `Sans`), Home monochrome wallpapers (`Pure Paper`, `Dot Matrix`, `Notebook Grid`, `Ink Waves`), and KOReader sleep screen wallpapers (`Book Cover`, `Custom Image`, `Sleep Message`, `Off`).
- **Device Properties & KOReader Built-in Options (`ui/settings_view.lua`, `core/hardware.lua`):** Dedicated zero-scroll submenus to inspect live hardware properties (model, resolution, DPI, battery, frontlight/warmth, Wi-Fi, KOReader revision) and launch 14 built-in KOReader tools (Classic Browser, Top Menu, History, Favorites, Collections, Search, Stats, Vocab Builder, KOSync, OPDS, Calibre, Network, Sleep, Restart).
- **Distraction-Free Reader Overlay (`ui/reader_overlay.lua`):** Clean reading screen with no persistent top controls clutter; tap top-center while reading for a minimal Zen HUD (`<- Home`, `Classic Menu`, `Serif`/`Sans` + `A-`/`A+` font controls, and 10-step page scrubber).
- **Smart E-Ink Refresh Governor (`core/refresh.lua`):** Uses zero-flash `"fast"` updates for sliders and pills, scoped `"ui"` updates for navigation, and automatic `"flashui"` / `"full"` waveform clears to prevent ghosting.

---

## Installation on KOReader

> **Note:** Disable conflicting full-UI plugins such as *ZenOS* or *Project: Title* in KOReader's **Plugin management** before enabling AeraOS.

1. Download or locate **`dist/paperos.koplugin.zip`** and extract it so you have a folder named **`paperos.koplugin`**.
2. Copy the **`paperos.koplugin`** folder into your device's KOReader `plugins` directory:
   - **Kobo:** `/mnt/onboard/.adds/koreader/plugins/`
   - **Kindle:** `/mnt/base-us/koreader/plugins/`
   - **PocketBook:** `/mnt/ext1/applications/koreader/plugins/`
   - **Android:** `/sdcard/koreader/plugins/`
   - **Desktop (Linux/macOS/Windows):** `<koreader-config>/plugins/`
3. Restart KOReader. AeraOS launches automatically on startup (or open it via **Tools → More tools → AeraOS Home**).

---

## Running the Interactive E-Ink Simulator

Open **`simulator/index.html`** directly in any modern browser to preview and test:
- Kobo Clara 6", Kindle Paperwhite 6.8", and Kobo Libra 7" (with clickable physical Page buttons + Warmth hardware toggle)
- Horizontal swipe to turn pages & switch tabs, plus Portrait & Landscape rotation
- Fonts & Wallpapers, Device Properties, KOReader Built-in Options, and customizable Nav Bar / Quick Controls
- Live KOReader E-Ink refresh telemetry (`Refresh:fast`, `Refresh:ui`, `Refresh:flashui`, `Refresh:full`)

## Running Tests & Packaging

```bash
python3 tests/run_lua_tests.py
python3 scripts/package_plugin.py
```
