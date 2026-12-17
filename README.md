# Autumn-G2

Autumn G2 turns Even G2 glasses into a research results viewer. A Flutter Web
app runs inside the Even Realities app (Consumer Even Hub WebView) and drives
the 576 × 288 HUD through the official Even Hub JS bridge. It calls the Autumn
AI API, with a local canned response for token-free development. The Enterprise
mobile SDK path is intentionally stubbed for later.

The phone UI mirrors nutshell-G2 using Forui: a compact icon header with a
Light / Dark / System theme toggle, nutshell's light/dark palette and type
scale, card-based Assistant and Settings views, result detail, and even-toolkit
pixel-art icons. Settings stores the Autumn API key locally, tracks credits via
`GET /credits`, and exposes persisted Glasses layout controls (menu width and
preview chars).

| Companies & results | Settings & layout |
| --- | --- |
| ![Autumn G2 phone view](assets/screenshot.png) | ![Autumn G2 Settings with API key, usage, and Glasses layout](assets/screenshot-settings.png) |

## On the glasses

The HUD has two levels: a results menu split between nav on the left and a live
preview on the right, and a full-screen entry page with all fields for the
selected result. Scroll to move through rows or pages, tap a row to open its
entry, double-tap to go back to results (or close from results).

**Results** — row titles on the left, selected row summary on the right.

![Results screen, first row](assets/glasses-results.png)

**Entry** — tap a row to open all fields and sources on one flat, scrollable
page. Scrolling past an entry's bottom flows to the next entry's top; scrolling
up past the top flows to the previous entry's bottom.

![Entry screen, all fields](assets/glasses-entry.png)

The same two levels are available on the phone: result rows → detail fields →
**Show on glasses** at any row.

## People profiles

Person rows (`output.kind: "person"`) use a schema template that maps flat
Autumn schema columns onto a profile layout: a small headshot beside the name
and headline, inline `LOCATION:` metadata, about prose, experience, education,
notes, and links. On the glasses the headshot renders in an image container
pinned next to the name header while the profile body pages below. Results
cards and the split-view preview use the profile schema formatting too.

Canned sample: **Settings → Canned sample → Profile** (or add `&profile=1` to
the URL). The canned people are Claude Shannon, Grace Hopper, and Alan Turing
with local, lightly preprocessed grayscale headshots.

| People results | People profile |
| --- | --- |
| ![People results with headshots](assets/screenshot-people-list.png) | ![People profile on the phone](assets/screenshot-people.png) |

![People profile on the glasses](assets/glasses-profile.png)

## What works

- Autumn task flow: `POST /task` → poll `/task/{id}?wait=50` → fetch output
  `rows`; dynamic cells with `_sources` URLs and `_`-metadata filtering.
- API key + usage in Settings: save a key locally (masked key with copy/remove
  and clear state), read credits from `GET /credits`, refresh, and surface
  errors; canned response remains the default.
- Profile layout for `person` schemas: headshot + name/headline header, inline
  metadata, prose and sections, links; glasses image container via
  `updateImageRawData`; alias-based template in `AutumnProfileSchema`.
- Canned samples: companies (`web/dev/autumn_response.json`) and profile
  (`web/dev/autumn_profile_response.json`) switchable in Settings; both
  gitignored and stripped from release output.
- Glasses layout controls in Settings: collapse/expand card with **Menu width**
  (60–240 px) and **Preview chars** (60–400) sliders, persisted locally and
  pushed to the open HUD after a debounce.
- Canned dev response (`web/dev/autumn_response.json`, gitignored) behind the
  same `AutumnApi` interface, default on; toggle to live API with
  `--dart-define=AUTUMN_API_KEY=...` or the Settings field.
- Two-level HUD: results split view → single full-screen entry with all fields,
  paginated under the page byte budget, bidirectional cross-entry scrolling,
  click drill-in, double-click back/close.
