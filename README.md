# AeraOS (`paperos.koplugin`) — Minimalist E-Ink UI for KOReader

**AeraOS** is a clean, minimalist, zero-scroll e-ink UI overhaul for **KOReader**, paired with a 1:1 interactive browser simulator.

## Features

- **Context-Aware Navigation (`ui/shell.lua`, `ui/components.lua`):** No header Back button is shown when the bottom nav bar is visible (`Home`, `Library`); opening `Settings` (or nav-bar Settings shortcuts) from the nav bar hides the nav bar and shows a clean `Done` exit pill, while drilling into Settings submenus or opening Quick Controls customization shows `← Back` to step back cleanly.
- **Hidden Nav Bar in Settings (`ui/shell.lua`, `ui/settings_view.lua`):** Entering **Settings** or any Settings submenu automatically hides the bottom navigation bar across paginated zero-scroll views, with a **Return to Kindle UI** button that cleanly exits KOReader to stock firmware.
- **Home Dashboard & Presets (`ui/home_view.lua`):** Choose between `Balanced`, `Minimal`, `Focus`, and `Editorial` Home layouts, toggle Date & Time greeting, Daily Reading Goal bar, 7-day reading streak & sparkline, tappable **Book Strip** sources (`Recent`, `Favorites`, `To Be Read`, `Reading`, `Finished`), tap-to-cycle literary quotes, and monochrome Home paper wallpapers.
- **Library Search & OPDS Browser (`ui/library_view.lua`, `ui/keyboard_modal.lua`, `core/data.lua`):** On-screen monochrome **E-Ink Keyboard Search** to filter titles/authors across subfolders, plus an in-app **OPDS Catalog Browser** (Standard Ebooks, Project Gutenberg) to download EPUBs directly into `Library/Downloads`.
- **Bookshelf Grid & Long-Press Book Menu (`ui/library_view.lua`, `ui/book_menu.lua`):** Configurable Grid density (`2×2`, `3×2`, `3×3`) plus List mode, `All / Reading / Unread / Done / Fav / TBR` filters, `Recent / Title / Author / Progress` sorting, horizontal swipe navigation, **Zen Root Lock**, and long-press **Book Options** (`Open`, `Favorite`, `TBR`, `Status`).
- **Book Cover Extraction & Fit Modes (`core/data.lua`, `ui/components.lua`):** Extracts real EPUB/PDF/CBZ covers via `FileManagerBookInfo` with direct `DocumentRegistry` fallback, and supports both `Fit` and `Fill` (center-cropped) cover display.
- **Customizable Bottom Nav Bar (`ui/components.lua`, `core/actions.lua`):** Toggle, reorder, and add built-in AeraOS shortcuts (`OPDS`, `BT Audio`, `Kindle UI`, etc.) or KOReader / `.koplugin` actions.
- **Borderless Quick Controls Drawer (`ui/quick_controls.lua`):** Pull down flush from the top edge anywhere for customizable tiles (`Wi-Fi`, `Bluetooth`, `Night Mode`, `Frontlight`, `Rotation`, `Zen Lock`, `Incognito`, `Lockdown`, `De-Ghost`, `Sleep`, plus `.koplugin` actions), `Brightness` & `Warmth` sliders, and lighting presets.
- **Focus, Power Timers & Sleep Verification (`ui/settings_view.lua`, `core/hardware.lua`):** **Incognito Mode**, **Lockdown Mode**, **Lighting Schedules** (`Night Sync`, `Evening 20:00`), **Auto-Sleep** & **Wi-Fi Auto-Off** idle timers, plus live verification that KOReader native sleep screens pass through unobstructed.
- **Bluetooth Audio & HID Page Turners (`ui/settings_view.lua`, `core/hardware.lua`):** Manage Bluetooth radio, paired devices (`Kindle Turner Pro`, `Monochrome Buds`, `E-Ink Mini Key`), HID BT page-turner support, and Bluetooth Audio / TTS (`Read Aloud`).
- **Gestures, Hardware Keys & Backup/Restore (`ui/settings_view.lua`, `core/data.lua`):** Customize top-left/right corner taps, bottom bezel swipes, and physical page-turn button mappings, plus one-tap **Export & Restore** for AeraOS layouts, stats, and favorites.
- **Reader Page Browser HUD & Tune Sliders (`ui/reader_overlay.lua`):** Clean reading canvas; swipe up or tap center for `Browse` (`pg/hr`, chapter ETA, `+ Mark`, `Serif`/`Sans`, `A-`/`A+`, scrubber), **`Tune`** (`Ink Contrast`, `Line Spacing`, `Page Margins`), `TOC`, `Marks`, `Details` (`Read Aloud`, book ETA), and `End-of-Book` rating card.
- **Smart E-Ink Refresh Governor (`core/refresh.lua`):** Zero-flash `"fast"` updates for sliders and keys, scoped `"ui"` transitions, and automatic `"flashui"` / `"full"` anti-ghost clears.

---

## Installation on KOReader

> **Note:** Disable conflicting full-UI plugins such as *ZenOS* or *Project: Title* in KOReader's **Plugin management** before enabling AeraOS.

### Option A: Install via KOReader Storefront / App Store
1. Open KOReader → **Tools → Storefront** (or **App Store**).
2. Search for **`AeraOS`** or **`Paperos`** (once the catalog refreshes), tap **Install**, and restart KOReader.
3. **Or install immediately from URL:** tap Storefront's **Settings (gear) → Install plugin from URL** and enter `https://github.com/vyasvihaanv-cyber/Paperos` (owner `vyasvihaanv-cyber`, repo `Paperos`).

### Option B: Manual Installation
1. Download **`paperos.koplugin.zip`** from the [Releases](https://github.com/vyasvihaanv-cyber/Paperos/releases) page (or locate `dist/paperos.koplugin.zip`) and extract it so you have a folder named **`paperos.koplugin`**.
2. Copy the **`paperos.koplugin`** folder into your device's KOReader `plugins` directory:
   - **Kindle:** `/mnt/base-us/koreader/plugins/` (or `/mnt/us/koreader/plugins/`)
   - **Kobo:** `/mnt/onboard/.adds/koreader/plugins/`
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
