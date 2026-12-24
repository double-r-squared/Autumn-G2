# Even G2 Dashboard Widget — research + mockups

## What Even Hub Widgets support

Sources: Even Hub **Build → Widgets** docs (`https://hub.evenrealities.com/docs/build/widgets`) and the official `everything-evenhub` Widgets skill.

- An Even Hub app can ship **one Widget** alongside its Plugin experience in the same `.ehpk`. It appears on the glasses **Dashboard**, not inside the app.
- Widgets have two host-controlled views sharing the same configuration/data:
  - **Card:** `352 × 288`
  - **Expanded:** `576 × 288`
- **No custom interaction:** the Widget cannot handle taps, swipes, or scrolling. The host handles clicking a Card to expand/collapse it.
- **Phone-mediated data:** the Even Realities App reads `widget/manifest.json`, requests `data.endpoint` while the app is running and the Widget is on the Dashboard, maps JSON via `responseMap`, then binds fields into `widget/layout.json`.
- **Refresh:** `data.interval` is a positive integer in seconds, minimum `60` (e.g. `300` for 5 min). A successful snapshot stays on the glasses if a later refresh fails. App running/glasses reconnected/settings changed can trigger refreshes.
- **Response:** UTF-8 JSON, 2xx, max `256 KB` including base64 images, `15 s` timeout. Use HTTPS for release packages. Return display-ready formatted strings from the backend.
- **Layout limits:** both `card` and `expanded` views required; up to **8 text + 4 image containers per view**; containers stay inside the view; IDs/names unique within a view (same name across views shares a binding).
- **Text:** fixed **20 px** font, **28 px** line height, top-left aligned, wraps/clips to container. Use heights in multiples of 28. Initial `defaultData` content is limited to **32 UTF-8 bytes per container**; refreshed text up to **512 bytes per container**.
- **Images:** up to 4 per view, each 20–100 px (docs say max 100 × 100). Backend returns **base64 image files** (not URLs); App converts to 16-level grayscale, treats transparency as black, scales/crops to the container. Optional bundled 24×24 status `icon` is separate from layout images.
- **Config/settings:** can bind `config.<field>` from SDK `localStorage` keys (saved by the Plugin settings page) into request query parameters. Missing required settings put the Widget in **needs setup**.
- **Requirements:** Even Realities App **2.5.0+**, `min_sdk_version >= 0.0.16` (we already build against `0.0.16`; `min_app_version` would need bumping from `2.2.10` to `2.5.0`).
- **Testing:** **evenhub-simulator does not preview Widgets** (Plugin only). Use a LAN dev server + `evenhub qr` → Even app → Developer hub → **Widget preview**; then **Add to Dashboard** to check on glasses. Packaging needs `widget/manifest.json` + `widget/layout.json` beside `index.html`.
- **Dashboard slots:** 5 slots shared by built-in and third-party Widgets. Notifications are optional and separate.

## Integration notes for Autumn-G2

- Put widget files under `web/widget/` so Flutter copies them to `build/web/widget/` beside `index.html`; `pack_beta.mjs` already copies the whole build output (just make sure `web/widget/` is not stripped/ignored).
- Add a `/widget` endpoint to the existing Cloudflare Worker (`worker/src/index.js`) that returns display-ready JSON from the latest canned/live task snapshot. For live account data, a Widget config field can carry the saved API key/token from localStorage into a query parameter (or use an opaque token issued by the worker); keep all formatting/conditional logic in the Worker.
- Because refreshed text is limited to 512 bytes per container and line height is fixed, the backend should pre-summarize: task title, result count, status, match counts, and short top-result lines.
- No interaction means the Widget should be a **glanceable snapshot**, not a mini HUD browser.

## Mockup direction A — Active Task Snapshot (recommended)

Closest to the current app's main value: see the active task and its top results at a glance.

### Card (352 × 288)

![Active task widget card](mockups/widget-a-card.png)

### Expanded (576 × 288)

![Active task widget expanded](mockups/widget-a-expanded.png)

## Mockup direction B — Task Dashboard

Shows all canned/account tasks and their statuses, plus the latest result. Better if the main goal is switching between tasks, but less detail per task.

### Card (352 × 288)

![Task dashboard widget card](mockups/widget-b-card.png)

### Expanded (576 × 288)

![Task dashboard widget expanded](mockups/widget-b-expanded.png)

## Mockup direction C — Split Glance

Mirrors the glasses HUD split view inside the Expanded widget: task list on the left, results on the right. Uses multiple text containers (within the 8-container limit).

### Card (352 × 288)

![Split glance widget card](mockups/widget-c-card.png)

### Expanded (576 × 288)

![Split glance widget expanded](mockups/widget-c-expanded.png)

## Recommendation

Start with **Direction A (Active Task Snapshot)**:

- simplest layout: one card/expanded text set, no interaction required
- immediately useful: active task status + match breakdown + top matches
- easiest backend response: one task summary + formatted result lines
- leaves room to add a small 24×24 Autumn status icon later

Direction C is the best follow-up if you want the Expanded view to feel like the HUD split view; Direction B is best if multi-task overview matters more than result detail.

## Implemented

**Direction A (Active Task Snapshot)** is implemented in `web/widget/` with a `/widget` endpoint on the hosted Worker. The layouts use 7 text containers per view so every `defaultData` value stays within the 32-byte initial budget while live fields can refresh up to 512 bytes. The hosted Worker returns the sample snapshot when no API key is configured, or summarizes the newest/active Autumn task using the saved `autumn:api-key` localStorage value passed as the `key` query parameter. Widget preview requires Even App 2.5.0+ and is tested from **Even Hub → profile → Developer hub → Widget preview**; the simulator does not render Widgets.
