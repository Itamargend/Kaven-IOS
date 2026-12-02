# Kaven A/B polls: poll code map

Where the A/B poll feature hooks into each app. Found by a code search on 2026-11-22 on `ab-polls`. Line numbers
drift as the code changes; if one has moved, search for the named function. Android paths start at
`TMessagesProj/src/main/java/org/telegram/` (Kaven-ANDROID); iOS paths start at `submodules/` (Kaven-IOS).

## What the map changes in the design

- Answers that carry media lose our tag. Both apps send such an answer as `inputPollAnswer`, which has no option field,
  so the server picks its bytes (Android `ui/Components/poll/PollAttachedMediaPack.java:147-158` and
  `TL_inputPollAnswer.serializeToStream` in `tgnet/TLRPC.java`; iOS
  `TelegramCore/Sources/PendingMessages/PendingMessageUploadedContent.swift:442-449`). A version's picture or video
  therefore goes on the question (the poll's attached media), and answer media stays off in A/B mode.
- The answer number goes first in the tag. Android's vote-in-progress spinner matches answers by the first byte only
  (`messenger/SendMessagesHelper.java:3929`, `ui/Cells/ChatMessagePoll.java:573`); if every tag began with `K`, the
  spinner could jump to the wrong answer. Tag, 8 bytes: answer number (`'0'` + index), `K` (versions A and B) or `L`
  (A, B and neutral), 4-character group ID, question number, version letter. `3K7fQ20A` is answer 3 of an A/B poll,
  group `7fQ2`, question 0, version A. The version count lets one message decide a reader's version, before the
  other versions load (`messenger/kaven/KavenAbTag.java`, `KavenAbPolls.java`).
- Version choice: the first 4 bytes of SHA-256("userId:groupId") as an unsigned number, modulo the number of
  versions (`messenger/kaven/KavenAbTag.java` `pickVersion`). Not the apps' answer-shuffle recipe (CRC32,
  `messenger/utils/tlutils/TlUtils.java:277-305`): CRC32 is linear, so a new group ID flips every reader's result the
  same way, and the same people would land in A in every poll. A test of 10,000 readers across two polls confirmed
  it (all 10,000 matched with CRC32; 5,069 with SHA-256). iOS must use the same SHA-256 recipe. Reference values,
  group `7fQ2`, versions A/B: user 1 → B, 42 → A, 777000 → A, 5000000123 → B; versions A/B/N: 1 → B, 42 → B,
  777000 → A, 5000000123 → B.
- Hiding works only inside our app. Unread counts and push notifications come from the server and count every
  version (Android `messenger/NotificationsController.java`, iOS `Telegram/NotificationService`). Stock Telegram
  shows every version.
- Both composers make channel polls anonymous and turn off reader-added answers, so voter lists (`PollVotesAlert`)
  don't apply to A/B polls in channels.
- Deleting a poll with versions in our app deletes every version, the same way (for everyone or only on this device);
  otherwise the other versions would stay in the chat for the readers assigned to them. A stock client deletes only the
  message picked. A version that failed to send isn't hidden, so its sender can retry or delete it.

## Built on Android so far (`messenger/kaven/`)

- `KavenAbTag`: the tag (encode, decode, version pick). `KavenAbPolls`: hidden versions, the picture and video locks,
  reveal and watched state (per account, in shared preferences), opt-in debug-only demo-reader override
  (`files/kaven_demo_reader.txt`, off by default, forces `A`/`B`/`N` reader view and hides `A/B Results`), and the event
  log (`files/kaven_ab_events.jsonl`, one JSON line per reveal, watched clip, vote or retracted vote, with group,
  question, version and answer).
- Composer (`ChatAttachAlertPollLayout`): the **A/B Test** switch (`Split readers across versions`), top `A/B Test`
  header (`kavenModeHeaderRow`) + 3-way Wording/Picture/Video mode picker (`KavenModePickerCell`, no helper text),
  stacked **Questions** (`Version A (control)` / `Version B (variant)`) in Wording mode or **Question** + colored
  `A`/`B`/`N` media rows (`KavenMediaRowCell`, media indices -2, -20, -21, gallery-only with media-type check; `Add
  picture`/`Add video` hidden once thumbnail is attached, `Neutral` / `Optional`), `+ Add question` follow-up cards
  (`KavenExtraHeaderCell`, `KavenExtraEditCell`, up to 10 total questions), **Preview**
  (`ui/Components/poll/KavenPollPreviewSheet.java`, with Version A/B/Neutral tabs, question chips, interactive blur
  reveal, video lock preview, and `Post` CTA, no explanatory note), and default 24-hour Limit Duration + Hide Results
  (composer instructional footers and redundant channel `Anonymous voting` row removed). Each question and version posts
  in order (`q = 0..Q-1`, A/B/N) with its own media pack.
