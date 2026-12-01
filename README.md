# AeraOS (`paperos.koplugin`) — Minimalist E-Ink UI for KOReader

**AeraOS** is a clean, minimalist, zero-scroll e-ink UI overhaul for **KOReader**, paired with a 1:1 interactive browser simulator.

## Features

- **Context-Aware Navigation (`ui/shell.lua`, `ui/components.lua`):** No header Back button is shown when the bottom nav bar is visible (`Home`, `Library`); opening `Settings` (or nav-bar Settings shortcuts) from the nav bar hides the nav bar and shows a clean `Done` exit pill, while drilling into Settings submenus or opening Quick Controls customization shows `← Back` to step back cleanly.
- **Hidden Nav Bar in Settings (`ui/shell.lua`, `ui/settings_view.lua`):** Entering **Settings** or any Settings submenu automatically hides the bottom navigation bar for an unobstructed, zero-scroll view, returning via top `← Back`.
- **Home Dashboard & Presets (`ui/home_view.lua`):** Choose between `Balanced`, `Minimal`, `Focus`, and `Editorial` Home layouts, toggle Date & Time greeting, Daily Reading Goal bar, 7-day reading streak & sparkline, tappable **Book Strip** sources (`Recent`, `Favorites`, `To Be Read`, `Reading`, `Finished`), tap-to-cycle literary quotes, and monochrome Home paper wallpapers.
- **Library / Bookshelf & Book Context Menu (`ui/library_view.lua`, `ui/book_menu.lua`):** Configurable Grid density (`2×2`, `3×2`, `3×3`) plus List mode, `All / Reading / Unread / Done / Fav / TBR` filters, `Recent / Title / Author / Progress` sorting, horizontal swipe & physical page-turn button navigation, optional **Zen Root Lock**, and long-press **Book Options** modal (`Open`, `Favorite`, `TBR`, `Status: Unread/Reading/Done`).
- **Book Cover Extraction & Fit Modes (`core/data.lua`, `ui/components.lua`):** Extracts real EPUB/PDF/CBZ covers via `FileManagerBookInfo` with direct `DocumentRegistry` fallback, and supports both `Fit` and `Fill` (center-cropped) cover display.
- **Customizable Bottom Nav Bar (`ui/components.lua`, `core/actions.lua`):** Toggle, reorder, and add built-in AeraOS shortcuts or KOReader / `.koplugin` actions (`History`, `Favorites`, `Collections`, `Statistics`, `Vocab Builder`, `KOSync`, `OPDS`, `Device`, `KOReader`, `Theme`, `Incognito`, plus auto-discovered `Dispatcher` actions).
- **Customizable Swipe-Down Quick Controls (`ui/quick_controls.lua`):** Pull down from the top edge anywhere for customizable tiles (`Wi-Fi`, `Bluetooth`, `Night Mode`, `Frontlight`, `Rotation`, `Zen Lock`, `Incognito`, `Lockdown`, `De-Ghost`, `Sleep`, `Classic Menu`, `Auto-Warmth`, `Cover Fit`, plus `.koplugin` actions), toggleable `Brightness` & `Warmth` step-sliders, and lighting presets.
- **Focus Modes & Lighting Schedules (`ui/settings_view.lua`, `core/hardware.lua`):** **Incognito Mode** pauses history/stats tracking; **Lockdown Mode** enforces a simplified `2×2` grid and hides Settings & book context menus; **Lighting Schedules** (`Off`, `Night Sync`, `Evening 20:00`) synchronize frontlight & warmth automatically.
- **Fonts & Wallpapers (`ui/settings_view.lua`, `core/theme.lua`):** Zero-scroll UI for switching system fonts (`Clean Sans`, `Book Serif`, `Compact`), reader font family (`Serif` / `Sans`), Home monochrome wallpapers (`Pure Paper`, `Dot Matrix`, `Notebook Grid`, `Ink Waves`), and KOReader sleep screen wallpapers (`Book Cover`, `Custom Image`, `Sleep Message`, `Off`).
- **Device Properties & KOReader Built-in Options (`ui/settings_view.lua`, `core/hardware.lua`):** Inspect live hardware properties (model, resolution, DPI, battery %, live battery drain `%/hr`, frontlight/warmth, Wi-Fi, Bluetooth, KOReader revision) and launch 14 built-in KOReader tools (Classic Browser, Top Menu, History, Favorites, Collections, Search, Stats, Vocab Builder, KOSync, OPDS, Calibre, Network, Sleep, Restart).
- **Reader Page Browser HUD (`ui/reader_overlay.lua`):** Clean reading screen with no persistent chrome; swipe up or tap top-center while reading for a tabbed Page Browser HUD (`Browse` with `+ Mark`, `Serif`/`Sans`, `A-`/`A+`, 10-step scrubber; `TOC`; `Bookmarks`; `Details` & `End-of-Book` rating card) with `← Back` returning to the exact previous screen.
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
- Global `← Back` navigation history, hidden bottom nav bar inside Settings, horizontal swipe to turn pages, and Portrait & Landscape rotation
- Home presets & strip sources, long-press/right-click Book Options modal, Focus modes, Lighting schedules, Fonts & Wallpapers, Device Properties (with Battery Drain & Bluetooth), and Reader Page Browser HUD
- Live KOReader E-Ink refresh telemetry (`Refresh:fast`, `Refresh:ui`, `Refresh:flashui`, `Refresh:full`)

## Running Tests & Packaging

```bash
python3 tests/run_lua_tests.py
python3 scripts/package_plugin.py
```
