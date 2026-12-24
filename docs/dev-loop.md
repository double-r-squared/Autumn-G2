# Dev Loop and Toolchain

## Installed toolchain

| Tool | Version | Location |
| --- | --- | --- |
| Flutter SDK | 3.50.3 stable | `~/development/flutter` |
| Node.js | 24.14.0 | nvm |
| `evenhub` CLI | 0.3.1 | global npm |
| `evenhub-simulator` | 0.9.5 | global npm |

`~/development/flutter/bin` is not on the default `PATH`; add it (e.g. in
`~/.zshrc`):

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
```

Flutter 3.50 notes:

- Material widgets now come from `package:material_ui/material_ui.dart`
  (`material_ui: ^1.1.0` in `pubspec.yaml`), not `package:flutter/material.dart`.
- Flutter commands must be run as your user, not root (root-owned files in the
  project or Flutter cache cause permission problems).

## Local dev loop (simulator)

Terminal 1 — Flutter web dev server on a fixed port:

```bash
flutter run -d web-server --web-port 5173 --web-hostname 127.0.0.1
```

Terminal 2 — Even Hub simulator:

```bash
evenhub-simulator http://127.0.0.1:5173
```

In canned/dev mode the app auto-seeds all three local synthetic fixtures from
`web/dev/` (Cascadia graph theory, sample doctoral ancestry, and the people
profile sample) when no saved task has rows; see [autumn.md](autumn.md) for the
fixture formats. Real task captures used for parity reference stay in
gitignored `web/dev/reference/` and are not used by the demo. With debug
logging (prints every bridge call received by the simulator):

```bash
RUST_LOG=debug evenhub-simulator http://127.0.0.1:5173
```

### Live API in the local simulator

Autumn's API only permits CORS from `https://platform.autumn.ai`, so direct
browser/WebView calls from `http://127.0.0.1:5173` fail at preflight/fetch even
with a valid key. Live builds default to the hosted Cloudflare Worker proxy
`https://autumn-g2-proxy.roadview.workers.dev` (source in `worker/`). For
offline/local development against the bundled proxy:

```bash
# Terminal 1 — forwards /task, /tasks, /upload, /credits with local CORS headers
npm run proxy   # node tool/autumn_proxy.mjs -> http://127.0.0.1:8787

# Terminal 2 — Flutter dev server pointed at the local proxy
npm run dev:live
# flutter run -d web-server --web-port 5173 --web-hostname 127.0.0.1 \
#   --dart-define=AUTUMN_API_BASE=http://127.0.0.1:8787
```

Then in Settings paste the API key and turn **Use canned response** off (both
persist locally). The Tasks root shows **Live Autumn account** with Refresh and
loads `GET /task`; tasks without cached rows load `/task/{id}/output` on open.
`AUTUMN_API_BASE` overrides the default proxy URL for both `HttpAutumnApi` and
`HttpAutumnCreditsApi`.

Notes:

- Debug builds take ~20 s to compile/serve before the app boots in the sim.
- The simulator's webview screenshot endpoint (`/api/screenshot/webview`) can
  come back blank because Flutter renders inside a shadow root that
  `html2canvas` does not traverse; use the glasses framebuffer screenshot and
  simulator logs for assertions instead.
- `evenhub-simulator` opens a GUI window; header log lines confirm the
  automation server once `--automation-port` is passed.

## Headless automation

```bash
# Needs the local fixtures in web/dev/ (gitignored); see autumn.md
evenhub-simulator "http://127.0.0.1:5173" --automation-port 9898
# or: npm run sim:demo
```

Canned mode auto-seeds all three local fixture tasks together when no saved
task has rows: Cascadia graph theory (`web/dev/autumn_response.json`, 16 rows),
sample doctoral ancestry (`web/dev/autumn_doctoral_response.json`, 15 rows),
and the people profile sample (`web/dev/autumn_profile_response.json`, 12
rows). `?seed=1` runs that
seed step explicitly. Connecting the bridge always ensures the fixtures exist,
then opens the HUD **tasks** list showing all three tasks.
Add `&profile=1` or `&doctoral=1` to select that sample initially; `?demo=1`
runs the selected canned fixture in a task view in a plain browser tab (no
bridge) for phone UI screenshots (graph theory by default;
`?demo=1&profile=1` for people, `?demo=1&doctoral=1` for doctoral ancestry).
`?reset=1` clears persisted tasks first for deterministic runs.

Endpoints (`http://127.0.0.1:9898`):

