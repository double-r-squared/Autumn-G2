# Backlog

## BL-001 — Schema-driven HUD layout scaffold and entry formatting refactor

**Status:** Backlog (not started)
**Area:** HUD layout/formatting (`lib/hud/hud_text.dart`, future layout layer),
Autumn result schema (`lib/services/autumn/`), entry/preview rendering
**Depends on:** Final Autumn task schema / output shape (see open questions)

### Problem

The current entry view is a generic field dump: every field renders as a
stacked label above a value, followed by a `Source:` line, in raw JSON/fixture
order. For a company result that produces:

```
[1/8] Modal Labs

name
Modal Labs
Source: https://modal.com

description
Serverless GPU compute for AI inference and training.
Source: https://modal.com

location
New York, NY
Source: https://example.com/modal-labs

stage
Series B
Source: https://modal.com

hiring_signal
Hiring founding infrastructure engineers; 12 open roles.
Source: https://example.com/modal-jobs

website
https://modal.com
Source: https://modal.com
```

The stacked labels look like regular content, push useful metadata below
prose, repeat low-signal data (`website`, `Source:`) on every field, and make
the entry harder to scan on the glasses and in the right-hand preview.

### Direction

Move from field dumping to a **schema → layout → UI scaffold** pipeline:

1. **Generic result envelope (minimum contract).**
   - Every result schema provides at least a **title**. The title fills the
     results/menu list and anchors the selected preview and expanded entry.
   - Other schema fields are optional/presentation-aware; the research
     response can remain open-ended.
2. **Schema → generic UI scaffold.**
   - A layout/translator layer takes a result schema + data and produces a
     schema-agnostic scaffold: header/title, inline metadata rows, prose
     blocks, sections, optional nested entries, and images.
   - Known schemas (company/person profiles) can map fields intentionally;
     unknown/open-ended `research` payloads get a graceful fallback.
   - The same scaffold renders in the designated area to the right of the menu
     (selected preview) or expands into the full-screen entry when clicked, and
     can be reused for future nested research sections/entries.
   - `HudController` stays responsible for navigation/paging/cross-entry
     scrolling; it should only receive rendered pages, not schema details.
3. **Formatting rules to apply per layout.**
   - **No stacked labels above values by default.** Low-signal labels such as
     `description` dissolve into a prose block; `location` either dissolves
     into its value or sits to the left/inline as decided by the layout.
   - **Inline all-caps metadata labels** for structured facts that should draw
     the eye and create a visual boundary, e.g. `STAGE: Series B`,
     `LOCATION: New York, NY`.
   - **Order by usefulness, not JSON order.** Key metadata like stage/location
     should come before long prose; `name` dissolves into the title/header.
   - **Drop low-value HUD noise by default:** `website` and per-field `Source:`
     lines can likely be omitted from glasses entries (keep them on the phone
     detail view; a layout may opt back in later).
   - Consistent spacing between blocks; images later render as an image object
     with the name to its right.

Example target shape (illustrative, not final):

```
Modal Labs                        1/8

STAGE: Series B
LOCATION: New York, NY

Serverless GPU compute for AI inference and training.

HIRING SIGNAL: Hiring founding infrastructure engineers;
12 open roles.
```

### Acceptance criteria

- [ ] A generic layout/scaffold model exists and can represent title, inline
      all-caps metadata rows, prose blocks, sections, nested entries, and
      images without leaking raw Autumn field keys into rendering.
- [ ] Company/person-style rows use a schema-aware layout: metadata ordered
      before prose, inline all-caps labels, `description` dissolved into a
      prose block, `location` inline or dissolved, and `website`/`Source:`
      omitted by default.
- [ ] Results preview (right pane) and full-screen entry use the same scaffold
      formatting; the menu list still uses the schema's title.
- [ ] Unknown/open-ended `research` fields fall back to a readable layout
      instead of raw `label\nvalue` dumps.
- [ ] Existing tasks → results → entry navigation, line/byte pagination, and
      cross-entry scrolling remain unchanged; controller tests stay green.
- [ ] Unit tests cover ordering, inline metadata formatting, dissolved prose
      labels, omitted website/source, fallback behavior, and future nested
      sections/images.
- [ ] `docs/hud-ui.md` and screenshots reflect the new entry layout.

### Open questions / decisions needed

