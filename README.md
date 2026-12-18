# Autumn-G2

Autumn G2 turns Even G2 glasses into a research results viewer. A Flutter Web
app runs inside the Even Realities app (Consumer Even Hub WebView) and drives
the 576 × 288 HUD through the official Even Hub JS bridge. It calls the Autumn
AI API, with local canned responses for token-free development. The Enterprise
mobile SDK path is intentionally stubbed for later.

The phone UI keeps nutshell-G2's compact icon header and Forui styling, now
organized around saved **tasks**: a task list with a **New task** button, and a
task view with collapsible entry rows plus a growing AI-chat composer at the
bottom (attachments, model picker, send). Tasks, results, prompts, theme, API
key, and layout knobs persist locally. A third warm **Autumn** theme adds
autumn.ai's cream/espresso/orange palette alongside Light, Dark, and System.

| Tasks (Light) | Task chat layer with results stub + composer |
| --- | --- |
| ![Autumn G2 tasks list](assets/screenshot.png) | ![Autumn G2 task chat with artifact stub](assets/screenshot-case.png) |

## Tasks and chat

- The top phone screen lists tasks as compact rows and has **New task** at the
  top. A new task opens immediately with a default name like
  `task-1 (2026-12-17)`.
- The first prompt names the task; renaming any time sets a custom name that
  later prompts never override. The task header has back and rename controls.
- Each task opens on a **chat layer**: a fixed-height **Results** stub card
  sits at the top in its own row, headed by `Results` with the result count in
  a smaller secondary font (and no "Artifact" label). It contains a scrollable
  peek of the compact entry rows (company logo/name/location/description or
  person headshot/name/headline) with a small drop shadow. The header overlays
  the rows as an opaque-to-blurred gradient, while the list starts with top
  padding (and ends with bottom padding) so the first row is clear on open and
  rows blur/fade under the top and bottom edges instead of hard-cutting. The
  card stays the same height regardless of result count (even with one result;
  a special single-entry fill is deferred). Below it, the chat area fills the
  remaining column with the latest user prompt bubble and Autumn's chat thread:
  task visibility card while running, then an assistant response bubble when
  idle.
- Tapping the Results stub opens a nested detail view (header subtitle shows
  `Results · N`) with the full expandable entry accordion (company/person rows
  expand inline to fields, sources, or the complete profile) and no chat
  composer. Its header back arrow collapses the list back into the stub card
  on the outer chat layer; with more than 4 entries a small translucent
  **Collapse all** / **Expand all** pill floats at the bottom-left and the
  glasses toggle floats at the bottom-right. Entry headers show only the
  collapse chevron.
- The rounded chat composer floats over the scrolling entries with a
  transparent surround and a clear-to-blurred fade scrim underneath. In standby
  it is one line: **+** inline with `Message Autumn...`; focusing/typing or
  attaching files expands it upward (up to 6 lines) and reveals the model
  picker + circular **↑** send button in the bottom-right footer. Attached files
  appear above the text as file-stub tiles with extension, name, size, and
  remove control. A persistent glasses toggle floats above the composer on the
  right: tapping shows the first expanded/first entry on the glasses (connecting
  if needed) and tapping again while the HUD is open hides the glasses page
  without disconnecting. The model dropdown lists all tiers with the selected
  tier first highlighted, sized to its largest label with equal padding; the
  selection persists. The old prompt card and **Results** heading are gone.
- Theme toggle and Settings gear appear only on the Tasks root screen; task
  view and Settings use their own headers for more vertical space.

| People results (photos + initials fallback) | People profile in nested detail view |
| --- | --- |
| ![People results with headshots and initials](assets/screenshot-people-list.png) | ![People profile on the phone](assets/screenshot-people.png) |

| Settings, credits & layout | Autumn theme |
| --- | --- |
| ![Autumn G2 Settings with API key, credits bar, and Glasses layout](assets/screenshot-settings.png) | ![Autumn G2 tasks in the Autumn theme](assets/screenshot-autumn.png) |

## On the glasses

The HUD has three levels: the **tasks** list (nav + task preview), a task's
**results** split view (nav + selected entry preview), and the full-screen
**entry**. Scroll to move through tasks/rows/pages, tap to open, double-tap to
go back one level; double-tap on the tasks screen closes the HUD. Opening the
HUD normally lands on the task list; **Show on glasses** from a result opens
that task's results at the chosen row. The root tasks view puts an all-caps
**TASKS** label above the menu box (no task-level `i/total` counter). The right
preview keeps the task name to one line (cut with `...` if needed), puts the
result count on the second line underneath, and lists just a few result names
so it never overflows or shows a scrollbar. Long task/result lists window with
centered **↑** / **↓** arrows showing more entries above or below (matching
nutshell-G2).