| Endpoint | Purpose |
| --- | --- |
| `GET /api/ping` | Health check → `pong` |
| `GET /api/screenshot/glasses` | 576×288 RGBA PNG of the framebuffer; lit pixels have `alpha > 0` |
| `GET /api/screenshot/webview` | Host webview PNG via html2canvas |
| `GET /api/console[?since_id=N]` | Captured console/error entries |
| `DELETE /api/console` | Clear console buffer |
| `POST /api/input` | `{"action": "up\|down\|click\|double_click\|long_press\|long_press_release\|context_menu"}` |

Smoke loop:

```bash
curl -X POST http://127.0.0.1:9898/api/input \
  -H 'Content-Type: application/json' -d '{"action":"click"}'
curl -s http://127.0.0.1:9898/api/screenshot/glasses -o glasses.png
```

Input is silently dropped until an event-capturing container exists; allow
~4 s after launch (keying off a log line is better than sleeping).

Verified behavior (simulator 0.9.5, SDK 0.0.16):

1. Bridge connected → auto-seeds all three canned tasks (Cascadia graph
   theory 16 rows, doctoral ancestry 15 rows, people profile 12 rows) and opens
   the **tasks** split view: `CreateStartUpPageContainer` with 3 text
   containers: `nav` (1, x=0 width 160, height 288, border 1 / radius 4 /
   padding 6, textColor 4, 6-row window), `preview` (2, 412×288 at x=164, y=0,
   capture 0), and the invisible full-canvas `capture` box (18, empty content,
   capture 1) so scrolling the menu does not jump the preview; `menuObject` has
   New Task + Select Model; nav shows the three task titles (`> Cascadia G...`,
   `   Sample Doc...`, `   Build me t...`), preview shows `Cascadia Graph
   Theory Researchers`, `16 results` on the next line, then a short list
   (`· Avery Chen`, `· Jordan Ellis`, `· Morgan Patel`, `· Riley Nakamura`, and
   `...`).
2. `down` / `up` on tasks scrolls tasks with `TextContainerUpgrade` on
   containers 1 and 2. `click` opens that task's results with
   `RebuildPageContainer` (nav textColor 4 + selected preview; no counter in
   results). With 16 entries the nav windows to 8 rows (max 10 lines with
   arrows, no host scrollbar) and shows a centered `↓` glyph at the bottom
   initially, `↑` above and `↓` below when scrolled into the middle, and `↑`
   at the top when at the end; arrows are centered against the actual nav
   width. Every results preview uses the pinned
   `previewhdr` (7) + `preview` body (2) layout mirroring the entry, wrapped
   at the preview column width and truncated to the Preview chars setting and
   7-line window with `...`, with `previewimg` (4) when a headshot/logo is
   available. While collapsed, `preview` has capture 0 and the invisible
   `capture` box (18) has capture 1.
3. In results, `down` / `up` updates containers 1, 7, and 2 and changes rows
   directly (the truncated preview fits without scrolling). `click` expands
   the preview body in place to the full native-scroll entry text at the same
   preview width/geometry, removes the `capture` box, moves capture to
   `preview` (1), and adds the `preview-border`; a second `click` opens the
   entry view; changing rows resets the truncated preview. `double_click`
   while expanded collapses back to the menu-focused preview and swaps capture
   back to the invisible box; `double_click` from the collapsed results returns
   to tasks. Every entry uses a pinned header container
   (`profile` 5 or `company` 5) + one native-scroll body (`entry` 3 at y=72)
   + `counter` (6); company rows with `logo_url` add logo image `logo` (4),
   profile rows add `headshot` (4); generic rows keep the header without an
   image (name + first field; graph theory entry shows Avery Chen's schema
   fields and `1/16`). Titles omit the `[i/total]` prefix and lines wrap at 62
   columns to use the full canvas width.
4. In entry, the full body text sits in container 3 and the host scrolls it
   natively one line per swipe; hitting the bottom boundary advances to the
   next entry (in place, wrapping). Chat history is a
   single native-scroll container ending exactly at the footer top (height
   224px, aligned with the 8 blank footer lines + padding) so the last line is
   not clipped early; the full-size `chat-footer` container pads the footer to
   the bottom with blank lines, draws the frame, and uses dimmer textColor than
   the history; chat continuation lines use three spaces to align with the
   `/ ` / `> ` prefix text; no image masks are used. Images sent to the
   glasses are raw grayscale byte arrays (headshots 64×64).
5. `double_click` in entry → back to results with current row selected;
   `double_click` in results → back to tasks; `double_click` on tasks does not
   power off the display (host/contextual menu owns that). Contextual menu
   `New Task` starts the draft composer; `Select Model` opens the separate
   `model-picker` container (just Ranger/Scout/Magpie; `>` points at the
   selection, active tier bracketed, no instructions; scroll moves selection,
   click applies, double-click cancels) and returns to the previous screen.
