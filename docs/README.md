# Autumn-G2 System Documentation

Autumn-G2 is an Even G2 HUD research client in the **Consumer Even Hub WebView**
phase. A Flutter Web app runs inside the Even Realities app (or the Even Hub
simulator) WebView, saves local research **tasks**, calls the Autumn AI API (or
a local canned response), and renders a nutshell-style tasks → results → entry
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
- `lib/theme/autumn_theme.dart` owns nutshell's Light/Dark palette and type
  scale, Material theme, and Forui theme. `lib/widgets/autumn_widgets.dart`
  wraps Forui widgets and even-toolkit pixel icons in nutshell-style primitives
  (cards, yellow buttons, inputs, icon buttons, segmented control, empty state,
  status dot).
- `AppState` persists tasks/settings to `lib/services/storage/` (localStorage
  on web, memory fallback elsewhere): title/custom-title flag, prompts, rows,
  output kind, errors, messages/answer, remote row-count hints, timestamps,
  theme/layout/model tier, API key, and the canned/live (`autumn:use-fixture`)
  choice. In live mode, account tasks from `GET /task` are canonical; loaded
  output rows are lazily fetched per task and cached locally.

## Current behavior

1. **Tasks tab** (top-level phone view) — **New task** button + compact task
   list. New tasks get `task-n (YYYY-MM-DD)` defaults and open immediately;
   the first prompt names the task unless it was renamed first (custom titles
   are never overridden).
2. **Task view (nested chat + results stub)** — back/rename header. The outer
   chat layer keeps a fixed-height **Results** stub card at the top in its own
   layout row (no "Artifact" label): primary `Results` text with the count in
   a smaller secondary font, plus a scrollable peek of compact entry rows
   built from the same company/person headers and a small drop shadow. The
   header overlays the rows as an opaque-to-blurred gradient; list top/bottom
   padding keeps the first row clear on open and lets rows fade/blur under the
   edges rather than hard-cutting. The card does not grow with results
   (single-entry fill deferred). Tapping it opens its own nested detail view
   (header subtitle shows `Results · N`; back arrow returns to chat; no chat
   UI/composer there) containing the full inline accordion in one card
   (first expanded by default). Entry headers show only two fields — the name
   plus the first following field (or name + headline for people profiles) —
   and the expanded body omits anything already shown in the header. Field
   rows stay inline when they fit on one line and fall back to label-above-value
   when they wrap; field labels are humanized (`rule_` stripped, underscores as
   spaces), `rule_*` fields render in a section at the bottom after a divider:
   `match` rows collapse to a right-aligned green check icon, `not match` shows
   a red X, and other values pass through as text.
   URLs in field values, sources, and profile sections are underlined and open
   externally on tap. Company rows use a contained logo thumbnail with
   initials fallback; people rows use a headshot/initials fallback with name +
   headline, and expanded profiles put `LOCATION:` at the top of the body
   followed by about prose, Experience/Education/Notes bullets, clickable Links,
   and extras. Entry headers show only the collapse chevron; >4 entries add an
   opaque **Collapse all** / **Expand all** pill bottom-left and keep the glasses
   toggle bottom-right). The outer chat layer below the
   stub holds user prompt bubbles (the only boxed chat messages, using the
   subtle surface/border style), unboxed markdown-rendered assistant responses
   (or an unboxed live task status row while running), error card, and the
   rounded composer that floats over scrolling chat content without an opaque
   footer. Standby is
   one line: **+** inline with `Message Autumn...`; focusing/typing/attaching
   expands upward (up to 6 lines) with model picker + **↑** send in the footer
   and file-stub attachment tiles above. A persistent glasses toggle sits above
   the composer on the right: shows the first expanded/first entry on the
   glasses (connecting if needed), and pressing it while the HUD is open hides
   the HUD page without disconnecting (tapping again shows it). A
   clear-to-blurred bottom fade scrim reduces visual noise behind the composer.
