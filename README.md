# Autumn-G2

Even G2 starter harness — Flutter WebView phase (Consumer Even Hub), with the
Enterprise mobile SDK intentionally stubbed for later.

The phone screen hosts a small Flutter control panel. The glasses render a
576 × 288 text container through the official Even Hub JS bridge. Touchpad/ring
gestures come back to the phone UI and update the HUD in place.

## What works

- Bridge status banner (`connected` / `browserPreview` / …)
- **Open HUD Page** → `createStartUpPageContainer`
- **Increment Counter** → `textContainerUpgrade` (no rebuild, no flicker)
- **Close HUD Page** → `shutDownPageContainer`
- Inbound input log for click / scroll / double-click / long-press

## Project layout

```
app.json                          # Even Hub manifest (com.doublersquared.autumng2)
AGENTS.md                         # Agent guardrails (WebView-first scope)
web/index.html                    # Loads even_hub_sdk.js before flutter_bootstrap.js
web/even_hub_sdk.js               # Bundled @evenrealities/even_hub_sdk (generated)
lib/main.dart                     # Phone control panel / test harness
lib/models/hud_layout.dart        # 576 × 288 canvas + payload builders
lib/services/glasses/
  glasses_service.dart            # Abstract contract (UI + input streams)
  glasses_factory.dart            # Conditional import router
  glasses_service_stub.dart       # Analyzer fallback
  glasses_service_web.dart        # ACTIVE: dart:js_interop → Even Hub WebView
  glasses_service_mobile.dart     # STUBBED: throws UnimplementedError
test/hud_layout_test.dart         # Payload shape tests
```

## Prerequisites

- Flutter SDK (`flutter --version`; installed at `~/development/flutter`)
- Node.js 22.13+
- `evenhub` CLI and `evenhub-simulator` (global npm packages)
- Developer Mode enabled on the G2 (see the vendor quickstart docs)

System details live in [`docs/`](docs/README.md):
[architecture](docs/README.md), [SDK notes](docs/even-hub-sdk.md), and
[dev loop](docs/dev-loop.md).

## Dev loop

```bash
# 1. Phone-side UI (fixed port)
flutter run -d web-server --web-port 5173

# 2. Glasses preview (second terminal)
evenhub-simulator http://localhost:5173

# 3. Optional: expose the headless control plane for screenshots/input
evenhub-simulator http://localhost:5173 --automation-port 9898
```

Headless smoke loop (`?autostart=1` auto-opens the HUD page on connect):

```bash
evenhub-simulator "http://localhost:5173/?autostart=1" --automation-port 9898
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
flutter test               # payload tests
flutter build web --release
npm run build:sdk          # regenerate web/even_hub_sdk.js after SDK upgrades
evenhub pack app.json build/web --sdk-ver 0.0.16 -o autumn-g2.ehpk
```

## Scope guardrails

See `AGENTS.md`. In short: all glasses calls go through `GlassesService`;
`glasses_service_mobile.dart` stays a stub until the Enterprise phase.
