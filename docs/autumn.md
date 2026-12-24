# Autumn AI Integration

Autumn research tasks run on the phone side (`lib/services/autumn/`). Results
are parsed into rows and rendered on the glasses HUD as a flat list:
results → one scrollable entry page with all fields for the selected row (see
[hud-ui.md](hud-ui.md)).

## Client interface

`AutumnApi` (`lib/services/autumn/autumn_api.dart`) has two implementations
behind one interface:

- `HttpAutumnApi` — live client through the hosted Cloudflare proxy
  (`https://autumn-g2-proxy.roadview.workers.dev` by default; base overridable
  via `--dart-define=AUTUMN_API_BASE=...`, shared by `HttpAutumnCreditsApi`).
- `FixtureAutumnApi` — canned response loaded over HTTP from
  `/dev/autumn_response.json` (default in dev, toggleable in Settings; the
  choice persists under `autumn:use-fixture`).

`AppState` picks the implementation on first run. Switching the canned
response switch or changing the API key while live resets the client.

### Browser CORS and the hosted proxy

`api.autumn.ai` answers CORS preflights only for allowed origins
(`https://platform.autumn.ai` at the time of testing); it returns
`access-control-allow-origin` only for that origin and otherwise rejects with
`Disallowed CORS origin`. A browser/WebView page therefore needs a proxy that
forwards the API paths with permissive CORS headers.

- **Hosted beta/live proxy:** `https://autumn-g2-proxy.roadview.workers.dev`
  (Cloudflare Worker in `worker/`, deployed with
  `wrangler deploy` from `worker/`). It forwards `/task`, `/tasks`, `/upload`,
  and `/credits` to `https://api.autumn.ai`, forwards `X-API-Key` unchanged,
  and exposes CORS headers. This is the default `autumnApiBase`; the origin is
  in `app.json` `network.whitelist`.
- **Local dev proxy:** `tool/autumn_proxy.mjs` listens on
  `http://127.0.0.1:8787` with the same path forwarding and CORS headers. Run
  it with `npm run proxy` and start Flutter with
  `AUTUMN_API_BASE=http://127.0.0.1:8787` (`npm run dev:live`).

No API key is stored in the proxy; callers send their own `X-API-Key` header.

## Live API flow

Headers: `X-API-Key: <key>`, `Content-Type: application/json`.

1. `GET /task?limit=50` lists account tasks (task ID, name, state, done,
   outcome, row count, timestamps) for the live Tasks root. Tasks are
   account-scoped and canonical on the server; the app caches loaded rows and
   a `remote_row_count` hint locally. `Refresh`, key changes, switching to
   live mode, returning to Tasks, and closing a task refresh the list.
   Opening a task with no cached details calls `GET /task/{task_id}?wait=0`
   (loads `spec.brief`, `queued_messages`, `message`/`answer`, `toolCalls`/
   `toolNames` from tool events, `credits_used`, `elapsed_s`) and
   `GET /task/{task_id}/output` (rows, `output.kind`, and optional
   `output.schema`/`schema_order`). The chat then shows each ask bubble,
   assistant responses (unique `message` events present in the returned
   events plus the latest `message`/`answer`; when all of those are absent it
   falls back to the latest `phase_changed.reason`, then `run_finished.detail`),
   Autumn-style **activity
   groups** per turn, and a compact tool/credit/duration meta line. Activity
   groups summarize the turn as `Thought, ran commands, used tools, updated
   files` (or the applicable subset) as plain collapsible header rows matching
   Autumn's native chat UI; expanding reveals indented icon rows for thoughts,
   `Ran …` commands/code, saved/updated table rows (`Saved 1 row · 16 rows, 11
   columns`), plan updates, and used-tool summaries. Tapping a row expands its
   raw args/result detail. Note: the public API returns only the last 100
   events and latest `message`; earlier assistant turns that have fallen
   outside that event window are not available through the public endpoints
   (the dashboard's internal chat history would need a dedicated history
   route).
