# Even Hub Store Listing

## Identity

- **Package ID:** `com.doublersquared.autumng2`
- **Name:** Autumn G2
- **Version:** 0.2.0
- **Tagline:** Autumn research, at a glance on Even G2
- **Category:** AI
- **Store icon:** `assets/evenhub-icon.png` — 24×24 green-on-transparent Even Hub store icon (kept in the portal's required 2×2-block format).
- **README logo:** `assets/logo.png` — dark badge rendition of the new white pixel icon (`assets/autumn-ai.png`).
- **Entrypoint:** `index.html`
- **SDK:** 0.0.16 · **Min Even App:** 2.5.0 · **Edition:** 202601
- **Languages:** English

## Store description

Autumn G2 brings Autumn research to your Even G2 glasses.

Ask Autumn from your phone to build a research table, then browse the results directly on the 576 × 288 HUD. Tasks open into native-scroll result lists and full-screen entries with pinned headers, schema-ordered fields, profile headshots, company logos, and citation links. Results previews stay compact with a trailing ellipsis until clicked: the first click expands the preview in place with a focus border and dims the menu, and the second click opens the full entry. The glasses view includes a native-scroll terminal chat with a dimmer footer, touchpad navigation, a hold-to-talk voice composer, and an animated working signifier.

Features:
- Glasses-first HUD: tasks → results → entry navigation with a windowed task menu, result counts, i/total counters, native-scroll entry/chat bodies, and a contextual New Task + Select Model menu shared with the phone picker.
- Dashboard Widget: add the Autumn G2 widget to the Even G2 Dashboard for an at-a-glance Active Task Snapshot (Card + Expanded) with result and rule-check counts and top matches. Uses the saved Autumn API key when available, with a sample snapshot fallback.
- Structured results: people profiles, companies, links, and arbitrary research schemas rendered as a readable terminal-style entry with expandable preview focus.
- Chat and voice flow: single native-scroll terminal chat, dim bracketed hints, a status timer, and hold-to-talk input panels.
- Phone companion UI: task list, markdown responses, expandable activity groups, model picker, attachments, themes, and HUD layout controls.
- Built-in sample tasks: explore canned graph theory, doctoral ancestry, and people profile examples without an API key.

This beta build includes local sample tasks for evaluation. Add your own Autumn API key in Settings (the card links directly to the Autumn sign-in/sign-up page) to try live tasks when network access is available. Voice transcription is simulated in this beta.

## Permissions

- **network** (`https://autumn-g2-proxy.roadview.workers.dev`, `https://api.autumn.ai`) — live Autumn API requests through the hosted Cloudflare proxy when an API key is saved.
- **g2-microphone** — glasses microphone control while holding to talk.

## Beta distribution notes

- Beta builds must include the synthetic sample fixtures under `build/web/dev/` (never `web/dev/reference/`); the normal release build strips `dev/`.
- Promote the build to **Beta** and invite `natealmanza3@gmail.com` in **Testing group**. The tester must accept the email invitation so Status becomes **Active**.
- Install on phone: **Even Realities App → Me → Beta tester → Install**. The app then appears in the glasses menu.
- Beta availability requires both a build on the Beta channel and an Active tester membership.
