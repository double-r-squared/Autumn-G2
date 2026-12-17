# Autumn AI Integration

Autumn research tasks run on the phone side (`lib/services/autumn/`). Results
are parsed into rows and rendered on the glasses HUD as a flat list:
results → one scrollable entry page with all fields for the selected row (see
[hud-ui.md](hud-ui.md)).

## Client interface

`AutumnApi` (`lib/services/autumn/autumn_api.dart`) has two implementations
behind one interface:

- `HttpAutumnApi` — live `https://api.autumn.ai` client.
- `FixtureAutumnApi` — canned response loaded over HTTP from
  `/dev/autumn_response.json` (default in dev, toggleable in Settings).

`AppState` picks the implementation on first run. Switching the canned
response switch or changing the API key while live resets the client.

## Live API flow

Headers: `X-API-Key: <key>`, `Content-Type: application/json`.

1. `POST /task` with body
   `{"prompt": "...", "clarify": false, "version": "ranger"}`.
   `version` is `ranger`, `scout`, or `magpie`.
   Structured task schemas (for example company/person profiles from the API
   docs) are not sent yet; `research` stays open-ended until those output
   schemas are decided. The HUD entry model already supports future nested
   sections and image rows.
2. `GET /task/{task_id}?wait=50` in a loop until `done: true`.
   HTTP 429/503 pauses for `Retry-After` seconds (default 5) and retries.
   `state: failed` / `canceled` or `state: input-required` surfaces the task
   message as an error.
3. `GET /task/{task_id}/output?limit=100` fetches `rows`.

The API key comes from `--dart-define=AUTUMN_API_KEY=...` and/or the Settings
field (in-memory only; not persisted). If the canned response is off and the
key is empty, the phone shows an error card instead of calling the API.

## API key and usage

- Create a key in Autumn's dashboard (**Settings → Connect** per Autumn docs)
  and save it in the app's **Settings → Autumn API** card.
- The key is stored locally on the device (web: `localStorage` under
  `autumn:api-key`; memory fallback on other platforms) and is not synced.
  `--dart-define=AUTUMN_API_KEY=...` still works as an initial fallback when no
  local key is saved.
- Usage tracking calls `GET /credits` with `X-API-Key: <key>`. Response fields
  parsed by `AutumnCredits`: `plan`, `unlimited`, `credits_remaining`,
  `credits_used`, `credits_total`, `monthly_credits`, `billing_reset_at`,
  `user_id`, `email`. The Settings card shows used/total (or remaining)
  credits, plan, and surfaces `401`/network errors as unavailable with a
  refresh action.
- The canned response default does not require a key; a saved key is only
  needed for live task calls (`Use canned response` off) and usage display.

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

## Canned fixture (default)

Fixtures are local-only: `/web/dev/` is gitignored, served by the Flutter dev
server at `/dev/autumn_response.json`, and removed from release output by
`npm run build:web`. Nothing from `web/dev/` ships in the `.ehpk`.

Create `web/dev/autumn_response.json` with at least:

```json
{
  "task": {
    "task_id": "dev-task-001",
    "state": "completed",
    "done": true,
    "progress": { "rows": 2 }
  },
  "output": {
    "rows": [
      {
        "name": { "value": "Modal Labs", "source_id": "s1" },
        "description": {
          "value": "Serverless GPU compute for AI inference.",
          "source_id": "s1"
        },
        "_sources": { "s1": "https://modal.com" }
      },
      {
        "name": { "value": "Together AI", "source_id": "s1" },
        "description": {
          "value": "Open-source generative AI cloud.",
          "source_id": "s1"
        },
        "_sources": { "s1": "https://together.ai" }
      }
    ]
  }
}
```

Fixture behavior:

- `start` returns the fixture task marked `working` and not done.
- `wait` pauses 600 ms, then returns the fixture task (`done` from the file).
- `rows` returns `output.rows`.
- If the file is missing (HTTP 404), the phone shows a clear error telling you
  to create it locally.
- Settings → **Reload canned response** clears the cached file so edits are
  picked up without restarting.

The default demo prompt (used by `?demo=1` and `?autostart=1` when no results
exist) is:

> Find AI infrastructure startups hiring founding engineers.
