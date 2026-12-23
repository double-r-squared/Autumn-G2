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
```

Contextual menu (`menuObject`) starts with **New Task** and **Select Model**.
The SDK's contextual menu is flat first-level items only (max 10, no nested
submenus), so selecting Select Model opens a separate on-screen `model-picker`
container listing just **Ranger**, **Scout**, **Magpie** (no title or
instructions; `>` points at the highlighted tier and the currently active tier
is bracketed, e.g. `> [Ranger]`), with scroll to move `>` and click/double-click
to select/cancel. Picking a
tier updates the same persisted model version used by the phone composer
picker and returns to the previous screen. New Task opens the draft task
composer. Task switching stays in the on-screen menu because that menu is
effectively unbounded while the contextual menu is capped at 10 items.
Double-click no longer closes the HUD; display power is left to the
host/contextual menu.

| Screen | Left container | Right / full container | Touchpad / ring |
| --- | --- | --- | --- |
| Tasks | Task titles, windowed (full height) | Selected task name (one cut line), count underneath, then a few entry names (unchanged) | Scroll: change task (wraps); click: open task results; double-click ignored |
| Results | Row titles, windowed | Pinned entry header + truncated preview body with `...` (no entry counter) | Scroll: change row (wraps); when preview is expanded, scroll natively and hit bottom/top boundaries to move to the next/previous entry while keeping preview focus; click: expand preview to the full scrollable body and border it, click again: open entry; double-click: while expanded returns to the collapsed menu-focused preview, otherwise back to tasks |
| Entry | Pinned header: name + first following param (no image needed) | One native-scroll body with every other field | Scroll: native host scrolling inside the body; hitting the bottom boundary advances to the next entry (wraps); top boundary stays; double-click: back to results; click opens chat |
| Profile entry | Headshot image + name/headline header | Profile body: location, about, experience, education, notes, extras in one native-scroll container | Same native scrolling; header stays pinned |
| Company logo entry | Logo image + name/location header | Compact field body (logo key omitted) in one native-scroll container | Same native scrolling; logo stays pinned |

- Text containers holding overflowing content scroll **natively in the host**
  when they capture events (`isEventCapture: 1`). The app keeps the complete
  body/chat text in that one container and never fakes line-by-line scrolling
  by swapping windowed content. The host emits boundary `textEvent`s (`1` =
  top, `2` = bottom) only when the user scrolls past the end; Entry uses the
  bottom boundary to advance to the next entry (in place, wrapping) and ignores
  the top boundary.
- Entry bodies and chat history are clamped to the SDK `textContainerUpgrade`
  2000-character limit (entry bodies truncate with `...`; chat keeps the tail
  with a leading `...`). Initial page create/rebuild payloads are clamped to
  the 1000-character limit and immediately upgraded to the full text when
  needed.
- Results previews keep the same pinned two-line header for every template,
  but their body starts truncated to the **Preview chars** setting (and a
  7-line preview window) with a trailing `...` so it fits without scrolling
  and a swipe moves directly to the next/previous row. Clicking the preview
  expands its body in place to the full native-scroll entry text, draws a
  `preview-border` (`1px`, radius 4) around the whole preview pane (header +
  content) and lowers the left menu border to 0; clicking again opens the
  full-screen entry page, double-click
  while expanded returns to the collapsed menu-focused preview, and changing
  rows resets the preview, border, and menu styling. While expanded, hitting
  the bottom/top scroll boundary moves to the next/previous entry and keeps
  preview focus while updating the menu selection. The Tasks preview stays a
  compact task summary (title, result count, first four entry names).
- Menu gradient experiment (Tasks + Results): two `nav-fade-top` / `nav-fade-bot`
  image containers (`14`/`15`, inset 1px, `(navWidth-2) × 64`, rounded outer
  corners, z-order **underneath** the nav: 0/1 vs nav 2) carry an
  ordered-dithered (Bayer 4×4) raw grayscale gradient (`255`/`0` bytes, no
  alpha PNG). The "on" pixels are max brightness white (`255`) and the nav text
  is max brightness (`textColor: 4`) so the dither and text have the same
  brightness/color and the dots do not stand out as a cover layer; black holes
  let the background through and thin out inward. No smooth alpha gradient or
  solid mask is used.
- Opening HUD normally lands on **Tasks** with the active phone task selected;
  **Show on glasses** deep-links to that task's Results at the chosen row.
- Navigation only listens while the page is open and no render/update is in
  flight.
- With no tasks, the tasks split view opens with `(no tasks)` and a "No tasks
  yet" hint (click ignored). With no rows, a task's results view opens with
  `(no results)` and "No entries yet".

## Container layout

| Screen | `containerID` / name | Position / size | Border | `isEventCapture` |
| --- | --- | --- | --- | --- |
| Tasks root | `1` / `nav` | `x=0, y=0, width=navWidth, height=288` default | width 1, color 8, radius 4, padding 6, textColor 4 | 0 |
| Tasks root | `2` / `preview` | `x=navWidth+4, y=0, previewWidth × 288` default | none, padding 6 | 0 |
| Tasks/Results capture box | `18` / `capture` | `x=0, y=0, 576 × 288` | none, padding 0, empty content | 1 while the collapsed menu/preview is shown |
| Menu gradient top/bottom | `14` / `nav-fade-top`, `15` / `nav-fade-bot` | `x=1, y=1` and `y=223`, `(navWidth-2) × 64` | Bayer-dithered raw grayscale bytes (`255`/`0`) with rounded outer corners, underneath nav (z-order 0/1; nav z2), white matches text brightness | 0 |
| Results | `1` / `nav` | `x=0, y=0, width=navWidth, height=288` default | width 1, color 8, radius 4, padding 6, textColor 4 (width 0 while preview is expanded) | 0 |
| Results header | `7` / `previewhdr` | `x=navWidth+4, y=0, previewWidth × 68` (or inset 78px beside an image) | none, padding 6 | 0 |
| Results with image | `4` / `previewimg` | `x=navWidth+10, y=6, 64 × 64` default | none | 0 |
| Results body | `2` / `preview` | `x=navWidth+4, y=72, previewWidth × 216` default | none, padding 6 | 1 only while preview is expanded |
| Expanded preview border | `8` / `preview-border` | `x=navWidth+4, y=0, previewWidth × 288` | width 1, color 8, radius 4, padding 0 | 0 |
| Entry header | `5` / `profile` or `company` | `x=0, y=0, 508 × 68` (or `x=78` beside a 64px image) | capture 0, padding 6; name + first following param (or headline/location) |
| Entry | `6` / `counter` | `x=512, y=0, 64 × 40` | none, padding 6 | 0 |
| Entry | `3` / `entry` | `x=0, y=72, 576 × 216` | none, padding 6; capture 1 |

The Tasks root no longer has a `tasks-title` container: New Task lives in the
contextual menu and the task menu starts at `y=0` with full height. Both left
menus share the same on-screen geometry (`x=0`, `width=navWidth`, border 1,
radius 4, padding 6). Results nav lists window to 8 rows and add centered `↑` / `↓`
glyph rows when entries exist above or below the window (matching nutshell-G2),
up to 10 lines; Tasks nav windows to 6 rows. Arrow rows are centered in the
actual `navWidth` using the G2 space/glyph pixel metrics so they stay centered
when the menu width changes. Results preview titles/headers use
the full width to the right edge—there is no `counter` in Results anymore; the
`i/total` entry counter appears only on the full-screen Entry page.

Results previews use the same pinned header + body layout as the expanded
entry for every template, just sized inside the preview pane: the image (when
present) sits top-left, the two-line header aligns beside it or spans the
preview width, and the body holds the remaining fields/sources truncated to the
**Preview chars** setting and 7-line window with a trailing `...` (so it does
not require scrolling to change rows). Preview rows are wrapped from the
original fields at the preview column width (not re-wrapped from 62-column
full-screen lines), and expanding keeps the same body container geometry
(`y=72, height 216, padding 6`) while reflowing at that same preview width, so
text does not shift or pick up unexpected host wrapping. Selecting a row
updates the nav, header, and body via `textContainerUpgrade`; if the selected
row changes between image/no-image layouts the page rebuilds. The Tasks preview
stays a compact summary, wrapped/truncated to the same preview column width.
Brightness: the Results nav uses `textColor: 4` to match the max-brightness
dither pixels; preview/entry stays default brightness 4.

While the Results preview is collapsed (and on Tasks), the visible text
containers have `isEventCapture: 0` and the empty full-canvas `capture` box
(`18`) is the only capture container, so scrolling the menu list updates the
preview content without host scroll movement/jump. Expanding the preview moves
capture to the `preview` body so the host can natively scroll it, and removes
the `capture` box; collapsing swaps it back.

Exactly one container per page captures events. Selection changes on results
and page/entry changes inside the entry view use `textContainerUpgrade` on the
stable `nav`, `preview`, `previewhdr`, `counter`, `profile`, and `entry`
containers (no rebuild, no flicker). Entering/leaving a screen uses
`rebuildPageContainer` because the container set or geometry changes; first
open uses `createStartUpPageContainer`.

### Unified entry header and body

Every full-screen entry keeps the same pinned header/body layout: a 64×64
image beside a two-line header when one is available, otherwise the header
centered at `x=0` left of the counter; one native-scroll body sits underneath
at `y=72` with the complete text (no line window). Generic rows put the title
plus the first following field (`Label: value`, truncated to fit) in the
header and put every other field/source in the body; profile and company rows
use the same header/body structure. At the bottom scroll boundary a swipe down
advances to the next entry (in place, wrapping); the top boundary is ignored.
Use double-click to return to Results.

| Container | `containerID` / name | Position / size | Notes |
| --- | --- | --- | --- |
| Image | `4` / `headshot` (person) or `logo` (company) | `x=6, y=6, 64 × 64` | PNG bytes sent after page create/rebuild via `updateImageRawData` |
| Header text | `5` / `profile` (person/generic) or `company` (company) | `x=78` with image or `x=0` without, `width=508` without image / `430` with, `y=0, height 68` | capture 0, padding 6; generic: name + first field; person: name + headline; company: name + location |
| Entry body text | `3` / `entry` | `x=0, y=72, 576 × 216` | capture 1, padding 6; one native-scroll container with all remaining body lines; company body omits logo + name/title keys |
| Entry counter | `6` / `counter` | `x=512, y=0, 64 × 40` | capture 0, padding 6; `i/total` entry position |

When a profile or company has no loaded image, the header uses the width left
of the counter (`x=0, width=508`) and header + body + counter text containers
are created. The body is a single native-scroll container. Selecting Select
Model opens the separate on-screen `model-picker` container (model names only;
`>` highlights the picker selection and the active tier is bracketed); closing
it rebuilds the previous screen.
If the container set changes (image ↔ no image), the controller uses rebuild.
Image sends wait ~250 ms after create/rebuild and are additive to the text
HUD,
so text remains usable if the host rejects an image. See `HudImageRenderer` in
`lib/services/glasses/glasses_service.dart`; the mobile stub is unchanged.

`textColor` (brightness 0–4) is omitted on the preview, entry, header, and
counter containers so the host defaults to brightness 4. The Tasks/Results nav
containers also use brightness 4 so the ordered-dither gradient pixels (white
255) match the text brightness instead of appearing as a brighter/darker cover
layer. SDK `0.0.16` has no container fill/shading field; the palette uses
borders and layout, and `HudTextContainer` can carry a future shading field
when the SDK adds one.

## Glasses image preprocessing

Profile and company images sent to the glasses go through
`MonotoneGlassesImageFilter`
(`lib/services/images/glasses_image_filter.dart`) before being converted to
raw 64×64 grayscale bytes (one byte per pixel, sent as a `number[]` in
`updateImageRawData`). Output is always 64×64 grayscale composited on black,
quantized to 16 greyscale levels.

- **Faces / headshots** (`GlassesImageKind.face`):
  1. Center-crop to square, resize to 64×64, flatten alpha on black.
  2. Red-biased grayscale `0.40 R + 0.50 G + 0.10 B`.
  3. Gentle 3×3 Gaussian smoothing (`[1, 2, 1]`) to suppress pore/JPEG noise.
  4. Mild contrast stretch (55% blend toward a 2%–98% percentile stretch) +
     gamma lift (γ≈1.15) to preserve facial shading without blowing highlights,
     plus a soft 40% radial edge vignette that fades from 25% to 80% radius.
  5. Subtle 4×4 Bayer ordered dithering (0.8-step strength) to 16 levels to
     avoid contour rings.
- **Logos / graphics** (`GlassesImageKind.logo`):
  1. Flatten alpha on black and fit inside 64×64 with a 4px margin.
  2. Stronger red/blue separation grayscale `0.50 R + 0.40 G + 0.10 B`.
  3. Black-level crush: luminance below 20 forced to 0.
  4. Stronger unsharp mask (5-tap Gaussian blur, amount 1.15).
  5. Clean 16-level quantization with no dithering.
- Both pipelines finish with a **10px rounded-corner mask** baked into the
  PNG (pixels outside the rounded rect become black/off), so headshots and
  logos look rounded on the glasses without an SDK image-radius field.

Malformed/unsupported image bytes fall back to the original bytes so the HUD
never drops an image. The phone continues to display the original images.

### Working and listening dividers

The footer animations are text-only and use no image containers or spinner.
`HudController` runs a self-scheduling 100ms divider loop: it awaits each
`textContainerUpgrade` completion, then waits the remaining interval (minimum
16ms) before the next frame, avoiding the old skip-tick stutter when a host
call takes slightly longer than 100ms. The working/listening dividers use
container 9 / 10 while active.

- **Working (agent running):** `chat-footer` container `9` shows a 28-cell
  connected rule (`─`, 20px advance). The thinnest `─` cells form the full-width
  base; a 20-cell stretched connected gradient
  `────════━━━━════────` slides left-to-right two cells per tick over it
  (24-frame loop: 20 visible positions + 4 base-only spacing ticks). The wave
  enters and exits fully before the next pulse begins. `chat-footer` still
  holds the status line and timer; the old image spinner and 5-space indent are
  gone.
- **Listening (user speaking):** `compose-footer` container `10` shows a
  27-cell connected rule in the listening phase. A centered thick band (`━`,
  3→9 cells) grows outward and shrinks back (6-frame ping-pong, 100ms/tick),
  flanked by four-cell `═` bands over the full-width thinnest `─` base. The
  center is never empty. Review mode keeps the static 27-cell `─` divider above
  Send / Cancel.

## Text budget

- Canvas content limit for create/rebuild is 1000 chars/bytes; `updateText`
  allows 2000. The app clamps page payloads to 999 UTF-8 bytes and upgrades to
  1999 UTF-8 bytes so simulator/firmware byte limits are never exceeded;
  longer bodies or chat logs get a follow-up `textContainerUpgrade` with the
  full clamped text so native scrolling has everything that fits.
- Results nav shows a window of up to 8 rows around the active item; the Tasks
  root nav windows to 6 rows. Rows are prefixed with `> ` when active and
  three spaces when inactive so the first label character aligns across
  selector/no-selector rows, truncated dynamically from menu width (max 24
  characters per label), and use centered `↑` / `↓` overflow markers
  (at most 10 lines on Results, 8 on Tasks, fitting inside the padded menu
  without a host scrollbar). Chat continuation lines are indented with three
  spaces so wrapped chat text aligns with the text after the `/ ` or `> `
  turn prefix.
- Task preview keeps the task name to one line at 444px (cut with `...` if
  needed), puts the result count (`16 results`) on a second line underneath,
  then shows just the first four result names (`· Avery Chen`, ...) plus `...`
  when more exist, so it previews a few bits without overflowing or triggering
  the host's scrollbar. The Tasks screen has no task-position counter.
- The contextual menu has **New Task** + **Select Model** only; Select Model
  opens the separate `model-picker` container (`17`, `150,24, 276 × 240`,
  capture 1, border 1/radius 4) with just Ranger / Scout / Magpie: `>` points
  at the picker selection and the active tier is bracketed (`[Ranger]`), no
  title or instructions; scroll moves `>`, click selects, double-click
  cancels. Task switching stays on-screen (unbounded task menu). The phone
  composer picker and glasses picker share the same persisted model tier.
- When a row carries `AutumnSchema` metadata (`output.schema` /
  `schema_order`), explicit fields are ordered by that schema and the primary
  name field is preferred for titles; this is additive for arbitrary research
  schemas (no per-schema UI code). The canned Cascadia graph-theory and
  doctoral ancestry samples exercise this with schema-shaped outputs (local
  live references stay in gitignored `web/dev/reference/`); known person/company
  templates still layer their richer layouts on top.
- Results preview keeps the full entry's pinned two-line header and shows the
  remaining body fields/sources truncated to the **Preview chars** setting and
  a 7-line window (with trailing `...`), so it fits without native scrolling;
  swiping changes rows. The same slider continues to control the compact Tasks
  preview.
- Entries always use the pinned header + one native-scroll body. Generic
  fields render inline as `Label: value` (humanized labels, e.g. `Studies graph
  theory: match`), with title + first field in the header and every other
  field/source in the scrolling body; long lines wrap at 62 columns. The entry
  counter `i/total` lives in the separate top-right `counter` container only.
- Profile body lines use inline all-caps labels (`LOCATION: ...`), dissolve
  about prose (no "about" label), use `EXPERIENCE` / `EDUCATION` / `NOTES`
  headings with hyphen bullets, and omit links/sources/website from the glasses
  entry.
- Chat history keeps all lines in one native-scroll text container
  (`x=0, y=0, 576 × 224`, textColor 4, z-order 0) ending exactly at the footer
  top (`224 = 8px padding + 8 blank lines × 27px`) so the last visible chat
  line is not clipped early. The full-size `chat-footer` container
  (`x=0, y=0, 576 × 288`, border 1, radius 12, padding 8, z-order 1) draws the
  rounded frame and pads the footer to the bottom with 8 blank lines before
  the divider/status, so its transparent upper area leaves the history visible
  while the history viewport ends exactly where the footer content begins.
  Footer text is dimmer (textColor 2) than chat history, and `chat-hint`
  (z-order 2, textColor 1) sits at bottom-right. No image masks are used; the
  host's native scroll starts at the top, and when content exceeds 2000
  characters the tail is shown with a leading `...`. The waiting input footer
  has no timer; the timer appears only while the agent is working.
- Entry labels and source URLs are flattened to one line; field values keep
  line breaks.
- Row title resolution prefers `title`, `name`, `company`, `person`, or
  `headline`, then the first non-empty field.
- `_sources` maps a cell's `source_id` to a URL, shown as `Source: <url>`.
  Keys starting with `_` never render as fields.

## Extensible entry model

`lib/hud/hud_text.dart` maps every row into continuous entry data via
`HudEntryData` (always a pinned two-line header + line list) and
`entryBodyText` (full native-scroll body text with limit clamping). Generic rows use
`HudEntryDocument` with `HudEntrySection` groups (optional heading + blocks);
profile rows map through `AutumnProfileSchema` to dedicated profile data with
headline, inline all-caps metadata, dissolved prose and bullet sections.
Future nested `research` responses can add sections/entries without rewriting
navigation. Headshot images render through `HudImageRenderer` with the
name/headline header beside them.

Generic field formatting uses inline `Label: value` rows with humanized labels
and `Source: ...` lines; broader schema-driven company formatting remains in
[`backlog.md`](backlog.md) (BL-001).

## Phone UI

Flutter + Forui (`forui: ^0.28.1`) with nutshell typography and two palettes in
`lib/theme/autumn_theme.dart` (Light and Dark), shared wrappers in
`lib/widgets/autumn_widgets.dart`, and the 191-icon Even pixel-art set from
even-toolkit in `assets/icons/` (MIT; see
`assets/icons/LICENSE-even-toolkit.txt`). Inter (bundled with Forui)
approximates nutshell's FK Grotesk.

- **Header** (compact, `px-3 pt-2 pb-1`, **root screen only**): theme toggle
  on the left cycling Light → Dark → System (default Dark, sun/moon icon
  reflecting the effective theme); Settings gear on the right. These
  icons are hidden on the Task screen and Settings screen to give them more
  vertical space. The Task header owns back/rename; Settings has its own back
  header to return to the Tasks root.
- **Tasks** (top-level): yellow **New task** button at the top, then a simple
  card list of saved tasks (title + `N entries`/kind, chevron). Empty state
  prompts creating a task. Pressing **New task** creates a `task-n (date)`
  default and opens it immediately.
- **Task**: header with back to tasks, title, and rename button (dialog; a
  rename marks the title custom so the first prompt won't replace it).
  - The outer **chat layer** keeps a fixed-height **Results** stub card at the
    top in its own layout row (it does not overlay or grow with results, and
    has no "Artifact" label). Its header shows `Results` with the count in a
    smaller secondary font; the header is an opaque-to-blurred gradient
    overlay over the scrollable peek of compact company/person entry rows,
    with a small drop shadow and blurred bottom fade. The list has top/bottom
    padding so the first row is clear on open and rows fade/blur under the
    edges instead of hard-cutting. Tapping opens the nested detail view.
  - The nested **results detail view** has its own header with a back arrow to
    chat and `Results · N` as the subtitle, plus the full inline **accordion**
    in one card. Collapsed/expanded entry headers show only the first two
    elements: name plus the first following field (e.g. `Institution: ...` or
    `Generation: 0`), with a contained logo thumbnail / initials fallback for
    generic research and company rows, or a headshot/initials fallback + name
    and headline for people rows. The expanded body skips fields already shown
    in the header so nothing is reiterated. Tap a row to collapse/expand it;
    the first entry is expanded by default. Generic/company fields render one
    row per field: label + value stay inline when they fit on one line and
    drop the value underneath the label when they wrap (or when the value has
    line breaks). Field labels are humanized (leading `rule_`/`rules_` prefix
    stripped, `_`/`-` replaced with spaces, first letter capitalized). Rule
    fields are grouped into a rule section at the bottom, separated from the
    regular fields by a divider. Matches collapse to a single line with a green
    stylized check icon on the right instead of the word `match`; values
    matching `not match`/`no match`/`mismatch` show a red X icon on the right;
    uncertain values (`unclear`/`unsure`/`uncertain`/`unknown`/`unverified`/
    `partial`) collapse to an amber `?` aligned in the same right-hand column;
    any other value is passed through inline as `Label: value`. Every URL in field values, `Source:` lines,
    Sources,
    profile sections, and Links is underlined and tappable to open externally.
    Expanded people rows become the full profile view inline: 64px headshot
    (or initials), name + headline, then body starting with `LOCATION:` (no
    longer repeated in the header), about prose, Experience / Education / Notes
    bullets, clickable Links (underlined with a chevron), and extras. With more
    than 4 entries an opaque **Collapse all** / **Expand all** pill floats
    bottom-left; the glasses toggle floats bottom-right. The nested detail view
    keeps no chat/composer; its back arrow collapses the list back into the
    stub card on the chat layer.
  - **Task visibility / AI responses** (phone only): in the outer chat layer
    below the Results stub, each saved prompt appears as a right-aligned user
    bubble in the subtle surface/border style — user prompts are the only boxed
    chat messages. While running, an unboxed `TaskActivityCard` row shows live
    status (animated `.` `..` `...` dots, progress rows/target, optional
    tool-call count and credits, latest markdown `message`); when idle, saved
    assistant responses render unboxed, left-aligned, markdown-formatted
    (headings, paragraphs, bold/italic, inline code, links, lists, code blocks,
    tables, quotes) with optional meta lines for tool calls / credits / elapsed
    time and tool names. Live tasks populate these from
    `GET /task/{id}`; `message` events present in the last 100 events plus the
    latest `message`/`answer` are shown (older turns outside that window are
    not exposed by the public API). Autumn-style **activity groups** sit
    directly in the chat without card chrome: each turn is a collapsible row
    with a note icon, summary phrase (`Thought, ran commands, used tools,
    updated files`), and chevron. Expanding reveals indented icon rows for
    thoughts (pencil), `Ran …` commands (`>_`), saved/updated table rows,
    plan updates, and used-tool summaries; tapping an entry expands raw
    args/result detail. This mirrors nutshell-G2's busy-dot signifier and
    Autumn's native chat tool-use presentation; the HUD stays focused on
    entries/results.
  - **Chat composer** floats over the scrolling chat content (Stack overlay)
    with no opaque footer bar or top border; chat messages remain visible
    behind the transparent surround and can scroll underneath. In standby it is one
    rounded line: **+** inline with the centered `Message Autumn...` hint.
    Focusing/typing or attaching files expands it upward; the text area grows
    up to 6 lines and the bottom-right footer reveals the compact model picker
    (`Ranger ⌄`) and circular yellow **↑** send button. Attached files appear
    above the text as removable file-stub tiles (extension, filename, size).
    Attach supports `.csv`/`.txt`/`.md`/`.markdown` up to 10 MB and uploads via
    draft → `/upload` → `/task` `input_files` in live mode (canned mode rejects
    attachments). The model dropdown lists Ranger/Scout/Magpie with the
    selected tier first highlighted in the accent color and is sized to the
    largest label with equal horizontal padding. A **persistent glasses
    toggle** floats above the composer on the right: when the HUD is hidden it
    shows the selected card (first expanded entry, or the first entry) on the
    glasses/connects if needed; when the HUD is open it appears active in the
    accent color and tapping hides the HUD page without disconnecting the
    bridge (quiet mode), then tapping again restores the visible entry. A
    clear-to-blurred gradient with a soft background scrim sits behind the
    composer at the bottom of the screen to reduce visual noise from scrolling
    entries. Busy status appears just above the box; errors appear as a card
    in the body. The task title updates from the first prompt unless renamed.
    In live mode without a saved API key the composer form is hidden and a
    notice says to add a key in Settings; dev mode (canned responses) keeps it
    visible.
- **Settings**: Autumn API card, Glasses card, collapsible **Glasses layout**
  card, and tappable **Reload canned response** card.
  - **Autumn API**: when no key is saved, a joined input + **Save** button
    stores the key locally (`localStorage` on web, memory fallback elsewhere)
    and fetches usage from `GET /credits`. Below the hint is an underlined
    **Sign in or sign up for an API key** link that opens
    `https://platform.autumn.ai` externally (with a snackbar fallback if the
    host cannot launch it). When saved, the card header adds
    **Plan** + the account plan right-aligned inline with **Autumn API**, and
    the card shows the masked key with copy/remove actions and a **credits
    usage bar** (remaining/total fraction, `N of M credits left`, unlimited
    handling, reset date when present, refresh action, loading/error states),
    followed by the canned-response switch. The switch loads the graph theory,
    doctoral tree, and people sample tasks from `web/dev/` together (no
    single-sample picker). In dev mode without a key the card shows a
    placeholder credits bar (`Dev mode` + "Add an API key..." caption); in live
    mode without a key the credits bar is hidden until a key is saved.
  - **Glasses**: a single row with the status dot, **Glasses** label, and one
    **Connect** button (shows `Connecting` while connecting and `Connected`
    when the bridge is connected; both are disabled). Connect calls
    `GlassesService.initialize()` through `AppState.connectGlasses()`; opening
    the HUD is handled by the glasses toggle in the task view, not Settings.
    The old bridge/last-input debug text is removed.
  - **Glasses layout**: collapsible card modeled on nutshell-G2's layout card
    with sliders for **Menu width** (60–240 px, step 4, default 128 px) and
    **Preview chars** (60–400, step 10, default 330). Menu label truncation is
    derived from the menu width; Preview chars truncates the results preview
    body (with `...`) and the Tasks preview. Changes persist and are pushed to
    an open HUD after a 300 ms debounce via `rebuildPageContainer` so the
    nav/preview container geometry updates.
  - Controls shown only in dev mode: **Reload canned response** card. Model
    tier is no longer in Settings; it lives in the task composer picker and
    the glasses contextual menu, and persists locally.
  - Storage: saved tasks (titles, custom-title/prompted flags, prompts, rows,
    output kind, errors), theme preference, API key, and layout knobs persist
    across reloads on web through `lib/services/storage/` (memory fallback
    elsewhere). `?reset=1` clears stored tasks for deterministic dev runs.

