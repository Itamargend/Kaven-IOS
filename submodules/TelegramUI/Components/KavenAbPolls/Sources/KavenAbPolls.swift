import Foundation
import SwiftSignalKit
import TelegramCore

/// Kaven A/B polls on the reader's side (see KAVEN.md): which version of a poll this account sees, the vote lock (a
/// version's picture stays blurred until tapped; its video has to be played to the end), and the event log. Same
/// rules as Android's `KavenAbPolls.java`.
public enum KavenAbPolls {
    public static func poll(of message: EngineRawMessage) -> TelegramMediaPoll? {
        return message.media.first(where: { $0 is TelegramMediaPoll }) as? TelegramMediaPoll
    }

    /// The tag of a poll with versions, or nil for an ordinary poll.
    public static func tag(of poll: TelegramMediaPoll) -> KavenAbTag? {
        for option in poll.options {
            if let tag = KavenAbTag.decode(option.opaqueIdentifier) {
                return tag
            }
        }
        return nil
    }

    public static func tag(of message: EngineRawMessage) -> KavenAbTag? {
        return self.poll(of: message).flatMap { self.tag(of: $0) }
    }

    public static func userId(_ accountPeerId: EnginePeer.Id) -> Int64 {
        return accountPeerId.id._internalGetInt64Value()
    }

    private static let cacheLock = NSLock()
    private static var knownQuestionCounts: [String: Int] = [:]

    /// Scans a batch of chat messages before hiding so we know how many questions each poll group has
    /// ("Question 1 of 3") and which questions this account has already answered or seen closed.
    public static func observeHistory(_ messages: [EngineRawMessage], accountPeerId: EnginePeer.Id) {
        for message in messages {
            self.observeMessage(message, accountPeerId: accountPeerId)
        }
    }

    public static func observeMessage(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) {
        guard let poll = self.poll(of: message), let tag = self.tag(of: poll) else {
            return
        }
        let countKey = self.questionCountKey(peerId: message.id.peerId, groupId: tag.groupId, accountPeerId: accountPeerId)
        let candidateCount = tag.questionIndex + 1
        self.cacheLock.lock()
        let prev = self.knownQuestionCounts[countKey]
        let stored = prev ?? max(1, UserDefaults.standard.integer(forKey: countKey))
        if candidateCount > stored {
            self.knownQuestionCounts[countKey] = candidateCount
            UserDefaults.standard.set(candidateCount, forKey: countKey)
        } else if prev == nil {
            self.knownQuestionCounts[countKey] = stored
        }
        self.cacheLock.unlock()

        let isVoted = poll.results.voters?.contains(where: { $0.selected }) ?? false
        if !self.isWrongVersion(message, accountPeerId: accountPeerId) && (isVoted || poll.isClosed) {
            self.markAnsweredQuiet(peerId: message.id.peerId, groupId: tag.groupId, questionIndex: tag.questionIndex, accountPeerId: accountPeerId)
        }
    }

    public static func questionCount(peerId: EnginePeer.Id, groupId: String, accountPeerId: EnginePeer.Id, minCount: Int = 1) -> Int {
        let countKey = self.questionCountKey(peerId: peerId, groupId: groupId, accountPeerId: accountPeerId)
        self.cacheLock.lock()
        defer { self.cacheLock.unlock() }
        if let cached = self.knownQuestionCounts[countKey] {
            return max(cached, minCount)
        }
        let stored = max(minCount, UserDefaults.standard.integer(forKey: countKey))
        self.knownQuestionCounts[countKey] = stored
        return stored
    }

    /// True when this message is a version of a poll that this account doesn't see.
    public static func isWrongVersion(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        guard let tag = self.tag(of: message) else {
            return false
        }
        if message.flags.contains(.Failed) {
            return false
        }
        return tag.version(forUserId: self.userId(accountPeerId)) != tag.version
    }

    /// True when this is a follow-up question waiting for the reader to answer the question before it.
    public static func isWaitingPreviousQuestion(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        guard let poll = self.poll(of: message), let tag = self.tag(of: poll) else {
            return false
        }
        if message.flags.contains(.Failed) || tag.questionIndex <= 0 {
            return false
        }
        if poll.isClosed || (poll.results.voters?.contains(where: { $0.selected }) ?? false) {
            return false
        }
        return !self.isAnswered(peerId: message.id.peerId, groupId: tag.groupId, questionIndex: tag.questionIndex - 1, accountPeerId: accountPeerId)
    }