2. `POST /task` with body
   `{"prompt": "...", "clarify": false, "version": "ranger"}`.
   `version` is `ranger`, `scout`, or `magpie`. With attachments the body also
   carries the draft `task_id` and `input_files`. Continuing an already-listed
   server task sends its `task_id`; a new live task adopts the server
   `task_id` once `POST /task` returns.
   Structured task schemas are not sent on `POST /task` yet; `research` stays
   open-ended and the client consumes whatever `output.schema`/`schema_order`
   comes back. The HUD entry model already supports future nested sections and
   image rows.
3. `GET /task/{task_id}?wait=50` in a loop until `done: true`.
   HTTP 429/503 pauses for `Retry-After` seconds (default 5) and retries.
   `state: failed` / `canceled` or `state: input-required` surfaces the task
   message as an error; a 402 `out_of_credits` response is shown as the task
   error card.
4. `GET /task/{task_id}/output?limit=100` fetches `rows`.

The API key comes from `--dart-define=AUTUMN_API_KEY=...` and/or the Settings
field (persisted in local storage on web; not synced). If the canned response
is off and the key is empty, the phone shows an error card instead of calling
the API.

## API key and usage

- Create a key in Autumn's dashboard (**Settings → Connect** per Autumn docs)
  and save it in the app's **Settings → Autumn API** card.
- The key is stored locally on the device (web: `localStorage` under
  `autumn:api-key`; memory fallback on other platforms) and is mirrored to the
  Even Hub SDK storage bridge so the Dashboard Widget can bind it; it is not
  synced to Autumn's servers. `--dart-define=AUTUMN_API_KEY=...` still works as
  an initial fallback when no local key is saved.
- Usage tracking calls `GET /credits` with `X-API-Key: <key>`. Response fields
  parsed by `AutumnCredits`: `plan`, `unlimited`, `credits_remaining`,
  `credits_used`, `credits_total`, `monthly_credits`, `billing_reset_at`,
  `user_id`, `email`. The Settings card renders a **usage bar** showing credits
  left (remaining / total; derived from used/total when remaining is absent;
  full bar for unlimited) with `N of M credits left`, plan, optional reset date,
  and a refresh action; `401`/network errors show `Unavailable` with detail.
- Key-gated forms are hidden when live mode is selected without a saved key:
  the task chat composer and usage bar are hidden until a key is saved. In dev
  mode (canned responses on) the composer and canned controls remain visible
  and the usage bar shows a dev placeholder prompting for a key; saving a key
  in dev mode still fetches and displays real credits.
- The canned response default does not require a key; a saved key is only
  needed for live task calls (`Use canned response` off) and real credits.

## Composer, model tiers, and attachments

- The task composer was moved out of Settings into the task view and floats
  over the scrolling entries without an opaque footer bar. In standby it is a
  single rounded line: **+** inline with `Message Autumn...`. Focusing/typing
  or attaching files expands it upward; the footer reveals the **model picker**
  (`Ranger ⌄`) to the left of a circular **↑** send button. The multiline text
  area grows upward with a 6-line height cap.
- Model tiers are `ranger` → **Ranger**, `scout` → **Scout**, and `magpie` →
  **Magpie** (default `ranger`). The selected tier is persisted under
  `autumn:model-version` and is sent as `version` on `POST /task`.
- The model dropdown lists all tiers with the selected tier first, highlighted
  in the accent color, and is sized to the largest label with equal padding on
  both ends. Autumn exposes no model status endpoint, so no status indicators
  are shown.
- The **+** button picks `.csv`, `.txt`, `.md`, or `.markdown` files (10 MB
  limit; `file_selector` on web) and expands the composer upward with removable
  file-stub tiles (extension, filename, size). On send in live mode:
  `POST /tasks/draft` → for each file
  `POST /upload?task_id=...&filename=...` with raw bytes and
  `Content-Type: application/octet-stream` → `POST /task` with `task_id`,
  `input_files` (validated filenames returned by `/upload`), prompt, and version.
  Canned mode rejects attachments with a message to turn off canned responses;
  no uploads are faked.

