<p align="center">
  <img src="assets/logo.png" width="112" alt="Autumn-G2 pixel logo">
</p>

<h1 align="center">Autumn-G2</h1>

<p align="center">
  <strong>Autumn research, at a glance on your Even G2 glasses.</strong><br>
  Ask from your phone. Browse cited results on a 576 × 288 HUD.
</p>

<p align="center">
  <a href="#screenshots">Screenshots</a> ·
  <a href="#on-the-glasses">Glasses UI</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="docs/README.md">Docs</a>
</p>

Autumn-G2 turns Even G2 glasses into a research results viewer. A Flutter Web
app runs inside the Even Realities app (Consumer Even Hub WebView), drives the
576 × 288 HUD through the official Even Hub JS bridge, and talks to the Autumn
AI API — or to local canned fixtures for token-free development. The
Enterprise mobile SDK path is intentionally stubbed for later.

<p align="center">
  <img src="assets/demo.gif" width="195" alt="Autumn-G2 phone demo">
</p>

## What it does

- **Phone:** a task list and nested task view — fixed-height **Results** stub,
  chat layer with Autumn-style expandable activity groups
  (`Thought, ran commands, used tools, updated files`), schema-ordered entry
  detail, and a growing composer with model picker and file attachments.
- **Glasses:** tasks → results → entry split/full-screen navigation over the
  Even Hub bridge, with `TASKS` root label, windowed nav with `↑` / `↓`
  overflow arrows, image headers for people/company logos, and `i/total`
  counters.
- **Live Autumn:** account task sync (`GET /task`), task prompts/responses and
  tool activity, credits, uploads (`draft` → `/upload` → `/task`), and an
  additive schema scaffold that works with arbitrary research outputs without
  per-schema UI code.
- **Canned mode:** three local fixtures seeded together for development and
  screenshots — the real **Maryland Graph Theory Mathematicians** and **Paulo
  Barreto doctoral ancestry** research outputs plus a 12-person profile sample.
- **Theming:** Light, Dark (default), Autumn (autumn.ai palette), and System;
  persisted HUD layout sliders for menu width and preview characters.

All screenshots and GIFs below are captured in canned mode from the local
fixtures in `web/dev/` — no live account data.

## Screenshots

| Task chat layer | Expanded activity groups |
| --- | --- |
| ![Task chat with Results stub and activity groups](assets/screenshot-case.png) | ![Expanded thought, command, and file activity rows](assets/screenshot-activity.png) |

| Nested results detail | People profile detail |
| --- | --- |
| ![Schema-ordered results detail view](assets/screenshot-case-detail.png) | ![People profile with clickable links](assets/screenshot-people.png) |

| Tasks (Dark, default) | Tasks (Autumn) | Settings |
| --- | --- | --- |
| ![Tasks list with all canned tasks](assets/screenshot.png) | ![Tasks in the Autumn theme](assets/screenshot-autumn.png) | ![Settings with API key, plan, credits, and Connect](assets/screenshot-settings.png) |

## On the glasses

Canned Maryland graph-theory and people profile flows:

| Tasks → results → entry | People profile flow |
| --- | --- |
| ![Glasses HUD navigating tasks, results, and entry](assets/glasses-demo.gif) | ![Glasses HUD browsing people profiles with headshots](assets/glasses-profile.gif) |

Still frames:

| Tasks | Results | Entry | Profile |
| --- | --- | --- | --- |
| ![Glasses tasks list](assets/glasses-cases.png) | ![Glasses results list](assets/glasses-results.png) | ![Glasses entry page](assets/glasses-entry.png) | ![Glasses profile page](assets/glasses-profile.png) |

More assets (including the doctoral task and people list) are in
[`assets/`](assets/) and embedded in [`docs/hud-ui.md`](docs/hud-ui.md).

## Quick start

Prerequisites: Flutter Web, Node.js 22.13+, `evenhub` CLI + `evenhub-simulator`,
and Developer Mode on the G2 for real hardware.

```bash
# Local canned fixtures in web/dev/ are gitignored; formats/examples:
#   docs/autumn.md
npm run dev    # flutter run -d web-server --web-port 5173
npm run sim    # evenhub-simulator http://localhost:5173
```

In the phone UI, canned mode auto-seeds the graph theory, doctoral tree, and
people sample tasks. Open a task to see asks/responses, activity groups, and
the **Results** stub; tap **Results** for the full entry detail. The
persistent glasses toggle above the composer (or bottom-right in detail)
shows/hides the HUD.

### Live Autumn API in the browser/WebView

`api.autumn.ai` only allows CORS from `https://platform.autumn.ai`; local
WebView requests need the bundled dev proxy:

```bash
npm run proxy       # terminal 1: http://127.0.0.1:8787 -> api.autumn.ai
npm run dev:live    # terminal 2: dev server pointed at the proxy
npm run sim         # terminal 3
```

Then save an API key in **Settings** and turn **Use canned response** off.
A hosted/released WebView needs a hosted proxy or an Autumn CORS allowlist
entry — see [`docs/autumn.md`](docs/autumn.md) and
[`docs/dev-loop.md`](docs/dev-loop.md) for details, dev hooks, and hardware/QR
testing.

## Checks and builds

```bash
flutter analyze
flutter test
npm run build:web   # release build; strips build/web/dev
npm run build:sdk   # regenerate web/even_hub_sdk.js after SDK upgrades
evenhub pack app.json build/web --sdk-ver 0.0.16 -o autumn-g2.ehpk
```

## Documentation

- [`docs/README.md`](docs/README.md) — architecture, current behavior, contracts, repo map
- [`docs/hud-ui.md`](docs/hud-ui.md) — phone UI, glasses HUD layouts, image filtering, themes
- [`docs/autumn.md`](docs/autumn.md) — Autumn API flow, live sync, schema scaffold, fixtures
- [`docs/dev-loop.md`](docs/dev-loop.md) — simulator automation, live proxy, hardware QR, screenshots
- [`docs/even-hub-sdk.md`](docs/even-hub-sdk.md) — bridge payloads and SDK gotchas
- [`docs/backlog.md`](docs/backlog.md) — future ideas and work items

## Guardrails

See [`AGENTS.md`](AGENTS.md). In short: all glasses calls go through
`GlassesService`; `lib/services/glasses/glasses_service_mobile.dart` stays a
stub until the Enterprise phase.
