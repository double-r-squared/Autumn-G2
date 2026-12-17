# Autumn-G2 System Documentation

Autumn-G2 is an Even G2 HUD research client in the **Consumer Even Hub WebView**
phase. A Flutter Web app runs inside the Even Realities app (or the Even Hub
simulator) WebView, saves local research **cases**, calls the Autumn AI API (or
a local canned response), and renders a nutshell-style cases → results → entry
flow on the glasses through the official Even Hub JS bridge.

The Enterprise mobile SDK path is intentionally stubbed and untouched.

## Architecture

```
Phone UI (Flutter Web + Forui)
  lib/main.dart, lib/views/*, lib/widgets/*, lib/theme/*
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
- `lib/theme/autumn_theme.dart` owns nutshell's palette/type scale plus an
  Autumn palette sampled from autumn.ai's site, Material theme, and Forui
  theme. `lib/widgets/autumn_widgets.dart` wraps Forui widgets and
  even-toolkit pixel icons in nutshell-style primitives (cards, yellow buttons,
  inputs, icon buttons, segmented control, empty state, status dot).
- `AppState` persists cases to `lib/services/storage/` (localStorage on web,
  memory fallback elsewhere): title/custom-title flag, prompts, rows, output
  kind, errors, timestamps.

## Current behavior

1. **Cases tab** (top-level phone view) — **New case** button + compact case
   list. New cases get `case-n (YYYY-MM-DD)` defaults and open immediately;
   the first prompt names the case unless it was renamed first (custom titles
   are never overridden).
2. **Case view** — back/rename header, entries list (cards for 1–2 rows,
   dense single-card rows for >2; company rows with location right of the name
   and a one-line description; people rows with 32/44px headshots), error card,
   and a bottom chat composer with inline circular send button. No old prompt
   card or Results heading.
3. **Result detail** — back header, field/source cards, sources list, and
   **Show on glasses**; person profiles render the headshot/name/headline
   header, inline `LOCATION:`, about prose, Experience / Education / Notes
   sections, Links, and extras.
4. **Settings tab** — Autumn API key (saved locally, masked key + copy/remove,
   usage from `GET /credits`, plan), canned-response switch, **Canned sample**
   (Companies / Profile), model tier (`ranger` / `scout` / `magpie`), Glasses
   card, persisted Glasses layout controls (menu width + preview chars), and
   fixture reload.
5. **Header** — compact nutshell-style bar with a theme toggle cycling
   Light → Dark → Autumn → System (default Light) and a Settings/Assistant icon
   button. The Autumn palette uses autumn.ai's cream/espresso/orange tokens.
6. **Autumn task flow** — `POST /task` → poll `GET /task/{id}?wait=50` →
   `GET /task/{id}/output?limit=100`; rows are parsed into dynamic fields with
   `_sources` URLs and `output.kind` (`research` / `person` / `company`). See
   [autumn.md](autumn.md).
7. **Profile layout** — `person` rows map through `AutumnProfileSchema` to a
   headshot + name/headline header, inline `LOCATION:`, about prose,
   experience/education/notes sections, links and inline extras on phone and
   glasses; canned profile fixture selectable in Settings or `?profile=1`.
8. **Glasses HUD** — cases split view → case results split view (nav + live
   preview) → single full-screen entry page, paginated when needed with
   continuous cross-entry scrolling. Selection/page changes use
   `textContainerUpgrade`; click drills in; double-click backs up one level or
   closes from cases. Person profiles add a pinned headshot image container
   (`updateImageRawData`). See [hud-ui.md](hud-ui.md).
9. **Dev hooks** — `?autostart=1` runs the canned fixture on bridge connect and
   opens the HUD cases list; `?profile=1` selects the profile sample;
   `?demo=1` opens the fixture in a case view in a plain browser tab;
   `?reset=1` clears saved cases before hooks.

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

`HudImageRenderer` (also `WebGlassesService`, kept separate from the mobile
stub) adds:

- `createImagePage(HudPage)` / `rebuildImagePage(HudPage)` → page payload with
  text + `imageObject`, then image send
- `updateImageRawData(HudImageData)` → `updateImageRawData` (base64 PNG bytes)

`GlassesInputEvent` carries `kind` (`system`, `text`, `list`), numeric `type`
(host event enum), `containerName`, optional list `index`/`itemName`, and a
human-readable `label`.

`HudTextContainer` / `HudImageContainer` page payloads drive the HUD:
`HudController` exposes `openCases`, `showCaseResults`, and the original
direct-results helpers used by tests. Screens are `HudScreen.cases`,
`HudScreen.results`, and `HudScreen.entry`.

## Repository map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App shell: theme mode, compact header, cases/case switch |
| `lib/app_state.dart` | Cases, bridge, theme, settings, task flow, dev hooks |
| `lib/models/autumn_case.dart` | Saved case model (rows, prompts, title flags) |
| `lib/theme/autumn_theme.dart` | Nutshell + Autumn palette tokens, typography, Material/Forui themes |
| `lib/widgets/autumn_widgets.dart` | Shared nutshell-style Forui-based UI primitives |
| `lib/widgets/glasses_card.dart` | Shared Glasses bridge + HUD open/close card |
| `lib/widgets/profile_headshot.dart` | Phone headshot image with initials fallback |
| `lib/hud/hud_text.dart` | Windowed nav, case/results/profile previews, entry/profile pages |
| `lib/hud/hud_controller.dart` | Cases ↔ results ↔ entry navigation, profile images, HUD rendering |
| `lib/models/hud_layout.dart` | Canvas constants, text/image containers, page payloads |
| `lib/views/cases_view.dart` | Top-level case list and **New case** button |
| `lib/views/case_view.dart` | Case header, card/dense entry list, bottom chat composer |
| `lib/views/result_detail_view.dart` | Field/source detail, profile detail, **Show on glasses** |
| `lib/views/settings_view.dart` | API key/usage, canned sample/toggle, tier, layout, reload |
| `lib/services/autumn/autumn_models.dart` | Task/row/cell/credits parsing |
| `lib/services/autumn/autumn_api.dart` | `AutumnApi`, `HttpAutumnApi`, `FixtureAutumnApi` |
| `lib/services/autumn/autumn_credits.dart` | `GET /credits` client for key/usage |
| `lib/services/autumn/profile_schema.dart` | Alias-based person profile schema template |
| `lib/services/images/image_loader.dart` | Headshot fetch/cache for HUD image containers |
| `lib/services/storage/` | Persisted settings store (`localStorage` web / memory fallback) |
| `lib/services/glasses/glasses_service.dart` | Shared contract, events, `HudRenderer`, `HudImageRenderer` |
| `lib/services/glasses/glasses_factory.dart` | Conditional import router |
| `lib/services/glasses/glasses_service_stub.dart` | Analyzer fallback |
| `lib/services/glasses/glasses_service_web.dart` | Active Even Hub JS bridge implementation |
| `lib/services/glasses/glasses_service_mobile.dart` | Enterprise stub — do not implement yet |
| `web/index.html` | Flutter web entrypoint; loads SDK bundle first |
| `web/even_hub_sdk.js` | Generated SDK IIFE bundle (`global EvenHubSDK`) |
| `web/dev/` | Local canned responses + profile headshots (gitignored, stripped from release) |
| `assets/icons/` | Selected even-toolkit pixel-art SVGs (+ MIT license) |
| `app.json` | Even Hub manifest |
| `test/` | Cases, layout, text/entry formatting, profile schema, credits, HUD controller tests |
| `assets/` | Phone and glasses screenshots used in the README |
| `AGENTS.md` | Guardrails for coding agents |
| `docs/` | System documentation (this folder) |
| `docs/backlog.md` | Backlog work items (schema-driven layout scaffold, etc.) |
| `plan/` | Local-only plans/state (gitignored) |

See also:

- [autumn.md](autumn.md) — API flow, output row format, canned fixture
- [hud-ui.md](hud-ui.md) — cases/results/entry HUD layout, controls, text limits, phone UI
- [even-hub-sdk.md](even-hub-sdk.md) — bridge API, container schema, events, gotchas
- [dev-loop.md](dev-loop.md) — toolchain, simulator automation, hardware QR, build/pack
- [backlog.md](backlog.md) — future work items