- Reader: `ChatActivity` scans loaded/new batches (`KavenAbPolls.observeMessages`), hides wrong versions and unrevealed
  follow-up questions (stashing this account's pending follow-up questions in `kavenDeferredQuestions` and revealing
  them immediately when `NotificationCenter.kavenAbPollsDidChange` or `didUpdatePollResults` fires), `DialogCell` shows
  "A/B test", `ChatMessagePoll` shows the label (plus "Question X of Y" when multi-question), blurs the picture until
  the first tap (`PollContentDrawable.kavenBlurred`, `"Tap to reveal"`) and refuses votes until then;
  `SendMessagesHelper.sendVote` logs every vote and marks the question answered.
- Video versions: the clip's badge reads "0:05 · Watch to vote" (`PollContentDrawable.setKavenVideoLocked`), and votes
  are refused until the clip has played to the end in the full-screen viewer. `ChatActivity` links the viewer's copy of
  the message to the poll (`KavenAbPolls.trackVideo`); `PhotoViewer` reports progress and the end (`onVideoProgress`,
  `onVideoEnded`). The viewer loops clips of 30 seconds or less, so a jump back from the clip's last fifth also counts
  as the end. Playing inline in the chat doesn't count.
- Telegram 13.2.2 couldn't send a poll with a video. With no caption, `SendMessagesHelper.sendMessage` left the poll
  message's text null, so `MessageObject.createMessageSendInfo` dropped the video settings and the conversion never
  started: the post stayed "sending", and the log said "multi media not ready". Our copy sets an empty text (`// Kaven`
  next to `newMsg.media = pollSendParams.poll`). A video poll still sending when the app closes isn't resent: Telegram's
  retry fails on it, and the post shows an error.
- Deleting every version: `MessagesController.deleteMessages`, which every delete in the app goes through, hands the
  IDs to `KavenAbPolls.deleteOtherVersions`. It reads the local database (same chat and poll group across all questions,
  posted within five minutes) and deletes every version and question with the same "for everyone" choice; those
  deletions don't search again.
- Results and export (owner only): `KavenAbPolls.canCompareResults` gates the **A/B Results** button under every A/B
  test poll (`ChatMessageCell.INSTANT_BUTTON_TYPE_KAVEN_COMPARE`, `ChatMessagePoll.checkInstantButtonForPoll`) and the
  **A/B Results** poll context menu item (`ChatActivity.OPTION_KAVEN_COMPARE`). `messenger/kaven/KavenAbResults.java`
  loads all group versions/questions from `MessagesStorage` plus `kaven_ab_events.jsonl`, runs the deterministic
  SHA-256 + SplitMix64 generator and 95% normal-approximation confidence intervals (plus positive winner relative lift),
  and generates CSV, OOXML `.xlsx` (`java.util.zip`), and upgraded 1080×1350 PNG Compare cards into `files/cache/`.
  `ui/Components/poll/KavenResultsActivity.java` renders the simplified Compare and per-version tabs (creative face-off
  thumbnails with winner badge, `✓ Clear winner` pill, `pts`/`%` toggle, 2-line hero verdict, 95% CI Forest Plot with
  `95% CI · +5 to +9 pts` caption, 3-tile KPI strip, tappable legend filter chips, CI whiskers on answer bars,
  against-neutral mini lift bars, scrubbable 24-hour gradient area-line chart with touch-only HUD, flag emojis +
  color-tinted segment pills) and shares exports via `FileProvider` (`Intent.ACTION_SEND`).
- Localization and RTL: `res/values-iw/strings.xml` and `messenger/kaven/KavenAbHebrew.java` (hooked into
  `LocaleController.getStringV2`) translate all `KavenPoll…` keys when Hebrew is active, including under Telegram's
  remote Hebrew langpack. Because Telegram for Android sets `android:supportsRtl="false"`, `KavenModePickerCell`,
  `KavenPollPreviewSheet`, and `KavenResultsActivity` explicitly mirror horizontal row order, text gravity, and progress
  bar direction when `LocaleController.isRTL` is true.
- Stock clients show every version and the picture unblurred: poll media ignores the spoiler flag.

## Built on iOS so far (`TelegramUI/Components/KavenAbPolls`)

