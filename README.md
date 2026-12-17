# Autumn-G2

Autumn G2 turns Even G2 glasses into a split-view research results viewer. A
Flutter Web app runs inside the Even Realities app (Consumer Even Hub WebView)
and drives the 576 × 288 HUD through the official Even Hub JS bridge. It calls
the Autumn AI API, with a local canned response for token-free development.
The Enterprise mobile SDK path is intentionally stubbed for later.

The phone UI mirrors nutshell-G2: header with segmented **Assistant /
Settings** nav, card-based views, result list, result detail, and settings for
the API key, canned fixture, and model tier.

![Autumn G2 phone view and glasses display](assets/screenshot.png)

## On the glasses

The HUD mirrors nutshell-G2's split view: nav on the left, live preview on the
right. Scroll to move the selection, tap to drill in, double-tap to go back.

**Results** — row titles on the left, selected row summary on the right.

![Results screen, first row](assets/glasses-results.png)

**Fields** — tap a row to browse its fields; the preview shows the selected
field and its source.

![Fields screen, name field](assets/glasses-fields.png)

**Value** — tap a field to open the full value and source on the full canvas.

![Value screen](assets/glasses-value.png)

The same hierarchy is available on the phone: result rows → detail fields →
**Show on glasses** at any row.

## What works

- Autumn task flow: `POST /task` → poll `/task/{id}?wait=50` → fetch output
  `rows`; dynamic cells with `_sources` URLs and `_`-metadata filtering.
- Canned dev response (`web/dev/autumn_response.json`, gitignored) behind the
  same `AutumnApi` interface, default on; toggle to live API with
  `--dart-define=AUTUMN_API_KEY=...` or the Settings field.
- Nested glasses list: results → fields → full value; windowed nav, scroll
  wrap-around, click drill-in, double-click back/close.
- Split-view rendering with in-place `textContainerUpgrade` on selection
  changes and `rebuildPageContainer` on screen changes.
- Phone UI: Assistant prompt/results/glasses cards, result detail, Settings,
  headless hooks `?autostart=1` and `?demo=1`.
- Release build strips `build/web/dev` so the canned response never ships.

## Project layout

```
app.json                          # Even Hub manifest (com.doublersquared.autumng2)
AGENTS.md                         # Agent guardrails
assets/                           # README screenshots
web/index.html                    # Loads even_hub_sdk.js before flutter_bootstrap.js
web/even_hub_sdk.js               # Bundled @evenrealities/even_hub_sdk (generated)
web/dev/                          # Local canned response (gitignored)
lib/main.dart                     # App shell: header + segmented nav
lib/app_state.dart                # Bridge, settings, task flow, autostart/demo
lib/hud/                          # HUD text formatting + nested navigation controller
lib/models/hud_layout.dart        # 576 × 288 canvas + container payload models
lib/services/autumn/              # Autumn models, live HTTP client, fixture client
lib/views/                        # Assistant, result detail, settings views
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
- [`docs/hud-ui.md`](docs/hud-ui.md) — HUD layout, controls, text budgets, phone UI
- [`docs/even-hub-sdk.md`](docs/even-hub-sdk.md) — bridge schema and gotchas
- [`docs/dev-loop.md`](docs/dev-loop.md) — simulator automation, hardware, build/pack

## Scope guardrails

See `AGENTS.md`. In short: all glasses calls go through `GlassesService`;
`glasses_service_mobile.dart` stays a stub until the Enterprise phase.
