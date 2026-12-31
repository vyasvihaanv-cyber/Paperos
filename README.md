# AeraOS (`paperos.koplugin`) — Minimalist E-Ink UI for KOReader

**AeraOS v2.1.0** pairs a **100% custom AeraOS E-Ink frontend** (`ui/*`, `core/theme.lua`, `core/refresh.lua`) with the **headless backend engine** from [ZenOS / Zen UI](https://github.com/xZenLabs/zen-os) (`common/*`, `config/*`, `modules/filebrowser/metadata/*`, `modules/global/*`, `modules/menu/bluetooth*`, `modules/menu/network_adapters/*`, `modules/menu/app_launcher/*`, `modules/quotes/*`, `modules/reader/{annotations,book_note,toc_tree}.lua`), licensed under **GPL-3.0** (see [LICENSE.md](LICENSE.md)). Zero Zen UI frontend widgets, assets, or UI monkeypatches are included.

## Features

- **Context-Aware Navigation (`ui/shell.lua`, `ui/components.lua`):** No header Back button is shown when the bottom nav bar is visible (`Home`, `Library`); opening `Settings` (or nav-bar Settings shortcuts) from the nav bar hides the nav bar and shows a clean `Done` exit pill, while drilling into Settings submenus or opening Quick Controls customization shows `← Back` to step back cleanly.
- **Hidden Nav Bar in Settings (`ui/shell.lua`, `ui/settings_view.lua`):** Entering **Settings** or any Settings submenu automatically hides the bottom navigation bar across paginated zero-scroll views, with a **Return to Kindle UI** button that cleanly exits KOReader to stock firmware.
- **Home Dashboard & Presets (`ui/home_view.lua`):** Choose between `Balanced`, `Minimal`, `Focus`, and `Editorial` Home layouts, toggle Date & Time greeting, Daily Reading Goal bar, 7-day reading streak & sparkline (powered by Zen UI `StatsDB` & `LibraryDB`), tappable **Book Strip** sources (`Recent`, `Favorites`, `To Be Read`, `Reading`, `Finished`), tap-to-cycle literary quotes (593 Zen UI quotes), and monochrome Home paper wallpapers.
- **Library Search & OPDS Browser (`ui/library_view.lua`, `ui/keyboard_modal.lua`, `core/data.lua`):** On-screen monochrome **E-Ink Keyboard Search** to filter titles/authors across subfolders (using Zen UI `BookWalker`, `HistoryIndex`, `TitleSort`, and `AuthorSort`), plus an in-app **OPDS Catalog Browser** (Standard Ebooks, Project Gutenberg) to download EPUBs directly into `Library/Downloads`.
- **Bookshelf Grid & Long-Press Book Menu (`ui/library_view.lua`, `ui/book_menu.lua`):** Configurable Grid density (`2×2`, `3×2`, `3×3`) plus List mode, `All / Reading / Unread / Done / Fav / TBR` filters (synced with Zen UI `BookStatus` & `TBRIndex`), `Recent / Title / Author / Progress` sorting, horizontal swipe navigation, **Zen Root Lock**, and long-press **Book Options** (`Open`, `Favorite`, `TBR`, `Status`).
- **Book Cover Extraction & Fit Modes (`core/data.lua`, `ui/components.lua`):** Extracts real EPUB/PDF/CBZ covers via `FileManagerBookInfo` with direct `DocumentRegistry` fallback, and supports both `Fit` and `Fill` (center-cropped) cover display.
- **Customizable Bottom Nav Bar (`ui/components.lua`, `core/actions.lua`):** Toggle, reorder, and add built-in AeraOS shortcuts (`OPDS`, `BT Audio`, `Kindle UI`, etc.) or KOReader / `.koplugin` actions.
- **Borderless Quick Controls Drawer (`ui/quick_controls.lua`):** Pull down flush from the top edge anywhere for customizable tiles (`Wi-Fi`, `Bluetooth`, `Night Mode`, `Frontlight`, `Rotation`, `Zen Lock`, `Incognito`, `Lockdown`, `De-Ghost`, `Sleep`, plus `.koplugin` actions), `Brightness` & `Warmth` sliders, and lighting presets.
- **Focus, Power Timers & Sleep Verification (`ui/settings_view.lua`, `core/hardware.lua`):** **Incognito Mode**, **Lockdown Mode**, **Lighting Schedules** (`Night Sync`, `Evening 20:00`), **Auto-Sleep** & **Wi-Fi Auto-Off** idle timers, headless Zen UI platform stability guards (`kindle_*`, `kobo_bluetooth_fix`, `night_mode_schedule`, `warmth_schedule`, `brightness_schedule`, `incognito_mode`, `cloud_storage_home`), and live verification that KOReader native sleep screens pass through unobstructed.
- **Bluetooth Audio & HID Page Turners (`ui/settings_view.lua`, `core/hardware.lua`):** Manage Bluetooth radio (backed by Zen UI `bluetooth` & platform adapters), paired devices (`Kindle Turner Pro`, `Monochrome Buds`, `E-Ink Mini Key`), HID BT page-turner support, and Bluetooth Audio / TTS (`Read Aloud`).
- **Gestures, Hardware Keys & Backup/Restore (`ui/settings_view.lua`, `core/data.lua`):** Customize top-left/right corner taps, bottom bezel swipes, and physical page-turn button mappings, plus one-tap **Export & Restore** for AeraOS layouts, stats, and favorites.
- **Reader Page Browser HUD & Tune Sliders (`ui/reader_overlay.lua`):** Clean reading canvas; swipe up or tap center for `Browse` (`pg/hr` powered by Zen UI `StatsDB`, chapter ETA, `+ Mark`, `Serif`/`Sans`, `A-`/`A+`, scrubber), **`Tune`** (`Ink Contrast`, `Line Spacing`, `Page Margins`), `TOC` (enriched with Zen UI `TocTree`), `Marks`, `Details` (`Read Aloud`, book ETA), and `End-of-Book` rating card.
- **Installed `.koplugin` Discovery & Storefront Access (`core/actions.lua`, `ui/settings_view.lua`):** Browse and launch every installed KOReader plugin (including **Storefront**, Wallabag, Wikipedia, Statistics, etc.) directly from **Settings → Installed Plugins (.koplugin)**, cross-referenced via Zen UI `PluginScan` and routed into AeraOS's `plugin_detail` view via `menu_host.lua`, or pin any `.koplugin` action to the Bottom Nav Bar and Quick Controls.
- **Responsive Landscape & Portrait UI + Rotation Refresh (`ui/shell.lua`, `ui/*_view.lua`):** Adapts cleanly to wide landscape screens (2-column Home & Settings layouts, `4×2` / `5×2` Library grids, 2-pane Quick Controls drawer, centered HUD & keyboard panels) and triggers full `SetRotationMode` + `ScreenResize` + `Refresh:full("all")` clears when rotating.
- **200 MB RAM Optimized (`core/data.lua`, `common/memory_policy.lua`, `ui/components.lua`, `ui/shell.lua`):** Thumbnail-only LRU cover cache (capped at 10 C `BlitBuffer`s, registered with Zen UI `MemoryPolicy` and freed immediately when entering Settings, suspending, or opening a book), zero-allocation canvas wallpapers, capped directory scans, and explicit widget tree teardown to run smoothly on 200 MB RAM e-readers.

---

## Installation on KOReader

> **Important:** Disable conflicting full-UI plugins such as *ZenOS* or *Project: Title* in KOReader's **Tools → More tools → Plugin management** before enabling AeraOS.

### Option A: Direct Zip Download — Recommended
1. Download a ready-to-install plugin zip:
   - **Plugin + README bundle:** [`AeraOS-release.zip`](https://github.com/vyasvihaanv-cyber/Paperos/raw/main/dist/AeraOS-release.zip) (contains `paperos.koplugin/` + `README.md` + `LICENSE.md`)
   - **Plugin folder only:** [`paperos.koplugin.zip`](https://github.com/vyasvihaanv-cyber/Paperos/raw/main/dist/paperos.koplugin.zip) (or grab the source zip from the [Releases](https://github.com/vyasvihaanv-cyber/Paperos/releases) page)
2. Extract the zip file — it unpacks the folder **`paperos.koplugin`** containing the custom AeraOS frontend and Zen UI headless backend.
3. Connect your e-reader over USB (or copy via SSH/FTP) and place the **`paperos.koplugin`** folder inside your KOReader `plugins` directory:
   - **Kindle:** `/mnt/base-us/koreader/plugins/` (or `/mnt/us/koreader/plugins/`)
   - **Kobo:** `/mnt/onboard/.adds/koreader/plugins/`
   - **PocketBook:** `/mnt/ext1/applications/koreader/plugins/`
   - **Android:** `/sdcard/koreader/plugins/`
   - **Desktop (Linux / macOS / Windows):** `<koreader-config>/plugins/`
4. Verify the folder is **not** nested twice. The final path should look like:
   ```text
   koreader/plugins/paperos.koplugin/
   ├── _meta.lua
   ├── main.lua
   ├── common/
   ├── config/
   ├── core/
   ├── modules/
   └── ui/
   ```
5. Safely eject your device and **restart KOReader**. AeraOS launches automatically on startup (or open it anytime via **Tools → More tools → AeraOS Home**).

### Option B: Install via KOReader Storefront / App Store
1. Open KOReader → **Tools → Storefront** (or **App Store**).
2. Tap Storefront's **Settings (gear) → Install plugin from URL** and enter:
   - URL: `https://github.com/vyasvihaanv-cyber/Paperos` (owner `vyasvihaanv-cyber`, repo `Paperos`)
   - Or search for **`AeraOS`** / **`Paperos`** once the catalog refreshes, tap **Install**, and restart KOReader.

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