## Company schema template

Company rows (and generic research rows with a company-style logo) map through
`AutumnCompanySchema` (`lib/services/autumn/company_schema.dart`) onto a shared
header layout with person profiles:

- `logo_url` (aliases: `logo`, `company_logo_url`, `company_logo`,
  `logo_image_url`, `logo_image`, `brand_logo_url`, `brand_logo`, `icon_url`,
  `icon`, `image_url`, `image`) — company logo URL or local path. When
  `output.kind` is `company`, `image_url`/`image` work as shared entity image
  aliases; `logo_url` is preferred to avoid a missing-kind row being parsed as
  a person profile.
- `location` (`headquarters`, `hq`, `based_in`, `city`)
- `description` (`summary`, `about`, `product`), with a first-fields fallback
  when absent.

Phone company headers show the logo as a contained thumbnail (32px collapsed,
64px expanded) with company-initials fallback, inline with the title and
location just like person headshots. Expanded fields omit raw logo and
name/title keys since the name is already in the header. On the glasses,
company rows with a logo use the compact header layout with containers
`5`/`company` (name + location) and `4`/`logo` plus the body and counter;
profiles use `5`/`profile` and `4`/`headshot`. Company bodies omit logo and
name/title keys so the name is not repeated. Both entity types therefore share
the same image + header + body structure. Person profile links are clickable on
the phone (open externally in a new tab/window) but are omitted from the
glasses profile body along with sources and website.

## Local tasks

The phone app groups task runs into saved tasks persisted on the device through
`SettingsStore` (`autumn:cases` and `autumn:case-seq` in `localStorage` on web—
legacy key names retained so existing saved tasks still load; memory fallback
elsewhere):

- Each `SavedTask` stores `id`, `title`, `titleCustomized`, `hasPrompted`,
  user `prompts`, `rows` (serialized via `AutumnRow.toJson`, preserving raw
  list values), `outputKind`, `schema` (optional parsed `AutumnSchema`),
  `error`, `lastMessage`, `answer`, `responses` (assistant bubbles),
  `toolCalls`, `toolNames`, `activityGroups` (Autumn-style expandable
  `AutumnActivityGroup`/`AutumnActivityEntry` turns), `creditsUsed`,
  `elapsedSeconds`,
  `remoteRowCount` (server row-count hint for unopened live tasks), and
  timestamps. `resultCount` prefers loaded `rows.length` and falls
  back to `remoteRowCount`. The chat renders every saved prompt bubble, the
  assistant response bubble, and a compact tool/credit/duration meta line
  (plus tool names) when present.
- In live mode, `GET /task` replaces the visible task list with server tasks
  (reconciling existing local rows/messages by server ID); an active unsynced
  local draft is preserved at the top until sent. Live `run()` adopts the
  returned server task ID, uses `task_id` for follow-up prompts, and refreshes
  the list after completion. Remote tasks without cached rows show their
  server row count and load `GET /task/{id}/output` lazily on open (with a
  loading card/disabled composer while fetching).
- New tasks get a default `task-n (YYYY-MM-DD)` title. The first submitted
  prompt becomes the title unless the user renamed the task first
  (`titleCustomized`); later prompts never override a custom or first-prompt
  title. Renaming always works from the task header.