3. **Task visibility + AI responses (phone only)** — in the outer chat layer,
   every saved prompt renders as a right-aligned bubble; `TaskActivityCard`
   below the results stub shows live status while running with animated `.`
   `..` `...` dots (nutshell-G2 style), progress rows/target, optional
   tool-call count and credits, and latest message. When idle, assistant
   responses (message events in the last 100 events + latest
   `message`/`answer`) render unboxed, left-aligned, markdown-formatted, with
   tool/credit/elapsed meta. User prompts are right-aligned in subtle
   surface/border bubbles. Autumn-style **activity groups** appear directly in
   the chat (plain
   collapsible summary rows like `Thought, ran commands, used tools, updated
   files`); expanding shows indented thought/command/file/plan/tool rows with
   icons, and tapping an entry reveals raw args/result detail. The public API
   exposes only the last 100 events and latest status message, so turns
   outside that window cannot be reconstructed. `HttpAutumnApi.wait`
   reports status updates through an `onUpdate` callback; `getTask` fetches the
   status/events/prompts for live tasks.
4. **Composer model picker + attachments** — Ranger/Scout/Magpie with the
   selected tier first and accent-highlighted in a compact dropdown sized to
   the largest label, persisted selection, removable file-stub tiles for
   `.csv`/`.txt`/`.md`/`.markdown`; live uploads use draft → `/upload` →
   `/task` `input_files`. No model status endpoint exists, so no status bars.
5. **Settings tab** — Autumn API key input with a **Sign in or sign up for an
   API key** link to `https://platform.autumn.ai` (saved locally, masked key +
   copy/remove, usage from `GET /credits`, plan shown inline with the Autumn API
   header), canned-response switch (loads the graph theory, doctoral tree, and
   people sample tasks together), Glasses card with a single **Connect**
   control, persisted Glasses layout controls (menu width default 160 px +
   preview chars default 330), and fixture reload.
6. **Header** — compact nutshell-style bar on the Tasks root only, with a
   theme toggle cycling Light → Dark → System (default Dark) and a Settings
   gear. Task view and Settings hide these icons for extra space; Task has its
   own back/rename header and Settings has its own back header.
7. **Autumn task flow** — `GET /task?limit=50` → tasks list (live mode) with
   lazy `GET /task/{id}?wait=0` + `GET /task/{id}/output?limit=100` (prompts,
   response, tool/credit meta, rows, optional schema); new runs use
   `POST /task` → poll `GET /task/{id}?wait=50` →
   `GET /task/{id}/output?limit=100`. Rows are parsed into dynamic fields with
   `_sources` URLs and `output.kind` (`research` / `person` / `company`);
   optional `output.schema` + `schema_order` feeds the additive
   `AutumnEntryScaffold` (title/image/summary + explicit ordered fields) so
   unknown research schemas need no hardcoded model. Live browser calls need
   the local dev proxy (`npm run proxy` + `npm run dev:live`) or an allowed
   CORS origin; see [autumn.md](autumn.md).
8. **Profile layout** — `person` rows map through `AutumnProfileSchema` to a
   headshot + name/headline header (expanded phone body starts with the
   `LOCATION:` line, no longer repeated in the header), about prose,
   experience/education/notes sections, clickable links and inline extras on
   phone and glasses; the canned profile fixture is seeded alongside the other
   sample tasks and selectable initially with `?profile=1`.
