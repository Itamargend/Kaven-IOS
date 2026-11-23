# Kaven A/B polls: build brief

Read this before working in this repo. It is one of two private copies of Telegram's open-source apps,
used to build one feature for an entry to the Telegram Designers channel:

- `Kaven-IOS`: Telegram for iOS 13.2 (TelegramMessenger/Telegram-iOS, commit 24638bc, tag release-13.2)
- `Kaven-ANDROID`: Telegram for Android 13.2.2 (DrKLO/Telegram, commit 21f7d10)

Owner: Itamar Gendelman. Full spec and roadmap: the "Kaven for Telegram" tab of the plan,
https://claude.ai/artifact/BFw2mSQCbd8peqBkqYp5US#f9b602f0-5a63

Status, what's left, and how to build and test: `KAVEN-PLAN.md`. It also copies what the build needs from the spec,
which tools outside claude.ai can't open.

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

Telegram's servers can't be changed, so this copy does the split on the phone and the README says so plainly
(decision 7 in the spec):

- Each version posts as its own ordinary poll in the channel, with its own wording and picture or video. A poll
  with several questions becomes one poll per question per version; the demo needs only one question.
- The versions are linked by a short hidden tag in each answer's option bytes (the IDs the app chooses for each
  answer; stock Telegram never shows them).
- Our app picks each reader's version from hash(user ID + poll group), so the same people don't land in A every
  time. It shows only that version, with the label, and hides the others in the chat list.
- Votes are real and counted per version by Telegram. The demo's large totals are made up, and the README says so.
- First check (2026-11-22, Android, test servers): the server accepts custom option bytes up to 8 bytes, stores them
  unchanged, and counts votes against them. 9 bytes or more fails with `POLL_OPTION_INVALID`. So the tag fits in 8
  printable ASCII bytes (binary bytes untested). The tag: the answer number first (Android's vote spinner matches
  answers by the first byte), then `K` for a poll with versions A and B or `L` when it also has a neutral version, a
  4-character poll group ID (base62), the question number, and the version letter (A, B, or N); for example
  `3K7fQ20A`. Since each tag says how many versions exist, a reader's version is decided from any one message. An answer with media can't carry a tag, so a version's
  picture or video goes on the question. Still to check: reading a tagged poll from a second account. If a later
  server change rejects the tag, fall back to invisible characters in the question and tell Itamar. Where the
  feature hooks into each app: `KAVEN-POLL-MAP.md`.

## Rules

- `main` is Telegram's released code plus build fixes only. Feature work goes on `ab-polls`, in small
  commits, through a draft PR into `main`. Never push to `main`.
- API keys never enter git and are never printed. They live on Itamar's Mac in
  `~/.kaven-secrets/telegram-api.env` (`TELEGRAM_API_ID`, `TELEGRAM_API_HASH`). The build reads them through
  a gitignored local file.
- No real personal data anywhere. Demo accounts live on Telegram's test servers.
- Nothing goes public (repo visibility, posts, messages to Telegram) without Itamar's go.
- Both upstream READMEs ask that copies not be called Telegram or use its logo: the build gets its own name
  and icon. Done 2026-11-23: both apps are called Kaven and use the Kaven icon, two stacked poll cards on violet
  (source: `branding/kaven-icon.svg`).
  - Android: `AppName` and `AppNameBeta` in every bundled `strings.xml`. `LocaleController.getStringV2` keeps those
    two local, because Telegram's server strings would say Telegram. The chat list's title (`DialogsActivity`) shows
    the name as text instead of Telegram's wordmark. The icon layers are `res/drawable-v26/kaven_icon_*.xml`;
    Android 6 and 7 use `mipmap-*/ic_launcher*.png`.
  - iOS: `CFBundleDisplayName` in `Telegram/BUILD`, plus the Arabic and Korean `InfoPlist.strings`. The icon is
    `Telegram-iOS/Kaven.icon`, selected by `composer_icon_folders`.
  - Unchanged: Telegram's alternate icons, its logo inside the app (the intro, and the stories row's header when there
    are stories), and the word Telegram in its own texts.