- The task view has an outer **chat layer** and a nested **results detail
  view**. The chat layer pins a fixed-height Results stub card at the top in
  its own row (primary `Results` + secondary count; no "Artifact" label): a
  scrollable peek of compact entry headers (company/logo rows, person/headshot
  rows) with an opaque-to-blurred gradient header overlay, blurred bottom fade,
  and small drop shadow. List top/bottom padding keeps the first row clear on
  open and lets rows fade under the card edges. The card stays the same height
  regardless of result count (single-entry fill deferred). Tapping it opens the
  detail view (back arrow returns to chat; subtitle shows `Results · N`; no
  chat UI/composer there),
  where entries render as an inline accordion in one card: first expanded by
  default, each header toggles fields/sources or the full person profile
  inline, and >4 entries add an opaque **Collapse all** / **Expand all** pill
  bottom-left and keep the glasses toggle bottom-right. Entry headers show the
  name plus one following field (the expanded body omits it), fields are
  humanized and adaptive inline/stacked, `rule_*` fields sit in a divider-
  separated section at the bottom with right-aligned checks for `match` (X for
  not-match; other values pass through) on the phone, and URLs are tappable
  links.
  Running a prompt updates rows/kind and saves immediately; the outer layer
  also keeps the persistent glasses toggle above the composer.
- **Phone task visibility**: the outer chat layer shows user prompts in subtle
  surface/border bubbles (the only boxed chat messages), an unboxed
  `TaskActivityCard` status row while a task is running, and unboxed
  markdown-rendered assistant responses when saved `answer`/`message` text is
  available. `AutumnTask` parses
  `message`/`answer`, `progress.rows` (falling back to `output_count`) +
  `progress.target`, `stage`/`activity`/`queue.position` for the status label,
  optional tool counts (`tool_calls`/`tool_count`/`tools_used` or tool entries
  in an `events` list), and `credits_used`; `HttpAutumnApi.wait` calls an
  `onUpdate` callback on each status poll so the card updates live. While busy the card shows the animated
  `.` `..` `...` ellipsis (nutshell-G2 style) plus progress rows/tool/credit
  metadata and the latest message; once finished it shows the saved `answer`
  (or latest `message`) as selectable AI response text. This task/response UI
  is intentionally phone-only for now.
- **Canned multi-task dev state**: in canned/dev mode, the app seeds/refreshes
  all three local fixtures as saved tasks: **Cascadia Graph Theory
  Researchers** (16 rows), **Sample Doctoral Ancestry Tree** (15 rows), and the
  **people profile sample** (12 rows). Existing sample tasks are updated in
  place on launch from their fixtures (matched by prompt/title) so stale saved
  rows do not persist across fixture updates; user-created tasks are preserved.
  `?seed=1` triggers seeding explicitly; connecting the bridge / `openHud()`
  ensures the fixtures are seeded before opening the HUD. The glasses root task
  list
  then shows all three tasks, mirroring an account loaded from a live API key.
  Each seeded task carries the fixture's name/prompts, responses, activity
  groups, and tool/credit/elapsed metadata when present, plus schema metadata
  when the fixture output includes it.

## Additive schema scaffold

New output schemas do not need hardcoded classes. `AutumnSchema`
(`lib/services/autumn/autumn_schema.dart`) parses optional `output.schema`
field metadata (type/description/priority) and `output.schema_order` from the
API, and `AutumnEntryScaffold`
(`lib/services/autumn/entry_scaffold.dart`) turns any row into a minimal
presentation:

- **Title**: schema field with `type == "name"` (priority first), else common
  title/name keys, else the first non-empty field.
- **Image** (optional): a field with an image-like type or common
  image/logo/photo/headshot key.
- **Summary** (optional): `description`, `summary`, `about`, `bio`,
  `headline`, `subtitle`, `tagline`, `role`, or `product`.
- **Explicit fields**: every remaining non-empty field in schema order (schema
  keys first, then unmapped row keys), with its humanized label (`rule_` /
  `rules_` prefix stripped, `_`/`-` replaced with spaces, first letter
  capitalized), value, source URL, and optional schema description preserved
  for explicit display. Rule fields with a `match` value are flagged for the
  phone's check-icon row treatment; `not match`/`no match`/`mismatch` values
  use an X icon, and any other value passes through as text.

Higher-level UI (header thumbnails, result rows, previews) only consumes the
title/image/summary roles; the detail views show the explicit fields. Existing
`AutumnProfileSchema` and `AutumnCompanySchema` remain optional templates on
top of this scaffold for richer person/company presentation; the company
fallback still works for arbitrary unknown research rows.

