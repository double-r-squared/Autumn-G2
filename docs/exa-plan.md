# Exa integration plan (draft)

Status: **planning only** — no Exa code, settings, or proxy routes are
implemented yet. This is a draft for refinement before Phase 1 starts.

## Goal

Add Exa as a second live research provider alongside Autumn. Users can save an
Exa API key, create Exa searches from the existing task flow, and see results in
the same phone chat, results view, and glasses HUD without building a separate
display pipeline.

Non-goals for Phase 1:

- Replacing Autumn as the default live provider.
- Exa Agent async runs, streaming answers, Monitors, Websets, or image thumbnails.
- Changing the Dashboard Widget (stays Autumn-backed initially).
- Sending Exa output through Autumn's `/task` API.

## Exa API summary

Reference docs: <https://exa.ai/docs/llms.txt>,
<https://exa.ai/docs/search/quickstart>, <https://exa.ai/docs/search/deep-search>,
<https://exa.ai/docs/reference/answer>, <https://exa.ai/docs/agent/quickstart>.

- Base URL: `https://api.exa.ai`
- Auth: `x-api-key: <EXA_API_KEY>` or `Authorization: Bearer <key>`
- Key creation: <https://dashboard.exa.ai/api-keys>
- Relevant endpoints:
  - `POST /search` — ranked web results with optional `contents.highlights`,
    `contents.text`, `contents.summary`, and `outputSchema` synthesis. Search
    types: `lite` (~200 ms), `auto` (default, ~1 s), `deep-lite` (~4 s),
    `deep` (3–12 s). No pagination; `numResults` up to 100.
  - `POST /answer` — direct answer/summary with citations and optional
    `outputSchema`.
  - `POST /contents` — extract highlights/text/summary for known URLs.
  - `POST /agent/runs` — async, usage-based research/list-building agent;
    poll `GET /agent/runs/{id}` or stream SSE. Supports `outputSchema`,
    `output.text`/`output.structured`/`output.grounding`, `previousRunId` for
    follow-ups, and `effort`/`budget` controls.
- `outputSchema` works with every search type except `lite` and adds an
  `output` object to the response. Text schemas return `output.content`;
  object schemas return structured JSON plus field grounding.
- Responses include `costDollars.total` and result metadata such as `title`,
  `url`, `publishedDate`, `author`, `image`, and `favicon`.

## Recommended architecture

```
Composer → AppState provider mode
  ├─ Canned → FixtureClient  (local fixtures)
  ├─ Autumn → AutumnClient   → Worker /task…      → api.autumn.ai
  └─ Exa    → ExaClient      → Worker /exa/search → api.exa.ai
        │
        ▼  each client maps its wire payload into provider-neutral domain models
  TaskRun / ResultOutput / ResultRow / ResultSchema
        │
        ▼
  SavedTask (local; provider tag + provider metadata)
        │
        ▼
  Phone chat + results + glasses HUD (no provider imports)
```

Why this shape:

- **Provider is not row type.** Both providers can represent people, companies,
  or web pages. Shared UI should depend on generic rows (plus optional row
  kind/details), never on `AutumnRow` or `ExaRow`.
- **No Exa → Autumn normalization.** Exa and Autumn each adapt their own wire
  response into shared domain models. `AutumnTask`/`AutumnRow` stop being the
  app-wide currency; the shared models are `ResultRow`, `ResultOutput`,
  `TaskRun`, etc.
- `outputSchema: { type: "text" }` on `auto`/`deep` gives both ranked results
  and a synthesized answer for the chat bubble in one request.
- Exa Search has no server-side task list/history like Autumn's `GET /task`, so
  Exa tasks remain local `SavedTask` records.
- The Worker keeps the existing browser transport/whitelist and avoids direct
  cross-origin calls from the WebView.

## Domain model: provider-neutral rows

Introduce/move shared types into `lib/models/` (or rename in place if churn
stays manageable):

```text
lib/models/
  result_row.dart      ResultRow, ResultCell, ResultOutput, ResultSchema
  research_task.dart   TaskRun, TaskSummary, ActivityGroup, ActivityEntry
  saved_task.dart      SavedTask + provider + provider metadata
```

- `ResultRow` is the current generic row behavior with a neutral name:
  ordered `fields: Map<String, ResultCell>`, `sources: Map<String, String>`,
  and optional `kind` (`generic`, `webResult`, `person`, `company`) plus
  optional typed details/metadata when a presentation needs more than
  label/value cells.