- `KavenAbTag`: the same tag and version pick as Android (checked against the reference values above).
  `KavenAbPolls`: hidden versions, the picture and video locks, reveal and watched state (per account, in
  `UserDefaults`), opt-in debug/simulator-only demo-reader override (`Documents/kaven_demo_reader.txt`, off by default,
  forces `A`/`B`/`N` reader view and hides `A/B Results`), and the event log (`Documents/kaven_ab_events.jsonl`, the
  same fields as Android's). `KavenAbStrings` holds English and Hebrew strings synced with Telegram's active language
  from `SharedAccountContext.swift` (`KavenAbStrings.setLanguageCode`); `KavenResultsController.swift` and
  `KavenPollPreviewSheet.swift` apply `.forceRightToLeft` `semanticContentAttribute` to their horizontal stack views and
  progress bars in Hebrew. The module uses TelegramCore's engine types (`EngineRawMessage`, `EnginePeer.Id`), because
  Postbox's list of allowed clients only shrinks.
- Composer (`ComposePollScreen`): the **A/B Test** switch (channels, first under Settings, `Split readers across
  versions`), top 3-way Wording/Picture/Video `SegmentControlComponent` (no helper text), stacked **Questions**
  (`Version A (control)` / `Version B (variant)`) in Wording mode or **Question** + colored `A`/`B`/`N` media rows with
  `KavenMediaThumbComponent` (gallery-only with media-type check; `Add picture`/`Add video` hidden once thumbnail is
  attached, `Neutral` / `Optional`), `+ Add question` follow-up cards (`KavenExtraHeaderComponent`, up to 10 total
  questions), **Preview** (`KavenPollPreviewSheet.swift`, with Version A/B/Neutral tabs, question chips, interactive
  blur reveal, video lock preview, and `Post` CTA, no explanatory note), and default 1-day Limit Duration + Hide Results
  (composer instructional footers and redundant channel `Anonymous voting` row removed). `ComposedPoll.kavenVersions`
  carries B, N, and all follow-up questions in order; `ChatControllerOpenAttachmentMenu` sends them in one call and
  reports how many questions/versions were posted and which version this account sees.
- Reader: `ChatHistoryEntriesForView` scans the history batch (`KavenAbPolls.observeHistory`) and hides wrong versions
  and unrevealed follow-up questions; `ChatHistoryListNode.bumpKavenRevision()` re-runs filtering immediately when
  `KavenAbPolls.didChangeNotification` fires on vote. `ChatListItemStrings` previews "A/B test", the poll bubble shows
  the label (plus "Question X of Y" when multi-question), `ChatMessageInteractiveMediaNode` covers the picture with
  Telegram's own spoiler (blur and dust) plus "Tap to reveal", and `ChatController`'s `requestSelectMessagePollOptions`
  refuses votes until the tap and logs every vote. Retract Vote takes another path (`requestUnvoteInMessage` in
  `ChatControllerLoadDisplayNode`), which logs the retracted vote.
- Video versions: `ChatMessageInteractiveMediaNode` adds "Watch to vote" to the clip's badge,
  `ChatMessageMediaBubbleContentNode` turns off inline autoplay while the clip locks the vote, and `ChatController`
  refuses votes until the clip has played to the end in the full-screen gallery. `UniversalVideoGalleryItem` samples
  the player every 0.2 seconds (`KavenAbVideoWatcher`: within 0.25 seconds of the end, or a jump back from the last
  fifth, since the gallery loops clips of 30 seconds or less) and calls `KavenAbPolls.markWatched`, which posts
  `KavenAbPollsDidChange`; `ChatControllerLoadDisplayNode` then redraws that message. `ChatMessageInteractiveMediaBadge`
  measured its label 160 points wide but sized the badge for 240, which cut the hint short; both are 240 now.
- Deleting every version: the chat's deletes (`beginDeleteMessagesWithUndo` in `ChatControllerAdminBanUsers`, and
  Delete on a failed or still-sending message in `ChatController` and `ChatControllerLoadDisplayNode`) go through
  `KavenAbPolls.deleteMessages`. It looks up the messages within ±50 IDs of each one deleted (covering up to 10
  questions × 3 versions = 30 messages) through the engine's message data, adds every message with the same poll group
  across all questions, and deletes them all the same way.