9. **Glasses HUD** — tasks split view → task results split view (nav + live
   preview; no counter there) → entry page with a pinned header (always name +
   first following param, even without an image) and its own top-right
   `counter`, with every other field in one native-scroll body container.
   Results previews mirror the entry header for every template with the body
   truncated to the Preview chars setting + 7-line window (`...`) so swipes
   move rows; click expands the preview to the full scrollable entry text,
   draws a border around the preview pane, and dims/thins the menu border; click
   again opens the full entry view (the Tasks preview stays the compact task
   summary). Full entry and chat content is never faked with line-window swaps;
   host-native scrolling handles overflow; full-screen entries advance to the
   next entry at the bottom boundary and expanded preview focus advances to the
   next/previous entry while keeping focus. Chat is a single scrollable history
   container above a dimmer
   full-size footer frame; no image masks are used there. Chat history ends
   exactly at the footer top (224px) and wrapped chat lines align under the
   turn text with three-space indentation. The Tasks/Results nav
   menus use an experimental ordered-dithered raw grayscale gradient
   underneath the nav at top and bottom (64px, inset 1px, hugging the rounded
   border): max-brightness white pixels at the edge thin to black holes
   inward, matching the max-brightness nav text so the dots blend with text
   instead of appearing as a cover layer. Full-screen entries
   advance to the next entry at the bottom scroll boundary; expanded preview
   focus does the same while keeping focus and updating the menu. While the
   preview is collapsed, an invisible full-canvas `capture` text box is the
   event-capture container so menu scrolling updates the preview without host
   scroll movement; expanding moves capture to the preview body for native
   scrolling. Preview text wraps at the preview column width in both states so
   it does not shift or pick up unexpected host wrapping. Both split menus use
   border 1, radius 4, padding 6 on-screen. The contextual menu (`menuObject`)
   stays flat with New Task + Select Model; Select Model opens a separate
   on-screen `model-picker` container for Ranger/Scout/Magpie (model names
   only, `>` selection pointer, active tier bracketed; shared with the phone
   composer picker). Task switching stays on-screen, letting the task
   menu start at y=0. Selection changes use `textContainerUpgrade`; click
   drills in; double-click backs up (it no longer powers off the display).
   Person profiles/company logos use fixed image containers (rounded corners
   baked into filtered 64×64 PNGs). Entry text wraps at 62 columns. See
   [hud-ui.md](hud-ui.md).
10. **Dev hooks** — canned mode auto-seeds all three local fixtures together
    when no saved task has rows: Cascadia graph theory (16 rows), sample
    doctoral ancestry (15 rows), and the people profile sample (12 rows).
    Connecting the bridge always opens the HUD tasks list. `?seed=1` forces
    that seed step explicitly; `?profile=1` / `?doctoral=1` select that sample
    initially; `?demo=1` runs the selected fixture in a task view in a plain
    browser tab (default graph theory); `?reset=1` clears saved tasks before
    hooks. The longer 16/15-row result lists show centered `↑` / `↓` overflow
    arrows while scrolling.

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

- `createPage(List<HudTextContainer>, {menuItems})` / `rebuildPage(...)` →
  `createStartUpPageContainer` / `rebuildPageContainer` (menu payload included)

`HudImageRenderer` (also `WebGlassesService`, kept separate from the mobile
stub) adds:

- `createImagePage(HudPage)` / `rebuildImagePage(HudPage)` → page payload with
  text + `imageObject` + optional `menuObject`, then image send
- `updateImageRawData(HudImageData)` → `updateImageRawData` (raw grayscale
  `number[]` pixels for
  profile/logo images)

`GlassesInputEvent` carries `kind` (`system`, `text`, `list`, `menu`), numeric
`type` (host event enum or menu item ID), `containerName`, optional list
`index`/`itemName`, and a human-readable `label`.

`HudTextContainer` / `HudImageContainer` / `HudMenuItem` page payloads drive
the HUD (including contextual `menuObject` items):
`HudController` exposes `openTasks`, `showTaskResults`, and the original
direct-results helpers used by tests. Screens are `HudScreen.tasks`,
`HudScreen.results`, and `HudScreen.entry`.

