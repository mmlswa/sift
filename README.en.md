<div align="center">
  <img src="app/docs/hero.png" alt="Sift — your own magazine, rebuilt from RSS" width="100%">
</div>

<p align="center">
  <a href="https://flutter.dev"><img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white&style=flat-square"></a>
  <a href="https://developer.android.com"><img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white&style=flat-square"></a>
  <a href="https://github.com/mmlswa/sift/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/mmlswa/sift/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-MIT-5F6F57?style=flat-square"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a>
</p>

Sift is an RSS reader for Android, written in Flutter. It ships with 152 public feeds, prefers the ones matching your device language, and does most of the work on the phone: headline analysis, dedupe, a first pass of about 40 recommendations plus 16 explorations. The model only picks 8 + 6 of those to rewrite. The final order still comes from the local ranker. Slide near the bottom and it quietly pulls another small batch.

No account, no cloud library. Feeds, profile, saved items and reading history stay on the phone.

## Install

Signed APK is in [Releases](https://github.com/mmlswa/sift/releases/latest). Android 7.0 (API 24) and up. If you'd rather build it yourself, the commands are further down.

## Screens

<p align="center">
  <img src="app/docs/screenshots/feed.png" width="19%" alt="Recommendation card">
  <img src="app/docs/screenshots/reading.png" width="19%" alt="In-app reading">
  <img src="app/docs/screenshots/wide.png" width="19%" alt="Wide image shown in full">
  <img src="app/docs/screenshots/text.png" width="19%" alt="Text-only layout">
  <img src="app/docs/screenshots/settings.png" width="19%" alt="Settings">
</p>

<p align="center">
  <sub>Recommendation card · in-app reading · wide images · text-only layout · settings</sub>
</p>

## Why

RSS isn't dead. Most readers just turn "unread" into another job. Sift tries to have something to read the moment you open it: about 40 cards up front, more when you reach the bottom, and no "you're all caught up" dead end.

Signals come from saving, read-later, finishing an article, and swiping past one quickly. Exploration slots cover areas your profile hasn't touched, so the feed doesn't narrow onto the same three topics. Swipe sideways to save or defer; those actions shape the next ranking.

## How it works

**Feeds follow the system language.** `Platform.localeName` decides whether Chinese or English sources dominate: about 68% of each batch, with a soft quota around 75% in the final layout. When system-language sources run short, other languages fill in. No padding with duplicates, no filtering down to an empty feed.

**Forty locally, then the model picks seeds.** The first pass ranks 40 recommendations and 16 explorations on device, so the feed is full immediately. The model only chooses 8 + 6 out of 64 candidates to rewrite. The final 40 come from merging those picks with the local pool, and if the model call fails the pool is still readable.

**Refills don't interrupt the page.** With fewer than ~8 pages left, the next batch of feeds is fetched in the background, producing 12 recommendations and 6 explorations, deduped by `articleId` and appended to the tail. A refill never overwrites the first-round cache, and repeated collisions or failures trigger a 20-second cooldown so it stops hitting the model on every swipe.

**Images decide the layout.** About 30% of pages hold two cards. Normal images get their height from the aspect ratio, low-resolution ones shrink to a side thumbnail, and extreme panoramas show only their top half. Two-card pages put the image on the side so text leads. The two-card budget goes to the emptiest short text pages; long articles and unreadable items never get squeezed in. Text-only content has its own centered full-page layout.

**Nothing is cropped.** Normal images use `BoxFit.contain`, with the same image blurred behind as fill. Only extreme panoramas get cut on the card; the reading view still shows them whole. If an image fails to load, the card falls back to text.

**The home summary is switchable.** Settings can prefer the model's two-sentence rewrite, or turn it off and use the feed's own summary. When the model is unavailable it degrades on its own.

## Flow

```mermaid
flowchart TD
    A["152 bundled feeds"] --> B["Rotating fetch<br/>32 feeds per round · system language first"]
    B --> C["Headline analysis · dedupe"]
    C --> P["Candidate pool<br/>model 64 / local 64"]
    P --> D["Local first pass<br/>40 recommendations + 16 explorations"]
    P --> F["Model picks 8 + 6 seeds"]
    F --> G["Headline · summary rewrite"]
    G --> H["Merge and rank with local pool"]
    H --> I["Swap the current layout in background"]
    D --> I["Card queue"]
    I --> J["Fewer than 8 pages left"]
    J --> K["Fetch 12 + 6 more"]
    K --> I
    classDef local fill:#F7F3E8,stroke:#2B2B2B,stroke-width:1px,color:#1B1B1B;
    classDef model fill:#E8EEE4,stroke:#5F6F57,stroke-width:1px,color:#1B1B1B;
    class A,B,C,P,D,I,J,K local;
    class F,G,H model;
```

A refresh has two halves. The first runs entirely on device and decides what you see first. Only the second calls the model, which filters candidates and rewrites summaries. Original links always come from the RSS.

## Features

- 152 bundled feeds across 20 categories, Chinese and international. 32 fetched per round, 4-second timeout per feed.
- System language first: about 68% of each batch, 75% soft quota in recommendations, backfilled by other languages.
- 40 + 16 read queue: 40 recommendations and 16 explorations ranked locally; an incomplete 0.7.6 cache gets regenerated.
- Tail fetching: under ~8 pages left, 12 + 6 items are appended after dedupe, without jumping the current page.
- Coverage before ranking: every domain and every fetched source keeps a representative before scores fill in the rest, so small domains aren't cut before the model sees them.
- In-app reading: full text when it can be fetched, summary plus original link when it can't.
- Save and read-later: swipe or tap, stored on device.
- Switchable home summary: model rewrite or the feed's own, with automatic fallback.
- Adaptive images: aspect ratio, clarity and cards-per-page pick large, side or partial layouts.
- Reading profile: saving, read-later, finishing and fast swiping all feed it; weights decay over a 21-day half-life.
- Replaceable model: DeepSeek by default, any OpenAI-compatible endpoint accepted.
- Cache first: local data on launch, no repeat model call within 5 minutes.

## Build

Flutter 3.x, Dart 3.3+ and the Android SDK. minSdk 24, targetSdk 36.

```bash
cd app
flutter pub get
flutter test
flutter run
```

Release builds read the model config from environment variables; there's a PowerShell script in `app/tools/` that wraps this:

```bash
flutter build apk \
  --dart-define=SIFT_API_KEY=sk-... \
  --dart-define=SIFT_BASE_URL=https://api.deepseek.com \
  --dart-define=SIFT_MODEL=deepseek-flash
```

Without a key the app opens its first-run setup page. The distributed build compiles endpoint, model and key in through `--dart-define`; the key also goes into secure storage and never into the repo.

There are 72 Flutter tests: source catalog, headline analysis, dedupe, candidate coverage, system-language selection and ranking, pagination, image sizing and extraction, card layout, reading-page fallback.

## Boundaries

- Sift filters and rewrites. It doesn't judge whether a story is true, and every item keeps its source and original link.
- Of the first 40 cards, only 8 recommendations and 6 explorations come from model candidates; the rest are ranked from the local pool. Covers are filled for the first 18 items only; later ones may keep the feed image or have none.
- System language comes from the device locale, not an in-app switch. On an `en-US` simulator English feeds come first, by design.
- Model costs are yours, billed by your provider.
- Images and text belong to their original sites. The app only displays them for reading.
- Android only for now. No cloud sync, no multi-device.

## Version

`0.7.7`. This one adds system-language feed priority, the 40 + 16 read queue and tail fetching, while keeping adaptive images, ~30% two-card pages and narrow-screen / large-font support from 0.7.6. Details in [RELEASE-0.7.7.md](app/RELEASE-0.7.7.md).

## Contributing

Open an issue, or send a PR. [CONTRIBUTING.md](CONTRIBUTING.md) has the details, [ROADMAP.md](ROADMAP.md) shows what I'm likely to touch next. New here? Start with a `good first issue`.

## Credits

A personal project. Interface and interaction take cues from [ReadYou](https://github.com/Ashinch/ReadYou), [Capy Reader](https://github.com/jocmp/capyreader) and [Feeder](https://gitlab.com/spacecowboy/Feeder).

## License

[MIT](LICENSE).
