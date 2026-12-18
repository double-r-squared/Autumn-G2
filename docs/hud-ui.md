# Glasses HUD and Phone UI

The HUD has three levels on the 576 × 288 canvas: a **tasks** menu, a **results
menu** split between a navigation column and a live preview, and a single
full-screen **entry** page with all fields for the selected result. The phone
app mirrors this as a tasks list → task view (inline collapsible entries +
floating chat composer).

## Screens

```
Tasks (split view) ──click──► Results (split view) ──click──► Entry (full screen)
      ▲                              ▲                              │
      │                              └────────double-click──────────┘
      └────────double-click──────────┘
      │
      └──double-click──► close page (shutDownPageContainer)
```

| Screen | Left container | Right / full container | Touchpad / ring |
| --- | --- | --- | --- |
| Tasks | Task titles, windowed | Selected task summary (entries/kind/last prompt) | Scroll: change task (wraps); click: open task results; double-click: close HUD |
| Results | Row titles, windowed | Selected row summary / profile preview | Scroll: change row (wraps); click: open entry at top; double-click: back to tasks |
| Entry | — | All fields + sources, paginated if needed | Scroll: page within entry, then previous/next entry (wraps); double-click: back to results; click ignored |
| Profile entry | Headshot image + name/headline header | Profile body: location, about, experience, education, notes, extras | Same paging/cross-entry controls as Entry; headshot stays pinned |
| Company logo entry | Logo image + name/location header | Compact field body (logo key omitted) | Same paging/cross-entry controls as Entry; logo stays pinned |

- Scroll events are boundary `textEvent`s (`1` = top, `2` = bottom) and wrap
  around lists so every swipe moves the selection.
- Entry scrolling is continuous across entries: scrolling past an entry's
  bottom opens the next entry at page 1; scrolling up past the first page opens
  the previous entry's last page. With multiple rows, boundaries wrap around.
- On returning to results, the results selection follows the row most recently
  viewed in the entry. Opening HUD normally lands on **Tasks** with the active
  phone task selected; **Show on glasses** deep-links to that task's Results at
  the chosen row.
- Navigation only listens while the page is open and no render/update is in
  flight.
- With no tasks, the tasks split view opens with `(no tasks)` and a "No tasks
  yet" hint (click ignored, double-click closes). With no rows, a task's
  results view opens with `(no results)` and "No entries yet".

## Container layout

| Screen | `containerID` / name | Position / size | Border | `isEventCapture` |
| --- | --- | --- | --- | --- |
| Tasks & Results | `1` / `nav` | `x=0, y=0, 128 × 288` default (menu width) | width 1, color 8, radius 12, padding 6 | 0 |
| Tasks & Results | `2` / `preview` | `x=132, y=0, 444 × 288` default | none, padding 6 | 1 |
| Results & Entry | `6` / `counter` | `x=512, y=0, 64 × 40` | none, padding 6 | 0 |
| Entry | `3` / `entry` | `x=0, y=0, 576 × 288` | none, padding 6 | 1 |

The top-right `counter` container shows the entry position (`i/total` for
entries; entry headers no longer show an entry page count). It is a stable
anchor while scrolling the results list or crossing between entries; title
headers no longer carry a `[i/total]` prefix. Its height is 40px so the host
does not draw a built-in scrollbar inside the counter. The results preview
title is truncated to fit left of the counter. Tasks split view keeps
`[i/total] Task title` in its preview.

Exactly one container per page captures events. Selection changes on results
and page/entry changes inside the entry view use `textContainerUpgrade` on the
stable `nav`, `preview`, `counter`, `profile`, and `entry` containers (no
rebuild, no flicker). Entering/leaving a screen uses `rebuildPageContainer`
because the container set or geometry changes; first open uses
`createStartUpPageContainer`.

### Profile and company entry layout

Person profiles (rows parsed by `AutumnProfileSchema`, usually with
`output.kind: "person"`) and company rows with a logo (parsed by
`AutumnCompanySchema`) share the same image-container layout: a 64×64 image
beside a two-line header and a shorter body container.