## Repository map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App shell: theme mode, compact header, tasks/task switch |
| `lib/app_state.dart` | Tasks, bridge, theme, settings, task flow, dev hooks |
| `lib/models/saved_task.dart` | Saved task model (rows, prompts, title flags) |
| `lib/theme/autumn_theme.dart` | Nutshell Light/Dark palette tokens, typography, Material/Forui themes |
| `lib/widgets/autumn_widgets.dart` | Shared nutshell-style Forui-based UI primitives |
| `lib/widgets/glasses_card.dart` | Settings Glasses card with Connect control |
| `lib/widgets/profile_headshot.dart` | Shared phone headshot/company-logo thumbnail with initials fallback |
| `lib/hud/hud_text.dart` | Windowed nav, task/results/profile previews, entry/profile pages, footer divider animations |
| `lib/hud/hud_controller.dart` | Tasks ↔ results ↔ entry navigation, profile images, HUD rendering |
| `lib/models/hud_layout.dart` | Canvas constants, text/image containers, page payloads |
| `lib/views/tasks_view.dart` | Top-level task list and **New task** button |
| `lib/views/task_view.dart` | Task header, collapsible entries + inline detail, growing composer |
| `lib/views/settings_view.dart` | API key/usage/plan, canned toggle, layout, reload |
| `lib/services/autumn/autumn_models.dart` | Task/row/cell/event/activity/upload/credits parsing |
| `lib/services/autumn/autumn_schema.dart` | Optional `output.schema` / `schema_order` parser |
| `lib/services/autumn/entry_scaffold.dart` | Schema-agnostic title/image/summary + ordered fields scaffold |
| `lib/services/autumn/autumn_api.dart` | `AutumnApi`, `HttpAutumnApi`, `FixtureAutumnApi` (tasks + uploads) |
| `lib/services/autumn/autumn_attachments.dart` | Supported upload types, 10 MB limit, pending file model |
| `lib/services/autumn/autumn_model_tiers.dart` | Ranger/Scout/Magpie tier labels + ids |
| `lib/services/autumn/autumn_credits.dart` | `GET /credits` client for key/usage |
| `lib/services/autumn/profile_schema.dart` | Alias-based person profile schema template |
| `lib/services/autumn/company_schema.dart` | Company logo/location/description aliases + initials |
| `lib/services/images/image_loader.dart` | Headshot fetch/cache for HUD image containers |
| `lib/services/images/glasses_image_filter.dart` | Face/logo monotone preprocessing for 4-bit glasses display |
| `lib/services/storage/` | Persisted settings store (`localStorage` web / memory fallback) |
| `lib/services/glasses/glasses_service.dart` | Shared contract, events, `HudRenderer`, `HudImageRenderer` |
| `lib/services/glasses/glasses_factory.dart` | Conditional import router |
| `lib/services/glasses/glasses_service_stub.dart` | Analyzer fallback |
| `lib/services/glasses/glasses_service_web.dart` | Active Even Hub JS bridge implementation |
| `lib/services/glasses/glasses_service_mobile.dart` | Enterprise stub — do not implement yet |
| `web/index.html` | Flutter web entrypoint; loads SDK bundle first |
| `web/even_hub_sdk.js` | Generated SDK IIFE bundle (`global EvenHubSDK`) |
| `web/dev/` | Local canned responses + profile headshots + company logos (gitignored, stripped from release) |
| `assets/icons/` | Selected even-toolkit pixel-art SVGs (+ MIT license) |
| `app.json` | Even Hub manifest |
| `test/` | Tasks, layout, text/entry formatting, profile schema, credits, HUD controller tests |
| `assets/` | Phone and glasses screenshots used in the README |
| `AGENTS.md` | Guardrails for coding agents |
| `docs/` | System documentation (this folder) |
| `docs/backlog.md` | Backlog work items (schema-driven layout scaffold, etc.) |
| `plan/` | Local-only plans/state (gitignored) |

See also:

- [autumn.md](autumn.md) — API flow, output row format, canned fixture
- [hud-ui.md](hud-ui.md) — tasks/results/entry HUD layout, controls, text limits, phone UI
- [even-hub-sdk.md](even-hub-sdk.md) — bridge API, container schema, events, gotchas
- [dev-loop.md](dev-loop.md) — toolchain, simulator automation, hardware QR, build/pack
- [backlog.md](backlog.md) — future work items