![Glasses tasks list](assets/glasses-cases.png)

**Results** — row titles on the left, selected row summary on the right.

![Results screen, first row](assets/glasses-results.png)

**Entry** — tap a row to open all fields and sources on one flat, scrollable
page. Scrolling past an entry's bottom flows to the next entry's top; scrolling
up past the top flows to the previous entry's bottom.

![Entry screen, all fields](assets/glasses-entry.png)

## People profiles

Person rows (`output.kind: "person"`) use a schema template that maps flat
Autumn schema columns onto a profile layout: a small headshot beside the name
and headline, inline `LOCATION:` metadata, about prose, experience, education,
notes, and links. On the glasses the headshot renders in an image container
pinned next to the name header while the profile body pages below. Results
rows and the split-view preview use the profile schema formatting too.

Canned sample: **Settings → Canned sample → Profile** (or add `&profile=1` to
the URL). The fixture has 12 people: Claude Shannon, Grace Hopper, Alan Turing,
Ada Lovelace, Marie Curie, and Albert Einstein use local, lightly preprocessed
grayscale headshots, while six more scientists/mathematicians use initials
fallbacks. The 12 rows overflow so the list exercises the **↑** / **↓** arrows
and shows both photo and fallback representations.

![People profile on the glasses](assets/glasses-profile.png)

## What works

- Tasks layer: saved local tasks with title/prompts/rows/output kind, default
  `task-n (date)` naming, rename, first-prompt titling (unless renamed first),
  inline expanded entry details, and navigation back to the task list.
- Live task sync: when **Use canned response** is off and a key is saved, the
  Tasks root loads account tasks from `GET /task` (with a Live account
  Refresh action and error/retry state), shows cached row counts, and lazily
  fetches `GET /task/{id}` + `GET /task/{id}/output` when a task is opened.
  Opening a live task populates the chat with the ask(s) from `spec.brief` +
  `queued_messages`, assistant responses (any `message` events present plus
  the latest `message`/`answer`), and **activity groups** modeled on Autumn's
  native chat UI: plain collapsible rows summarized as `Thought, ran commands,
  used tools, updated files` (grouped per turn from the event feed).
  Expanding shows indented rows with icons for thoughts, `Ran …` commands,
  saved/updated table rows, plan updates, and used-tool summaries; tapping a
  row reveals raw args/result details. A compact tool-call/credit/elapsed meta
  line sits in the assistant bubble. The public task API exposes only the
  latest status message and the last 100 events; older assistant turns are not
  returned by the API.
  Live runs adopt the server task ID and follow-up prompts pass `task_id`; the
  canned/live choice persists under `autumn:use-fixture`. In live mode, server
  tasks are the canonical list (with an unsynced active New task preserved
  until sent).
- Additive schema scaffold: no per-schema hardcoding is required for new
  outputs. The optional `output.schema` + `schema_order` metadata parsed from
  `/task/{id}/output` orders explicit fields and picks the primary name; the
  generic `AutumnEntryScaffold` only assumes basic roles (title, optional
  image, optional summary) for high-level cards/rows and renders every other
  field explicitly. Existing person/company templates layer on top when
  matched; arbitrary research schemas work through the generic scaffold.
- Autumn task flow: `POST /task` → poll `/task/{id}?wait=50` → fetch output
  `rows`; dynamic cells with `_sources` URLs and `_`-metadata filtering.
  Attachments use `POST /tasks/draft` → `POST /upload` → `POST /task`
  (`task_id` + `input_files`).
- Phone task visibility + AI responses: in the outer chat layer below the
  results stub, a card shows live status with animated `.` `..` `...` dots
  (nutshell-G2 style), progress rows/target, optional tool-call count/credits,
  and latest message; idle responses render as a left-aligned assistant bubble
  with saved `answer`/`lastMessage` selectable text. The user's latest prompt
  appears above it as a right-aligned bubble.
- Canned multi-task dev state: `?autostart=1` / **Open HUD** in canned mode
  seed both the companies and profile fixture tasks (12 entries each, with
  fixture messages) so the glasses root task list exercises multiple tasks
  like an API key would and each results list demonstrates the overflow arrows.
