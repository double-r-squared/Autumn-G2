# Glasses HUD and Phone UI

The HUD has two levels on the 576 × 288 canvas: a **results menu** split
between a navigation column and a live preview, and a single full-screen
**entry** page with all fields for the selected result. The phone app mirrors
the same two levels as nutshell-style cards.

## Screens

```
Results (split view) ──click──► Entry (full screen, flat scrollable fields)
       ▲                              │
       └────────double-click──────────┘
       │
       └──double-click──► close page (shutDownPageContainer)
```

| Screen | Left container | Right / full container | Touchpad / ring |
| --- | --- | --- | --- |
| Results | Row titles, windowed | Selected row summary | Scroll: change row (wraps); click: open entry at top; double-click: close HUD |
| Entry | — | All fields + sources, paginated if needed | Scroll: page within entry, then previous/next entry (wraps); double-click: back to results; click ignored |

- Scroll events are boundary `textEvent`s (`1` = top, `2` = bottom) and wrap
  around the results list, so every swipe moves the selection.
- Entry scrolling is continuous across entries: scrolling past an entry's
  bottom opens the next entry at page 1; scrolling up past the first page opens
  the previous entry's last page. With multiple rows, boundaries wrap around.
- On returning to results, the results selection follows the row most recently
  viewed in the entry.
- Navigation only listens while the page is open and no render/update is in
  flight.
- With no rows, the results split view still opens and shows `(no results)`
  plus a hint on the preview; click is ignored and double-click closes.

## Container layout

| Screen | `containerID` / name | Position / size | Border | `isEventCapture` |
| --- | --- | --- | --- | --- |
| Results | `1` / `nav` | `x=0, y=0, 224 × 288` | width 1, color 8, radius 12, padding 6 | 0 |
| Results | `2` / `preview` | `x=228, y=0, 348 × 288` | none, padding 6 | 1 |
| Entry | `3` / `entry` | `x=0, y=0, 576 × 288` | none, padding 6 | 1 |

Exactly one container per page captures events. Selection changes on results
and page/entry changes inside the entry view use `textContainerUpgrade` on the
stable `nav`, `preview`, and `entry` containers (no rebuild, no flicker).
Entering/leaving a screen uses `rebuildPageContainer` because the container
set or geometry changes; first open uses `createStartUpPageContainer`.

`textColor` (brightness 0–4) is omitted, so the host uses its default
brightness 4. SDK `0.0.16` has no container fill/shading field; the palette
uses borders and layout, and `HudTextContainer` can carry a future shading
field when the SDK adds one.

## Text budget

- Canvas content limit for create/rebuild is 1000 chars/bytes; `updateText`
  allows 2000.
- Results nav shows a window around the active item (about 8 labels), prefixed
  with `> ` when active, truncated to 24 characters per label, with `^` / `v`
  overflow markers. At most 10 lines.
- Results preview shows `[i/total] Title` plus the first non-title fields,
  truncated to 250 characters.
- Entry pages keep every field (including title/name, description, location,
  stage, hiring signal, website) and its `Source: <url>` line on one flat page
  when they fit. Pages are capped at 10 rendered lines (header + blank + up to
  8 body lines) and 960 bytes, with a `[i/total] Title · page/pages` header
  (title truncated to 24 chars). Long lines word-wrap at 52 columns and field
  blocks stay together on a page unless a single block is taller than a page.
- Keeping each page within the viewport means no host-internal scrolling: every
  touchpad/ring scroll reaches a page boundary and produces the boundary
  `textEvent` the controller uses for page/entry transitions.
- Entry labels and source URLs are flattened to one line; field values keep
  line breaks.
- Row title resolution prefers `title`, `name`, `company`, `person`, or
  `headline`, then the first non-empty field.
- `_sources` maps a cell's `source_id` to a URL, shown as `Source: <url>`.
  Keys starting with `_` never render as fields.

## Extensible entry model

`lib/hud/hud_text.dart` builds an entry as a `HudEntryDocument` with
`HudEntrySection` groups (optional heading + blocks) and an image list
(`HudEntryImage`). Autumn rows map to one section with one block per field;
future `research` responses can nest selectable sections/entries without
rewriting `HudController`. Images are attached to the first page in
`HudEntryPage.images`; rendering them as an image object with the name to its
right is a future addition to the page layout.

Formatting is currently generic (`label\nvalue\nSource: ...` in row order).
Replacing that with schema-driven inline labels/prose/scaffold layouts is
planned in [`backlog.md`](backlog.md) (BL-001).

## Phone UI

Flutter + Forui (`forui: ^0.28.1`) with nutshell's light/dark palette and
typography tokens from `lib/theme/autumn_theme.dart`, shared wrappers in
`lib/widgets/autumn_widgets.dart`, and the 191-icon Even pixel-art set from
even-toolkit in `assets/icons/` (MIT; see
`assets/icons/LICENSE-even-toolkit.txt`). Inter (bundled with Forui)
approximates nutshell's FK Grotesk.

- **Header** (compact, `px-3 pt-2 pb-1`): theme toggle on the left cycling
  Light → Dark → System (default Light, sun/moon icon reflecting the effective
  theme); Settings gear on the right, swapping to a Home icon on Settings to
  return to Assistant.
- **Assistant**: prompt card with Forui multiline input, status line, and
  yellow **Go** button; error card when a task fails; **Results** section header
  with count, tappable result cards (title, dim subtitle, chevron), and the
  Glasses card with bridge state, last input event, and **Open HUD / Close
  HUD**.
- **Result detail**: back header, one card with every field and source, a
  sources card, and full-width yellow **Show on glasses** (opens the HUD at
  that row and returns).
- **Settings**: Autumn API card, Glasses card, collapsible **Glasses layout**
  card, and tappable **Reload canned response** card.
  - **Autumn API**: when no key is saved, a joined input + **Save** button
    stores the key locally (`localStorage` on web, memory fallback elsewhere)
    and fetches usage from `GET /credits`. When saved, the card shows the masked
    key with copy/remove actions, credit usage with a refresh button, and the
    account plan, followed by the canned-response switch and model tier
    segmented control (`Ranger` / `Scout` / `Magpie`).
  - **Glasses layout**: collapsible card modeled on nutshell-G2's layout card
    with sliders for **Menu width** (60–240 px, step 4, default 224 px) and
    **Preview chars** (60–400, step 10, default 250). Menu label truncation is
    derived from the menu width; changes persist and are pushed to an open HUD
    after a 300 ms debounce via `rebuildPageContainer` so the nav/preview
    container geometry updates.
  - Storage: theme preference, API key, and layout knobs persist across
    reloads on web through `lib/services/storage/` (memory fallback elsewhere).

## Dev hooks

- `?autostart=1` — when the bridge connects, run the canned fixture (if no
  results yet) and open the results HUD. Used by simulator automation.
- `?demo=1` — run the canned fixture immediately, even in a plain browser tab
  with no bridge, for phone UI screenshots.

## Screenshots

- Phone UI: [`assets/screenshot.png`](../assets/screenshot.png)
- Phone Settings + Glasses layout: [`assets/screenshot-settings.png`](../assets/screenshot-settings.png)
- Glasses results split view: [`assets/glasses-results.png`](../assets/glasses-results.png)
- Glasses entry page: [`assets/glasses-entry.png`](../assets/glasses-entry.png)