- `ResultCell` keeps `value`, `sourceId`, and `rawValue`; Exa highlights/dates
  can stay structured in `rawValue` or be formatted at the adapter boundary.
- `ResultSchema` replaces `AutumnSchema`; existing profile/company schemas
  become domain schemas/row-kind helpers over `ResultRow` rather than
  Autumn-named row wrappers.
- `TaskRun` is the provider-neutral live status model used during execution
  (state, done, message, answer, progress, cost/usage fields, activity).
  Autumn wire/event parsing stays in `lib/services/autumn/` and maps into
  `TaskRun`; Exa parsing stays in `lib/services/exa/` and maps into
  `TaskRun`/`ResultOutput`.
- Shared widgets, HUD, and `SavedTask` should not import
  `lib/services/autumn/` or `lib/services/exa/`; only `AppState`/provider
  clients touch wire DTOs.

### Extending/specializing rows

Prefer composition/kind over provider subclassing:

- Keep a single `ResultRow` contract for ordering, labels, sources, and HUD
  rendering.
- If a specialized UI needs more structure (for example Exa web-result cards
  with highlights, favicon, published date, or future profile sections), add
  optional `kind` + typed details (`WebResultDetails`, `PersonDetails`, etc.)
  or schema hints. Unknown/unsupported kinds still render through the generic
  field fallback on both phone and HUD.
- Avoid `ExaRow extends ResultRow` / `AutumnRow extends ResultRow` as the main
  extension axis; provider-specific data that leaks into saved tasks belongs in
  row details/metadata or `SavedTask.providerMeta`, not in provider-named rows.
- Incremental migration path: rename `AutumnRow`/`AutumnCell`/`AutumnOutput`/
  `AutumnSchema` to `ResultRow`/`ResultCell`/`ResultOutput`/`ResultSchema` and
  update imports/tests first (temporary typedef aliases are fine within one
  change if needed). Do this as a behavior-preserving Phase 0 before adding Exa.

## Provider and task model

1. Replace the binary `useFixture` mode with a persisted provider mode:

   ```text
   canned | autumn | exa
   ```

   Storage key suggestion: `research:provider` (or `autumn:provider`), with a
   migration from `autumn:use-fixture` (`false` → `autumn`, otherwise `canned`).

2. Tag every `SavedTask` with a provider (`fixture`, `autumn`, `exa`), persisted
   in `SavedTask.toJson` / `fromJson`. Existing tasks without a provider default
   to `autumn` or `fixture` based on legacy mode. Add optional provider
   metadata such as `costUsd` (Exa `costDollars.total`).

3. Autumn remote sync must only merge/replace Autumn tasks:
   - `refreshTasks()` / `_mergeRemoteTasks()` must not remove Exa tasks.
   - Exa tasks skip `GET /task` remote row loading and server refresh.
   - Mixed lists can show all local tasks, with an `Exa` badge/filter later.

4. Define provider capabilities instead of forcing one interface shape:

   - `PromptRunner` (`start`/`poll` or `run` + output) — Autumn async polling,
     Exa synchronous `/search`, Exa Agent async later.
   - `RemoteTaskCatalog` — Autumn `GET /task`; Exa Agent later; Exa Search has
     no remote list.
   - `AttachmentUploader` — Autumn only (draft → upload); the UI checks this
     capability to hide/disable attachments for Exa rather than calling a stub
     that throws.
   - `UsageProvider` — Autumn credits vs Exa per-response `costDollars`.

   `AppState` selects the active provider client and runs the common task
   lifecycle; provider clients map wire JSON into domain models. Do not make
   `ExaClient` implement Autumn's `AutumnApi` with fake methods.

5. Provider-specific details:
   - Attachments (`createDraft`/`upload`) are unsupported by Exa Search: hide
     or disable the attach affordance while Exa is active and explain why.
   - Follow-ups: Exa Search has no thread; re-run with the new prompt (optionally
     pass prior answer context in `systemPrompt`) and replace the task's latest
     rows/answer while keeping chat prompt history. True conversational
     follow-ups wait for Exa Agent `previousRunId`.
   - Do not map Exa rows through person or company schemas in Phase 1; use
     generic `web_results` rows and add typed details later if needed.

## Phase 0 — Shared domain model refactor (prerequisite, no behavior change)

