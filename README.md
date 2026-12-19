# StrataWeb — Material You Status Monitor for Strata

**English** | [简体中文](README.zh-CN.md)

A minimalist, **Material You (Material Design 3)** real-time status monitoring dashboard built for [Strata](https://github.com/Niko1221/Strata) local LLM inference servers.

It replaces Strata's default chat-heavy web interface (`serve/web/index.html`) with a pure telemetry & monitoring dashboard packaged as a **single self-contained offline HTML file** — requiring **zero backend `.py` changes** and **zero external CDN dependencies**.

![StrataWeb Dashboard Preview](docs/assets/dashboard-preview.png)

---

## ✨ Features

- **Authentic Material You (Material Design 3) Dynamic Color**
  - Powered by `@material/material-color-utilities` (`Hct`, `SchemeTonalSpot`, `MaterialDynamicColors`, `Blend.harmonize`).
  - Defaults to following system dark/light preference (`prefers-color-scheme`), with manual Dark / Light override.
  - 4 curated seed palettes (Indigo, Sage, Terracotta, Ocean) plus a custom color picker, with smooth tonal color transitions.
- **Single-File Offline Deployment**
  - Built with `vite-plugin-singlefile` so all Vue, Vuetify, ECharts, and MDI SVG icons are inlined into one `dist/index.html`, fully compatible with Strata's `serve/webfiles.py` static file allowlist.
  - Preserves `/api-monitor` (`monitor.html`) untouched.
- **Real-Time Model & Multi-Slot Telemetry**
  - Live **Model State** card supporting multi-slot concurrent batching (`--batch N`), solo fast-path detection, `Idle` / `Prefill` / `Thinking` / `Generating` / `Loading` / `Unloading` / `Unloaded` / `Queued` / `Image` / `Session Save & Restore` states with animated status chips.
  - Standalone **Load / Unload Model** control (`POST /load`, `POST /unload`) with confirmation dialog and busy protection.
- **Core KPI Cards & Interactive ECharts**
  - **6 KPI Cards**: Inference Speed (Decode / Prefill), GPU VRAM & Expert Residency, System RAM, Expert VRAM Hit / KV Reuse Rate, Conversation Cache (parked sessions), and Draft Acceleration (DFlash2 / MTP).
  - **5 Interactive Charts**:
    1. Inference Speed Trend (Decode & Prefill tok/s)
    2. Real-Time Resource Usage (60-slot rolling VRAM / RAM in GiB or %)
    3. CPU / GPU Utilization (60-slot rolling %)
    4. GPU Temperature & Power (60-slot rolling °C / W)
    5. Cache & Draft Efficiency (Expert Hit, KV Reuse, Draft Acceptance %)
  - **Paginated Recent Requests Table**: Scrollbar-free pagination on desktop and native stacked Material You cards on mobile.
- **Responsive & Mobile-First (Android / Desktop)**
  - Widescreen Bento layout (`>= 1360px`) and touch-friendly Android layout with `viewport-fit=cover`, dynamic `theme-color`, and zero horizontal overflow.
- **i18n & Persistent Settings**
  - Built-in **English / Simplified Chinese** localization with automatic browser language detection.
  - Persists language, theme mode, seed color, polling interval (`1s` / `2s` / `5s`), pause state, GiB/% unit, and optional `Bearer` API key in `localStorage`.

---

## 🚀 Quick Start

### Option A: Standalone One-Line Deploy (No Node.js Required)

Both `apply.ps1` and `apply.sh` work standalone — they auto-detect your Strata installation (PATH, standard installer, Scoop, Chocolatey, Winget, Homebrew) and automatically download the latest `index.html` from GitHub Releases:

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/EdgeAtZero/StrataWeb/main/apply.ps1 | iex
```

**Linux / macOS / Git Bash:**

```bash
curl -fsSL https://raw.githubusercontent.com/EdgeAtZero/StrataWeb/main/apply.sh | bash
```

*(You can also download `apply.ps1` / `apply.sh` alone and run `.\apply.ps1 -Download` or `./apply.sh --download`, or pass `-Version v1.0.0` / `--version v1.0.0` for a specific release.)*

### Option B: Build from Source

#### Prerequisites

- Node.js `>= 18`
- A running local Strata instance

#### Install & Build

```bash
npm install
npm run build
```

The single-file output is generated at `dist/index.html`.

#### Deploy from Cloned Repository

##### Windows (PowerShell)

Use [apply.ps1](apply.ps1) to build, back up Strata's original `index.html`, and deploy automatically without restarting Strata:

```powershell
# Build and deploy (auto-detects PATH, standard installer, Scoop, Chocolatey, Winget, or STRATA_WEB_DIR)
.\apply.ps1 -Build

# Deploy an existing dist\index.html without rebuilding
.\apply.ps1

# Force download latest GitHub Release instead of local build
.\apply.ps1 -Download

# Deploy to a custom Strata web directory
.\apply.ps1 -Build -TargetDir "path\to\strata\control\serve\web"

# Restore Strata's original index.html from backup
.\apply.ps1 -Restore
```

##### Linux / macOS / Git Bash

Use [apply.sh](apply.sh) to build, download, back up, and deploy:

```bash
chmod +x apply.sh

# Build and deploy (auto-detects PATH / common paths, or pass --target-dir / STRATA_WEB_DIR)
./apply.sh --build

# Force download latest GitHub Release instead of local build
./apply.sh --download

# Deploy to a custom Strata web directory
./apply.sh --target-dir "/path/to/strata/control/serve/web"

# Restore Strata's original index.html from backup
./apply.sh --restore
```

Then open your Strata server URL (default: `http://127.0.0.1:8080/`) in your browser.

---

## 🔌 Strata API Endpoints Used

| Endpoint | Purpose |
| :--- | :--- |
| `GET /health` | Service health, model name, max context, loaded state |
| `GET /v1/status` | Engine version, uptime, concurrency, active in-flight count, GPU/RAM snapshot |
| `GET /metrics?requests=all` | Live inference & per-slot state, request history, expert/KV/conversation cache, hardware telemetry & history |
| `GET /api/requests` | Automatic fallback for request history if `/metrics` is unavailable |
| `POST /load` / `POST /unload` | Load or unload the model on demand |

Optional `Authorization: Bearer <apiKey>` headers are supported and configurable in the **Settings** dialog.

---

## 🛠️ Tech Stack

- **Framework**: [Vue 3](https://vuejs.org/) + [Vite 6](https://vite.dev/)
- **UI & Material Design 3**: [Vuetify](https://vuetifyjs.com/) (MD3 Blueprint) + [`@material/material-color-utilities`](https://github.com/material-foundation/material-color-utilities) + `@mdi/js`
- **Charts**: [Apache ECharts 6](https://echarts.apache.org/) + `vue-echarts`
- **Bundling**: [`vite-plugin-singlefile`](https://github.com/richardtallent/vite-plugin-singlefile)

---

## 📁 Project Structure

```text
StrataWeb/
├── apply.ps1                        # One-click build / deploy / restore script (Windows)
├── apply.sh                         # One-click build / deploy / restore script (Linux/macOS)
├── index.html                       # Entry HTML with flash-free theme boot script
├── vite.config.js                   # Vite + Vuetify + single-file build config
├── docs/
│   └── assets/
│       ├── dashboard-preview.png    # English README preview screenshot
│       └── dashboard-preview-zh.png # Chinese README preview screenshot
└── src/
    ├── App.vue                      # Main layout & telemetry wiring
    ├── main.js                      # App bootstrap & tree-shaken ECharts setup
    ├── plugins/vuetify.js           # Vuetify MD3 blueprint configuration
    ├── styles/app.css               # M3 type scale, tonal surfaces & transitions
    ├── utils/format.js              # Number, token, context & time formatters
    ├── composables/
    │   ├── useM3Theme.js            # Dynamic HCT Material You palette engine
    │   ├── useI18n.js               # zh-CN / en localization
    │   └── useStrataMonitor.js      # Polling, ring buffer & model load/unload
    └── components/
        ├── TopStatusBar.vue         # Minimal header + Load/Unload & Settings actions
        ├── ModelStateCard.vue       # Live global & multi-slot state monitor
        ├── KpiCardsGrid.vue         # 6-card telemetry KPI grid
        ├── ChartsSection.vue        # 5 interactive ECharts panels
        ├── RecentRequestsTable.vue  # Paginated table (desktop) / cards (mobile)
        ├── SettingsDialog.vue       # Theme, polling & API key configuration
        ├── M3SegmentedButton.vue    # MD3 outlined segmented button
        └── M3Switch.vue             # MD3 pill switch
```

---

## 📄 License

This project is licensed under the [MIT License](LICENSE).