- Split-view rendering with in-place `textContainerUpgrade` on selection/page
  changes and `rebuildPageContainer` on screen changes.
- Phone UI: Forui-based nutshell styling, compact header theme toggle
  (Light → Dark → System), Assistant prompt/results/glasses cards, result
  detail, Settings, headless hooks `?autostart=1` and `?demo=1`.
- Even-toolkit pixel-art icons bundled from `assets/icons/` (MIT).
- Release build strips `build/web/dev` so the canned response never ships.

## Project layout

```
app.json                          # Even Hub manifest (com.doublersquared.autumng2)
AGENTS.md                         # Agent guardrails
assets/                           # README screenshots
assets/icons/                     # Selected even-toolkit SVGs + MIT license
web/index.html                    # Loads even_hub_sdk.js before flutter_bootstrap.js
web/even_hub_sdk.js               # Bundled @evenrealities/even_hub_sdk (generated)
web/dev/                          # Local canned response (gitignored)
lib/main.dart                     # App shell: theme mode + compact header
lib/app_state.dart                # Bridge, theme pref, settings, task flow, dev hooks
lib/theme/autumn_theme.dart       # Nutshell palette/type tokens + Material/Forui themes
lib/widgets/                      # Shared nutshell-style UI wrappers + glasses card
lib/widgets/profile_headshot.dart # Phone headshot with initials fallback
lib/hud/                          # Results/entry formatting + HUD controller
lib/models/hud_layout.dart        # 576 × 288 canvas + text/image container models
lib/services/autumn/              # Autumn models, clients, fixture, profile schema
lib/services/images/              # Headshot fetch/cache for HUD image containers
lib/views/                        # Assistant, result/profile detail, settings views
lib/services/glasses/
  glasses_service.dart            # Contract, events, HudRenderer
  glasses_factory.dart            # Conditional import router
  glasses_service_stub.dart       # Analyzer fallback
  glasses_service_web.dart        # ACTIVE: dart:js_interop → Even Hub WebView
  glasses_service_mobile.dart     # STUBBED: throws UnimplementedError
test/                             # Layout, HUD text/controller, Autumn model tests
docs/                             # System documentation
```

## Prerequisites

- Flutter SDK (`flutter --version`; installed at `~/development/flutter`)
- Node.js 22.13+
- `evenhub` CLI and `evenhub-simulator` (global npm packages)
- Developer Mode enabled on the G2 (see the vendor quickstart docs)

## Getting started

1. Create the local canned response (gitignored; format and minimal example in
   [`docs/autumn.md`](docs/autumn.md)):

   ```bash
   mkdir -p web/dev
   # write web/dev/autumn_response.json
   ```

2. Start the phone-side UI and simulator:

   ```bash
   npm run dev    # flutter run -d web-server --web-port 5173
   npm run sim    # evenhub-simulator http://localhost:5173
   ```

3. In the phone UI, press **Go** to run the prompt, then **Open HUD** (or tap
   a row → **Show on glasses**). To use the live API instead, turn off **Use
   canned response** in Settings and enter an API key (or pass
   `--dart-define=AUTUMN_API_KEY=...`).

Headless demo (`?autostart=1` runs the canned fixture and opens the HUD on
connect):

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
- [`docs/autumn.md`](docs/autumn.md) — Autumn API flow, row format, canned fixture
- [`docs/hud-ui.md`](docs/hud-ui.md) — two-level HUD layout, controls, text budgets, phone UI
- [`docs/even-hub-sdk.md`](docs/even-hub-sdk.md) — bridge schema and gotchas
- [`docs/dev-loop.md`](docs/dev-loop.md) — simulator automation, hardware, build/pack
- [`docs/backlog.md`](docs/backlog.md) — backlog work items

## Scope guardrails

See `AGENTS.md`. In short: all glasses calls go through `GlassesService`;
`glasses_service_mobile.dart` stays a stub until the Enterprise phase.
