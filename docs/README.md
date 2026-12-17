# Autumn-G2 System Documentation

Autumn-G2 is an Even G2 HUD research client in the **Consumer Even Hub WebView**
phase. A Flutter Web app runs inside the Even Realities app (or the Even Hub
simulator) WebView, calls the Autumn AI API (or a local canned response), and
renders a nutshell-style split-view list on the glasses through the official
Even Hub JS bridge.

The Enterprise mobile SDK path is intentionally stubbed and untouched.

## Architecture

```
Phone UI (Flutter Web)
  lib/main.dart, lib/views/*
        │
        ▼
AppState (lib/app_state.dart)
  ├── AutumnApi ──► HttpAutumnApi / FixtureAutumnApi
  │                  lib/services/autumn/*
  └── HudController (lib/hud/)
        │
        ▼
GlassesService (abstract contract)
  lib/services/glasses/glasses_service.dart
        │
        ├── conditional import ──────────────────────────┐
        ▼                                                ▼
WebGlassesService (ACTIVE)                 MobileEnterpriseGlassesService (STUB)
  glasses_service_web.dart                   glasses_service_mobile.dart
        │
        ▼  dart:js_interop
window.EvenHubSDK (web/even_hub_sdk.js)
        │
        ▼  host bridge
Even Realities app / Even Hub simulator ──► G2 display (576 × 288) + input
```

- `glasses_factory.dart` picks the implementation with conditional imports:
  `dart.library.js_interop` → web, `dart.library.io` → mobile (stub).
- UI widgets and controllers never import `dart:js_interop`; all HUD and sensor
  calls go through `GlassesService` (and the web-only `HudRenderer` extension
  for multi-container page creation/rebuild).
- `web/index.html` loads `even_hub_sdk.js` before `flutter_bootstrap.js` so
  `window.EvenHubSDK` exists when Dart boots. The bundle is generated from
  `@evenrealities/even_hub_sdk` (currently `0.0.16`) with `npm run build:sdk`.
- `lib/models/hud_layout.dart` owns the 576 × 288 canvas constants and the JSON
  payload shape for page creation/rebuild.

## Current behavior

1. **Assistant tab** — prompt text field, status line, **Go**, result rows as
   tappable cards, and a **Glasses** card (bridge state, last input event,
   **Open HUD / Close HUD**).
2. **Result detail** — field cards with selectable values and sources, plus
   **Show on glasses** to open the HUD at that row.
3. **Settings tab** — Autumn API key, canned-response switch (default on),
   model tier (`ranger` / `scout` / `magpie`), glasses card, and fixture reload.
4. **Autumn task flow** — `POST /task` → poll `GET /task/{id}?wait=50` →
   `GET /task/{id}/output?limit=100`; rows are parsed into dynamic fields with
   `_sources` URLs. See [autumn.md](autumn.md).
5. **Glasses HUD** — split view (nav + live preview) for results and fields;
   full-screen value view. Scroll changes the selection in place with
   `textContainerUpgrade`; click drills in; double-click goes back or closes.
   See [hud-ui.md](hud-ui.md).
6. **Dev hooks** — `?autostart=1` runs the canned fixture on bridge connect and
   opens the HUD; `?demo=1` runs it in a plain browser tab for screenshots.

In a plain browser tab there is no host, so the service settles on
`browserPreview` and HUD calls are no-ops so the phone UI stays clickable.

## Contracts

`GlassesService` exposes:

- `requiresManualPairing`, `connectionState`, `inputEvents`
- `initialize()`
- `createStartupPage(containerId, containerName, content)`
- `updateText(containerId, containerName, content)`
- `shutdownPage()`, `dispose()`

`HudRenderer` (implemented by `WebGlassesService`) adds:

- `createPage(List<HudTextContainer>)` → `createStartUpPageContainer`
- `rebuildPage(List<HudTextContainer>)` → `rebuildPageContainer`

`GlassesInputEvent` carries `kind` (`system`, `text`, `list`), numeric `type`
(host event enum), `containerName`, optional list `index`/`itemName`, and a
human-readable `label`.

## Repository map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App shell: header + Assistant/Settings segmented nav |
| `lib/app_state.dart` | Bridge, settings, task flow, autostart/demo hooks |
| `lib/hud/hud_text.dart` | Windowed nav, preview/value formatting, truncation |
| `lib/hud/hud_controller.dart` | Results → fields → value navigation and HUD rendering |
| `lib/models/hud_layout.dart` | Canvas constants and container payload models |
| `lib/views/assistant_view.dart` | Prompt, status, results list, glasses card |
| `lib/views/result_detail_view.dart` | Field/source detail and **Show on glasses** |
| `lib/views/settings_view.dart` | API key, fixture toggle, tier, fixture reload |
| `lib/services/autumn/autumn_models.dart` | Task/row/cell parsing |
| `lib/services/autumn/autumn_api.dart` | `AutumnApi`, `HttpAutumnApi`, `FixtureAutumnApi` |
| `lib/services/glasses/glasses_service.dart` | Shared contract, events, `HudRenderer` |
| `lib/services/glasses/glasses_factory.dart` | Conditional import router |
| `lib/services/glasses/glasses_service_stub.dart` | Analyzer fallback |
| `lib/services/glasses/glasses_service_web.dart` | Active Even Hub JS bridge implementation |
| `lib/services/glasses/glasses_service_mobile.dart` | Enterprise stub — do not implement yet |
| `web/index.html` | Flutter web entrypoint; loads SDK bundle first |
| `web/even_hub_sdk.js` | Generated SDK IIFE bundle (`global EvenHubSDK`) |
| `web/dev/` | Local canned response (gitignored, stripped from release build) |
| `app.json` | Even Hub manifest |
| `test/` | Layout, text formatting, model parsing, and HUD controller tests |
| `assets/` | Phone and glasses screenshots used in the README |
| `AGENTS.md` | Guardrails for coding agents |
| `docs/` | System documentation (this folder) |
| `plan/` | Local-only plans/state (gitignored) |

See also:

- [autumn.md](autumn.md) — API flow, output row format, canned fixture
- [hud-ui.md](hud-ui.md) — split-view layout, controls, text limits, phone UI
- [even-hub-sdk.md](even-hub-sdk.md) — bridge API, container schema, events, gotchas
- [dev-loop.md](dev-loop.md) — toolchain, simulator automation, hardware QR, build/pack