- In the iOS repo, Telegram's own `CLAUDE.md` and `AGENTS.md` still apply for building, testing and code
  style. Follow them.

## Phase 1: set up

Gate: both stock apps build, log in on the test servers, and post to a test channel.

Passed 2026-11-22: the Android emulator and the iOS simulator are logged in to one owner account on the test servers,
and each posted to the private test channel "Kaven Test". Still open: the two reader accounts, which need two more
phone numbers, and reading a tagged poll from a second account.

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
4. Simulator first. The fake profiles in `build-system/fake-codesigning` expired on 2026-10-30, so `Make.py build`
   fails at `ProcessEntitlementsFiles`. `--disableProvisioningProfiles` exists only on `generateProject`, and
   `--bazelArguments` is not applied by `build`. What works: run `Make.py build` once so it writes the config
   (set `team_id` to `C67CF9S4VU` and `bundle_id` to `ph.telegra.Telegraph` in the local config and pass
   `--codesigningInformationPath build-system/fake-codesigning`; the fake profiles are tied to those two), then run
   `./build-input/bazel-9.2.0-darwin-arm64 build Telegram/Telegram -c dbg --ios_multi_cpus=sim_arm64
   --watchos_cpus=arm64_32 --define=buildNumber=1 --//Telegram:disableProvisioningProfiles` (plus the other flags
   `Make.py` printed). Install from `bazel-bin/Telegram/Telegram.ipa` the way `CLAUDE.md` describes. The random
   `org.<hex>.Telegram` bundle ID comes back for the iPhone build. Before `xcrun simctl install`, touch every file
   in the unzipped `Telegram.app` (`find Payload/Telegram.app -exec touch {} +`): the ipa dates every file
   1980-01-01, and the simulator skips a framework whose size and date look unchanged, so a rebuild can quietly
   install old code (seen 2026-11-23). Reinstall over the app; never uninstall it, which logs the test account out.
5. To drive the simulator (screenshots, taps, recording), add XcodeBuildMCP (`npx -y xcodebuildmcp@latest mcp`),
   as `CLAUDE.md` does.
6. Test servers: the Debug menu's Accounts screen does nothing while logged out, and `--ui-test` wipes the app's data
   on every launch. Our build adds `--kaven-test-servers` (`AppDelegate.swift`): on a fresh install, launch once with
   it (`xcrun simctl launch <simulator> ph.telegra.Telegraph --kaven-test-servers`) and the login goes to the test
   servers. The account remembers that, so later launches need no flag. Test data centers answer on 149.154.175.10,
   149.154.167.40 and 149.154.175.117; the app's log shows which it uses.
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
5. Test servers: `ConnectionsManager.switchBackend`, called from `ProfileActivity` and `LoginActivity`. The debug
   build's login screen has a Test Backend checkbox: tick it before entering the number.

### Both

- Test accounts: Telegram turned off the public test numbers in 2026. `99966XYYYY` with the code X repeated
  five times now fails with `PHONE_CODE_INVALID` on all three test data centers, in our builds, with Telegram's
  own API key, and in Telegram's own web client (`web.telegram.org/k/?test=1`). Checked 2026-11-22; Telegram's
  answer is in tdlib/td#3083; core.telegram.org/api/auth is out of date.
- A test-server account now needs a real phone number and must be created in an official Telegram app. On iPhone:
  tap the Settings tab ten times quickly → Debug → Accounts → Login to another account → Test. It is a separate
  account on separate servers, not the real Telegram account with that number. Our builds then log in to it on
  the test servers, and the code arrives inside the official app, not by SMS (reported by others; not yet
  checked here). Hide the number in its privacy settings, and put nothing real in it. Make three: an owner with a
  test channel, and two readers, which takes three numbers.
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
