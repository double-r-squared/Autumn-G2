# Autumn-G2 System Documentation

Autumn-G2 is a starter harness for the Even G2 smart glasses, currently in the
**Consumer Even Hub WebView** phase. A Flutter Web app runs inside the Even
Realities app (or the Even Hub simulator) WebView and drives the glasses display
and input through the official Even Hub JS bridge.

The Enterprise mobile SDK path is intentionally stubbed and untouched.

## Architecture

```
Phone UI (Flutter Web)
  lib/main.dart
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
- UI widgets never import `dart:js_interop`; all HUD and sensor calls go through
  `GlassesService`.
- `web/index.html` loads `even_hub_sdk.js` before `flutter_bootstrap.js` so
  `window.EvenHubSDK` exists when Dart boots. The bundle is generated from
  `@evenrealities/even_hub_sdk` (currently `0.0.16`) with `npm run build:sdk`.
- `lib/models/hud_layout.dart` owns the 576 × 288 canvas constants and the JSON
  payload shapes for the two container calls.

## Current behavior

`HelloG2Screen` in `lib/main.dart` is the phone-side test harness with no
custom styling (default Material widgets only):

1. **Connection banner** — shows `GlassesService.connectionState`
   (`connecting`, `connected`, `browserPreview`, `disconnected`).
2. **Open HUD Page** — `createStartUpPage` with one full-screen text container
   (`containerID: 1`, `containerName: 'main'`, `isEventCapture: 1`).
3. **Increment Counter** — `updateText` via `textContainerUpgrade` (no rebuild).
4. **Close HUD Page** — `shutdownPage` via `shutDownPageContainer`.
5. **Input log** — listens to `GlassesService.inputEvents`; a `CLICK`
   increments the counter and pushes a text update if the HUD page is open.
6. **`?autostart=1`** query parameter — opens the HUD page automatically once
   the bridge reports `connected` (used for headless simulator testing).

In a plain browser tab there is no host, so the service settles on
`browserPreview` and HUD calls are no-ops so the UI stays clickable.

## Contracts

`GlassesService` exposes:

- `requiresManualPairing`, `connectionState`, `inputEvents`
- `initialize()`
- `createStartupPage(containerId, containerName, content)`
- `updateText(containerId, containerName, content)`
- `shutdownPage()`
- `dispose()`

`GlassesInputEvent` carries a readable `label`, the `rawCode` from the host
event enum, and a timestamp.

## Repository map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | Phone UI / test harness |
| `lib/models/hud_layout.dart` | Canvas constants and payload builders |
| `lib/services/glasses/glasses_service.dart` | Shared contract and event model |
| `lib/services/glasses/glasses_factory.dart` | Conditional import router |
| `lib/services/glasses/glasses_service_stub.dart` | Analyzer fallback |
| `lib/services/glasses/glasses_service_web.dart` | Active Even Hub JS bridge implementation |
| `lib/services/glasses/glasses_service_mobile.dart` | Enterprise stub — do not implement yet |
| `web/index.html` | Flutter web entrypoint; loads SDK bundle first |
| `web/even_hub_sdk.js` | Generated SDK IIFE bundle (`global EvenHubSDK`) |
| `app.json` | Even Hub manifest |
| `test/hud_layout_test.dart` | Payload shape tests |
| `AGENTS.md` | Guardrails for coding agents |
| `docs/` | System documentation (this folder) |
| `plan/` | Local-only plans/state (gitignored) |

See also:

- [even-hub-sdk.md](even-hub-sdk.md) — bridge API, container schema, events, gotchas
- [dev-loop.md](dev-loop.md) — toolchain, simulator automation, hardware QR, build/pack
