<picture>
  <source media="(prefers-color-scheme: dark)" srcset="branding/kaven-header-dark.svg">
  <img alt="Kaven — Native A/B Polls for Telegram Channels" src="branding/kaven-header-light.svg" height="68">
</picture>

# A/B Polls for Telegram Channels — iOS (Kaven Prototype)

Turn any Telegram channel poll into a native A/B test across wording, pictures, or videos. Each subscriber sees only one assigned version — with spoiler-blur reveal and watch-to-end playback locks — while channel owners view private A/B results with 95% confidence intervals and export to CSV, Excel, or PNG.

> **Unofficial prototype.** Kaven is an independent design and engineering showcase built on **Telegram for iOS 13.2** (`TelegramMessenger/Telegram-iOS@24638bc`). It is not affiliated with Telegram, uses its own app name (**Kaven**) and icon, and preserves Telegram's GPLv2 license.

![A/B Polls for Channels — Create, Split Readers, and Owner A/B Results](Media/preview.jpg)

**Related repositories:**
- **Unified submission hub & `git apply` patches:** [`Itamargend/kaven-ab-polls`](https://github.com/Itamargend/kaven-ab-polls) (`ios/` + `android/` patches, `Media/demo.mp4`, and MTProto proposal)
- **Full iOS diff:** [`main...ab-polls`](https://github.com/Itamargend/Kaven-IOS/compare/main...ab-polls) (`28` feature files, `+6,378 / -161` lines)
- **Android parity build:** [`Itamargend/Kaven-ANDROID`](https://github.com/Itamargend/Kaven-ANDROID/tree/ab-polls) (Telegram for Android 13.2.2 + [`.apk` Release](https://github.com/Itamargend/Kaven-ANDROID/releases/tag/v1.0-ab-polls))

---

## Why Native A/B Polls Are a Revenue Engine Waiting Inside Telegram

Telegram Channels are no longer broadcast lists — they are full-scale media businesses, product communities, newsrooms, and creator storefronts reaching hundreds of millions of readers every day. Yet channel owners still make their highest-leverage creative decisions by gut feel.

When a publisher wants to test two headlines, a creator wants to pick between two cover posters, or a brand wants to validate two product teasers before going to press, Telegram gives them two broken choices: post both publicly (polluting the feed and introducing order bias) or link out to an external survey tool (losing ~90% of readers the moment they leave the chat).

Native A/B Polls close that loop right where the audience already reads — and unlock a rare **dual-sided revenue engine** built entirely on monetization rails Telegram already owns:

1. **Telegram Stars (Pay-per-test and scale tiers):** Channel owners spend Stars to run larger audience splits, extended test durations, or multi-question research funnels. Audience insight becomes immediate, recurring Stars demand from the exact segment with the highest willingness to pay: commercial channels and creators.
2. **Channel Boosts (Level-gated power tools):** Unlocking Neutral baseline controls, geographic and language breakdowns, and one-tap CSV / Excel / PNG exports at higher Channel Boost tiers gives channel owners a concrete commercial reason to drive Premium boosts from their audience.
3. **Telegram Business & Telegram Ads (Higher platform-wide CTR):** Before putting paid budget behind a Telegram Ad or sponsored post, businesses can A/B test two creatives organically inside their own channel with blurred or watch-to-end validation, ship only the statistically proven winner, and lift click-through rates — directly increasing advertiser ROI, retention, and Telegram Ads revenue.

### Why this must be native — never a bot or Mini App

Third-party bots and Mini Apps cannot enforce a native spoiler-blur tap-to-reveal lock inside the channel bubble, cannot gate voting behind full-screen watch-to-end video playback, cannot silently assign each subscriber to a single feed message without cluttering the timeline, and immediately break the zero-friction trust of a standard Telegram poll. Only first-party client and server support makes a 50/50 split feel as effortless as tapping an ordinary poll.

---

## How It Works

### 1. Composer (`A/B Test`)
- Inside a channel's **New Poll** sheet, switch on **A/B Test** (`Split readers across versions`).
- Pick **Wording**, **Picture**, or **Video** from the top segmented control.
- Enter **Version A (control)** and **Version B (variant)** back-to-back, plus an optional **Neutral** baseline in Picture or Video mode.
- Add sequential follow-up questions with **+ Add question** (up to 10; readers unlock each next question only after voting on the previous one).
- Tap **Preview A/B test** before posting to inspect every version and simulate reveal/watch locks.
- Results stay hidden until close (24 hours by default) and channel polls remain anonymous.

### 2. Reader Experience & Media Locks
- Each reader sees only their assigned version, subtly labeled **A/B test** in the poll bubble and chat list preview.
- **Picture tests** arrive under Telegram's native spoiler dust blur (`Tap to reveal`). Voting stays locked until the reader reveals the image.
- **Video tests** show a `Watch to vote` lock and require watching the clip to the end in the full-screen video player before voting unlocks.
- Votes stay isolated per version so Version A and Version B never leak into each other.

### 3. Owner-Only `A/B Results` & Export
- Channel owners and admins see **A/B Results** directly under the poll bubble and in the message context menu.
- **Compare tab:** Clear-winner hero card with side-by-side creative thumbnails, animated `pts` / `%` lift toggle, 95% confidence Forest Plot, 3-tile KPI strip (`Total votes`, `Split`, `Revealed` / `Watched`), tappable version chips, answer distribution bars with 95% CI whiskers, lift-against-neutral bars (when Neutral is attached), scrubbable 24-hour area-line chart, and country/language splits.
- **Per-version tabs (`Version A`, `Version B`, `Neutral`):** Per-variant voter counts, reveal/watch completion rates, and option breakdowns.
- **One-tap export:** **CSV (`.csv`)**, **Excel (`.xlsx`)**, and shareable **Results image (`.png`)**.
- **Full parity:** Identical behavior, design, Light/Dark themes, and **English + Hebrew (RTL)** localization across iOS and Android.

---

## Architecture & Upstream Footprint

Pure A/B Polls feature diff against `TelegramMessenger/Telegram-iOS@24638bc`: **28 files changed (`+6,378 / -161` lines)**.

### New Feature Modules (6 files)
| File | Responsibility |
| :--- | :--- |
| `submodules/TelegramUI/Components/KavenAbPolls/BUILD` | Bazel module target for core A/B poll logic |
| `submodules/TelegramUI/Components/KavenAbPolls/Sources/KavenAbTag.swift` | 8-byte ASCII option-ID tag encoder/decoder (`KavenAbTag`) |
| `submodules/TelegramUI/Components/KavenAbPolls/Sources/KavenAbPolls.swift` | Deterministic SHA-256 split, group visibility filter, reveal/watch locks, multi-question sequencing, local telemetry, EN/HE strings |
| `submodules/TelegramUI/Components/ComposePollScreen/Sources/KavenPollPreviewSheet.swift` | Pre-post interactive preview sheet for A / B / Neutral versions and follow-up questions |
| `submodules/TelegramUI/Sources/KavenAbResults.swift` | Wilson & Wald 95% CI statistics, deterministic seeded channel-scale aggregator layered over real votes, CSV / XLSX / PNG exporters |
| `submodules/TelegramUI/Sources/KavenResultsController.swift` | Native UIKit / Display `A/B Results` controller (hero card, Forest Plot, `pts`/`%` toggle, CI bars, 24h area chart, regions, export sheet) |

### Upstream Integration Hooks (22 files)
| Area | Touched Upstream Files |
| :--- | :--- |
| **Poll Composer & Sending** | `ComposePollScreen/{BUILD,Sources/ComposePollScreen.swift}`, `ChatControllerOpenAttachmentMenu.swift` |
| **Timeline Filtering & Deletion** | `ChatHistoryEntriesForView.swift`, `ChatHistoryListNode.swift`, `ChatControllerAdminBanUsers.swift`, `ChatListUI/{BUILD,Sources/Node/ChatListItemStrings.swift}` |
| **Poll Bubble, Media Spoiler & Video Lock** | `ChatMessagePollBubbleContentNode/{BUILD,Sources/...}`, `ChatMessageInteractiveMediaNode/{BUILD,Sources/...}`, `ChatMessageMediaBubbleContentNode/{BUILD,Sources/...}`, `ChatMessageInteractiveMediaBadge.swift`, `GalleryUI/{BUILD,Sources/Items/UniversalVideoGalleryItem.swift}` |
| **Owner Results Entry & Locale** | `ChatController.swift`, `ChatControllerLoadDisplayNode.swift`, `ChatInterfaceStateContextMenus.swift`, `SharedAccountContext.swift`, `TelegramUI/BUILD` |

---

## Proposed Production MTProto TL Schema

In production, Telegram's servers would assign buckets, enforce reveal/watch gates, and return private owner metrics directly instead of posting parallel polls:

```tl
poll#... flags:# id:long closed:flags.0?true public_voters:flags.1?true
    multiple_choice:flags.2?true quiz:flags.3?true
    ab_require_view:flags.7?true
    question:TextWithEntities answers:Vector<PollAnswer>
    close_period:flags.4?int close_date:flags.5?int
    ab_group_id:flags.6?long ab_version:flags.6?int ab_version_count:flags.6?int = Poll;

pollAbMetrics#... version:int voters:int impressions:int revealed_or_watched:int
    results:Vector<PollAnswerVoters> = PollAbMetrics;

messages.pollAbResults#... flags:# ab_group_id:long variants:Vector<PollAbMetrics>
    min_confidence:double = messages.PollAbResults;

messages.getPollAbResults#... peer:InputPeer ab_group_id:long = messages.PollAbResults;
```

### Prototype Scope & Known Limits
Because this prototype runs directly against unmodified Telegram test servers:
1. **Client-side split:** Each version (and follow-up question) posts as a standard Telegram poll linked by an 8-byte ASCII tag in the answer option IDs. The client computes `SHA-256(userId + ":" + groupId) % versionCount` and hides non-assigned versions. Unmodified stock Telegram clients display every posted version and unblurred pictures.
2. **Real votes + deterministic demo scale:** Every vote cast in the channel is real and stored by Telegram's servers per version, and reveal/watch events are logged locally. To demonstrate `A/B Results` and exports at realistic channel scale (~10K votes, 95% CI Forest Plot, 24-hour curves, and geo/language splits), real votes and local events layer onto a deterministic seeded dataset that produces identical numbers on both iOS and Android.

---

## Building & Testing

No Telegram API keys are committed to this repository.

1. Obtain your own `api_id` and `api_hash` at [my.telegram.org](https://my.telegram.org).
2. Copy `build-system/template_minimal_development_configuration.json` to a gitignored file (for example `build-system/kaven-local-configuration.json`) and fill in your `api_id`, `api_hash`, Apple `team_id`, and a unique `bundle_id` (`org.<random-hex>.Telegram`).
3. Follow the upstream compilation commands below (see [`KAVEN-PLAN.md`](KAVEN-PLAN.md) for simulator flags and Bazel build invocation).
4. **Test servers:** Pass `--kaven-test-servers` on first launch after a fresh install and sign in with a Telegram test-server account.
5. **Testing Reader A / Reader B on one device (debug/simulator):** Place a single-line file `kaven_demo_reader.txt` containing `A` or `B` in the app's `Documents` container and relaunch to preview the subscriber split without a second phone number; delete the file to return to Owner mode.

For full cross-platform implementation maps and design notes, see [`KAVEN.md`](KAVEN.md), [`KAVEN-PLAN.md`](KAVEN-PLAN.md), and [`KAVEN-POLL-MAP.md`](KAVEN-POLL-MAP.md).

---

# Telegram iOS Source Code Compilation Guide

We welcome all developers to use our API and source code to create applications on our platform.
There are several things we require from **all developers** for the moment.

# Creating your Telegram Application

1. [**Obtain your own api_id**](https://core.telegram.org/api/obtaining_api_id) for your application.
2. Please **do not** use the name Telegram for your app — or make sure your users understand that it is unofficial.
3. Kindly **do not** use our standard logo (white paper plane in a blue circle) as your app's logo.
3. Please study our [**security guidelines**](https://core.telegram.org/mtproto/security_guidelines) and take good care of your users' data and privacy.
4. Please remember to publish **your** code too in order to comply with the licences.

# Quick Compilation Guide

## Get the Code

```
git clone --recursive -j8 https://github.com/TelegramMessenger/Telegram-iOS.git
```

## Setup Xcode

Install Xcode (directly from https://developer.apple.com/download/applications or using the App Store).

## Adjust Configuration

1. Generate a random identifier:
```
openssl rand -hex 8
```
2. Create a new Xcode project. Use `Telegram` as the Product Name. Use `org.{identifier from step 1}` as the Organization Identifier.
3. Open `Keychain Access` and navigate to `Certificates`. Locate `Apple Development: your@email.address (XXXXXXXXXX)` and double tap the certificate. Under `Details`, locate `Organizational Unit`. This is the Team ID.
4. Edit `build-system/template_minimal_development_configuration.json`. Use data from the previous steps.

## Generate an Xcode project

```
python3 build-system/Make/Make.py \
    --cacheDir="$HOME/telegram-bazel-cache" \
    generateProject \
    --configurationPath=build-system/template_minimal_development_configuration.json \
    --xcodeManagedCodesigning
```

# Advanced Compilation Guide

## Xcode

1. Copy and edit `build-system/appstore-configuration.json`.
2. Copy `build-system/fake-codesigning`. Create and download provisioning profiles, using the `profiles` folder as a reference for the entitlements.
3. Generate an Xcode project:
```
python3 build-system/Make/Make.py \
    --cacheDir="$HOME/telegram-bazel-cache" \
    generateProject \
    --configurationPath=configuration_from_step_1.json \
    --codesigningInformationPath=directory_from_step_2
```

## IPA

1. Repeat the steps from the previous section. Use distribution provisioning profiles.
2. Run:
```
python3 build-system/Make/Make.py \
    --cacheDir="$HOME/telegram-bazel-cache" \
    build \
    --configurationPath=...see previous section... \
    --codesigningInformationPath=...see previous section... \
    --buildNumber=100001 \
    --configuration=release_arm64
```

# FAQ

## Xcode is stuck at "build-request.json not updated yet"

Occasionally, you might observe the following message in your build log:
```
"/Users/xxx/Library/Developer/Xcode/DerivedData/Telegram-xxx/Build/Intermediates.noindex/XCBuildData/xxx.xcbuilddata/build-request.json" not updated yet, waiting...
```

Should this occur, simply cancel the ongoing build and initiate a new one.

## Telegram_xcodeproj: no such package 

Following a system restart, the auto-generated Xcode project might encounter a build failure accompanied by this error:
```
ERROR: Skipping '@rules_xcodeproj_generated//generator/Telegram/Telegram_xcodeproj:Telegram_xcodeproj': no such package '@rules_xcodeproj_generated//generator/Telegram/Telegram_xcodeproj': BUILD file not found in directory 'generator/Telegram/Telegram_xcodeproj' of external repository @rules_xcodeproj_generated. Add a BUILD file to a directory to mark it as a package.
```

If you encounter this issue, re-run the project generation steps in the README.


# Tips

## Codesigning is not required for simulator-only builds

Add `--disableProvisioningProfiles`:
```
python3 build-system/Make/Make.py \
    --cacheDir="$HOME/telegram-bazel-cache" \
    generateProject \
    --configurationPath=path-to-configuration.json \
    --codesigningInformationPath=path-to-provisioning-data \
    --disableProvisioningProfiles
```

## Versions

Each release is built using a specific Xcode version (see `versions.json`). The helper script checks the versions of the installed software and reports an error if they don't match the ones specified in `versions.json`. It is possible to bypass these checks:

```
python3 build-system/Make/Make.py --overrideXcodeVersion build ... # Don't check the version of Xcode
```
