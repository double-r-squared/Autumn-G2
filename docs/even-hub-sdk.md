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

### Page payload used (`HudLayout.pagePayload`)

Both `createStartUpPageContainer` and `rebuildPageContainer` take the same
page shape. The results split view uses three text containers (`nav` +
`preview` + top-right `counter`, shown below). The tasks split view also uses
three text containers, swapping the counter for the root label: `tasks-title`
(`containerID: 8`, `128 × 40` at `x=0, y=0`, content `TASKS`), `nav` below it
(`x=0, y=40`, height `248`), and `preview` (`x=132, y=0, 444 × 288`, capture
1). No other page uses `tasks-title`.

```json
{
  "containerTotalNum": 3,
  "textObject": [
    {
      "xPosition": 0, "yPosition": 0,
      "width": 128, "height": 288,
      "borderWidth": 1, "borderColor": 8, "borderRadius": 12, "paddingLength": 6,
      "containerID": 1, "containerName": "nav",
      "isEventCapture": 0,
      "content": "..."
    },
    {
      "xPosition": 132, "yPosition": 0,
      "width": 444, "height": 288,
      "borderWidth": 0, "borderColor": 5, "borderRadius": 0, "paddingLength": 6,
      "containerID": 2, "containerName": "preview",
      "isEventCapture": 1,
      "content": "..."
    },
    {
      "xPosition": 512, "yPosition": 0,
      "width": 64, "height": 40,
      "borderWidth": 0, "borderColor": 5, "borderRadius": 0, "paddingLength": 6,
      "containerID": 6, "containerName": "counter",
      "isEventCapture": 0,
      "content": "1/8"
    }
  ]
}
```

The entry screen rebuilds to a full-screen container (`containerID: 3`,
`containerName: "entry"`, `576 × 288`, `isEventCapture: 1`, padding 6) holding
all fields and sources for the selected result, paginated if needed, plus the
same top-right `counter` container (`6` / `counter`, capture 0) showing the
entry position `i/total`. Profile entries add the pinned `headshot` image
container and `profile` header; company rows with a logo add `logo` and
`company` containers instead (see [hud-ui.md](hud-ui.md)).

### Image containers (profile headshots and company logos)

The same create/rebuild page payload accepts `imageObject` (max 4 per page)
alongside `textObject`; `containerTotalNum` counts both. Image container fields:
`xPosition`, `yPosition`, `width` 20–288, `height` 20–144, `containerID`,
`containerName` (≤16 chars); image containers cannot capture events (the entry
text container keeps `isEventCapture: 1`).

- Creation only reserves the image placeholder; call
  `bridge.updateImageRawData({containerID, containerName, imageData})` after
  create/rebuild succeeds. Profile/company images are sent as base64 PNG; the
  host decodes and converts them to 4-bit greyscale.
- The 20×20 working spinner sends **raw packed Gray4** instead: 200 bytes
  (2 pixels per byte, high nibble = left pixel, row-major), base64-encoded.
  SDK `0.0.16` stamps `compressMode: 2` on `ImageRawDataUpdate`, so Even App
  LZ4-compresses the payload in transit; the simulator (`0.9.2+`) accepts raw
  Gray4 directly. Raw Gray4 skips host PNG decode, resize, and greyscale
  conversion. Its pixel-art radar pulse with 16-level rings and core compresses
  to ~64–129 bytes per frame (404 bytes for the four unique frames).
- `zOrderIndex` can only be set at page create/rebuild; there is no in-place
  z-order update, and `rebuildPageContainer` clears image containers. Stacking
  four preloaded frame containers therefore cannot animate by reordering them
  (and would consume all four image slots); cycling frames in one container via
  `updateImageRawData` is the supported path.
- Wait ~100 ms after a rebuild before sending image data so the host registers
  the container. Never call `updateImageRawData` concurrently; send one image at
  a time and await each. Since SDK `0.0.14`, calls are paced at a 100 ms floor;
  the spinner skips a tick rather than queuing when a send is still in flight.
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
upgrades containers `1` (`nav`) and `2` (`preview`) separately on selection
changes; the entry screen upgrades container `3` (`entry`) when paging or
crossing into another entry. Profile entries also upgrade container `5`
(`profile`, name/headline header) with text and container `4` (`headshot`) with
image bytes; company entries with logos use container `5` (`company`) and
container `4` (`logo`).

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
  top/bottom boundary → `textEvent` (eventType `1` top / `2` bottom).
- List container capturing: single press selection → `listEvent`
  (`currentSelectItemIndex` / `currentSelectItemName`); double press →
  `sysEvent`.
- Lifecycle, IMU, and long-press events arrive on `sysEvent`.
- **Zero values may be omitted by the host.** If an event object exists but
  has no `eventType`, treat it as `CLICK_EVENT` (0). Only default after
  confirming that event object exists.
- `WebGlassesService` checks `listEvent`, then `textEvent`, then `sysEvent`,
  and emits a `GlassesInputEvent` with `kind`, `type`, `containerName`,
  optional list fields, and a readable `label`.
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