- What exact task schema(s) will be sent to `POST /task` (field names, types,
  order hints, description/prose roles, images), and how much schema metadata
  should drive layout vs. per-schema layout definitions?
- Which fields should always be inline all-caps vs. dissolved vs. hidden on
  the HUD (stage/location/hiring signal/website/source), and should `Source:`
  survive anywhere in the glasses UI?
- How should nested `research` sections/entries be represented in the same
  scaffold, and when should image objects + side names be rendered?
- Should layout selection be based on schema type/version, prompt intent, or a
  registered schema-to-layout map with a generic fallback?
- Follow-up: add the chosen structured schema to the Autumn API request once
  company/person/research formats are settled.

## BL-002 — Mobile WebView layout exploration (companies table + chat, people pair)

**Status:** Backlog / exploratory (not pressing)
**Area:** Phone WebView UI (`lib/views/*`, future schema-driven result views),
README screenshots
**Related:** BL-001 (schema → layout scaffold), Autumn.ai reference

### Context

The current phone prompt/results layout is functional but not final; prompt
and results presentation can be revisited later. The schema/layout work in
BL-001 should also feed higher-level phone layouts, not only the glasses HUD:
the schema needs at minimum a title for the list/menu, while specialised
layouts decide table columns, inline metadata, prose, images, and spacing.

### Design notes from Autumn.ai's site (observed 2026-12-16)

- **Research / spreadsheet + chat:** A prompt produces a cited table (e.g.
  "Find 25 Series A startups building AI developer tools.") with columns such
  as company, website, founders, headquarters, product, amount raised, lead
  investors, match/derived columns; every cell carries a source link. On
  desktop the spreadsheet sits alongside a chat UI on the left.
- **Company profile:** entity header (name/logo, domain/LinkedIn/contact,
  one-line status like `active · Series C · San Francisco, California, United
  States`), tabs (Overview, Financials, People, Market, News), a metric grid
  (total funding, last round, valuation, investors, employees, founded,
  monthly visits), overview prose, company info, latest rounds with source
  links, founders & leadership with avatars, sourced notes list, tech stack.
- **People profile:** person header with avatar/initials/name/role, sourced
  work history, social links, and notes.
- **Layout takeaway:** desktop's side-by-side spreadsheet + chat is awkward on
  a phone; translate the hierarchy rather than shrinking it. Company profile
  pages separate scannable facts (metadata/metrics) from long prose and keep
  every claim tied to its source.

### Mobile layout ideas to explore

- **Implemented first pass:** top-level task list + New task, task view with
  dense row format (card format for 1–2 entries), company location to the right
  of the name, and bottom chat composer. Remaining directions below are still
  open.

- **Companies/results:** place a static spreadsheet/table card above the chat
  composer. Default to roughly a quarter of the screen, showing the top ~3
  rows with a fade/ellipsis cue toward the end; allow scrolling inside that
  window and tapping to expand the card to full-screen. Keep the prompt/chat
  area underneath. Evaluate whether columns collapse to the most useful few
  (e.g. company, stage, location, description) on narrow screens.
- **People:** likely a different UI pair rather than forcing the company table
  pattern — consider a profile-oriented card/flow that shares the layout
  language of the glasses entry (title + inline metadata + prose/sections),
  or a list/detail pair; decide after the task schema is settled.
- Keep both layouts driven by the BL-001 schema/scaffold model so the same
  result schema can feed phone tables/profiles, the results menu, the glasses
  preview, and full-screen entries.
- Deferred for now; the current prompt/results UI remains as-is until this is
  prioritised.

### Acceptance criteria (once prioritised)

- [ ] Company/results view has a compact expandable table card above the
      chat composer (default limited rows with scroll/fade affordance, tap to
      expand full-screen, usable prompt area underneath).
- [ ] People view has an evaluated profile-oriented layout pair (or rationale
      for reusing another layout), using the same schema-driven scaffold.
- [ ] Layouts consume the BL-001 schema/scaffold layer rather than raw Autumn
      field keys.
- [ ] README screenshots are refreshed for the new phone layouts.

## BL-003 — Headshot preprocessing / monochrome image pipeline

**Status:** Backlog / exploratory (not a problem yet)
**Area:** image assets (`web/dev/profile_*.png`), `ImageLoader`, future HUD image
layout