- Results and export (owner only): `KavenAbPolls.canCompareResults` gates the **A/B Results** button under every A/B
  test poll (`ChatMessagePollBubbleContentNode`) and the **A/B Results** item in `ChatInterfaceStateContextMenus`, both
  routed through `ChatController.requestOpenMessagePollResults` to `TelegramUI/Sources/KavenResultsController.swift`
  (matching Android's simplified Compare & per-version UI: creative face-off thumbnails with winner badge, `✓ Clear
  winner` pill, `pts`/`%` toggle, 2-line hero verdict, 95% CI Forest Plot with `95% CI · +5 to +9 pts` caption, 3-tile
  KPI strip, tappable legend filter chips, CI whiskers, against-neutral mini lift bars, scrubbable 24-hour gradient
  area-line chart with touch-only HUD, flag emojis + color-tinted segment pills).
  `TelegramUI/Sources/KavenAbResults.swift` loads ±50 surrounding message IDs for the poll group plus
  `Documents/kaven_ab_events.jsonl`, runs the exact same SHA-256 + SplitMix64 generator and 95% confidence interval math
  as Android, and exports CSV, OOXML `.xlsx` (pure-Swift CRC-32 STORE zip writer), and upgraded 1080×1350 PNG Compare
  cards via `UIActivityViewController`.
- Reveal and watched state on both apps are keyed by chat, poll group and question, not by message ID: a just-posted
  poll keeps a temporary ID until the server confirms it. Both live on the device, so each app (and each phone) asks
  for its own tap or full play.

## Android

Composer: `ui/Components/ChatAttachAlertPollLayout.java`
- `:830` `onPollDoneButtonClick()` builds and sends the poll. `:870-893` poll flags: multiple choice, quiz, anonymous,
  open answers, revoting, shuffle, subscribers only, countries, close period or date, hide results until close.
- `:918-927` one `TL_pollAnswer` per answer; the option is set at `:922-923`. `:943-954` hands off to
  `delegate.sendPoll(...)`.
- `attachedMedia` is a `PollAttachedMediaPack`: media per answer index, plus `-2` for question media and `-3` for
  quiz explanation media.
- Send path: `ui/Components/ChatAttachAlert.java:4591` → `ui/ChatActivity.java:36570` `sendPoll()` →
  `ui/Components/poll/PollSendParams.java:24-64` → `messenger/SendMessagesHelper.java:11797-11891`
  `prepareSendingPoll`. To send N versions: one `PollSendParams` per version, each with its own media pack.

Rendering and voting
- `ui/Cells/ChatMessageCell.java:8485-8489` → `ui/Cells/ChatMessagePoll.java`: subtitle ("Anonymous Poll") at
  `:174-182` and `:269` (place for the version label); answers `:424-447`; results matched by
  `Arrays.equals(option)` `:514-556`; taps `:1008-1056`.
- `ui/ChatActivity.java:41600-41649` `didPressVoteButtons` → `messenger/SendMessagesHelper.java:3911-3948`
  `sendVote`, which sends the full option bytes.

Hiding a version
- Chat: `ui/ChatActivity.java:21918`, next to the existing `obj.type < 0` skip in the `messagesDidLoad` loop (after
  the paging bookkeeping, before insertion). Add the same skip in `processNewMessages` (`:26472`, `:26608`), and keep
  the jump anchor off hidden messages the way `:21532-21538` does for type < 0.
- Chat list preview: `ui/Cells/DialogCell.java:3322-3323` reads `dialogMessage`, which
  `messenger/MessagesController.java:21984-21990` (`updateInterfaceWithMessages`) fills. Only the top message is in
  memory.

## iOS

Composer: `TelegramUI/Components/ComposePollScreen/Sources/ComposePollScreen.swift`
- `:41-109` `ComposedPoll`. `:513-664` `validatedInput()`; the option ID is set at `:524` (`"\(index)"` as UTF-8): the
  tag goes here.
- `:3180-3193` send → `TelegramUI/Sources/ChatControllerOpenAttachmentMenu.swift:2439-2498`, which builds the
  `TelegramMediaPoll` and calls `sendMessages`. To send N versions: N messages in one call.

Model and API
- `TelegramCore/Sources/SyncCore/SyncCore_TelegramMediaPoll.swift` (`opaqueIdentifier: Data`),
  `TelegramCore/Sources/ApiUtils/TelegramMediaPoll.swift` (incoming bytes kept as-is),
  `TelegramCore/Sources/PendingMessages/PendingMessageUploadedContent.swift:371-478` (builds `inputMediaPoll`).

Rendering and voting:
`TelegramUI/Components/Chat/ChatMessagePollBubbleContentNode/Sources/ChatMessagePollBubbleContentNode.swift`
- `:2821-2854` type text (place for the label); `:2960-3024` votes and percents; `:3156` single-tap vote →
  `TelegramUI/Sources/ChatController.swift:4177-4210` → `TelegramCore/Sources/TelegramEngine/Messages/Polls.swift:40-46`
  `messages.sendVote`.

Hiding a version
- Chat: `TelegramUI/Sources/ChatHistoryEntriesForView.swift:181-183`, next to the `pendingRemovedMessages` skip. Feed
  the hidden message IDs the way `TelegramUI/Sources/ChatHistoryListNode.swift` feeds `pendingRemovedMessages`
  (`:671-675`, `:1868-1876`, `:2264-2292`).
- Chat list: `ChatListUI/Sources/Node/ChatListNodeEntries.swift:699-704` (`updatedMessages = entry.messages`). The
  previous message needs an async fetch.