## Output rows

Each row is a JSON object whose non-metadata keys are dynamic fields:

- Cell object `{"value": ..., "source_id": "s1"}` — or a plain scalar.
- Lists are joined with `, `; nested objects are JSON-encoded.
- Keys starting with `_` are metadata and never rendered as fields.
- `_sources` maps source IDs to URLs; the URL is attached to fields whose
  `source_id` matches it.
- Row titles prefer `title`, `name`, `company`, `person`, `headline`, then the
  first non-empty field.

Task status parsing accepts `task_id`/`id`, `state`/`status`, `done`, and
`progress.rows`.

`GET /task/{task_id}/output` also returns an `output` object
(`{id, kind, path}`); `HttpAutumnApi.rows` now returns `AutumnOutput(rows,
kind: ...)`. `kind` is `research`, `person`, or `company`. The fixture mirrors
this with `output.kind` (`dev/autumn_profile_response.json` uses `"person"`).

## Profile schema template

Person rows map through `AutumnProfileSchema` (`lib/services/autumn/profile_schema.dart`)
onto the profile layout. It accepts flat schema columns (lists are read from
raw cell values when the API returns arrays, otherwise newline-separated):

- `image_url` (aliases: `image`, `headshot_url`, `headshot`, `avatar_url`,
  `avatar`, `photo_url`, `photo`, `profile_image_url`, `picture`) — headshot
  URL or local path.
- `headline` (`role`, `tagline`, `subtitle`, or `title` when it differs from the
  name).
- `location` (`based_in`, `city`).
- `about` (`summary`, `bio`, `overview`, or `description`).
- `experience` (`work_experience`, `roles`, `career`).
- `education`, `notes` (`highlights`, `achievements`), `links` (`profiles`,
  `social_links`, `websites`, `urls`).
- Any other non-metadata column becomes an all-caps inline extra field (except
  `website`/`source`/`domain`, which are omitted).

Detection: `output.kind == "person"` always uses the profile layout; rows with
a strong profile signal (image/headline/experience/education/notes/links) and
no `company`/`research` kind also map; `company` and `research` remain on the
generic entry layout. Phone results show a headshot thumbnail, the preview uses
headline/location/about, and the phone detail / glasses entry render the profile
layout (glass entry adds the headshot image container beside the name; see
[hud-ui.md](hud-ui.md)).

### Canned profile fixture

`web/dev/autumn_profile_response.json` is a local-only fixture (gitignored,
stripped from release builds) with `output.kind: "person"` and 12 example rows
(Claude Shannon, Grace Hopper, Alan Turing, Ada Lovelace, Marie Curie, Albert
Einstein, Katherine Johnson, John von Neumann, Donald Knuth, Barbara Liskov,
Margaret Hamilton, and Tim Berners-Lee). The first six have headshots at
`web/dev/profile_claude_shannon.png`, `profile_grace_hopper.png`,
`profile_alan_turing.png`, `profile_ada_lovelace.png`,
`profile_marie_curie.png`, and `profile_albert_einstein.png` (downloaded
public-domain Wikimedia portraits, center cropped to 160×160, converted to
grayscale) referenced as `/dev/profile_*.png`; phone images and HUD
`ImageLoader` resolve leading-slash local asset paths relative to the app base
URL (`resolveAppAssetUri`), so packaged builds served under a path still find
the bundled fixtures and images. The remaining six omit
`image_url` and use initials fallbacks on the phone / text-only profile headers
on the glasses.
The 12 rows overflow the 8-row HUD results window so the centered `↑` / `↓`
overflow arrows are visible. The sample is seeded alongside the other canned
tasks; use `?profile=1` to select it initially (for example
`?demo=1&profile=1` or HUD profile captures).

## Canned fixtures

