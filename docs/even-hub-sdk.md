# Even Hub SDK Notes

Details gathered from the official docs
(<https://hub.evenrealities.com/docs/>) and from running against the simulator.

## Package and bundle

- `@evenrealities/even_hub_sdk` `0.0.16` (declared `minAppVersion` `2.2.10`).
- Bundled to `web/even_hub_sdk.js` as an IIFE exposing global `EvenHubSDK`:

  ```bash
  npm run build:sdk
  # esbuild node_modules/@evenrealities/even_hub_sdk/dist/index.js \
  #   --bundle --format=iife --global-name=EvenHubSDK --outfile=web/even_hub_sdk.js
  ```

- Must be loaded in `web/index.html` before `flutter_bootstrap.js`.

## Bridge methods used

Reached through `window.EvenHubSDK` via `dart:js_interop` in
`glasses_service_web.dart`:

| Method | Purpose |
| --- | --- |
| `waitForEvenAppBridge()` | Resolves to the `EvenAppBridge` object |
| `bridge.onEvenHubEvent(cb)` | Subscribe to host events; returns unsubscribe fn |
| `bridge.createStartUpPageContainer(payload)` | Create the initial page |
| `bridge.rebuildPageContainer(payload)` | Replace the active page with a new container set |
| `bridge.textContainerUpgrade(payload)` | Update text in place |
| `bridge.shutDownPageContainer(exitMode)` | Close the app page (`0`) |

### Host detection

In a plain browser tab the SDK still defines `EvenHubSDK` and
`waitForEvenAppBridge()` resolves with a bridge object whose `postMessage`
has no Flutter handler (it logs a warning and resolves). So the SDK's presence
is not a host indicator.

Reliable signal used here: `window.flutter_inappwebview` is injected only by
the Even Realities app (and the simulator binary, which embeds a compatible
webview host). If absent → `browserPreview`. If present, the bridge is awaited
with an 8 second timeout; failure/timeout also falls back to `browserPreview`.

### Dart js_interop notes (Dart shipped with Flutter 3.50)

- `dart:js_interop_unsafe`'s `JSObject[]` operator takes a Dart `String`
  directly (`event['sysEvent']`).
- `JSObject.callMethod<R>(JSAny method, [args...])` takes the method name as a
  JS string (`'textContainerUpgrade'.toJS`).
- Check JS values with `.isA<T>()` before casting; read numbers with
  `JSNumber.toDartInt`, strings with `JSString.toDart`.
- Dart callbacks passed to JS need `.toJS`; stored unsubscribe functions are
  `JSFunction` and invoked with `.callAsFunction()`.

## Display containers

- Canvas is **576 × 288 px** per eye, 4-bit greyscale (green).
- At most 4 image containers + 8 other containers per page.
- Exactly **one** container per page must set `isEventCapture: 1`; it receives
  input.
- Shared fields: `xPosition` 0–576, `yPosition` 0–288, `width` 0–576,
  `height` 0–288, unique `containerID` per page, unique `containerName`
  (max 16 chars), `isEventCapture` 0/1.
- Border fields (text/list only): `borderWidth` 0–5 (0 = none), `borderColor`
  0–15, `borderRadius` 0–10, `paddingLength` 0–32.
- `textColor` is brightness 0–4 (0 dimmest, 4 brightest; omitted = 4).
  Different scale from `borderColor`.
- `zOrderIndex` is all-or-nothing per page and must be unique per container.
- Content limits: create/rebuild ≤ 1000 chars, `textContainerUpgrade` ≤ 2000.
  A full-screen text container holds roughly 400–500 visible characters.
  Overflowing capture text containers scroll natively in the host; the app
  puts the complete text (clamped to 1999 UTF-8 bytes) in one container. Page
  payloads clamp content to 999 UTF-8 bytes and the controller sends a
  follow-up `textContainerUpgrade` for longer bodies/chat logs (simulator
  enforces a 999-byte page content limit).

### Page payload used (`HudLayout.pagePayload`)

Both `createStartUpPageContainer` and `rebuildPageContainer` take the same
page shape. The tasks split view uses three text containers: `nav` (`x=0`, width
`navWidth`, border 1 / radius 4 / padding 6, textColor 4), `preview`
(`x=navWidth+4`, full height, capture 0), and an empty full-canvas `capture`
box (`18`, capture 1) so scrolling the menu does not move the preview. The
results split view uses `nav`, a pinned `previewhdr` (2-line header, `y=0`,
height 68), and the `preview` body (`y=72`, height 216, truncated to the
Preview chars setting and a 7-line window with `...` so swipes change rows;
clicking expands it in place to the full native-scroll entry text at the same
preview width, removing the `capture` box and moving capture to `preview`; a
second click opens the entry view); image rows add `previewimg`.
Results has no `counter`; the entry count appears only on the full-screen entry
page. `menuObject` stays flat with root items **New Task** (id 1) and
**Select Model** (id 2) — the SDK supports only first-level menu items (max 10,
no submenus). Selecting Select Model opens a separate on-screen `model-picker`
text container (`17`, `150,24, 276 × 240`, capture 1) listing just **Ranger**,
**Scout**, **Magpie**; `>` points at the picker selection and the active tier
is bracketed (`[Ranger]`), with no title/instructions. Scroll moves `>`, click
selects, double-click cancels. Tasks stay in the on-screen menu.

```json
{
  "containerTotalNum": 3,
  "textObject": [
    {
      "xPosition": 0, "yPosition": 0,
      "width": 160, "height": 288,
      "borderWidth": 1, "borderColor": 8, "borderRadius": 4, "paddingLength": 6,
      "containerID": 1, "containerName": "nav",
      "isEventCapture": 0, "textColor": 4,
      "content": "..."
    },
    {
      "xPosition": 164, "yPosition": 0,
      "width": 412, "height": 288,
      "borderWidth": 0, "borderColor": 5, "borderRadius": 0, "paddingLength": 6,
      "containerID": 2, "containerName": "preview",
      "isEventCapture": 0,
      "content": "..."
    },
    {
      "xPosition": 0, "yPosition": 0,
      "width": 576, "height": 288,
      "borderWidth": 0, "borderColor": 8, "borderRadius": 0, "paddingLength": 0,
      "containerID": 18, "containerName": "capture",
      "isEventCapture": 1,
      "content": ""
    }
  ],
  "menuObject": {
    "menuItems": [
      {"itemID": 1, "itemName": "New Task"},
      {"itemID": 2, "itemName": "Select Model"}
    ]
  }
}
```

The entry screen rebuilds to a pinned header (`containerID: 5`,
`containerName: "profile"` or `"company"`, `508 × 68` without image / `430 × 68`
beside image, showing name + first following field or headline/location), a
native-scroll body container (`containerID: 3`, `"entry"`,
`x=0, y=72, 576 × 216`, capture 1) holding all remaining fields/sources in one
string, and the top-right `counter` container (`6` / `counter`) showing
`i/total`. Profile entries add the pinned `headshot` image container; company
rows with a logo add `logo` (see [hud-ui.md](hud-ui.md)).

### Image containers (profile headshots and company logos)

The same create/rebuild page payload accepts `imageObject` (max 4 per page)
alongside `textObject`; `containerTotalNum` counts both. Image container fields:
`xPosition`, `yPosition`, `width` 20–288, `height` 20–144, `containerID`,
`containerName` (≤16 chars); image containers cannot capture events (the entry
text container keeps `isEventCapture: 1`).

- Creation only reserves the image placeholder; call
  `bridge.updateImageRawData({containerID, containerName, imageData})` after
  create/rebuild succeeds. `imageData` is sent as a `number[]` of raw 8-bit
  grayscale pixels matching the container dimensions (e.g. 4096 bytes for a
  64×64 headshot, `(navWidth-2) × 64` for a dither fade); the SDK compresses it
  internally. Retry non-success results after a short delay.
- Working and listening footer dividers animate through
  `textContainerUpgrade` on ordinary text containers (20-cell connected wave
  over a `─` base / 27-cell centered breathing band flanked by four-cell `═`
  edges); no raw Gray4 image animation is shipped.
- `zOrderIndex` can only be set at page create/rebuild; there is no in-place
  z-order update, and `rebuildPageContainer` clears image containers. Stacking
  four preloaded frame containers therefore cannot animate by reordering them
  (and would consume all four image slots); cycling frames in one container via
  `updateImageRawData` is the supported path. Text containers are transparent
  (no fill field), so the chat page avoids image masks entirely: the scrollable
  history container ends above the footer divider, while a full-size
  `chat-footer` container with 8 leading blank lines draws the frame and bottom
  footer text above it via `zOrderIndex`.
- Wait ~250 ms after a rebuild before sending image data so the host registers
  the container. Never call `updateImageRawData` concurrently; send one image at
  a time and await each, retrying non-success results up to 3 times. Since SDK
  `0.0.14`, calls are paced at a 100 ms floor;
  footer text animations skip a tick rather than queuing when an update is
  still in flight.
- Profile entry layout uses image container `4` / `headshot` and company logo
  entries use `4` / `logo`, both at `x=6, y=6, 64 × 64`; see
  [hud-ui.md](hud-ui.md). The service exposes this via `HudImageRenderer`
  (implemented by `WebGlassesService`) so the mobile stub contract stays
  untouched.

`textColor` is brightness 0–4 (0 dimmest, 4 brightest). It is deliberately
omitted from create/rebuild payloads so the host default (4) applies;
`borderColor` uses a different 0–15 scale. SDK `0.0.16` has no container
fill/shading/background field — only border, radius, padding, and `textColor`
brightness. If a future SDK adds shading, extend `HudTextContainer` and
`HudLayout.pagePayload` with that field.

### Upgrade payload used (`HudLayout` / `GlassesService.updateText`)

```json
{
  "containerID": 1,
  "containerName": "nav",
  "content": "..."
}
```

`containerID` and `containerName` must match the active page. The split view
upgrades containers `1` (`nav`), `7` (`previewhdr`), and `2` (`preview`)
separately on selection changes. Entry bodies and chat history are sent as one
full content string (clamped to 2000 chars) and then scroll natively in the
host; closing the model picker rebuilds the previous screen. Profile entries
use container `5` (`profile`, name/headline
header) and container `4` (`headshot`) with image bytes; company entries with
logos use container `5` (`company`) and container `4` (`logo`).

## Events

`onEvenHubEvent` delivers an object that can carry `sysEvent`, `textEvent`,
`listEvent`, `audioEvent`, or `menuItemClickEvent`.

`sysEvent.eventType` values (`OsEventTypeList`):

| Code | Label |
| --- | --- |
| 0 | CLICK |
| 1 | SCROLL_UP (scroll top boundary) |
| 2 | SCROLL_DOWN (scroll bottom boundary) |
| 3 | DOUBLE_CLICK |
| 4 | FOREGROUND_ENTER |
| 5 | FOREGROUND_EXIT |
| 6 | ABNORMAL_EXIT |
| 7 | SYSTEM_EXIT |
| 8 | IMU_DATA |
| 9 | LONG_PRESS |
| 10 | LONG_PRESS_RELEASE |

Routing rules:

- Text container capturing: single/double press → `sysEvent`; scroll reaching
  top/bottom boundary → `textEvent` (eventType `1` top / `2` bottom). While an
  overflowing capture container scrolls internally, no scroll events are sent
  until the boundary is reached. Entry advances to the next entry on the bottom
  boundary (wraps) and ignores the top boundary; expanded Results preview focus
  advances to the next/previous entry at the bottom/top boundary while keeping
  focus and updating the menu; collapsed Results changes rows; Chat ignores
  boundaries.
- List container capturing: single press selection → `listEvent`
  (`currentSelectItemIndex` / `currentSelectItemName`); double press →
  `sysEvent`.
- Lifecycle, IMU, and long-press events arrive on `sysEvent`.
- Contextual menu selection arrives as `menuItemClickEvent.itemID`;
  `WebGlassesService` maps it to `GlassesEventKind.menu` (`type`/`index` = item
  ID). `HudLayout.pagePayload` serializes `menuObject.menuItems` for
  create/rebuild; omitting it clears the custom menu.
- Double-click no longer shuts down the page; display power stays with the
  host/contextual menu.
- **Zero values may be omitted by the host.** If an event object exists but
  has no `eventType`, treat it as `CLICK_EVENT` (0). Only default after
  confirming that event object exists.
- `WebGlassesService` checks `menuItemClickEvent`, then `listEvent`, then
  `textEvent`, then `sysEvent`, and emits a `GlassesInputEvent` with `kind`,
  `type`, `containerName`, optional list fields, and a readable `label`.
- `eventSource` (when provided): `1` right temple, `2` R1 ring, `3` left temple.
- Long press/release requires SDK ≥ 0.0.14 and app ≥ 2.2.9.

The web service also accepts string event names (e.g. `CLICK_EVENT`) from the
host and normalizes them before mapping to labels.

## Manifest (`app.json`)

- `package_id`: reverse-domain, lowercase letters/numbers only, no hyphens,
  ≥ 2 segments → `com.doublersquared.autumng2`.
- `name` ≤ 20 chars, `version` semver `x.y.z`.
- `min_sdk_version` must match the bundled SDK (`0.0.16`).
- `min_app_version` is stamped at pack time from the SDK floor (`2.2.10` for
  `0.0.16`); CLI 0.3.1 still requires the field to be present in `app.json`.
- `permissions` is an array of objects; can be empty (`[]`). Declare only what
  the app uses. `network` takes an optional `whitelist`; other names:
  `location`, `g2-microphone`, `phone-microphone`, `album`, `camera`.
- `supported_languages`: `en`, `de`, `fr`, `es`, `it`, `zh`, `ja`, `ko`.

Pack command:

```bash
evenhub pack app.json build/web --sdk-ver 0.0.16 -o autumn-g2.ehpk
```
