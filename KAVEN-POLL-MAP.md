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

## Built on Android so far (`messenger/kaven/`)

- `KavenAbTag`: the tag (encode, decode, version pick). `KavenAbPolls`: hidden versions, the picture lock, reveal state
  (per account, in shared preferences), and the event log (`files/kaven_ab_events.jsonl`, one JSON line per reveal,
  vote or retracted vote, with group, question, version and answer).
- Composer (`ChatAttachAlertPollLayout`): the Versions switch, version B and neutral questions, a picture per version
  (version A's is the question picture, B's and N's use media indices -20 and -21, each version sent with its own
  media pack). A version left without words reuses version A's question.
- Reader: `ChatActivity` hides other versions, `DialogCell` shows "Poll with versions", `ChatMessagePoll` shows the
  label, blurs the picture until the first tap (`PollContentDrawable.kavenBlurred`) and refuses votes until then;
  `SendMessagesHelper.sendVote` logs every vote.
- Stock clients show every version and the picture unblurred: poll media ignores the spoiler flag.

## Built on iOS so far (`TelegramUI/Components/KavenAbPolls`)

- `KavenAbTag`: the same tag and version pick as Android (checked against the reference values above).
  `KavenAbPolls`: hidden versions, the picture lock, reveal state (per account, in `UserDefaults`), and the event log
  (`Documents/kaven_ab_events.jsonl`, the same fields as Android's). `KavenAbStrings` holds the feature's English
  words; no keys were added to Telegram's localization files. The module uses TelegramCore's engine types
  (`EngineRawMessage`, `EnginePeer.Id`), because Postbox's list of allowed clients only shrinks.
- Composer (`ComposePollScreen`): the Versions switch (channels, first under Settings) and a Versions section under
  Settings with version B and the neutral version, each with a picture from the gallery. `ComposedPoll.kavenVersions`
  carries B and N; `ChatControllerOpenAttachmentMenu` sends one message per version and says which version this
  account sees.
- Reader: `ChatHistoryEntriesForView` hides other versions, `ChatListItemStrings` previews "Poll with versions", the
  poll bubble shows the label, `ChatMessageInteractiveMediaNode` covers the picture with Telegram's own spoiler (blur
  and dust) plus "Tap to see the picture", and `ChatController`'s `requestSelectMessagePollOptions` refuses votes until
  the tap and logs every vote. Retract Vote takes another path (`requestUnvoteInMessage` in
  `ChatControllerLoadDisplayNode`), which logs the retracted vote.
- Reveal state on both apps is keyed by chat, poll group and question, not by message ID: a just-posted poll keeps a
  temporary ID until the server confirms it.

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