    /// True when this message should stay hidden from this account: either another version of the poll, or a follow-up
    /// question waiting for the previous question to be answered. A version that failed to send stays visible.
    public static func isHiddenVersion(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        return self.isWrongVersion(message, accountPeerId: accountPeerId) || self.isWaitingPreviousQuestion(message, accountPeerId: accountPeerId)
    }

    /// True only for channel owners/admins (or poll creator) on a sent versioned poll. Readers never see results.
    public static func canCompareResults(_ message: EngineRawMessage) -> Bool {
        guard let poll = self.poll(of: message), self.tag(of: poll) != nil else {
            return false
        }
        if message.forwardInfo != nil || message.id.namespace != Namespaces.Message.Cloud || message.flags.contains(.Unsent) || message.flags.contains(.Failed) {
            return false
        }
        if poll.isCreator {
            return true
        }
        if let channel = message.peers[message.id.peerId] as? TelegramChannel {
            if channel.flags.contains(.isCreator) || (channel.adminRights?.rights.contains(.canPostMessages) == true) {
                return true
            }
        }
        return false
    }

    private static func answeredKey(peerId: EnginePeer.Id, groupId: String, questionIndex: Int, accountPeerId: EnginePeer.Id) -> String {
        return "kaven_ab_polls.\(accountPeerId.toInt64()).answered.\(peerId.toInt64()).\(groupId).\(questionIndex)"
    }

    private static func questionCountKey(peerId: EnginePeer.Id, groupId: String, accountPeerId: EnginePeer.Id) -> String {
        return "kaven_ab_polls.\(accountPeerId.toInt64()).qcount.\(peerId.toInt64()).\(groupId)"
    }

    public static func isAnswered(peerId: EnginePeer.Id, groupId: String, questionIndex: Int, accountPeerId: EnginePeer.Id) -> Bool {
        return UserDefaults.standard.object(forKey: self.answeredKey(peerId: peerId, groupId: groupId, questionIndex: questionIndex, accountPeerId: accountPeerId)) != nil
    }

    private static func markAnsweredQuiet(peerId: EnginePeer.Id, groupId: String, questionIndex: Int, accountPeerId: EnginePeer.Id) {
        let key = self.answeredKey(peerId: peerId, groupId: groupId, questionIndex: questionIndex, accountPeerId: accountPeerId)
        if UserDefaults.standard.object(forKey: key) == nil {
            UserDefaults.standard.set(NSNumber(value: self.nowMilliseconds()), forKey: key)
        }
    }