| Container | `containerID` / name | Position / size | Notes |
| --- | --- | --- | --- |
| Image | `4` / `headshot` (person) or `logo` (company) | `x=6, y=6, 64 × 64` | PNG bytes sent after page create/rebuild via `updateImageRawData` |
| Header text | `5` / `profile` (person) or `company` (company) | `x=78, y=0, 430 × 68` | capture 0, padding 6; person: name + headline; company: name + location |
| Entry body text | `3` / `entry` | `x=0, y=72, 576 × 216` | capture 1, padding 6; up to 7 wrapped lines per page; company body omits logo keys |
| Entry counter | `6` / `counter` | `x=512, y=0, 64 × 40` | capture 0, padding 6; `i/total` entry position |

When a profile or company has no loaded image, the header uses the width left
of the counter (`x=0, width=508`) and only header + body + counter text
containers are created. Page
changes update both `profile` and `entry` via `textContainerUpgrade`; crossing
to another profile updates the header/body text and sends new headshot bytes
(serial `updateImageRawData`) when the image changes. If the container set
changes (image ↔ no image), the controller uses rebuild. Image sends wait
100 ms after create/rebuild and are additive to the text HUD, so text remains
usable if the host rejects an image. See `HudImageRenderer` in
`lib/services/glasses/glasses_service.dart`; the mobile stub is unchanged.

`textColor` (brightness 0–4) is omitted, so the host uses its default
brightness 4. SDK `0.0.16` has no container fill/shading field; the palette
uses borders and layout, and `HudTextContainer` can carry a future shading
field when the SDK adds one.

## Glasses image preprocessing

Images sent to the glasses go through `MonotoneGlassesImageFilter`
(`lib/services/images/glasses_image_filter.dart`) before base64 PNG encoding,
with results cached by URL + kind in `HudController`. Output is always 64×64
RGB PNG composited on black, quantized to 16 greyscale levels.

- **Faces / headshots** (`GlassesImageKind.face`):
  1. Center-crop to square, resize to 64×64, flatten alpha on black.
  2. Red-biased grayscale `0.40 R + 0.50 G + 0.10 B`.
  3. Gentle 3×3 Gaussian smoothing (`[1, 2, 1]`) to suppress pore/JPEG noise.
  4. Mild 2%–98% percentile contrast stretch + gamma lift (γ≈1.15).
  5. Subtle 4×4 Bayer ordered dithering to 16 levels to avoid contour rings.
- **Logos / graphics** (`GlassesImageKind.logo`):
  1. Flatten alpha on black and fit inside 64×64 with a 4px margin.
  2. Stronger red/blue separation grayscale `0.50 R + 0.40 G + 0.10 B`.
  3. Black-level crush: luminance below 20 forced to 0.
  4. Stronger unsharp mask (5-tap Gaussian blur, amount 1.15).
  5. Clean 16-level quantization with no dithering.

Malformed/unsupported image bytes fall back to the original bytes so the HUD
never drops an image. The phone continues to display the original images.

## Text budget

- Canvas content limit for create/rebuild is 1000 chars/bytes; `updateText`
  allows 2000.
- Tasks and results nav show a window around the active item (about 8 labels),
  prefixed with `> ` when active, truncated dynamically from menu width (max
  24 characters per label), with `^` / `v` overflow markers. At most 10 lines.
- Task preview shows `[i/total] Task title`, entry count/kind, and last prompt
  (omitted when identical to the title), truncated to 330 characters.
- Results preview shows `Title` (truncated to fit left of the top-right
  counter) plus the first non-title fields, truncated to 330 characters.
- Entry pages keep every field (including title/name, description, location,
  stage, hiring signal, website) and its `Source: <url>` line on one flat page
  when they fit. Pages are capped at 10 rendered lines (header + blank + up to
  8 body lines) and 960 bytes, with a plain `Title` header (truncated to 50
  chars) and no entry page count. The entry counter `i/total` is in the
  separate top-right `counter` container. Long lines word-wrap at 62 columns to use the
  full 576px width and field blocks stay together on a page unless a single
  block is taller than a page.