## Dev hooks

- Canned mode auto-seeds all three local fixtures together when no saved task
  has rows: Cascadia graph theory (`web/dev/autumn_response.json`, 16 rows),
  sample doctoral ancestry (`web/dev/autumn_doctoral_response.json`, 15 rows),
  and the people profile sample (`web/dev/autumn_profile_response.json`, 12
  rows).
- Bridge connection always ensures the three canned tasks exist and opens the
  HUD **tasks** list with all three visible (no query flag required).
- `?seed=1` — explicitly run the fixture seed step in the constructor.
- `?profile=1` — select the people profile sample initially in the seeded list;
  combine with `?demo=1` to run it directly.
- `?doctoral=1` — select the sample doctoral ancestry task initially;
  combine with `?demo=1` to run it directly.
- `?demo=1` — create one task, run the selected canned fixture immediately
  (graph theory by default), and open it in the task view even in a plain
  browser tab with no bridge, for phone UI screenshots.
- `?reset=1` — clear persisted tasks before hooks run.

## Screenshots

- Pixel logo: [`assets/logo.png`](../assets/logo.png) (dark badge around the white 24×24 source icon [`assets/autumn-ai.png`](../assets/autumn-ai.png))
- Phone Tasks (Dark, default, all three canned tasks): [`assets/screenshot.png`](../assets/screenshot.png)
- Phone Task view (canned graph theory): [`assets/screenshot-case.png`](../assets/screenshot-case.png)
- Phone expanded activity groups: [`assets/screenshot-activity.png`](../assets/screenshot-activity.png)
- Phone nested results detail: [`assets/screenshot-case-detail.png`](../assets/screenshot-case-detail.png)
- Phone doctoral ancestry task: [`assets/screenshot-doctoral.png`](../assets/screenshot-doctoral.png)
- Phone Settings + Glasses card/layout: [`assets/screenshot-settings.png`](../assets/screenshot-settings.png)
- Phone People task: [`assets/screenshot-people-list.png`](../assets/screenshot-people-list.png)
- Phone People profile: [`assets/screenshot-people.png`](../assets/screenshot-people.png)
- Glasses tasks split view: [`assets/glasses-cases.png`](../assets/glasses-cases.png)
- Glasses results split view: [`assets/glasses-results.png`](../assets/glasses-results.png)
- Glasses entry page: [`assets/glasses-entry.png`](../assets/glasses-entry.png)
- Glasses people profile: [`assets/glasses-profile.png`](../assets/glasses-profile.png)