1. Move/rename `AutumnRow`, `AutumnCell`, `AutumnOutput`, `AutumnSchema` (and
   generic activity/task-status types) to provider-neutral `ResultRow`,
   `ResultCell`, `ResultOutput`, `ResultSchema`, `TaskRun`, `ActivityGroup`/
   `ActivityEntry`; update `SavedTask`, HUD, phone views, schemas, and tests.
2. Keep Autumn wire parsing (`AutumnTask.fromJson`, event payload parsing,
   credits, uploads) in `lib/services/autumn/` and map it into domain models.
3. Add provider capability contracts and `SavedTask` provider tagging
   (`provider`, `costUsd`/provider metadata) with legacy migration.
4. Verify `flutter analyze` and all existing tests pass before adding Exa.

## Phase 1 — Exa Search

### Worker proxy

Extend `worker/src/index.js` (hosted `autumn-g2-proxy`) and
`tool/autumn_proxy.mjs` (local dev):

- Add `/exa/*` routes mapped to `https://api.exa.ai/*`:
  - Phase 1: `POST /exa/search`
  - Phase 2 candidates: `POST /exa/answer`, `POST /exa/contents`, and
    `GET /exa/agent/runs/*`.
- Allowlist only known paths/methods; reject everything else with `404/405`.
- Forward caller headers unchanged:
  - `x-api-key` (Exa API key)
  - `content-type`
  - `accept`
  - optionally `authorization` only if bearer support is needed
- Forward upstream status, body, and retry headers; include CORS headers.
- Never store an Exa key in the Worker; add the same origin/path docs as Autumn.
- Browser base URL stays `https://autumn-g2-proxy.roadview.workers.dev`, so
  `app.json` network whitelist needs no change while all Exa traffic goes
  through the Worker.

### Exa client

Add `lib/services/exa/exa_api.dart`:

- `ExaClient` / `HttpExaApi(this.apiKey, {http.Client? client})`, mapping Exa
  wire responses directly into domain `TaskRun`/`ResultOutput`/`ResultRow`
  (no Autumn model imports).
- Calls `autumnApiUrl('/exa/search')` with `X-API-Key: <exa key>`,
  `Content-Type: application/json`.
- Default Phase 1 request:

  ```json
  {
    "query": "<prompt>",
    "type": "auto",
    "numResults": 10,
    "contents": { "highlights": true },
    "outputSchema": {
      "type": "text",
      "description": "Summarize the key findings in concise bullets with citations."
    }
  }
  ```

- Optional `systemPrompt` for source/format guidance (and later follow-up
  context).
- Timeouts: client timeout around 30–45 s for `deep`; `429`/`503` honor
  `Retry-After` and retry with bounded backoff.
- Error mapping:
  - `401` → invalid Exa API key
  - `402` → Exa credits or spending budget exhausted
  - `400` → invalid request/schema; surface Exa's `error` message
  - `429`/`503` → retry/backoff, then task error card
  - network failure → task error card; saved tasks remain intact

## Search tier mapping

Keep the existing Ranger / Scout / Magpie picker and map depth per provider:

| Tier | Exa request | Notes |
| --- | --- | --- |
| Magpie | `type: "lite"` + `contents.highlights` | Fast/cheap ranked results; no `outputSchema` (unsupported on `lite`), so no synthesized answer bubble |
| Scout | `type: "auto"` + `contents.highlights` + text `outputSchema` | Balanced answer + results |
| Ranger | `type: "deep"` + `contents.highlights` + text `outputSchema` | Iterative research answer + results; slower and higher cost |

Recommendation: when switching to Exa, default to **Scout** (or show a cost
hint in Settings) so the global default `Ranger` does not silently trigger
`deep` costs/latency. This mapping is open for refinement.

## Provider → domain mapping

`ExaClient` maps each Exa result directly to a `ResultRow` with stable field
order (no Autumn types involved):

| Exa response field | ResultRow field | Notes |
| --- | --- | --- |
| `title` | `title` | Primary header/title resolution already prefers `title` |
| hostname from `url` | `source` | Derived display source |
| `url` | `url` | Keep tappable link on phone; HUD shows generic field |
| `publishedDate` | `published_date` | Format date-only when valid; omit if absent |
| `author` | `author` | Include when present |
| `highlights` | `snippet` | Join first 1–2 highlights, flatten whitespace, cap ~600–1000 chars |
| `output.content` (text) | `TaskRun.answer` → `SavedTask.answer` | Chat bubble; also store in `responses` if needed |
| `costDollars.total` | `SavedTask.costUsd` | Show estimated cost in task meta; provider metadata, not Autumn credits |