- Composer model picker and attachments: Ranger/Scout/Magpie selection from
  the composer (persisted), compact selected-first highlighted dropdown sized
  to the largest label, and removable file-stub tiles for Autumn's supported
  upload types; the model tier is no longer a Settings form. No model status
  endpoint exists, so no status indicator is shown.
- API key + credits usage bar in Settings: save a key locally (masked key with
  copy/remove and clear state), read `GET /credits`, show remaining/total
  credits left as a bar with plan/reset detail and refresh, and surface errors;
  key-gated forms stay hidden in live mode until a key is saved (dev canned
  mode keeps them visible). The canned/live switch is persisted locally.
- Live browser CORS note: `api.autumn.ai` only allows CORS origin
  `https://platform.autumn.ai`, so direct calls from the local WebView/origin
  fail with `ClientException: Failed to fetch` / `Disallowed CORS origin`. Use
  the bundled dev proxy for local live testing (see below) or a hosted proxy /
  CORS allowlist for production WebView builds. The API key itself works; this
  is a browser-origin restriction, not an auth failure.
- Profile layout for `person` schemas: headshot + name/headline header,
  full-width `LOCATION:`, prose and sections, clickable Links (open externally
  on phone); glasses image container via `updateImageRawData`; alias-based
  template in `AutumnProfileSchema`. Glasses profile bodies omit links/sources/
  website by design.
- Company logo support: `logo_url` aliases (plus shared `image_url` when
  `output.kind` is `company`) map through `AutumnCompanySchema`; phone company
  rows/headers show contained logo thumbnails and glasses company entries use
  the `company` header + `logo` image containers.
- Glasses image preprocessing (`MonotoneGlassesImageFilter`): 64×64 monotone
  PNGs cached per URL+kind with rounded corners baked in. Faces get red-biased
  grayscale, gentle Gaussian smoothing, a 55%-blended contrast stretch +
  γ=1.15 gamma lift, a soft 40% radial edge vignette, and 0.8-strength 4×4
  ordered dithering to 16 levels.
  Logos get stronger red/blue grayscale separation, <20 black-level crush,
  unsharp masking, and clean quantization without dithering. Phone views keep
  the original images.
- Canned samples: companies (`web/dev/autumn_response.json`) and profile
  (`web/dev/autumn_profile_response.json`), 12 entries each and switchable in
  Settings; both gitignored and stripped from release output.
- Glasses layout controls in Settings: collapse/expand card with **Menu width**
  (60–240 px, default 128 px) and **Preview chars** (60–400, default 330)
  sliders, persisted locally and pushed to the open HUD after a debounce.
- Themes: Light / Dark / Autumn / System, default Light, persisted.
- Three-level HUD: tasks → results → entry, with split-view in-place
  `textContainerUpgrade` on selection/page changes and `rebuildPageContainer`
  on screen changes; profile/company images stay pinned and results previews
  use the same image + header + body layout with top-level summary details.
  The Results nav dims (`textColor: 2`) while preview is focused and brightens
  again on Tasks; Results and Entry show a stable `i/total` anchor in the
  top-right `counter` container (Tasks has no counter). Entry lines use the
  full canvas width; entry headers carry no redundant page count.
- Phone UI: Forui-based nutshell styling, compact header theme toggle, tasks
  list, task view with collapsible entries and growing chat composer
  (attachments + model picker), Settings, headless hooks.
- Even-toolkit pixel-art icons bundled from `assets/icons/` (MIT).
- Release build strips `build/web/dev` so canned responses never ship.

## Project layout

```
app.json                          # Even Hub manifest (com.doublersquared.autumng2)
AGENTS.md                         # Agent guardrails
assets/                           # README screenshots
assets/icons/                     # Selected even-toolkit SVGs + MIT license
web/index.html                    # Loads even_hub_sdk.js before flutter_bootstrap.js
web/even_hub_sdk.js               # Bundled @evenrealities/even_hub_sdk (generated)
web/dev/                          # Local canned responses + headshots (gitignored)
lib/main.dart                     # App shell: themes + compact header
lib/app_state.dart                # Tasks, bridge, settings, task flow, dev hooks
lib/models/saved_task.dart       # Saved task model (rows, prompts, title flags)
lib/models/hud_layout.dart        # 576 × 288 canvas + text/image container models
lib/theme/autumn_theme.dart       # Nutshell + Autumn palettes, type, Forui themes
lib/widgets/                      # Shared nutshell-style UI wrappers + inputs
lib/widgets/profile_headshot.dart # Shared headshot/company-logo thumbnail
lib/hud/                          # Tasks/results/profile text + HUD controller
lib/services/autumn/              # Autumn models, clients, fixture, profile/company schemas
lib/services/autumn/autumn_endpoint.dart # AUTUMN_API_BASE dart-define
lib/services/images/              # Headshot fetch/cache for HUD image containers
lib/views/tasks_view.dart         # Tasks list + New task button
lib/views/task_view.dart          # Collapsible entries + growing composer
lib/views/settings_view.dart      # API key/usage, samples, layout, reload
lib/services/storage/             # LocalStorage/settings persistence
lib/services/glasses/
  glasses_service.dart            # Contract, events, HudRenderer/HudImageRenderer
  glasses_factory.dart            # Conditional import router
  glasses_service_stub.dart       # Analyzer fallback
  glasses_service_web.dart        # ACTIVE: dart:js_interop → Even Hub WebView
  glasses_service_mobile.dart     # STUBBED: throws UnimplementedError
test/                             # Model, task, HUD, schema, API tests
docs/                             # System documentation
```

