# Kaven A/B polls: status and plan

What's built, what's left, and how to build and test it. Written 2026-11-23, when the work moved from Claude Code to
Google Antigravity; keep it current as steps finish. Read it with the other two Kaven files:

- `KAVEN.md`: the brief. The feature, how the prototype fakes it, the rules, and the setup notes from phase 1.
- `KAVEN-POLL-MAP.md`: where the feature hooks into each app's code, and what each app has built.

All three files are identical in `Kaven-ANDROID` and `Kaven-IOS`; change both copies in the same step. The spec lives in
Itamar's plan on claude.ai (the "Kaven for Telegram" tab), which other tools can't open. Section 7 copies what the build
needs from it. The spec stays the source of truth for design decisions.

## 1. Where things stand

- Phase 1 (set up) passed on 2026-11-22.
- Phase 2 (build) is complete (2026-12-02). Both apps have the full simplified composer, reader view, and redesigned
  owner results screen for single- and multi-question A/B test polls: the **A/B Test** switch (`Split readers across
  versions`), the top 3-way mode picker (**Wording**, **Picture**, **Video**), stacked **Questions** (`Version A
  (control)` / `Version B (variant)`) in Wording mode or **Question** plus colored **A / B / N** media rows (`Add
  picture`/`Add video`, hidden once attached, and `Neutral` / `Optional`) in Picture/Video mode, `+ Add question` (up to
  10 questions) with progressive reveal as readers vote, **Preview** before posting, default 24-hour end time with
  results hidden until close, one version per reader with a short **A/B test** label (and `Question X of Y` when
  multi-question), the picture blur (`Tap to reveal`) and play-to-the-end (`Watch to vote`) locks, the event log,
  deleting every version and question of a group at once, and the owner-only **A/B Results** screen (creative face-off
  thumbnails, `✓ Clear winner` badge, `pts` / `%` lift toggle, 2-line verdict + 95% CI Forest Plot with `95% CI · +5 to
  +9 pts`, 3-tile KPI strip, tappable legend chips, CI whiskers, against-neutral lift bars, scrubbable 24-hour area-line
  chart with touch-only HUD, country flags and tinted segment pills, and CSV / Excel / 1080×1350 PNG export). Light/dark
  themes and English/Hebrew (RTL) are verified in both apps on Telegram's test servers.
- Phase 3 (package) is complete (2026-12-03), pending only Itamar's final watch, optional newcomer 1-watch test, and
  his explicit go for Phase 4:
  - Demo Video v4 (`1920×1920`, true 1:1 `60 fps` composited single-pass directly from native `1206×2622` CFR captures,
    silent H.264, `19.4 s`, `6.3 MB` — under 9 MB for instant unblurred web preview on `t.me/s/designers`, `9:41` locked
    status bar, Retina 2.05× zoom-in → tick `A/B Test` OFF→ON → zoom-out into unbroken `Wording → Video → Picture →
    Recents`, clean 1→2 Split and 2-phone depth-tuck 2→1 Merge with zero pop, direct tap on blue `A/B Results` button
    with stationary-Dynamic-Island iOS push, smooth 60 fps scroll to the 24h chart & country breakdown, and 0ms-lag
    `Export` popup) is ready at `~/Developer/kaven-telegram/kaven-ab-polls-demo.mp4` (and published at
    `kaven-ab-polls/Media/demo.mp4`), with the 3-panel triptych at
    `~/Developer/kaven-telegram/kaven-ab-polls-preview.jpg` (`2400×800`).
  - Part 3 Manifesto + Engineering `README.md` (with `Media/preview.jpg`, revenue-engine thesis, exact diff stats, and
    proposed MTProto TL schema) is pushed on `ab-polls` in both `Kaven-IOS` and `Kaven-ANDROID`.
  - Unified local submission hub `~/Developer/kaven-telegram/kaven-ab-polls` (modeled on `@designers` `#278`) packs
    `Media/{demo.mp4,preview.jpg}`, isolated `ios/Feature/` + `android/Feature/`, and `git apply --check`-verified pure
    upstream patches (`telegram-ios.patch` against `24638bc`, `telegram-android.patch` against `21f7d10`), kept strictly
    local until Itamar's go.
  - Updated Android `.apk` (`afatDebug`) is staged at `~/Developer/kaven-telegram/Kaven-Android-ab-polls.apk`, and full
    zero-secret audits pass across all three repos.