For the canned profile sample, headshots were preprocessed once (center crop,
160×160, grayscale, slight contrast/brightness boost) so they read a little
better in the glasses' monochrome 4-bit display; the phone shows the same
processed image. The glasses SDK handles the final conversion and the controller
just sends PNG bytes through `updateImageRawData`.

Don't over-invest here until real profile images show problems. Later ideas:
- Per-surface variants: color/full-detail image for phone, higher-contrast
  monochrome (or dithered) for glasses.
- Automatic face-aware crop, contrast/levels normalization, optional dithering
  only when a photo looks muddy; keep a simple fallback.
- Cache/size budgets, remote image CORS/proxy strategy for live Autumn image
  URLs, and failure fallbacks.
- Decide whether the schema carries one `image_url` or separate variants.

## BL-004 — User-defined schema templates and layout picker

**Status:** Backlog / exploratory
**Progress:** Built-in profile template/alias mapping in `AutumnProfileSchema`
and person layout (phone + glasses); user-editable templates remain future.
**Area:** `AutumnProfileSchema` (current alias template), Settings, future
schema→scaffold layer

The current profile template maps a flat `person` row via field aliases
(`name`, `image_url`, `headline`, `about`, `experience`, `education`, `notes`,
`links`, plus extras) and uses `output.kind` when available. A future Settings
surface could let users pick or edit a schema template (map their own column
names to layout roles, choose a layout, preview the mapping), and optionally
send a structured `output.schema` / `schema_order` to `POST /task`. Keep the
built-in company/person/research templates and generic fallback as defaults.

## BL-005 — Map toolkit icons to common result fields

**Status:** Backlog / needs design discussion
**Area:** schema → scaffold → phone/HUD layout mapping, `lib/widgets/autumn_widgets.dart`
icons (`assets/icons/`), `AutumnEntryScaffold`

Idea: map a small, tractable set of semantic field roles to even-toolkit pixel
icons instead of showing only humanized text labels — for example `location`
→ map pin, `school`/`institution` → graduation cap or building, `profile_url`/
`website` → link, `date`/`year` → calendar, `id` → badge. This should be a
role/semantic mapping layer rather than per-schema UI code, and it needs design
discussion around where that mapping lives between the result model/schema,
the scaffold/view, and the HUD controller ("DOM" equivalent), how fallbacks
behave for unknown fields, and how icons fit the phone detail rows and HUD
text constraints.

## BL-006 — Move Autumn API proxy off the shared RoadView workers.dev subdomain

**Status:** Backlog (accepted for now)
**Area:** `worker/`, `lib/services/autumn/autumn_endpoint.dart`, `app.json`
network whitelist, `docs/autumn.md` / `docs/store-listing.md`

The live Autumn API proxy is a separate Cloudflare Worker (`autumn-g2-proxy`,
source in `worker/`) and does not share code with the RoadView proxy. It is
currently deployed under the same Cloudflare account, whose workers.dev
subdomain is `roadview.workers.dev`, so its URL is
`https://autumn-g2-proxy.roadview.workers.dev`.

### Direction

Give Autumn-G2 an isolated hostname when convenient: a custom domain
(e.g. `autumn-g2-proxy.<owned-domain>`), a separate Cloudflare subdomain, or a
separate account. Then update the app default base URL, `app.json` network
whitelist, store permissions copy, and tests, and repackage/promote a beta.

### Acceptance criteria

- [ ] Worker reachable on an Autumn-G2-specific hostname with the same CORS
      and upstream path forwarding behavior
- [ ] Default `autumnApiBase`, `app.json` whitelist, docs, and tests updated
- [ ] Old `autumn-g2-proxy.roadview.workers.dev` route removed/decommissioned
- [ ] New beta build uploaded and promoted

## Working agreements

- **README screenshots stay current:** whenever phone or HUD UI changes,
  recapture and replace `assets/screenshot.png`, `assets/screenshot-case*.png`,
  `assets/screenshot-activity.png`, `assets/screenshot-doctoral.png`,
  `assets/screenshot-settings.png`, `assets/screenshot-people*.png`,
  `assets/glasses-*.png`, `assets/logo.png`,
  and any README image embeds in the same change so the README reflects the
  current UI rather than an older iteration. README captures use canned
  fixtures, not live account results.