## Prerequisites

- Flutter SDK (`flutter --version`; installed at `~/development/flutter`)
- Node.js 22.13+
- `evenhub` CLI and `evenhub-simulator` (global npm packages)
- Developer Mode enabled on the G2 (see the vendor quickstart docs)

## Getting started

1. Create the local canned responses (gitignored; formats and examples in
   [`docs/autumn.md`](docs/autumn.md)):

   ```bash
   mkdir -p web/dev
   # write web/dev/autumn_response.json
   # optionally web/dev/autumn_profile_response.json + profile_*.png
   ```

2. Start the phone-side UI and simulator:

   ```bash
   npm run dev    # flutter run -d web-server --web-port 5173
   npm run sim    # evenhub-simulator http://localhost:5173
   ```

3. In the phone UI, press **New task**, send a prompt from the bottom composer
   (or load the Profile sample from Settings; its canned demo prompt asks for
   the profiles of important scientists), pick a model tier from the composer
   dropdown, attach files with **+** when using the live API, tap the
   **Results** card to inspect entries, then use the persistent glasses toggle
   above the composer (or bottom-right in the detail view) to show the first
   entry on the glasses. To use the live API instead, turn off **Use canned
   response** in Settings and enter an API key (or pass
   `--dart-define=AUTUMN_API_KEY=...`). For local browser/WebView live calls,
   start the dev proxy and point the app at it because of Autumn's CORS
   allowlist:

   ```bash
   # Terminal 1 — local CORS proxy for https://api.autumn.ai
   npm run proxy

   # Terminal 2 — dev server using the proxy base URL
   npm run dev:live
   ```

   Then run `npm run sim` in a third terminal and save the API key in Settings.
   Live mode lists account tasks from `GET /task`; with no credits, read-only
   sync/credits/output still work and starting a new task returns the API's
   `out_of_credits` error in the task card.

Headless demo (`?autostart=1` seeds both canned tasks on connect and opens the
HUD tasks list):

```bash
evenhub-simulator "http://127.0.0.1:5173/?autostart=1" --automation-port 9898
curl -X POST http://127.0.0.1:9898/api/input \
  -H 'Content-Type: application/json' -d '{"action":"click"}'
curl -s http://127.0.0.1:9898/api/screenshot/glasses -o glasses.png
```

On real hardware (same Wi-Fi):

```bash
evenhub qr --url "http://<YOUR_LAN_IP>:5173"
```

Then scan from the Even Realities app → Even Hub → Scan QR.

## Useful commands

```bash
flutter analyze            # static checks
flutter test               # unit tests
npm run build:web          # release build, strips build/web/dev
npm run build:sdk          # regenerate web/even_hub_sdk.js after SDK upgrades
evenhub pack app.json build/web --sdk-ver 0.0.16 -o autumn-g2.ehpk
```

## Docs

- [`docs/README.md`](docs/README.md) — architecture and repository map
- [`docs/autumn.md`](docs/autumn.md) — Autumn API flow, rows, tasks, canned fixtures
- [`docs/hud-ui.md`](docs/hud-ui.md) — HUD tasks/results/entry layouts, phone UI, themes
- [`docs/even-hub-sdk.md`](docs/even-hub-sdk.md) — bridge schema and gotchas
- [`docs/dev-loop.md`](docs/dev-loop.md) — simulator automation, hardware, build/pack
- [`docs/backlog.md`](docs/backlog.md) — backlog work items

## Scope guardrails

See `AGENTS.md`. In short: all glasses calls go through `GlassesService`;
`glasses_service_mobile.dart` stays a stub until the Enterprise phase.