    public static func markAnswered(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) {
        guard let tag = self.tag(of: message) else {
            return
        }
        self.markAnsweredQuiet(peerId: message.id.peerId, groupId: tag.groupId, questionIndex: tag.questionIndex, accountPeerId: accountPeerId)
        let messageId = message.id
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: self.didChangeNotification, object: nil, userInfo: ["messageId": messageId, "reveal": true])
        }
    }

    // MARK: Deleting every version

    /// Deletes the messages, and for a poll with versions every other version too (KAVEN.md): otherwise the others
    /// stay in the chat for the readers assigned to them. The others are deleted the same way (for everyone or here).
    public static func deleteMessages(engine: TelegramEngine, messageIds: [EngineMessage.Id], type: InteractiveMessagesDeletionType, deleteAllInGroup: Bool = false) {
        let _ = (self.withOtherVersions(engine: engine, messageIds: messageIds)
        |> mapToSignal { messageIds -> Signal<Void, NoError> in
            return engine.messages.deleteMessagesInteractively(messageIds: messageIds, type: type, deleteAllInGroup: deleteAllInGroup)
        }).startStandalone()
    }

    /// The messages plus every other version and question of any poll with versions among them: same chat and poll group.
    /// Up to 10 questions × 3 versions = 30 messages are sent together, so search ±50 IDs around each deleted message.
    public static func withOtherVersions(engine: TelegramEngine, messageIds: [EngineMessage.Id]) -> Signal<[EngineMessage.Id], NoError> {
        return engine.data.get(EngineDataMap(messageIds.map(TelegramEngine.EngineData.Item.Messages.Message.init(id:))))
        |> mapToSignal { originals -> Signal<[EngineMessage.Id], NoError> in
            var polls: [(peerId: EnginePeer.Id, groupId: String)] = []
            var candidates: [EngineMessage.Id] = []
            for id in messageIds {
                guard let message = originals[id] ?? nil, let tag = self.tag(of: message._asMessage()) else {
                    continue
                }
                polls.append((id.peerId, tag.groupId))
                for delta: Int32 in -50 ... 50 where delta != 0 {
                    let candidate = EngineMessage.Id(peerId: id.peerId, namespace: id.namespace, id: id.id &+ delta)
                    if !messageIds.contains(candidate) && !candidates.contains(candidate) {
                        candidates.append(candidate)
                    }
                }
            }
            if candidates.isEmpty {
                return .single(messageIds)
            }
            return engine.data.get(EngineDataMap(candidates.map(TelegramEngine.EngineData.Item.Messages.Message.init(id:))))
            |> map { found -> [EngineMessage.Id] in
                var result = messageIds
                for candidate in candidates {
                    guard let message = found[candidate] ?? nil, let tag = self.tag(of: message._asMessage()) else {
                        continue
                    }
                    if polls.contains(where: { $0.peerId == candidate.peerId && $0.groupId == tag.groupId }) {
                        result.append(candidate)
                    }
                }
                return result
            }
        }
    }

    /// A version's picture or video sits on the question (an answer with media can't carry a tag).
    public static func hasPicture(_ poll: TelegramMediaPoll) -> Bool {
        return poll.attachedMedia is TelegramMediaImage
    }

    public static func hasVideo(_ poll: TelegramMediaPoll) -> Bool {
        if let file = poll.attachedMedia as? TelegramMediaFile, file.isVideo {
            return true
        }
        return false
    }

    /// What still stands between this account and the vote.
    public enum LockReason {
        case none
        /// The version's picture hasn't been tapped yet.
        case picture
        /// The version's video hasn't been played to the end yet.
        case video
    }

    /// The lock on a poll with versions. A poll already voted on, or closed, is never locked.
    public static func lockReason(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> LockReason {
        guard let poll = self.poll(of: message), self.tag(of: poll) != nil else {
            return .none
        }
        if poll.isClosed {
            return .none
        }
        if let voters = poll.results.voters, voters.contains(where: { $0.selected }) {
            return .none
        }
        if self.hasPicture(poll) {
            return self.isRevealed(message, accountPeerId: accountPeerId) ? .none : .picture
        }
        if self.hasVideo(poll) {
            return self.isWatched(message, accountPeerId: accountPeerId) ? .none : .video
        }
        return .none
    }

    /// True while this account can't vote yet.
    public static func isVoteLocked(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        return self.lockReason(message, accountPeerId: accountPeerId) != .none
    }

    // MARK: Reveal state, per account

    /// Keyed by the poll's group and question, not the message ID: a poll that was just posted has a temporary local
    /// ID until the server confirms it, and a tap made in that moment must still count afterwards.
    private static func revealKey(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> String {
        let prefix = "kaven_ab_polls.\(accountPeerId.toInt64()).revealed.\(message.id.peerId.toInt64())"
        if let tag = self.tag(of: message) {
            return "\(prefix).\(tag.groupId).\(tag.questionIndex)"
        }
        return "\(prefix).\(message.id.namespace).\(message.id.id)"
    }

    private static func watchedKey(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> String {
        return self.revealKey(message, accountPeerId: accountPeerId).replacingOccurrences(of: ".revealed.", with: ".watched.")
    }

    public static func isWatched(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        return UserDefaults.standard.object(forKey: self.watchedKey(message, accountPeerId: accountPeerId)) != nil
    }

    /// Posted on the main queue after a version's video was played to the end, with the message ID as `messageId`,
    /// so an open chat can unlock the poll.
    public static let didChangeNotification = Notification.Name("KavenAbPollsDidChange")

    /// Remembers that the version's video was played to the end, logs it, and tells open chats.
    public static func markWatched(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) {
        if self.isWatched(message, accountPeerId: accountPeerId) {
            return
        }
        let now = self.nowMilliseconds()
        UserDefaults.standard.set(NSNumber(value: now), forKey: self.watchedKey(message, accountPeerId: accountPeerId))
        self.logEvent(type: "watched", message: message, accountPeerId: accountPeerId, tag: self.tag(of: message), answerIndex: nil, at: now)
        let messageId = message.id
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: self.didChangeNotification, object: nil, userInfo: ["messageId": messageId])
        }
    }

    public static func isRevealed(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        return UserDefaults.standard.object(forKey: self.revealKey(message, accountPeerId: accountPeerId)) != nil
    }

    /// Remembers the tap on a version's picture and logs it.
    public static func markRevealed(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) {
        if self.isRevealed(message, accountPeerId: accountPeerId) {
            return
        }
        let now = self.nowMilliseconds()
        UserDefaults.standard.set(NSNumber(value: now), forKey: self.revealKey(message, accountPeerId: accountPeerId))
        self.logEvent(type: "reveal", message: message, accountPeerId: accountPeerId, tag: self.tag(of: message), answerIndex: nil, at: now)
    }

    // MARK: Event log

    /// One JSON line per reveal, vote or retracted vote, with the same fields as Android's log.
    public static var eventsFileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("kaven_ab_events.jsonl")
    }

    private static let logQueue = DispatchQueue(label: "org.kaven.abpolls.log")

    /// Logs a vote (or, with no answers, a retracted vote) on a poll with versions.
    public static func logVote(_ message: EngineRawMessage, opaqueIdentifiers: [Data], accountPeerId: EnginePeer.Id) {
        guard let tag = self.tag(of: message) else {
            return
        }
        let now = self.nowMilliseconds()
        if opaqueIdentifiers.isEmpty {
            self.logEvent(type: "unvote", message: message, accountPeerId: accountPeerId, tag: tag, answerIndex: nil, at: now)
            return
        }
        for identifier in opaqueIdentifiers {
            let answerTag = KavenAbTag.decode(identifier)
            self.logEvent(type: "vote", message: message, accountPeerId: accountPeerId, tag: tag, answerIndex: answerTag?.answerIndex, at: now)
        }
        self.markAnswered(message, accountPeerId: accountPeerId)
    }

    /// Android's dialog ID for a chat: the user ID, or minus the group or channel ID.
    private static func dialogId(_ peerId: EnginePeer.Id) -> Int64 {
        let value = peerId.id._internalGetInt64Value()
        if peerId.namespace == Namespaces.Peer.CloudChannel || peerId.namespace == Namespaces.Peer.CloudGroup {
            return -value
        }
        return value
    }

    private static func nowMilliseconds() -> Int64 {
        return Int64(Date().timeIntervalSince1970 * 1000.0)
    }

    private static func logEvent(type: String, message: EngineRawMessage, accountPeerId: EnginePeer.Id, tag: KavenAbTag?, answerIndex: Int?, at: Int64) {
        var event: [String: Any] = [
            "type": type,
            "at": NSNumber(value: at),
            "user": NSNumber(value: self.userId(accountPeerId)),
            "dialog": NSNumber(value: self.dialogId(message.id.peerId)),
            "message": NSNumber(value: message.id.id)
        ]
        if let tag {
            event["group"] = tag.groupId
            event["question"] = tag.questionIndex
            event["version"] = String(tag.version)
        }
        if let answerIndex {
            event["answer"] = answerIndex
        }
        guard let data = try? JSONSerialization.data(withJSONObject: event, options: [.sortedKeys]) else {
            return
        }
        let url = self.eventsFileURL
        self.logQueue.async {
            var line = data
            line.append(0x0A)
            if let handle = try? FileHandle(forWritingTo: url) {
                defer {
                    try? handle.close()
                }
                let _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: line)
            } else {
                try? line.write(to: url)
            }
        }
    }
}

