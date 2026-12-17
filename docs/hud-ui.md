# Glasses HUD and Phone UI

The HUD mirrors nutshell-G2's split view on the 576 × 288 canvas: a nav column
on the left and a live preview on the right. The phone app shows the same
result hierarchy as cards, with the glasses as the compact viewer.

## Screens

```
Results (split view) ──click──► Fields (split view) ──click──► Value (full screen)
       ▲                              │                              │
       └────────double-click──────────┘◄────────double-click────────┘
       │
       └──double-click──► close page (shutDownPageContainer)
```

| Screen | Left container | Right / full container | Touchpad / ring |
| --- | --- | --- | --- |
| Results | Row titles, windowed | Selected row summary | Scroll: change row; click: open fields; double-click: close HUD |
| Fields | Field names of selected row | Selected field value + source | Scroll: change field; click: open full value; double-click: back to results |
| Value | — | Full field value + source | Double-click: back to fields; click/scroll ignored |

- Scroll events are boundary `textEvent`s (`1` = top, `2` = bottom) and wrap
  around the list, so every swipe moves the selection.
- Navigation only listens while the page is open and no render/update is in
  flight.
- With no rows, the split view still opens and shows `(no results)` plus a
  hint on the preview.

## Container layout

| Screen | `containerID` / name | Position / size | Border | `isEventCapture` |
| --- | --- | --- | --- | --- |
| Split view | `1` / `nav` | `x=0, y=0, 224 × 288` | width 1, color 8, radius 12, padding 6 | 0 |
| Split view | `2` / `preview` | `x=228, y=0, 348 × 288` | none, padding 6 | 1 |
| Value | `3` / `value` | `x=0, y=0, 576 × 288` | none, padding 6 | 1 |

Exactly one container per page captures events. Selection and field changes
use `textContainerUpgrade` on the stable `nav` and `preview` containers (no
rebuild, no flicker). Entering/leaving a screen uses `rebuildPageContainer`
because the container set or geometry changes; first open uses
`createStartUpPageContainer`.

`textColor` is omitted (host default brightness 4).

## Text budget

- Canvas content limit for create/rebuild is 1000 characters; `updateText`
  allows 2000.
- Nav shows a window around the active item (about 8 labels), prefixed with
  `> ` when active, truncated to 24 characters per label, with `^` / `v`
  overflow markers. At most 10 lines.
- Nav and preview text is flattened to one line per entry; the full value
  screen preserves line breaks inside field values.
- Preview is truncated to 250 characters; the value screen to 950 characters
  (stays under the 1000-character page limit).
- Row title resolution prefers `title`, `name`, `company`, `person`, or
  `headline`, then the first non-empty field.
- `_sources` maps a cell's `source_id` to a URL, shown as `Source: <url>` on
  field previews and the value screen. Keys starting with `_` never render as
  fields.

## Phone UI

Default Material widgets only, arranged like nutshell-G2:

- Header with `autumn` and a segmented **Assistant / Settings** switch.
- **Assistant**: prompt card with status and **Go**, result rows as tappable
  cards, and a **Glasses** card with the bridge state, last input event, and
  **Open HUD / Close HUD**.
- **Result detail**: field cards with selectable text and per-field sources,
  a sources list, and **Show on glasses** (opens the HUD at that row).
- **Settings**: Autumn API key, canned-response switch, model tier selector
  (`ranger` / `scout` / `magpie`), glasses card, and fixture reload.

## Dev hooks

- `?autostart=1` — when the bridge connects, run the canned fixture (if no
  results yet) and open the split-view HUD. Used by simulator automation.
- `?demo=1` — run the canned fixture immediately, even in a plain browser tab
  with no bridge, for phone UI screenshots.

## Screenshots

- Phone UI: [`assets/screenshot.png`](../assets/screenshot.png)
- Glasses results split view: [`assets/glasses-results.png`](../assets/glasses-results.png)
- Glasses fields split view: [`assets/glasses-fields.png`](../assets/glasses-fields.png)
- Glasses value screen: [`assets/glasses-value.png`](../assets/glasses-value.png)
