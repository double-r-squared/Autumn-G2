# Even Hub Store Listing

## Identity

- **Package ID:** `com.doublersquared.autumng2`
- **Name:** Autumn G2
- **Version:** 0.1.3
- **Tagline:** Autumn research, at a glance on Even G2
- **Store icon:** `assets/evenhub-icon.png` — 24×24 PNG direct downscale of the current pixelated Autumn AI logo (`assets/logo.png`), keeping its green-on-transparent image.
- **Entrypoint:** `index.html`
- **SDK:** 0.0.16 · **Min Even App:** 2.2.10 · **Edition:** 202601
- **Languages:** English

## Store description

Autumn G2 brings Autumn research to your Even G2 glasses.

Ask Autumn from your phone to build a research table, then browse the results directly on the 576 × 288 HUD. Tasks open into scrollable result lists and full-screen entries with schema-ordered fields, profile headshots, company logos, and citation links. The glasses view includes a layered terminal chat with touchpad navigation, a hold-to-talk voice composer, and an animated working signifier.

Features:
- Glasses-first HUD: tasks → results → entry navigation with a windowed task menu, result counts, and i/total counters.
- Structured results: people profiles, companies, links, and arbitrary research schemas rendered as a readable terminal-style entry.
- Chat and voice flow: layered terminal chat, dim bracketed hints, a status timer, and hold-to-talk input panels.
- Phone companion UI: task list, markdown responses, expandable activity groups, model picker, attachments, themes, and HUD layout controls.
- Built-in sample tasks: explore canned graph theory, doctoral ancestry, and people profile examples without an API key.

This beta build includes local sample tasks for evaluation. Add your own Autumn API key in Settings to try live tasks when network access is available. Voice transcription is simulated in this beta.

## Permissions

- **network** (`https://autumn-g2-proxy.roadview.workers.dev`, `https://api.autumn.ai`) — live Autumn API requests through the hosted Cloudflare proxy when an API key is saved.
- **g2-microphone** — glasses microphone control while holding to talk.

## Beta distribution notes

- Beta builds must include the synthetic sample fixtures under `build/web/dev/` (never `web/dev/reference/`); the normal release build strips `dev/`.
- Promote the build to **Beta** and invite `natealmanza3@gmail.com` in **Testing group**. The tester must accept the email invitation so Status becomes **Active**.
- Install on phone: **Even Realities App → Me → Beta tester → Install**. The app then appears in the glasses menu.
- Beta availability requires both a build on the Beta channel and an Active tester membership.