/// Decides when a looping clip has been played to the end. Players loop clips of up to 30 seconds instead of ending
/// them, so the end counts as reached when the position comes within a quarter second of the end, or jumps back to
/// the start from the clip's last fifth. Same rule as Android's `KavenAbPolls.onVideoProgress`.
public final class KavenAbVideoWatcher {
    private var lastPosition: Double?

    public init() {
    }

    /// Feed the player's position and the clip's duration, in seconds; true once the end has been reached.
    public func update(position: Double, duration: Double) -> Bool {
        guard duration > 0.0, position >= 0.0 else {
            return false
        }
        let last = self.lastPosition
        self.lastPosition = position
        if position >= duration - 0.25 {
            return true
        }
        if let last, last >= duration * 0.8, position < last - 0.5 {
            return true
        }
        return false
    }
}

/// The feature's words. English only for now: the prototype adds no keys to Telegram's localization files.
public enum KavenAbStrings {
    public static let pollWithVersions = "Poll with versions"
    public static let versions = "Versions"
    public static let versionsInfo = "Each reader sees one version. Compare the results later."
    public static let versionsHeader = "VERSIONS"
    public static let versionsFooter = "Version A is the question above. A version left without words uses version A's question."
    public static let versionBPlaceholder = "Version B: new wording, picture or video"
    public static let neutralPlaceholder = "Neutral version (optional)"
    public static let versionBNeeded = "Give version B its own wording, picture or video."
    public static let versionsNoAnswerMedia = "In a poll with versions, only the questions can have a picture or video. Remove it from the answer, or turn off Versions."
    public static let versionsTooManyAnswers = "A poll with versions can have up to 12 answers."
    public static let revealHint = "Tap to see the picture"
    public static let revealFirst = "Tap the picture first, then vote."
    public static let watchHint = "Watch to the end to vote"
    public static let watchFirst = "Watch the video to the end, then vote."
    public static let modeWording = "Wording"
    public static let modePicture = "Picture"
    public static let modeVideo = "Video"
    public static let versionBWordingPlaceholder = "Version B wording"
    public static let versionAPicture = "Version A picture"
    public static let versionBPicture = "Version B picture"
    public static let neutralPicture = "Neutral picture"
    public static let versionAVideo = "Version A video"
    public static let versionBVideo = "Version B video"
    public static let neutralVideo = "Neutral video"
    public static let pickPicture = "Tap to pick a picture"
    public static let pickPictureOptional = "Optional · Tap to pick a picture"
    public static let pickVideo = "Tap to pick a video"
    public static let pickVideoOptional = "Optional · Tap to pick a video"
    public static let pictureSelected = "Picture selected"
    public static let videoSelected = "Video selected"
    public static let uploading = "Uploading…"
    public static let versionsFooterWording = "Version A is the question above. Each reader sees one wording."
    public static let versionsFooterPicture = "All versions share the question above. Pictures stay blurred until tapped."
    public static let versionsFooterVideo = "All versions share the question above. Videos must play to the end to vote."
    public static let pickPictureError = "Pick a picture for a picture test."
    public static let pickVideoError = "Pick a video for a video test."
    public static let versionBWordingNeeded = "Write wording for version B."
    public static let picturesNeeded = "Pick a picture for both version A and version B."
    public static let videosNeeded = "Pick a video for both version A and version B."
    public static let wordingNoMedia = "In a wording test, remove the question's picture or video, or switch to Picture or Video."
    public static let anonymousTitle = "Anonymous voting"
    public static let anonymousInfo = "Channel polls don't show voters."
    public static let addQuestion = "Add question"
    public static let extraQuestionsInfo = "Readers answer one question at a time."
    public static let removeQuestion = "Remove"
    public static let followUpPlaceholder = "Ask a follow-up question"
    public static let compareVersions = "Compare versions"

    public static func questionHeader(_ number: Int) -> String {
        return "QUESTION \(number)"
    }

    public static func extraOptionPlaceholder(_ number: Int) -> String {
        return "Option \(number)"
    }

    public static func extraQuestionNeeded(_ number: Int) -> String {
        return "Fill in question \(number) and at least 2 answers, or remove it."
    }

    public static func questionOf(_ number: Int, total: Int) -> String {
        return "Question \(number) of \(total)"
    }

    public static func questionNum(_ number: Int) -> String {
        return "Question \(number)"
    }

    public static func posted(versionCount: Int, seenVersion: Character) -> String {
        if seenVersion == KavenAbTag.versionNeutral {
            return "Posted \(versionCount) versions. This account sees the neutral version."
        } else {
            return "Posted \(versionCount) versions. This account sees version \(seenVersion)."
        }
    }

    public static func postedMulti(questionCount: Int, versionCount: Int, seenVersion: Character) -> String {
        if seenVersion == KavenAbTag.versionNeutral {
            return "Posted \(questionCount) questions × \(versionCount) versions. This account sees the neutral version."
        } else {
            return "Posted \(questionCount) questions × \(versionCount) versions. This account sees version \(seenVersion)."
        }
    }
}
