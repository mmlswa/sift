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
  <a href="README.md">简体中文</a> · <b>English</b>
</p>

Sift is a Flutter RSS reader for Android. It fetches from 152 bundled public feeds, prefers feeds in your device language, and does headline analysis and de-duplication locally to lay out roughly 40 recommendations plus 16 explorations. The model only picks 8 + 6 seeds to rewrite; the final layout is still decided by the on-device ranker. As you approach the end of the queue, another small batch is fetched and appended.

No account, no cloud content library. Feeds, profile, saved items and reading history all stay on the phone.

## Install

Grab the latest signed APK from [Releases](https://github.com/mmlswa/sift/releases/latest). Android 7.0 (API 24) or newer.

No key is baked into the app: on first launch you can point it at any OpenAI-compatible endpoint, or build it yourself with `--dart-define` (see below).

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

RSS isn't dead — most readers just turn "unread" into another job. Sift tries to have something readable ready the moment you open it: about 40 cards up front, more appended when you reach the bottom, so you never hit a dead end.

Signals come from saving, read-later, finishing, and quickly swiping past. Exploration slots cover areas your profile hasn't reached yet, so the feed doesn't narrow over time. Swipe left or right to save or defer; those actions reshape the next ranking.

## Design choices

**Feed selection follows the system language.** `Platform.localeName` decides whether Chinese or English feeds dominate: about 68% of each batch, with a soft quota of roughly 75% in the final layout. Other languages fill the gap when the system-language pool runs short — no padding with duplicates, no filtering down to an empty feed.

**40 locally first, then let the model pick seeds.** The first pass ranks 40 recommendations + 16 explorations on device so the feed is instantly populated. The model only picks 8 + 6 of the 64 candidates to rewrite; the final 40 still come from merging model picks with the local pool. If the model call fails, the local pool remains readable.

**Tail fetching doesn't interrupt the current page.** When fewer than ~8 pages remain, the next batch of feeds is fetched in the background, producing 12 recommendations + 6 explorations, de-duplicated by `articleId` and appended to the tail. Refills never overwrite the first-round cache, and repeated collisions or failures trigger a 20-second cooldown.

**Images decide the layout; about 30% of pages hold two cards.** Normal images get height from their aspect ratio, low-resolution ones shrink to a side thumbnail, and extreme panoramas show only their top half. Two-card pages put the image on the side so text leads. The two-card budget goes to the emptiest short text pages — long articles, unusual panoramas, and unreadable items are never squeezed in. Text-only content gets its own centered full-page layout.

**Images are not cropped.** Normal images use `BoxFit.contain` with the same image blurred behind as fill; only extreme panoramas show their top half on the card, and the reading view still shows them whole. A failed load falls back to the text card.

**The home summary is switchable.** Settings can prefer the model's two-sentence rewrite, or turn it off and fall back to the feed's own summary. When the model is unavailable it degrades automatically.

## How content flows

```mermaid
flowchart TD
    A["152 bundled feeds"] --> B["Rotating fetch<br/>32 feeds per round · system language first"]
    B --> C["Headline analysis · de-duplication"]
    C --> P["Candidate pool<br/>model 64 / local 64"]
    P --> D["Local first pass<br/>40 recommendations + 16 explorations"]
    P --> F["Model picks 8 + 6 seeds"]
    F --> G["Headline · summary rewrite"]
    G --> H["Merge and rank with local pool"]
    H --> I["Replace the current layout in background"]
    D --> I["Card queue"]
    I --> J["Fewer than 8 pages left"]
    J --> K["Fetch 12 + 6 more"]
    K --> I
    classDef local fill:#F7F3E8,stroke:#2B2B2B,stroke-width:1px,color:#1B1B1B;
    classDef model fill:#E8EEE4,stroke:#5F6F57,stroke-width:1px,color:#1B1B1B;
    class A,B,C,P,D,I,J,K local;
    class F,G,H model;
```

A refresh has two halves. The first half runs entirely on device and decides what you see first; only the second half calls the model, which participates in candidate filtering and summary rewriting. Original links always come from the RSS feeds.

## Features

- **152 bundled feeds** across 20 categories, Chinese and international; 32 fetched per round, 4-second timeout per feed.
- **System language first**: ~68% of each batch, ~75% soft quota in recommendations, backfilled by other languages.
- **40 + 16 read queue**: first pass ranks 40 recommendations + 16 explorations locally; an incomplete 0.7.6 cache is regenerated.
- **Tail fetching**: when fewer than ~8 pages remain, 12 + 6 items are appended after de-duplication, without jumping the current page.
- **Coverage before ranking**: every domain and every fetched source keeps a representative before scores fill the rest, so small domains aren't cut before the model sees them.
- **In-app reading**: full text when it can be fetched, summary plus original link when it can't.
- **Save / read later**: swipe or tap, stored on device.
- **Switchable home summary**: model rewrite or the feed's own, with automatic fallback.
- **Adaptive images**: aspect ratio, clarity and cards-per-page choose large, side or partial layouts.
- **Reading profile**: saving, read-later, finishing and fast swiping all update it; weights decay over a 21-day half-life.
- **Replaceable model**: DeepSeek by default, any OpenAI-compatible endpoint accepted.
- **Cache first**: local data on launch, no repeat model call within 5 minutes.

## Build

Requires Flutter 3.x, Dart 3.3+ and the Android SDK. minSdk 24, targetSdk 36.

```bash
cd app
flutter pub get
flutter test
flutter run
```

Release packaging injects model config through environment variables (Windows / PowerShell script in `app/tools/`):

```bash
flutter build apk \
  --dart-define=SIFT_API_KEY=sk-... \
  --dart-define=SIFT_BASE_URL=https://api.deepseek.com \
  --dart-define=SIFT_MODEL=deepseek-flash
```

Without a key the app opens its first-run configuration page. The distributed build compiles endpoint, model and key in via `--dart-define`; the key is also stored in secure storage and never committed. 72 Flutter tests cover the source catalog, headline analysis, de-duplication, candidate coverage, system-language feed selection and ranking, pagination, image sizing/extraction, card layout and reading-page fallback.

## Boundaries

- Sift filters and rewrites; it does not judge whether news is true. Every item keeps its source and original link.
- Of the first 40 cards, only 8 recommendations + 6 explorations come from model candidates; the rest are ranked from the local pool. Covers are filled for the first 18 items only; later items may keep the feed image or none.
- The system language comes from the device locale, not an in-app switch; on an `en-US` simulator English feeds come first by design.
- Model costs are billed by your model provider.
- Images and text belong to their original sites; the app only displays them for reading.
- Android only for now. No cloud sync, no multi-device.

## Version

Current: `0.7.7`, adding system-language feed priority, the 40 + 16 read queue and tail fetching, while keeping adaptive images, ~30% two-card pages and narrow-screen / large-font support from 0.7.6. Details in [RELEASE-0.7.7.md](app/RELEASE-0.7.7.md).

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) and [ROADMAP.md](ROADMAP.md). New to the codebase? Start from a `good first issue`.

## Credits

A personal project. Interface and interaction take cues from [ReadYou](https://github.com/Ashinch/ReadYou), [Capy Reader](https://github.com/jocmp/capyreader) and [Feeder](https://gitlab.com/spacecowboy/Feeder).

## License

[MIT](LICENSE).