- Both apps are called Kaven and use the Kaven icon (2026-11-23).
- Phase 4 (public launch) is live on GitHub (2026-12-03, after Itamar's go):
  - Unified submission hub published public at `https://github.com/Itamargend/kaven-ab-polls` (`Media/demo.mp4`,
    `Media/preview.jpg`, verified iOS & Android `git apply` patches, Part 3 Manifesto, MTProto TL schema).
  - Both runnable forks switched to public (`https://github.com/Itamargend/Kaven-IOS/tree/ab-polls`,
    `https://github.com/Itamargend/Kaven-ANDROID/tree/ab-polls`), keeping `main` untouched and draft PRs #1 unmerged.
  - Android `.apk` (`Kaven-Android-ab-polls.apk`) published at
    `https://github.com/Itamargend/Kaven-ANDROID/releases/tag/v1.0-ab-polls`.
  - Remaining user step: Itamar sends the final DM to `t.me/designers` from his production Telegram account (attaching
    `kaven-ab-polls-demo.mp4` + exact 224-char description + `https://github.com/Itamargend/kaven-ab-polls`).

### Repos

| App | Repo (public) | Based on | PR / Branch |
| --- | --- | --- | --- |
| Submission Hub | github.com/Itamargend/kaven-ab-polls | Verified patches vs `24638bc` (iOS) & `21f7d10` (Android) | `main` |
| Android | github.com/Itamargend/Kaven-ANDROID | Telegram for Android 13.2.2 (DrKLO/Telegram@21f7d10) | #1, draft, `ab-polls` into `main` (+ `v1.0-ab-polls` APK release) |
| iOS | github.com/Itamargend/Kaven-IOS | Telegram for iOS 13.2 (TelegramMessenger/Telegram-iOS@24638bc) | #1, draft, `ab-polls` into `main` |

`main` holds Telegram's release plus build fixes. All feature work is on `ab-polls`; `git log origin/main..ab-polls`
lists it (22 commits on Android, 20 on iOS before this file).

### Devices on Itamar's Mac

- iOS simulator: iPhone 18 Pro, iOS 27.2, UDID `C48053E8-5F31-41EC-9789-BFACCCFC8C05`. The app's bundle ID is
  `ph.telegra.Telegraph`, because the fake signing profiles are tied to it; the home screen says Kaven.
- Android emulator: AVD `Medium_Phone_API_37.0` (`emulator-5554`), 1080×2400 pixels. The app is
  `app.kaven.polls.beta` (the debug build of `app.kaven.polls`).
- Both are logged in to one owner account on Telegram's test servers. It owns the private test channel `"Kaven Studio"`
  (renamed from `"Kaven Test"` with Itamar's approval for Demo Video v2).
- Debug/simulator-only demo-reader override (`kaven_demo_reader.txt`, off by default) lets Android emulator and iOS
  simulator act as independent readers (`A`, `B`, or `N`) without extra phone numbers (step 3.5).

### The test channel

`"Kaven Studio"` (formerly `"Kaven Test"`) holds test posts from the owner account, including these A/B test polls:

- a picture poll with versions A and B (IDs 15 and 16)
- a picture poll with versions A, B and neutral (IDs 17 to 19)
- "Which clip feels calmer", a video poll (IDs 20 and 21). The owner voted Calm.
- "Which clip feels brighter?", a video poll (IDs 22 and 23). Not voted; the clip still locks the vote for the owner
  on both apps, which makes it a handy test.
- "Which shape feels warmer?", a picture poll from Android (IDs 28 and 29), auto-closed after 24 hours with hidden
  results.
- "Should the park stay open later?", a wording poll from iOS (IDs 30 and 31), 24-hour end time with hidden results.
- "Should buses run all night?" + follow-up "Would you ride a night bus?", a 2-question wording poll from Android
  (IDs 32 to 35, group `2Xj1`). The owner voted Yes on question 1, revealing question 2 on both Android and iOS.
- "Which poster should we print?", the showcase 2-version Picture A/B test poll from Android (IDs 40 and 41, group
  `IrYP`, Aurora Fjord A vs Sunset Canyon B), verified with two-reader mode (Reader A on Android, Reader B on iOS), real
  votes cast on both versions, and used for the 30-second demo video.

## 2. What's built

### Shared design (both apps)

- Each version posts as its own ordinary poll, linked to the others by an 8-byte tag in each answer's option bytes
  (`KAVEN.md`, "How the prototype fakes it"). A version's picture or video goes on the question, because an answer
  with media can't carry a tag; answer media is refused while Versions is on.
- Each reader's version comes from the first 4 bytes of SHA-256("userId:groupId"), modulo the number of versions.
  Both apps match the reference values in `KAVEN-POLL-MAP.md`, and one account gets the same version on both apps
  (checked).
- The owner sees one version too. After posting, a note says "Posted 2 versions. This account sees version A."
- Composer: the Versions switch shows in channels only. Switching it on defaults Limit Duration to 24 hours with Hide
  Results enabled, and adds a read-only Anonymous voting note (channel polls are always anonymous). A 3-way picker
  chooses what changes: Wording (version B text only, no question media), Picture (version A, version B, and optional
  neutral picture from the gallery), or Video (version A, version B, and optional neutral clip from the gallery). Wrong
  media types are refused on pick. Up to 12 answers; answer media and reader-added answers stay off. Every poll setting
  (end time, hidden results, subscribers only, countries, multiple answers, quiz) is copied to every version.
- Reader: the other versions are hidden in the chat. The chat list previews "Poll with versions", and the same label
  sits under the question.
- Picture lock: the picture stays blurred under Telegram's own spoiler with "Tap to see the picture". A vote before
  the tap is refused with "Tap the picture first, then vote."
- Video lock: the clip's badge reads "0:05 · Watch to the end to vote". A vote is refused with "Watch the video to the
  end, then vote." until the clip has played to the end in the full-screen viewer. Playing inline in the chat doesn't
  count. The viewer loops clips of 30 seconds or less, so a jump back from the clip's last fifth also counts as the end.
- The tap and the watched state are stored per account on the device, keyed by chat, poll group and question (not by
  message ID, since a just-posted poll keeps a temporary ID until the server confirms it).
- Event log: one JSON line per reveal, watched clip, vote and retracted vote, with group, question, version and answer.
  Android writes `files/kaven_ab_events.jsonl`, iOS `Documents/kaven_ab_events.jsonl`.
- Delete: deleting one version deletes every version the same way (for everyone, or only on this device). A version
  that failed to send isn't hidden, so it can be retried or deleted.

### Android (paths start at `TMessagesProj/src/main/java/org/telegram/`)

- `messenger/kaven/KavenAbTag.java` (tag and version pick) and `messenger/kaven/KavenAbPolls.java` (hiding, locks,
  reveal and watched state, event log, deleting the other versions).
- Composer: `ui/Components/ChatAttachAlertPollLayout.java` (Versions switch, 3-way Wording/Picture/Video picker,
  version B wording or picture/video rows + optional neutral row using media indices -20 and -21, read-only anonymous
  voting note, default 24-hour Limit Duration + Hide Results, one poll per version via `kavenCopyForVersion`).
- Sending: `messenger/SendMessagesHelper.java`, including a fix for stock 13.2.2, which couldn't send a poll with a
  video (`// Kaven` next to `newMsg.media = pollSendParams.poll`).
- Reader: `ui/ChatActivity.java` (hiding, linking the viewer to the poll), `ui/Cells/DialogCell.java` (preview),
  `ui/Cells/ChatMessagePoll.java` and `PollContentDrawable` (label, blur, badge, refused votes), `ui/PhotoViewer.java`
  (clip progress and end).
- Delete: `messenger/MessagesController.java` `deleteMessages` → `KavenAbPolls.deleteOtherVersions`.
- Words: `res/values/strings.xml` (English) and `res/values-iw/strings.xml` + `messenger/kaven/KavenAbHebrew.java`
  (Hebrew, wired in `messenger/LocaleController.java` so Telegram's remote Hebrew langpack translates every `KavenPoll…`
  key immediately).
- Name and icon: `AppName` and `AppNameBeta` in every bundled `strings.xml`, `messenger/LocaleController.java`
  (`getStringV2` keeps those two local), `ui/DialogsActivity.java` (title as text), `res/drawable-v26/kaven_icon_*.xml`,
  `res/mipmap-*/ic_launcher*.png`.
- Keys and package: `BuildVars` reads the API keys from `local.properties` through `buildConfigField`;
  `APP_PACKAGE=app.kaven.polls` in `gradle.properties`.

### iOS (paths start at `submodules/`)

- `TelegramUI/Components/KavenAbPolls/Sources/KavenAbTag.swift` and `KavenAbPolls.swift` (hiding, locks, reveal and
  watched state, event log, `KavenAbVideoWatcher`, `deleteMessages`, and `KavenAbStrings`, English and Hebrew strings
  synced with Telegram's active language from `SharedAccountContext.swift`).
- Composer: `TelegramUI/Components/ComposePollScreen` (Versions switch first under Settings, 3-way Wording/Picture/Video
  `SegmentControlComponent`, version B wording or media rows + optional neutral media row with `KavenMediaThumbComponent`,
  read-only anonymous voting row, default 1-day Limit Duration + Hide Results). Sending:
  `TelegramUI/Sources/ChatControllerOpenAttachmentMenu.swift`.
- Reader: `TelegramUI/Sources/ChatHistoryEntriesForView.swift` (hiding), `ChatListItemStrings` (preview), the poll
  bubble (label), `ChatMessageInteractiveMediaNode` (spoiler, badge), `TelegramUI/Sources/ChatController.swift`
  (`requestSelectMessagePollOptions` refuses votes and logs them), `ChatControllerLoadDisplayNode` (retracted votes,
  redraw after a clip ends), `UniversalVideoGalleryItem` (clip progress), `ChatMessageInteractiveMediaBadge` (badge
  width).
- Delete: `TelegramUI/Sources/ChatControllerAdminBanUsers.swift`, `ChatController.swift` and
  `Chat/ChatControllerLoadDisplayNode.swift` call `KavenAbPolls.deleteMessages`.
- Test servers: `--kaven-test-servers` launch flag in `TelegramUI/Sources/AppDelegate.swift`.
- Name and icon: `CFBundleDisplayName` and `composer_icon_folders` in `Telegram/BUILD`, the icon
  `Telegram/Telegram-iOS/Kaven.icon`, and the Arabic and Korean `InfoPlist.strings`.

### Checked on the test servers

- 2026-11-22: custom option bytes up to 8 bytes are accepted, stored unchanged and counted; 9 or more fail with
  `POLL_OPTION_INVALID`.
- 2026-11-22 and 23: composer, hidden versions, label and picture lock on Android, then the same on iOS; one account
  gets the same version on both apps.
- 2026-11-23: video versions on both apps: post, lock, full play, unlock, vote, event log.
- 2026-11-23: deleting a poll from either app deletes every version; the other app saw the deletions.
- 2026-11-23: the name and icon on both home screens, and "Kaven" as the Android chat list title.
- 2026-12-01: Wording/Picture/Video mode picker, read-only anonymous voting note, and default 24-hour hidden results on
  both apps (verified `hide_results_until_close`, `close_period`, `close_date` and `public_voters=false` on both
  versions of Android picture poll IDs 28–29 and iOS wording poll IDs 30–31).
- 2026-12-01: multi-question polls ("+ Add question", up to 10 questions), progressive reveal (Q2 hidden until Q1 is
  voted or closed, then appears right below Q1 on both Android and iOS), "Question 1 of 2" / "Question 2 of 2" labels,
  and full-group delete across all questions (verified with 2-question wording poll IDs 32–35).
- 2026-12-01: owner-only "Compare versions" button under every versioned poll and in the poll context menu, native
  results screen with Compare / Version A / Version B / Neutral tabs, multi-question switcher, deterministic seeded
  numbers matching bit-for-bit across Android and iOS (checked on 2-question wording poll `2Xj1`, video poll, and
  3-version picture poll with Neutral), 95% confidence ranges, votes over time chart, country/language breakdowns,
  and CSV / Excel (.xlsx) / PNG exports via each platform's share sheet.
- 2026-12-01: light and dark themes, plus full Hebrew RTL translations and mirrored layouts across chat labels, video
  lock badges, poll composer, version preview sheet, and results screen on both Android and iOS.
- 2026-12-02: UX and visual upgrade verified on both apps in English/Hebrew and Light/Dark: renamed to **A/B Test** /
  **A/B test poll** / **Preview A/B test** / **A/B Results**; moved `[Wording | Picture | Video]` + 1-line helper to the
  top of New Poll with stacked **Questions · A vs B** in Wording mode and **Shared Question** + colored **A/B/N** rows
  in Picture/Video mode; redesigned **A/B Results** with creative face-off thumbnails, Absolute/Relative toggle, 95% CI
  Forest Plot, 3-tile KPI strip, tappable legend chips, CI whiskers, against-neutral mini lift bars, scrubbable 24-hour
  area-line chart, flag emojis + tinted segment pills, and upgraded 1080×1350 PNG export (identical numbers across
  Android and iOS).
- 2026-12-02: two-reader verification on "Which poster should we print?" (`IrYP`, IDs 40–41) using the debug/simulator
  demo-reader override (`kaven_demo_reader.txt`): Android acted as Reader A (blurred Aurora Fjord, vote-lock refusal
  before reveal, reveal + real server vote on msg 40) and iOS acted as Reader B (blurred Sunset Canyon, reveal + real
  server vote on msg 41), with `A/B Results` hidden for both readers and restored immediately on returning to owner mode.
- 2026-12-02: UI simplification verified on both apps in English and Hebrew: stripped instructional fluff across the
  composer (no mode hint under `[Wording | Picture | Video]`, `Questions` + `Version A (control)`/`Version B (variant)`,
  no composer footers, removed redundant `Anonymous voting` row, `Add picture`/`Add video` hidden once thumbnail is
  attached, `Neutral` / `Optional`), Preview sheet (no note, `Post` CTA), locks (`A/B test`, `Tap to reveal`, `Watch to
  vote`), and `A/B Results` (`✓ Clear winner`, `pts`/`%` pill, 2-line hero verdict, `95% CI · +5 to +9 pts` under Forest
  Plot, hidden 24h chart scrub hint until touched). Rebuilt staged APK and re-recorded the demo as a 25.2-second 1:1
  square (`1080×1080`) iPhone-only `@designers`-style MP4 with frosted touch dots and demo-only Liquid Glass callouts.

### Known limits

- Only our app hides versions. Unread counts and notifications come from the server and count every version. Stock
  Telegram shows every version, and shows pictures unblurred (poll media ignores the spoiler flag).
- The tap and the watched state live on the device, so each phone asks for its own tap or full play.
- Android finds the other versions to delete in its local database (same chat, poll group and question, posted within
  five minutes); iOS looks at the messages within eight IDs of the one deleted. A version this device never loaded
  can be missed.
- A video poll still sending when the Android app closes isn't resent: Telegram's own retry fails on it and the post
  shows an error. Delete it and post again.
- The feature's words are English and Hebrew (other languages fall back to English).

## 3. What's left, in order

Every step lands in both apps, behaves the same in both, and is checked on the test servers before it's called done.
Then update this file and `KAVEN-POLL-MAP.md`. Steps marked "Itamar decides" wait for his answer; propose an option,
don't pick one.

### Phase 2: build

Gate "Works": the demo script (section 7) runs on both phones, start to end, without a crash and without a step that
needs explaining.

**3.1 First-look fixes.** Done (2026-12-01): Itamar had no first-look notes yet.

**3.2 The rest of the composer.**
- Done (2026-12-01): 3-way mode picker (Wording | Picture | Video), results hidden until close on by default with a
  24-hour end time when Versions turns on (checked on the server for both versions), read-only anonymous voting note
  (Itamar decided: channels only), and no votes-per-version cap (Itamar decided: skip it).
- Done (2026-12-01): "+ Add question" (up to 10 questions total, `questionIndex` 0–9), progressive reveal as readers
  vote (Itamar decided), "Question X of Y" subtitles, and full-group delete across all questions of a group (Android
  ±5 minutes, iOS ±50 message IDs).
- Done (2026-12-01): "Preview versions" sheet in both composers (`KavenPollPreviewSheet.java` on Android,
  `KavenPollPreviewSheet.swift` on iOS) with Version A/B/Neutral tabs, question chips, interactive picture blur reveal,
  video play-to-end lock preview, and a direct Post button.

**3.3 Results and export** (owner only). Done (2026-12-01):
- Entry: "Compare versions" appears under every versioned poll and in the poll context menu only for the channel
  owner/admins (`KavenAbPolls.canCompareResults`). Readers never see it.
- Results screen (`KavenResultsActivity.java` on Android, `KavenResultsController.swift` on iOS): clean UI with no
  demo badge (Itamar decided; explained in README), optional multi-question chips, Compare / Version A / Version B /
  Neutral tabs, headline with 95% normal-approximation confidence interval bar ("Version B got X points more ... than
  A, range L to U." or "Too close to call."), side-by-side answer bars with 95% ranges, "Against neutral" card for
  3-version polls, 24-hour multi-line votes-over-time chart, country & language breakdowns, and per-version revealed /
  watched-before-voting totals.
- Numbers: real Telegram vote counts layered onto a deterministic SHA-256 + SplitMix64 seed (`"kaven-demo:<group>:<q>"`)
  implemented identically in Java and Swift (`KavenAbResults.java` / `KavenAbResults.swift`), verified to produce the
  exact same totals and intervals on both apps.
- Exports via each platform's share sheet: CSV (`kaven_poll_<group>.csv`, one row per vote, no names), Excel
  (`kaven_poll_<group>.xlsx`, OOXML zip with Summary + Votes sheets written via `java.util.zip` on Android and a
  pure-Swift CRC-32 STORE zip writer on iOS), and Results image (`kaven_results_<group>.png`, 1080×1350 Compare card).
  Exports combine deterministic sample rows with this device's real `kaven_ab_events.jsonl` events.

**3.4 Look.** Done (2026-12-01):
- Light and dark themes verified across chat, composer, version preview, and Compare versions on both Android and iOS.
- Full Hebrew translations and RTL mirroring on both apps:
  - Android: `res/values-iw/strings.xml`, `messenger/kaven/KavenAbHebrew.java` hooked into `LocaleController.getStringV2`
    (plus built-in Hebrew fallback in `LocaleController`), and manual RTL layout mirroring across `KavenModePickerCell`,
    `KavenPollPreviewSheet`, and `KavenResultsActivity` (tabs, question chips, legend, right-to-left answer bars,
    Against neutral, country/language rows, and KPI tiles).
  - iOS: bilingual EN/HE `KavenAbStrings` synced from `SharedAccountContext.swift` (`setLanguageCode`), thousands
    grouping in `KavenAbResults.formatInt`, and explicit `.forceRightToLeft` `semanticContentAttribute` on all
    horizontal `UIStackView`s, progress bars, question chips, and controls in `KavenResultsController.swift` and
    `KavenPollPreviewSheet.swift`.

**3.5 Reader accounts and the two-phone check.** Done (2026-12-02):
- Itamar approved testing without an extra phone number via an opt-in debug/simulator-only demo-reader override
  (`kaven_demo_reader.txt`, off by default) in both apps (`KavenAbPolls.demoReaderVersion`).
- Verified on "Which poster should we print?" (`IrYP`, IDs 40–41): Android (Reader A) saw only blurred Version A (Aurora
  Fjord), enforced the picture vote lock (`"Tap the picture first, then vote."`), hid `A/B Results`, revealed and cast a
  real vote on msg 40; iOS (Reader B) saw only blurred Version B (Sunset Canyon), hid `A/B Results`, revealed and
  received the real vote on msg 41; both logged events in `kaven_ab_events.jsonl`. Override files removed afterward.

**3.6 First look on devices.** Done (2026-12-02, Itamar decided Option B: Android emulator + iOS simulator, no
physical-phone Xcode signing).

**3.7 Demo script, start to end, on both platforms** (section 7). Done (2026-12-02): ran all three beats end-to-end on
Android emulator and iOS simulator with zero crashes, matching numbers (`9,753`, `50/50%`, `96.2%`, `+6.6 pts` /
`+13.3%`), and polished Android top `A/B Test` composer header so it never overlaps `Create`.

### Phase 3: package

Gate "Clear": three people who haven't seen the project can say what it does after one watch of the video.

- Done (2026-12-03): Clean code on `ab-polls` in both repos, git-history secret audit across all commits on `ab-polls`
  and `kaven-ab-polls` confirming zero API keys/phone numbers/login codes, and Part 3 Manifesto + Engineering
  `README.md` (with `Media/preview.jpg`, revenue-engine thesis, exact diff stats, proposed MTProto TL schema, and
  Telegram's GPLv2 license intact) pushed on `ab-polls` in both forks.
- Done (2026-12-03): Rebuilt and staged the simplified Android `.apk` (`afatDebug`, side-by-side `app.kaven.polls.beta`
  with Test Backend toggle) at `~/Developer/kaven-telegram/Kaven-Android-ab-polls.apk` ready for the Android release page.
- Done (2026-12-03): Recorded Demo Video v2 natively on iPhone 18 Pro Simulator (`Kaven-IOS`, `9:41` locked status bar,
  clean editorial Recents gallery, `"Kaven Studio"` channel, `Reader A -> Pass` vs `Reader B -> Love it` split) and
  mastered `~/Developer/kaven-telegram/kaven-ab-polls-demo.mp4` (`1920×1920`, `60 fps`, silent H.264 `yuv420p`,
  `26.9 s`, `5.4 MB` `< 9 MB` for unblurred `@designers` web preview, Retina 2.05× zoom-in → tick `A/B Test` OFF→ON →
  zoom-out into the transformed composer, smooth fading Liquid Glass pills, frosted touch dots, zero spinner frames)
  plus `~/Developer/kaven-telegram/kaven-ab-polls-preview.jpg` (`2400×800` 3-panel triptych); visually verified all QA
  keyframes.
- Done (2026-12-03): Built local unified submission hub `~/Developer/kaven-telegram/kaven-ab-polls` (`Media/`, `ios/` +
  `android/` isolated `Feature/` + `Integration/*.patch`, GPLv2, Part 3 Manifesto README) and verified both patches with
  `git apply --check` (zero errors) against `Telegram-iOS@24638bc` and `DrKLO/Telegram@21f7d10`.
- Done (2026-12-03): Locked Option B Title & Description (section 7; description `224 / 250` characters).
- Optional before Phase 4: Newcomer 1-watch test (Itamar).

### Phase 4: submit (Itamar's go given 2026-12-03)

- Done (2026-12-03): Re-read channel rules and latest 30 posts (`t.me/s/designers`, verified through `#299`).
- Done (2026-12-03): Published `https://github.com/Itamargend/kaven-ab-polls`, switched `Kaven-IOS` and
  `Kaven-ANDROID` to public, and published `Kaven-Android-ab-polls.apk` at
  `https://github.com/Itamargend/Kaven-ANDROID/releases/tag/v1.0-ab-polls`.
- Final step (Itamar): Open `@designers` on production Telegram → tap **Message** → attach `kaven-ab-polls-demo.mp4`
  and send the Title, 224-char Description, and `https://github.com/Itamargend/kaven-ab-polls` link.

### Phase 5: published

Telegram's call. If it isn't picked by the date Itamar sets, he posts the video and code himself as a showcase.

## 4. How to build, run and test

### 4.1 Android

Tools: Android Studio 2025.1.4, NDK 27.2.12479018, SDK 36 (keep `compileSdkVersion` and `targetSdkVersion` at 36; the
Mac also has SDK 37), JDK 21 from Homebrew. The API keys come from `local.properties`, which is gitignored: never open
it.

```sh
cd ~/Developer/kaven-telegram/Kaven-ANDROID
export JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home
./gradlew :TMessagesProj_App:assembleAfatDebug -q
ADB=~/Library/Android/sdk/platform-tools/adb
$ADB install -r TMessagesProj_App/build/outputs/apk/afat/debug/app.apk
$ADB shell am start -n app.kaven.polls.beta/org.telegram.ui.LaunchActivity
```

- Start the emulator, if it's off, in the background: `~/Library/Android/sdk/emulator/emulator -avd Medium_Phone_API_37.0`.
- Look: `$ADB exec-out screencap -p > shot.png`. Tap: `$ADB shell input tap X Y` in device pixels (1080×2400).
  Type: `$ADB shell input text '...'`. The screen's elements: `$ADB shell uiautomator dump /sdcard/ui.xml`, then
  `$ADB exec-out cat /sdcard/ui.xml`. The emulator can lag: take a screenshot after every tap before the next one.
- Logs: `$ADB logcat | grep -i kaven` (our log lines contain "kaven").
- Event log: `$ADB exec-out run-as app.kaven.polls.beta cat files/kaven_ab_events.jsonl`.
- Local database: copy `files/cache4.db` and `files/cache4.db-wal` out with `run-as ... cat` into a temporary folder,
  open the copy read-write with `sqlite3` so the WAL applies, and query `messages_v2` (`mid, uid, date, send_state,
  data`). Delete the copy afterwards.

### 4.2 iOS

Tools: Xcode 27.2. The repo pins 27.1; these builds skip the check (`KAVEN.md`, iOS step 1). The keys sit in
`build-system/kaven-local-configuration.json` and `build-input/configuration-repository/`, both gitignored: never
open them. They exist already. If `build-input/` gets wiped, redo `KAVEN.md` iOS step 4 (`Make.py build` once).

Telegram's own `CLAUDE.md` build command needs Telegram's private signing repo and password, which this copy doesn't
have; build with this instead. An incremental build takes a few minutes, a clean one far longer: run it in the
background.

```sh
cd ~/Developer/kaven-telegram/Kaven-IOS
./build-input/bazel-9.2.0-darwin-arm64 build Telegram/Telegram --keep_going \
  --features=swift.use_global_module_cache --verbose_failures --remote_cache_async \
  --define=buildNumber=1 --disk_cache=$HOME/telegram-bazel-cache -c dbg \
  --ios_multi_cpus=sim_arm64 --watchos_cpus=arm64_32 \
  '--@build_bazel_rules_swift//swift:copt="-j"' '--@build_bazel_rules_swift//swift:copt="8"' \
  --//Telegram:disableProvisioningProfiles
```

Install over the existing app. Never uninstall it: that logs the test account out.

```sh
SIM=C48053E8-5F31-41EC-9789-BFACCCFC8C05
D=$(mktemp -d)
unzip -q bazel-bin/Telegram/Telegram.ipa -d "$D"
# The ipa dates every file 1980-01-01; untouched, the simulator can keep old frameworks.
find "$D/Payload/Telegram.app" -exec touch {} +
xcrun simctl terminate $SIM ph.telegra.Telegraph
xcrun simctl install $SIM "$D/Payload/Telegram.app"
xcrun simctl launch $SIM ph.telegra.Telegraph
```

- Check the install took: compare `md5` of `Frameworks/TelegramUIFramework.framework/TelegramUIFramework` in `$D` and
  in the installed app (`xcrun simctl get_app_container $SIM ph.telegra.Telegraph`).
- A debug build shows a white screen for about ten seconds at launch.
- Start the simulator, if it's off: `xcrun simctl boot $SIM; open -a Simulator`.
- Look: `xcrun simctl io $SIM screenshot shot.png` (1206×2622 pixels, 3 per point; the screen is 402×874 points).
- Drive: XcodeBuildMCP (`npx -y xcodebuildmcp@latest mcp`; the repo's `.xcodebuildmcp/config.yaml` turns on its
  simulator, debugging and UI automation tools). Telegram's switches (Versions, Allow Multiple Answers) ignore quick
  synthetic taps: press for about 150 ms. Buttons, fields and rows take normal taps.
- Event log: `$(xcrun simctl get_app_container $SIM ph.telegra.Telegraph data)/Documents/kaven_ab_events.jsonl`.
- Telegram's `CLAUDE.md` and `AGENTS.md` still apply for code style and the subsystem notes. Their simulator section
  names Telegram's own simulators, which don't exist here.

### 4.3 Test servers and accounts

- Both apps reach Telegram's test servers: Android through the debug login screen's Test Backend checkbox, iOS through
  `--kaven-test-servers` on the first launch after a fresh install (`KAVEN.md`, Android step 5 and iOS step 6).
- The public 99966 test numbers are gone. A test account needs a real phone number and is created in an official
  Telegram app (`KAVEN.md`, "Both").
- Itamar types every login code. Never read out, copy or repeat a code (the "Telegram Notifications" chat shows them)
  or a phone number.
- Never log a real (production) Telegram account into these builds.
- If Android shows "Someone just got access to your account" after a login elsewhere, leave it: it's Itamar's call.
- Channel deletions reach the other app on its next update, about 30 seconds with the chat open.

## 5. Working rules

The same rules are in `.agents/rules/kaven.md` in each repo, which Antigravity loads in every conversation, and in
`KAVEN.md`.

- API keys never enter git, chat, logs or screenshots. Never open, print or paste `~/.kaven-secrets/telegram-api.env`,
  `Kaven-ANDROID/local.properties`, `Kaven-IOS/build-system/kaven-local-configuration.json` or
  `Kaven-IOS/build-input/configuration-repository/`.
- Work on `ab-polls` in small commits and push `ab-polls` after every commit. Never push to `main`, never merge the
  PRs, and ask before rewriting pushed history.
- Nothing goes public without Itamar's go: no repo visibility change, no release, no post outside "Kaven Test", no
  message to Telegram or anyone else.
- No real personal data in accounts, posts, files or commits.
- Ask before deleting channel posts or messages.
- The build is called Kaven, never Telegram, and nothing we add uses Telegram's logo.

## 6. Moving to Google Antigravity

- Open `~/Developer/kaven-telegram`, the folder that holds both repos, as the workspace: almost every step touches
  both apps. Its `AGENTS.md` (local, not in git) carries the same rules as `.agents/rules/kaven.md`, so opening one
  repo alone works too.
- Antigravity loads `AGENTS.md` and `.agents/rules/*.md` by itself. It doesn't read `CLAUDE.md`, which stays for
  Claude Code sessions.
- Keep the agent out of `Kaven-IOS/bazel-*`, `Kaven-IOS/build-input/` and `build/` folders: they are huge build
  outputs, and `build-input/` holds the keys.
- To drive the iOS simulator, add XcodeBuildMCP: in the agent panel, `…` → MCP Servers → Manage MCP Servers → View raw
  config (or `.agents/mcp_config.json` in the workspace), then add:

  ```json
  {
    "mcpServers": {
      "XcodeBuildMCP": { "command": "npx", "args": ["-y", "xcodebuildmcp@latest", "mcp"] }
    }
  }
  ```

- Starter prompt for a new conversation:

  > You're picking up the Kaven A/B polls prototype from another agent. Read `KAVEN.md`, `KAVEN-PLAN.md` and
  > `KAVEN-POLL-MAP.md` in `Kaven-ANDROID` (the copies in `Kaven-IOS` are identical) and follow the rules in
  > `AGENTS.md`. First, check the state without changing anything: both repos on `ab-polls`, clean and pushed; the
  > Android emulator and the iOS simulator running Kaven, logged in to the test owner account. Tell me what you find.
  > Then work through section 3 of `KAVEN-PLAN.md` in order, starting with step 3.1. My first-look notes: [paste them,
  > or write "none yet"]. Propose each change before you code it, and stop at every "Itamar decides".

## 7. The spec, as far as the build needs it

Copied on 2026-11-23 from "Kaven for Telegram" (v2) in Itamar's plan on claude.ai.

**The idea.** A channel owner posts one poll in two or three versions, changing the wording, the picture or the
video. Telegram shows each reader one version, and a vote counts only after the picture is revealed or the clip ends.
The owner gets the result with a range, and an export. No bot: it's a feature for Telegram's own polls, and the entry
is a working demo inside Telegram's open-source apps.

**Three tests.** Wording (one of two questions), picture (blurred until one tap; the tap is logged), video (the clip
must play to the end). The answers are the same in every version, so the votes compare directly. A poll tests one of
the three at a time. Optional neutral version: in a picture or video test, a third version shows something unrelated,
so the result shows how much each version moved readers, not only which one won.

**Creating an A/B poll.** Everything new sits behind one switch, so a normal poll stays as it is.
1. New poll, then switch on "Versions". Choose what changes: the wording, the picture or the video.
2. Write the question and answers once. They copy into every version.
3. Fill in version B: new wording, or a different picture or clip. Add a neutral version if you want one.
4. Add questions if needed: "+ Add question" puts several in one poll, answered one after another.
5. Choose who sees voters. Anonymous by default. A group poll can show voters; a channel poll can't.
6. Set the size and limits: votes per version or an end time, and, if wanted, only subscribers or only some
   countries. Results stay hidden until the poll closes.
7. Preview each version, then post. Pictures go out blurred, and clips must play to the end before the vote opens.
   That part can't be switched off.

**What readers see.** Each reader gets one version and keeps it on every device. A small "Poll with versions" label
tells them so. The app logs the tap on a picture, or the end of a clip, together with the vote. With several
questions, readers answer one card at a time, and each answer counts on its own.

**Results and export.** When the poll closes, the owner opens a results screen with a tab per version and a Compare tab.
- The headline (made-up numbers): "Version B got 9 points more 'Support' than A, range 7 to 11." If the range crosses
  zero, it says "Too close to call."
- Per version: votes, the share for each answer with its range, and how many readers revealed or watched before
  voting.
- Over time: Telegram's votes graph, one line per version.
- By country and language, for groups large enough to show.
- Per question, when the poll has several.
- With a neutral version: each version against it.

| Export | What's in it | For |
| --- | --- | --- |
| CSV | One row per vote: version, question, answer, time, revealed or watched; names only if the poll shows voters | Anyone's own analysis |
| Excel | The same rows, plus a summary sheet per version with ranges | Clients and analysts |
| Results image | The Compare chart as a picture | Posting the result back to the channel |

**The data, made up and nameless.** Versions: poll, version, question, picture or clip, neutral (yes or no). Votes
(the CSV): poll, version, question, answer, time, seen (revealed or watched); a Voter column only when the poll shows
voters, which Telegram allows only in groups. Summary (the Excel sheet), for example:

| Poll | Version | Votes | Support | Range |
| --- | --- | --- | --- | --- |
| P-31 | A | 4,812 | 52% | 50.6% to 53.4% |
| P-31 | B | 4,790 | 61% | 59.6% to 62.4% |

**The 19-second 1:1 iPhone demo (`@designers` style, v4 — `1920×1920`, true 1:1 `60 fps`, `6.3 MB`, `9:41`).**
- 0 to 6.8 seconds: single large upper-cropped iPhone — starts on normal New Poll (`A/B Test` OFF), smoothly zooms in
  (2.05× Retina) onto the `A/B Test` toggle, clearly ticks it from OFF to green ON, zooms back out as the composer
  morphs into `Wording | Picture | Video`, cycles unbroken `Wording → Video → Picture`, taps `Version A (control) / Add
  picture`, and opens the clean editorial Recents picker showing both posters.
- 6.8 to 11.7 seconds: clean 1→2 iPhone split transition into two side-by-side iPhones (`Reader A` left, `Reader B`
  right). Each reader sees a different blurred poster (`Tap to reveal`, `A/B test`, no `A/B Results`), taps in sync to
  reveal Aurora Fjord vs Sunset Canyon, and votes differently (`Reader A -> Pass`, `Reader B -> Love it`) in frame-locked
  sync.
- 11.7 to 19.4 seconds: clean 2-phone depth-tuck merge into the Owner iPhone (Right Sunset tucks behind solid Left
  Aurora while revealing the blue `A/B Results` button) — taps `A/B Results` directly, triggers a native iOS push
  (stationary Dynamic Island) into the populated hero card (`Sunset B ★ Winner`, `+6.6 pts`, `95% CI` Forest Plot),
  flips `pts` → `%` (`+13.4%`), glides smoothly at 60 fps down to `Answers by version`, the 24h `Votes over time` chart,
  and `By country`, and finishes with a 0ms-lag `Export` tap (`CSV`, `Excel`, `PNG`).

**Title (Option B, locked):** 📊 A/B Polls — Test What Wins Your Audience

**Description (Option B, 224 of 250 characters):** Turn any channel poll into an A/B test across wording, pictures, or
videos. Readers see one version — with blur and watch-to-end locks — while owners get private A/B results with 95%
confidence and CSV, Excel, or PNG export.

**Decisions (all made).**
1. The entry is a showcase, not Kaven's product.
2. Built in both Telegram for Android and Telegram for iOS, side by side.
3. The neutral version and several questions go in the description and the code, not in the 30-second video.
4. Export: one row per vote, no names, and only totals when a version has few votes. Names only if the poll shows
   voters, which channel polls can't.
5. A clip vote counts after the clip plays to the end; a picture vote after the blur is tapped, and the tap is logged.
6. Readers see a "Poll with versions" label.
7. One real poll per version, linked by a hidden tag in the answers' IDs; our app shows each reader only their version.

**Risks to keep in mind.** Split-testing messages on news channels can look like manipulation: the answer is the label
for readers and only totals for owners and clients. A per-vote export may worry Telegram even without names: the
fallback is totals only.
