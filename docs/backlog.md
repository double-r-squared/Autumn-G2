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
[1/8] Modal Labs · 1/2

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
- [ ] Existing two-level navigation, line/byte pagination, and cross-entry
      scrolling remain unchanged; controller tests stay green.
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