6. Even Hub **Widget** (`web/widget/`): packaged `layout.json` + `manifest.json`
   provide the Active Task Snapshot Card (352×288) and Expanded (576×288)
   views. The hosted Worker `/widget` endpoint returns the sample snapshot when
   no API key is configured, or summarizes the latest Autumn task using the
   saved `autumn:api-key` value (mirrored to the Even Hub SDK storage bridge
   for the Widget config binding). Widget preview requires Even App 2.5.0+ and
   is tested from Even app → Developer hub → Widget preview (the simulator does
   not render Widgets).
7. Glasses framebuffer PNGs captured for tasks, results, and entry (576×288,
   green RGBA lit pixels).
8. Profile sample (`?profile=1&reset=1`): opens tasks with the profile preview;
   `click` opens profile results (12 rows with `↓` overflow arrow); `click`
   opens entry with `RebuildPageContainer` containing `profile` header text
   (name + headline), `entry` body, top-right `counter` (`1/12`), and image
   object `headshot` (64×64); simulator logs `update_image_raw_data
   container=4` with PNG bytes and renders the headshot. `down` scrolls the
   body (native-scroll) via `TextContainerUpgrade` only when content changes;
   profiles after the first six have no image URL and
   use the text-only header layout with an initials fallback on the phone.

### Screenshots

- Glasses: `GET /api/screenshot/glasses` returns 576×288 RGBA with green RGB
  and alpha carrying intensity. Save docs screenshots with a transparent
  background (green pixels carry intensity as alpha; `assets/glasses-cases.png`,
  `assets/glasses-results.png`, `assets/glasses-entry.png`,
  `assets/glasses-profile.png`, `assets/glasses-chat.png`,
  `assets/glasses-chat-compose.png`).
- Phone: Flutter web debug serves `?demo=1`; default theme is Dark. Headless
  Chrome enforces a 500 px minimum window, so use CDP
  `Emulation.setDeviceMetricsOverride` at 390×844 (`deviceScaleFactor: 2`) to
  capture `assets/screenshot.png` (tasks root; `?reset=1` auto-seeds all three
  canned tasks), `assets/screenshot-case.png` (`?demo=1`),
  `assets/screenshot-activity.png`
  (expanded activity groups), `assets/screenshot-case-detail.png` (nested
  results detail), `assets/screenshot-doctoral.png` (`?demo=1&doctoral=1`),
  `assets/screenshot-settings.png`, `assets/screenshot-people-list.png`, and
  `assets/screenshot-people.png` (`?demo=1&profile=1` for the people views).
  `?reset=1` clears persisted tasks in dev hook sessions.
- All README captures use canned fixtures (`?reset=1` / `?demo=1`) rather than
  live account data. Refresh `assets/logo.png` and all screenshots as the
  phone/HUD UI evolves so the docs never show an outdated iteration.

## Real G2 hardware

Prereqs: Developer Mode enabled on the G2 (see the vendor quickstart docs),
same Wi-Fi for laptop and phone.

```bash
evenhub qr --url "http://<YOUR_LAN_IP>:5173"
```

Scan from the Even Realities app → Even Hub → Scan QR. The phone loads the
live dev server; keep the dev server running for hot reload.

## Checks and builds

```bash
flutter analyze
flutter test
flutter build web --release
evenhub pack app.json build/web --sdk-ver 0.0.16 -o autumn-g2.ehpk
npm run build:sdk
```

`flutter build web --release` copies `web/even_hub_sdk.js` into `build/web/`
and the custom `web/index.html` keeps the SDK script tag before
`flutter_bootstrap.js`. `npm run build:web` also removes `build/web/dev` so
the local canned response never enters release output or the `.ehpk`.

## Package scripts

- `npm run build:sdk` — rebundle `web/even_hub_sdk.js` from `node_modules`
- `npm run dev` — `flutter run -d web-server --web-port 5173`
- `npm run dev:live` — dev server with `AUTUMN_API_BASE=http://127.0.0.1:8787`
- `npm run proxy` — local CORS proxy for `https://api.autumn.ai`
- `npm run sim` — `evenhub-simulator http://localhost:5173`
- `npm run sim:demo` — `evenhub-simulator "http://localhost:5173/?autostart=1"`
- `npm run analyze` — `flutter analyze`
- `npm run test` — `flutter test`
- `npm run build:web` — `flutter build web --release && rm -rf build/web/dev`