Fixtures are local-only: `/web/dev/` is gitignored, served by the Flutter dev
server at `/dev/...`, and removed from release output by `npm run build:web`.
Nothing from `web/dev/` ships in the `.ehpk`.

The local fixtures contain synthetic canned examples shaped like real Autumn
task records (prompts, message/events, output rows, and output schema). Real
task responses used for parity work are kept only in gitignored
`web/dev/reference/` as local references and are never used by the demo,
screenshots, or shipped build:

| File | Rows | Contents | Initial sample hook |
| --- | --- | --- | --- |
| `web/dev/autumn_response.json` | 16 | **Cascadia Graph Theory Researchers** (`research`); synthetic task name, `spec.brief` + two sent `queued_messages`, `message`, multi-turn `events` for activity groups, and schema fields `name`, `institution`, `graph_theory_focus`, `region_since`, `profile_url`, `linkedin_url` (plus per-row `rule_*` fields with `match`/`unclear`/`not match` checks) | default / `?demo=1` |
| `web/dev/autumn_doctoral_response.json` | 15 | **Sample Doctoral Ancestry Tree** (`research`); synthetic `spec.brief`, multi-turn `events`, and schema fields `name`, `generation`, `doctoral_student`, `phd_institution`, `phd_year`, `dissertation`, `doctoral_advisors`, `genealogy_url` (plus `rule_chain_link`) | `?doctoral=1` |
| `web/dev/autumn_profile_response.json` | 12 | **People profile sample** (`person`); Claude Shannon, Grace Hopper, Alan Turing, Ada Lovelace, Marie Curie, Albert Einstein, Katherine Johnson, John von Neumann, Donald Knuth, Barbara Liskov, Margaret Hamilton, Tim Berners-Lee | `?profile=1` |

The doctoral fixture has no top-level `message`/`answer`; its final assistant
response falls back to the `phase_changed.reason` in the events list. The
graph-theory and doctoral fixtures carry multiple event turns so the chat shows
Autumn-style activity groups; both outputs exceed the 8-row HUD results window
to exercise the centered `↑` / `↓` arrows. Keep real API captures under
`web/dev/reference/` as development references when shaping canned data; do
not wire them into fixtures or public demo screenshots.

Because the fixtures are not committed, local development needs the files in
`web/dev/`. A minimal fixture has this shape:

```json
{
  "task": {
    "task_id": "dev-task-001",
    "name": "Example task title",
    "state": "completed",
    "done": true,
    "message": "Final response summary.",
    "spec": { "brief": "Initial prompt" },
    "queued_messages": [
      { "text": "Follow-up prompt", "state": "sent" }
    ],
    "events": [],
    "credits_used": 12,
    "elapsed_s": 30,
    "output_count": 2
  },
  "output": {
    "kind": "research",
    "schema_order": ["name", "description"],
    "schema": {
      "name": { "type": "name", "description": "Primary name" },
      "description": { "type": "str", "description": "Short summary" }
    },
    "rows": [
      {
        "name": { "value": "Example row", "source_id": "s1" },
        "description": { "value": "A short description.", "source_id": "s1" },
        "_sources": { "s1": "https://example.com" }
      }
    ]
  }
}
```

Fixture behavior:

- `start` returns the fixture task marked `working` and not done.
- `wait` pauses 600 ms, then returns the fixture task (`done` from the file).
- `rows` returns `output.rows`, `output.kind`, and parsed
  `output.schema`/`schema_order`.
- If the file is missing (HTTP 404), the phone shows a clear error telling you
  to create it locally.
- Settings → **Reload canned response** clears the cached file so edits are
  picked up without restarting. Canned runs still create/update a normal local
  task when sent from the task composer.

The demo prompts mirror each fixture's brief: `?demo=1` runs the Cascadia
graph-theory sample prompt by default (the fixture carries the initial brief
plus two follow-up prompts), `?demo=1&doctoral=1` runs the sample doctoral
ancestry prompt, and `?profile=1` uses **"Build me the profiles of important
scientists."** for the 12-person sample.
