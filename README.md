# Truth or Dare?? 🍾🔥

Native iOS party game (SwiftUI, iOS 17+) — 5 levels, 300 truths & dares, 13 languages, spin-the-bottle, premium subscription with a 3-day free trial.

## Features

| | |
|---|---|
| **Levels** | 🧊 Chill · 🎉 Party (free) · 😏 Flirty (3 free cards/day) · 🌶️ Spicy · 🔥 Extreme (Premium, 18+) |
| **Players** | Name, avatar, gender and who they're into. Flirty and higher pair partners by attraction (mutual matches first). |
| **Game modes** | Take turns (fair picker: whoever has had the fewest turns goes first, never twice in a row) or Spin the bottle |
| **Mechanics** | Forced dare after 2 truths in a row · 1 reroll per player · swap partner · 60-second dare timer · penalty when you chicken out (can't be skipped) · Hot Seat every 7 rounds · "Legendary" bonus · scoreboard + winner/loser |
| **Monetization** | Weekly + yearly subscription (both with a 3-day trial) + lifetime one-time purchase. Paywall after onboarding, on locked levels, when the daily Flirty cards run out and at the "peak moment" (card 12). |
| **Notifications** | Fri 20:00 / Sat 21:00 / Wed 19:30 party nudges · personal comeback after 3 days ("Lisa still owes everyone a dare") · Spicy teaser for free users · trial reminder 1 day before billing |
| **Languages** | en, nl, de, fr, es, it, pt, tr, pl, ru, ar, ja, zh-Hans — follows the device language automatically |
| **Extras** | Your own cards (Premium) · review prompt after the 2nd game · haptics · privacy manifest |

## Project structure

```
project.yml                 XcodeGen spec (the .xcodeproj is generated, not committed)
TruthOrDare/
  App/                      App entry + RootView
  Models/                   Player, Level, Card, GameMode
  Services/                 GameEngine, Store (StoreKit 2), Notifier, ContentStore, AppState
  Views/                    Onboarding, Home, Players, Game, Paywall, Settings
  Resources/
    Content/content_XX.json the cards per language (id/level/kind/text)
    XX.lproj/               UI translations
    Assets.xcassets         app icon + colors
  Configuration.storekit    local StoreKit test products (Xcode simulator)
tools/
  content_en.py             source of the English cards → content_en.json
  validate_l10n.py          checks all translations (also runs in CI)
  make_icon.py              generates the app icon
ci/ExportOptions.plist      App Store export/upload
.github/workflows/testflight.yml
```

## TestFlight via GitHub Actions

Every push to `main` builds the app and uploads it to TestFlight. You can also start it manually: **Actions → Build & TestFlight → Run workflow**.

### Secrets (Settings → Secrets and variables → Actions)

| Secret | What | Also accepted as |
|---|---|---|
| `APPLE_TEAM_ID` | 10-character Team ID (developer.apple.com → Membership) | `TEAM_ID` |
| `ASC_KEY_ID` | App Store Connect API Key ID | `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_API_KEY_ID`, `API_KEY_ID` |
| `ASC_ISSUER_ID` | Issuer ID (UUID) | `APP_STORE_CONNECT_ISSUER_ID`, `API_ISSUER_ID`, `ISSUER_ID` |
| `ASC_PRIVATE_KEY` | Contents of the `.p8` file (raw text **or** base64) | `APP_STORE_CONNECT_PRIVATE_KEY`, `APP_STORE_CONNECT_API_KEY`, `API_PRIVATE_KEY`, `P8_KEY` |
| `APP_BUNDLE_ID` *(optional)* | e.g. `com.yourname.truthordare`. Default: `com.gbict48.truthordare` | `BUNDLE_ID` |

Optional variable `BUILD_NUMBER_OFFSET`: use it if you've already uploaded builds with higher numbers.

> The API key needs the **Admin** role (App Store Connect → Users and Access → Integrations → Keys) so Xcode can create the distribution certificate and profiles itself ("cloud signing"). No certificates or match repo needed.

### One-time setup in App Store Connect

1. **Create the app**: My Apps → + → New App, with the same bundle ID as `APP_BUNDLE_ID`. Name: *Truth or Dare??* (or a variant if the name is taken).
2. **Subscriptions** (Monetization → Subscriptions): create the group **Premium** with
   - `tod.premium.yearly`: 1 year, suggested €29.99, **Introductory Offer → Free → 3 days**
   - `tod.premium.weekly`: 1 week, suggested €4.99, **Introductory Offer → Free → 3 days**
   - Put the yearly plan at the top of the group ranking.
3. **In-App Purchase** (Non-Consumable): `tod.premium.lifetime`, suggested €49.99.
4. **Age rating**: answer the questionnaire honestly (mature/suggestive themes → 18+).
5. **App Privacy**: "Data Not Collected". Privacy URL: the `PRIVACY.md` on GitHub (or your own page; update `AppConfig.privacyURL` to match).
6. Add the products to the first app version you submit for review.

> The product IDs live in `TruthOrDare/Support/Support.swift` (`AppConfig`). If you change them, change them in both places.

## Running locally (Mac)

```bash
brew install xcodegen
xcodegen generate
open TruthOrDare.xcodeproj
```

The scheme uses `Configuration.storekit`, so you can test the paywall and trial in the simulator without App Store Connect.

## Adding or changing cards

1. Edit `tools/content_en.py` and run `python tools/content_en.py TruthOrDare/Resources/Content/content_en.json`
2. Add the same `id` to the other `content_XX.json` files (missing translations automatically fall back to English)
3. `python tools/validate_l10n.py .`

Use `{partner}` in a card to have the app fill in another player's name.
