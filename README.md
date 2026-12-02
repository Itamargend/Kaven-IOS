# Kaven — A/B Polls Prototype (iOS)

> **Unofficial prototype.** Kaven is an independent design showcase built on Telegram for iOS 13.2 to demonstrate **A/B polls for channels**. It is not affiliated with Telegram, uses its own app name (**Kaven**) and icon, and keeps Telegram's GPL license intact.

## What this prototype adds

- **Composer (`A/B Test` switch):** Inside a channel's New Poll screen, switch on **A/B Test** and pick **Wording**, **Picture**, or **Video** at the top of the sheet. Add Version A and Version B back-to-back (plus an optional **Neutral** baseline in Picture or Video mode), add follow-up questions with **+ Add question** (up to 10, revealed one at a time as readers vote), and tap **Preview A/B test** to test every version before posting. Results stay hidden until close (1 day by default) and channel polls stay anonymous.
- **Reader experience:** Each reader sees only their assigned version, labeled **A/B test poll**. Picture tests stay blurred under Telegram's spoiler until tapped; video tests require watching the clip to the end in the full-screen viewer before voting unlocks.
- **Owner Results & Export (`A/B Results`):** Channel owners and admins see **A/B Results** under every A/B test poll and in its context menu. The results screen shows a **Compare** tab (winner hero card with creative thumbnails, Absolute/Relative delta toggle, 95% confidence Forest Plot, 3-tile KPI strip, tappable legend chips, answer bars with CI whiskers, against-neutral lift bars, scrubbable 24-hour area-line chart, and country/language breakdowns), per-version tabs (including revealed/watched-before-voting totals), and **CSV**, **Excel (`.xlsx`)**, and **PNG** exports.
- **Dark mode & Hebrew RTL:** Both light/dark themes and English/Hebrew (RTL) are supported across all new screens and controls.

## How the prototype fakes the server side

Telegram's servers are unchanged, so version splitting and large-scale demo results run on the device:

1. **Client-side split:** Each version (and follow-up question) posts as a regular Telegram poll linked by an 8-byte ASCII tag in the answer option IDs. This app assigns each account deterministically via `SHA-256(userId + ":" + groupId) % versionCount` and hides the other versions. Stock Telegram clients show every version and unblurred pictures.
2. **Real votes + seeded demo totals:** Votes cast in the channel are real and counted per version by Telegram, and local reveal/watch/vote events are logged on the device. To demonstrate the owner Results screen and exports at realistic channel scale, the large demo totals, confidence intervals, 24-hour curves, country/language breakdowns, and exported rows layer real votes/events onto a deterministic seeded dataset that produces identical numbers on both Android and iOS.

## Building with your own API keys

No Telegram API keys are stored in this repository. To build:

1. Obtain your own `api_id` and `api_hash` at [my.telegram.org](https://my.telegram.org).
2. Copy `build-system/template_minimal_development_configuration.json` to a gitignored local configuration file (for example `build-system/kaven-local-configuration.json`) and fill in your `api_id`, `api_hash`, Apple `team_id`, and a unique `bundle_id` (`org.<random-hex>.Telegram`).
3. Follow Telegram's build steps below using your local configuration file (see `KAVEN.md` and `KAVEN-PLAN.md` for simulator build flags).
4. To test safely against Telegram's test servers, pass `--kaven-test-servers` on the first launch after a fresh install and log in with a test-server account.

For the architecture map and cross-platform notes, see `KAVEN.md`, `KAVEN-PLAN.md`, and `KAVEN-POLL-MAP.md`.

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