Details:

- `ResultOutput.kind = "web_results"`.
- Do not include `image` or `favicon` in rows for Phase 1. HUD images require
  raw 64×64 grayscale preprocessing and reliable fetch/CORS; arbitrary web
  images are deferred. Later, raw Exa metadata can live in
  `WebResultDetails` for a specialized phone card or a safe Worker image route.
- Omit empty optional fields rather than rendering blank labels.
- `numResults` default 10; cap display rows consistently with existing HUD
  previews/entry clamping.
- Optionally create one provider-neutral `ActivityGroup` entry such as
  `Searched the web with Exa` with search type/result count/cost for phone
  parity, but do not fake Autumn tool activity.

## Settings and UI

### Settings

Add an **Exa API** card alongside the existing **Autumn API** card:

- Password-style key input, masked saved key display, copy button, remove/save
  actions.
- Link to <https://dashboard.exa.ai/api-keys>.
- `localStorage` key suggestion: `exa:api-key` (memory fallback elsewhere); no
  need to mirror to the Even Hub widget storage in Phase 1.
- No credits bar initially. Optionally show a short note that each task reports
  its estimated dollar cost from `costDollars.total`; Exa Team Management API
  credit checks are a later optional enhancement.
- Provider selector/documented default: **Canned**, **Autumn**, or **Exa**.
  Keep canned mode as the safe default for dev/canned fixtures.

### Phone

- Tasks list: Exa tasks show a provider badge (`Exa`) and
  `web_results · N results`; no remote refresh control behavior change for Exa.
- Task view: prompts + synthesized answer bubble (when synthesis is enabled),
  optional cost/duration meta line; attachments disabled/explained for Exa.
- Results detail: generic rows render title/source/url/published date/author/
  snippet; URLs remain tappable and opened externally as today.
- Composer model picker stays Ranger/Scout/Magpie; mapping is provider-aware.

### Glasses HUD

No layout changes required in Phase 1:

- Tasks → results → entry → chat flows consume the normalized saved task.
- Exa rows use the existing generic entry layout (title + fields, wrapped,
  native scroll, clamping).
- Exa chat uses the same prompt/answer history and footer controls.
- Model picker still lists Ranger/Scout/Magpie.
- Verify long URLs/snippets wrap cleanly at 62 columns and preview width; cap
  snippets to avoid huge entry bodies.
- No new image containers in Phase 1.

### Dashboard Widget

Keep the Worker `/widget` endpoint Autumn-backed in Phase 1. Supporting Exa in
the Widget would require Widget config/localStorage passing (for example an
`exaKey`/provider setting) and a Worker-side strategy for "latest Exa task"
since Exa Search keeps no server-side task list. Treat this as a later phase
only if wanted.

## Testing plan

1. **Dart unit tests** (`test/exa_api_test.dart`):
   - Request body mapping for `lite`/`auto`/`deep` tiers and `outputSchema`.
   - Auth header and proxy URL construction.
   - `ResultRow` mapping: missing `publishedDate`/`author`, multiple
     highlights, long snippet truncation, relative/odd URLs, empty results.
   - Error mapping (`401`, `402`, `400`, `429`/`503` retry).
   - `SavedTask` provider/cost serialization and legacy migration.
2. **Provider behavior tests**:
   - Switching provider persists and resets API state correctly.
   - Autumn remote merge preserves Exa tasks.
   - Exa tasks skip remote `GET /task` refresh.
3. **Worker/local proxy tests** (Node script or test harness):
   - `/exa/search` forwards method/headers/body/status to a mocked upstream.
   - Unknown `/exa/*` paths and wrong methods are rejected.
   - CORS preflight includes `X-API-Key`.
4. **Fixtures/dev loop**:
   - Add a synthetic local Exa search fixture under the existing `web/dev/`
     convention (gitignored) and a dev hook (for example `?exa=1`) to seed an
     Exa-style task for phone/HUD screenshots.
   - Run the local Worker proxy plus `flutter run -d web-server --web-port 5173`
     and verify live with a test Exa key; verify mismatch/401 and empty results.
   - Recheck simulator HUD: task list, results rows, entry wrapping/scroll,
     chat answer/footer, model picker.
5. **Docs and release**:
   - Update `docs/exa.md` or this plan into implementation docs, `docs/README.md`,
     `docs/dev-loop.md`, and README feature bullets when Phase 1 lands.
   - Recapture/update phone/HUD README assets if the UI changes (for example
     Settings Exa card).
   - For beta: bump version, pack with `npm run pack:beta`, upload, promote.