- Profile body pages are capped at 7 rendered lines and stay within the
  960-byte total together with the two-line profile header. Profile formatting
  uses inline all-caps labels (`LOCATION: ...`), dissolves about prose (no
  "about" label), uses `EXPERIENCE` / `EDUCATION` / `NOTES` headings with
  hyphen bullets, and omits links/sources/website from the glasses entry.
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

`lib/hud/hud_text.dart` maps rows into pages via `HudEntryPage`. Generic rows
use `HudEntryDocument` with `HudEntrySection` groups (optional heading +
blocks); profile rows map through `AutumnProfileSchema` to dedicated profile
pages with a two-line header, inline all-caps metadata, dissolved prose and
bullet sections. Future nested `research` responses can add sections/entries
without rewriting navigation. Headshot images render through
`HudImageRenderer` with the name/headline header beside them.

Generic field formatting (`label\nvalue\nSource: ...` row order) is still used
for non-profile rows; broader schema-driven company formatting remains in
[`backlog.md`](backlog.md) (BL-001).

## Phone UI

Flutter + Forui (`forui: ^0.28.1`) with nutshell typography and three palettes
in `lib/theme/autumn_theme.dart` (Light, Dark, and an Autumn palette sampled
from autumn.ai's cream `#F4F1EC` / surface `#FDFCFC` / espresso `#2E2219` /
orange `#D86B23` tokens), shared wrappers in `lib/widgets/autumn_widgets.dart`,
and the 191-icon Even pixel-art set from even-toolkit in `assets/icons/` (MIT;
see `assets/icons/LICENSE-even-toolkit.txt`). Inter (bundled with Forui)
approximates nutshell's FK Grotesk.

- **Header** (compact, `px-3 pt-2 pb-1`): theme toggle on the left cycling
  Light → Dark → Autumn → System (default Light, sun/moon icon reflecting the
  effective theme); Settings gear on the right, swapping to a Home icon on
  Settings to return to tasks/task.
- **Tasks** (top-level): yellow **New task** button at the top, then a simple
  card list of saved tasks (title + `N entries`/kind, chevron). Empty state
  prompts creating a task. Pressing **New task** creates a `task-n (date)`
  default and opens it immediately.
