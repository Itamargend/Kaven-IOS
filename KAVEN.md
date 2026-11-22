# Kaven A/B polls: build brief

Read this before working in this repo. It is one of two private copies of Telegram's open-source apps,
used to build one feature for an entry to the Telegram Designers channel:

- `Kaven-IOS`: Telegram for iOS 13.2 (TelegramMessenger/Telegram-iOS, commit 24638bc, tag release-13.2)
- `Kaven-ANDROID`: Telegram for Android 13.2.2 (DrKLO/Telegram, commit 21f7d10)

Owner: Itamar Gendelman. Full spec and roadmap: the "Kaven for Telegram" tab of the plan,
https://claude.ai/artifact/BFw2mSQCbd8peqBkqYp5US#f9b602f0-5a63

## The feature

A/B polls for channels. The owner writes one poll in two or three versions; each reader sees one.

- What can differ between versions: the wording, a picture, or a video. A poll can hold several questions.
- Composer: a Versions switch, version B and an optional neutral version, extra questions, who sees voters
  (anonymous by default; channels can't show voters), and results hidden until the poll closes.
- Reader: a picture stays blurred (spoiler) until tapped; a video has to play to the end. Only then does the
  vote unlock. The tap and the end of the clip are logged.
- Readers see a label that the poll has versions (spec: "What readers see").
- Results: Compare shows each version's result and the gap between them, with a range. Export: CSV (one row
  per vote), Excel, and a results image. Voter names only when the poll shows voters.

## How the prototype fakes it

Telegram's servers can't be changed, so this copy fakes the split and the results on the phone, and the
README says so plainly:

- Each account gets version A or B from its user ID and keeps it.
- Results show made-up totals (never real people's data) plus the votes cast on the device.
- How a posted A/B poll reaches readers' phones is still open. Decide it in phase 1, after mapping the poll
  code, and bring the options to Itamar before building.

## Rules

- `main` is Telegram's released code plus build fixes only. Feature work goes on `ab-polls`, in small
  commits, through a draft PR into `main`. Never push to `main`.
- API keys never enter git and are never printed. They live on Itamar's Mac in
  `~/.kaven-secrets/telegram-api.env` (`TELEGRAM_API_ID`, `TELEGRAM_API_HASH`). The build reads them through
  a gitignored local file.
- No real personal data anywhere. Demo accounts live on Telegram's test servers.
- Nothing goes public (repo visibility, posts, messages to Telegram) without Itamar's go.
- Both upstream READMEs ask that copies not be called Telegram or use its logo: the build gets its own name
  and icon.
- In the iOS repo, Telegram's own `CLAUDE.md` and `AGENTS.md` still apply for building, testing and code
  style. Follow them.

## Phase 1: set up

Gate: both stock apps build, log in on the test servers, and post to a test channel.

### iOS (Kaven-IOS)

1. `versions.json` pins Xcode 27.1 and macOS 27, and `Make.py` stops on a mismatch. `--overrideXcodeVersion`
   skips that check; Telegram's own build command in `CLAUDE.md` uses it.
   Itamar's Mac has Xcode 27.2, so build with the override. If compiler errors look like a version difference
   rather than our code, install Xcode 27.1 next to it (developer.apple.com/download/all) and point the build at
   it with `DEVELOPER_DIR`.
2. Clone with submodules (`git clone --recursive`). The `tgcalls` submodule URL on `main` was changed from a
   relative path to its GitHub URL, so it resolves from this copy.
3. Local config: copy `build-system/template_minimal_development_configuration.json` to
   `build-system/kaven-local-configuration.json` (gitignored) and fill it from the env file. Bundle ID:
   `org.<openssl rand -hex 8>.Telegram`, as the README says.
4. Simulator first, which needs no codesigning: `--disableProvisioningProfiles` (README, "Tips") and
   `--configuration=debug_sim_arm64`. Reinstall a rebuilt app the way `CLAUDE.md` describes (whole `.app` copy).
5. To drive the simulator (screenshots, taps, recording), add XcodeBuildMCP (`npx -y xcodebuildmcp@latest mcp`),
   as `CLAUDE.md` does.
6. Test servers: the debug accounts screen has a Test option (`submodules/DebugSettingsUI/Sources/DebugAccountsController.swift`).
7. Itamar's iPhone comes later: his Apple ID in Xcode, Developer Mode on the phone, then
   `--xcodeManagedCodesigning` (README).

### Android (Kaven-ANDROID)

1. Android Studio 2025.1.4, NDK 27.2.12479018, SDK 36 (README). Itamar's Mac also has SDK 37: keep the project on 36
   (don't change `compileSdkVersion` or `targetSdkVersion`). Clone with
   `git clone --recursive --shallow-submodules`.
2. Keys: `BuildVars.java` ships Telegram's own `APP_ID` and `APP_HASH`. Replace them with values read from
   `local.properties` (gitignored) through `buildConfigField`. Never commit the real ones.
3. Own package ID: `APP_PACKAGE` in `gradle.properties`. The dummy `google-services.json` needs a client entry
   for the new package, or the build fails.
4. Emulator first, with a debug build of `TMessagesProj_App`. Itamar's phone comes later (USB debugging).
5. Test servers: `ConnectionsManager.switchBackend`, called from `ProfileActivity` and `LoginActivity`.

### Both

- Test accounts: numbers `99966XYYYY`, where X is the data center (1 to 3); the login code is X repeated five
  (sometimes six) times. Anyone can log into these accounts, so nothing real goes there. Make three: an owner
  with a test channel, and two readers.
- Map the poll code, then propose how an A/B poll travels to readers' phones. Starting points:
  - iOS: `submodules/TelegramUI/Components/ComposePollScreen` (composer) and
    `submodules/TelegramUI/Components/Chat/ChatMessagePollBubbleContentNode` (the poll in a chat).
  - Android: `TMessagesProj/src/main/java/org/telegram/ui/Components/ChatAttachAlertPollLayout.java`,
    `TMessagesProj/src/main/java/org/telegram/ui/PollCreateActivity.java` and
    `TMessagesProj/src/main/java/org/telegram/ui/Components/PollVotesAlert.java`.

## Phases 2 to 5

Build the feature in both apps, with a first look on Itamar's phones before results and export; package it
(README, .apk, 30-second video, newcomer test); submit, only on Itamar's go; published. Steps and gates are in
the roadmap in the spec.