## Suggested file map

### Phase 0 — domain decoupling

| File | Change |
| --- | --- |
| `lib/models/result_row.dart` (new) | `ResultRow`, `ResultCell`, `ResultOutput`, `ResultSchema` moved from Autumn names |
| `lib/models/research_task.dart` (new) | Provider-neutral `TaskRun`, `TaskSummary`, activity types |
| `lib/services/research/research_client.dart` (new) | Provider enum + capability contracts |
| `lib/services/autumn/*` | Autumn wire parsing/event mapping into domain models; keep credits/uploads Autumn-specific |
| `lib/models/saved_task.dart` | Rows use `ResultRow`; add `provider`, `costUsd`/provider metadata + migration |
| `lib/hud/*`, `lib/views/*`, schemas, tests | Replace `AutumnRow`/`AutumnSchema` imports with domain `ResultRow`/`ResultSchema` |

### Phase 1 — Exa Search

| File | Change |
| --- | --- |
| `worker/src/index.js` | `/exa/search` proxy route + allowlist/CORS handling |
| `tool/autumn_proxy.mjs` | Local `/exa/search` proxy support |
| `lib/services/exa/exa_api.dart` | `ExaClient`/`HttpExaApi`, request + mapping to domain `ResultRow`, errors |
| `lib/services/storage/settings_store.dart` | `exaApiKeyStorageKey`, provider mode key |
| `lib/app_state.dart` | Provider mode, Exa task flow, remote merge guard, settings persistence |
| `lib/views/settings_view.dart` | Exa API card + provider selector |
| `lib/views/tasks_view.dart` / `task_view.dart` | Provider badge, Exa cost/error/attachment copy (small) |
| `test/exa_api_test.dart` | Unit tests for client/row mapping/errors |
| `test/app_state_provider_test.dart` (or existing test) | Provider selection/merge tests |
| `docs/exa.md`, `docs/README.md`, `docs/dev-loop.md`, `README.md` | Provider docs and screenshots if needed |

## Later phases

### Phase 2 — Answer, Contents, structured outputs

- Add `/exa/answer` mode for answer-first tasks with citations.
- Add `/exa/contents` for fetching a selected result URL / source detail.
- Support structured `outputSchema` tasks (object schemas) with grounding map
  into rows, similar to Autumn `output.schema`.
- Add per-task provider selection in the composer rather than only a global
  provider mode.
- Optional streaming answer updates while search is still running.

### Phase 3 — Exa Agent

- `POST /agent/runs` create run → poll status or stream events.
- Map status/running progress to the existing HUD working state; save run ID on
  `SavedTask` so results can be fetched/replayed.
- Map `output.text` → answer; `output.structured` → rows; `output.grounding` →
  citations/sources.
- Support `previousRunId` for real follow-up conversations.
- Expose `effort` and `budget.maxCostDollars` in Settings/composer for cost
  guardrails (Exa Agent `auto`/`ultra` are metered).
- Consider syncing Agent runs via `GET /agent/runs` into the tasks list.

### Phase 4 — Optional extras

- Exa Monitors / Websets (recurring searches, list building) if useful.
- Dashboard Widget integration for Exa tasks.
- Image/favicon handling on phone only or through a constrained Worker proxy.

## Open questions to refine

1. **Provider selection UX:** global Settings provider in Phase 1 vs a
   composer-level `Autumn | Exa` toggle sooner.
2. **Tier mapping/cost defaults:** confirm Magpie=`lite`, Scout=`auto`+text,
   Ranger=`deep`+text; should Exa default to Scout instead of the global
   Ranger? Should we disable `deep` or show a cost warning?
3. **Result presentation:** start with generic `web_results` `ResultRow`s and
   add optional `kind`/typed row details (`WebResultDetails`, etc.) later; do
   we want any Exa-specific phone card in Phase 1, or keep all rows generic?
   Keep Exa images off the HUD for now?
4. **Follow-up semantics:** re-run a new query in the same task with prior
   context via `systemPrompt`, or defer true follow-ups until Exa Agent?
5. **Widget scope:** confirm Dashboard Widget remains Autumn-only until a later
   phase.
6. **Exa cost visibility:** show `costDollars.total` per task only, or add a
   settings note/budget hint? (No confirmed Exa balance endpoint for regular
   API keys in this plan.)