- **Task**: header with back to tasks, title, and rename button (dialog; a
  rename marks the title custom so the first prompt won't replace it).
  - Entries are an **inline accordion** in one card (no separate result page):
    company rows show a contained logo thumbnail (32px collapsed / 64px
    expanded, initials fallback), name + location right, and a one-line
    description; people rows show a headshot + name/headline, chevron. Both
    entity types share the same thumbnail/header shape. Tap a row to
    collapse/expand it; the first entry is expanded by default. Expanded
    headers add an icon-only glasses button immediately left of the collapse
    chevron (**Show on glasses**), replacing the old full-width bar button.
    Expanded company/research rows show every field + `Source:` line and a
    Sources block. Expanded people rows become the full profile view inline:
    64px headshot, name + headline, `LOCATION:` on its own full-width line
    below the headshot row, about prose, Experience / Education / Notes
    bullets, Links, and extras. A single-entry
    task therefore opens directly as that expanded view/list. With more than 4
    entries a small slightly translucent **Collapse all** / **Expand all** pill
    floats above the composer on the left.
  - **Chat composer** floats over the scrolling entry content (Stack overlay)
    with no opaque footer bar or top border; entries remain visible behind the
    transparent surround and can scroll underneath. In standby it is one
    rounded line: **+** inline with the centered `Message Autumn...` hint.
    Focusing/typing or attaching files expands it upward; the text area grows
    up to 6 lines and the bottom-right footer reveals the compact model picker
    (`Ranger ⌄`) and circular yellow **↑** send button. Attached files appear
    above the text as removable file-stub tiles (extension, filename, size).
    Attach supports `.csv`/`.txt`/`.md`/`.markdown` up to 10 MB and uploads via
    draft → `/upload` → `/task` `input_files` in live mode (canned mode rejects
    attachments). The model dropdown lists Ranger/Scout/Magpie with the
    selected tier first highlighted in the accent color and is sized to the
    largest label with equal horizontal padding. A small icon-only glasses
    button floats above the composer on the right while the glasses are not
    connected (hidden once connected) and opens the HUD connection/tasks view.
    Busy status appears just above the box; errors appear as a card in the
    body. The task title updates from the first prompt unless renamed. In live
    mode without a saved API key the composer form is hidden and a notice says
    to add a key in Settings; dev mode (canned responses) keeps it visible.
- **Settings**: Autumn API card, Glasses card, collapsible **Glasses layout**
  card, and tappable **Reload canned response** card.
  - **Autumn API**: when no key is saved, a joined input + **Save** button
    stores the key locally (`localStorage` on web, memory fallback elsewhere)
    and fetches usage from `GET /credits`. When saved, the card shows the masked
    key with copy/remove actions, a **credits usage bar** (remaining/total
    fraction, `N of M credits left`, unlimited handling, reset date when
    present, refresh action, loading/error states), and the account plan,
    followed by the canned-response switch (**Canned sample**: Companies /
    Profile when enabled). In dev mode without a key the card shows a
    placeholder credits bar (`Dev mode` + "Add an API key..." caption); in live
    mode without a key the credits bar is hidden until a key is saved.
  - **Glasses layout**: collapsible card modeled on nutshell-G2's layout card
    with sliders for **Menu width** (60–240 px, step 4, default 128 px) and
    **Preview chars** (60–400, step 10, default 330). Menu label truncation is
    derived from the menu width; changes persist and are pushed to an open HUD
    after a 300 ms debounce via `rebuildPageContainer` so the nav/preview
    container geometry updates.
  - Controls shown only in dev mode: **Canned sample** selector and **Reload
    canned response** card. Model tier is no longer in Settings; it lives in
    the task composer picker and persists locally.
  - Storage: saved tasks (titles, custom-title/prompted flags, prompts, rows,
    output kind, errors), theme preference, API key, and layout knobs persist
    across reloads on web through `lib/services/storage/` (memory fallback
    elsewhere). `?reset=1` clears stored tasks for deterministic dev runs.

## Dev hooks

- `?autostart=1` — when the bridge connects, run the canned fixture if needed
  and open the HUD **tasks** list. Used by simulator automation.
- `?profile=1` — select the canned person-profile sample; combine with
  `?demo=1` or `?autostart=1` to run it directly.
- `?demo=1` — create a task, run the canned fixture immediately, and open it
  in the task view even in a plain browser tab with no bridge, for phone UI
  screenshots.
- `?reset=1` — clear persisted tasks before hooks run.

## Screenshots

- Phone Tasks (Light): [`assets/screenshot.png`](../assets/screenshot.png)
- Phone Task view (Light): [`assets/screenshot-case.png`](../assets/screenshot-case.png)
- Phone Settings + Glasses layout: [`assets/screenshot-settings.png`](../assets/screenshot-settings.png)
- Phone Autumn theme: [`assets/screenshot-autumn.png`](../assets/screenshot-autumn.png)
- Phone People task: [`assets/screenshot-people-list.png`](../assets/screenshot-people-list.png)
- Phone People profile: [`assets/screenshot-people.png`](../assets/screenshot-people.png)
- Glasses tasks split view: [`assets/glasses-cases.png`](../assets/glasses-cases.png)
- Glasses results split view: [`assets/glasses-results.png`](../assets/glasses-results.png)
- Glasses entry page: [`assets/glasses-entry.png`](../assets/glasses-entry.png)
- Glasses people profile: [`assets/glasses-profile.png`](../assets/glasses-profile.png)
