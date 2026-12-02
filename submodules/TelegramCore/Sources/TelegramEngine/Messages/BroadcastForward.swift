import Foundation
import Postbox
import SwiftSignalKit
internal import TelegramApi

private let broadcastFloodWaits = Atomic<[AccountRecordId: TimeInterval]>(value: [:])

public func canScheduleBroadcastForward(to peer: EnginePeer) -> Bool {
    guard case let .channel(channel) = peer, case .broadcast = channel.info else {
        return false
    }
    return channel.participationStatus == .member && channel.accessHash != nil && channel.hasPermission(.sendSomething)
}

public enum BroadcastForwardFailure {
    case sourceUnavailable
    case noPermission
    case dateExpired
    case offline
    case scheduleFull
    case floodWait(untilUptime: TimeInterval)
    case rpc(String)
}

public enum BroadcastForwardResult {
    case scheduled
    case unconfirmed(scheduled: Int, expected: Int)
    case failed(BroadcastForwardFailure)
}

public struct BroadcastForwardDestination {
    public let peerId: EnginePeer.Id
    public let time: Int32
    fileprivate let randomIds: [Int64]

    public init(peerId: EnginePeer.Id, time: Int32, messageCount: Int) {
        self.peerId = peerId
        self.time = time
        self.randomIds = (0 ..< messageCount).map { _ in
            Int64.random(in: 1 ... Int64.max)
        }
    }
}

private struct BroadcastForwardRequest {
    let sourcePeer: Api.InputPeer
    let ids: [Int32]
    let destination: Api.InputPeer
    let flags: Int32
    let videoTimestamp: Int32?
}

private enum BroadcastForwardPreparation {
    case ready(BroadcastForwardRequest)
    case failed(BroadcastForwardFailure)
}

private func broadcastForwardRequest(
    transaction: Transaction,
    accountPeerId: EnginePeer.Id,
    destination: BroadcastForwardDestination,
    messages: [EnqueueMessage],
    silentPosting: Bool
) -> BroadcastForwardPreparation {
    guard let peer = transaction.getPeer(destination.peerId) as? TelegramChannel,
          canScheduleBroadcastForward(to: .channel(peer)),
          let inputPeer = apiInputPeer(peer) else {
        return .failed(.noPermission)
    }

    var sourceIds: [EngineMessage.Id] = []
    var containsWidget = false
    var isGrouped = false
    var forwardOptions: ForwardOptionsMessageAttribute?
    var videoTimestamp: Int32?
    for entry in messages {
        guard case let .forward(source, _, _, attributes, _) = entry,
              let message = transaction.getMessage(source),
              !message.isCopyProtected(),
              let sourceId = forwardSourceId(transaction: transaction, sourceMessage: message),
              sourceId.namespace == Namespaces.Message.Cloud else {
            return .failed(.sourceUnavailable)
        }
        sourceIds.append(sourceId)
        containsWidget = containsWidget || message.media.contains(where: { $0 is TelegramMediaWidget })
        isGrouped = isGrouped || message.groupingKey != nil
        forwardOptions = forwardOptions ?? attributes.compactMap { $0 as? ForwardOptionsMessageAttribute }.first
        videoTimestamp = videoTimestamp ?? attributes.compactMap { ($0 as? ForwardVideoTimestampAttribute)?.timestamp }.first
    }

    guard let sourcePeerId = sourceIds.first?.peerId,
          sourceIds.allSatisfy({ $0.peerId == sourcePeerId }),
          Set(sourceIds).count == sourceIds.count,
          let source = transaction.getPeer(sourcePeerId),
          let sourcePeer = apiInputPeerOrSelf(source, accountPeerId: accountPeerId),
          sourceIds.count == destination.randomIds.count else {
        return .failed(.sourceUnavailable)
    }

    var flags: Int32 = 1 << 10 // schedule_date
    if silentPosting {
        flags |= 1 << 5
    }
    if isGrouped {
        flags |= 1 << 8
    }
    if forwardOptions?.hideNames == true && !containsWidget {
        flags |= 1 << 11
    }
    if forwardOptions?.hideCaptions == true {
        flags |= 1 << 12
    }
    if videoTimestamp != nil {
        flags |= 1 << 20
    }
    return .ready(BroadcastForwardRequest(
        sourcePeer: sourcePeer,
        ids: sourceIds.map(\.id),
        destination: inputPeer,
        flags: flags,
        videoTimestamp: videoTimestamp
    ))
}

public func scheduleBroadcastForward(
    account: Account,
    destination: BroadcastForwardDestination,
    messages: [EnqueueMessage],
    silentPosting: Bool
) -> Signal<BroadcastForwardResult, NoError> {
    if account.immediateNetworkType == .none {
        return .single(.failed(.offline))
    }
    return account.postbox.transaction { transaction in
        return broadcastForwardRequest(transaction: transaction, accountPeerId: account.peerId, destination: destination, messages: messages, silentPosting: silentPosting)
    }
    |> mapToSignal { preparation -> Signal<BroadcastForwardResult, NoError> in
        let request: BroadcastForwardRequest
        switch preparation {
        case let .ready(value):
            request = value
        case let .failed(failure):
            return .single(.failed(failure))
        }

        if let untilUptime = broadcastFloodWaits.with({ $0[account.id] }),
           untilUptime > ProcessInfo.processInfo.systemUptime {
            return .single(.failed(.floodWait(untilUptime: untilUptime)))
        }

        let now = max(account.network.globalTime, Date().timeIntervalSince1970)
        let leadTime = TimeInterval(destination.time) - now
        guard leadTime >= BroadcastSchedule.minimumLeadTime else {
            return .single(.failed(.dateExpired))
        }
        let confirmationTimeout = min(12, leadTime - BroadcastSchedule.cancellationLeadTime)
        let unconfirmed = BroadcastForwardResult.unconfirmed(scheduled: 0, expected: request.ids.count)
        // Bound the request lifetime so an offline retry cannot turn into a live post.
        // A timed-out request may have reached Telegram and must not be submitted with fresh random IDs.
        return account.network.request(Api.functions.messages.forwardMessages(
            flags: request.flags,
            fromPeer: request.sourcePeer,
            id: request.ids,
            randomId: destination.randomIds,
            toPeer: request.destination,
            topMsgId: nil,
            replyTo: nil,
            scheduleDate: destination.time,
            scheduleRepeatPeriod: nil,
            sendAs: nil,
            quickReplyShortcut: nil,
            effect: nil,
            videoTimestamp: request.videoTimestamp,
            allowPaidStars: nil,
            suggestedPost: nil
        ), automaticFloodWait: false, failOnServerErrors: true)
        |> map { updates -> BroadcastForwardResult in
            account.stateManager.addUpdates(updates)
            let messageIdsByRandomId = updates.updatedRawMessageIds
            let expectedIds = Set(destination.randomIds.compactMap { messageIdsByRandomId[$0] })
            let scheduledIds = Set(updates.allUpdates.compactMap { update -> Int32? in
                guard case let .updateNewScheduledMessage(data) = update,
                      let messageId = data.message.id(namespace: Namespaces.Message.ScheduledCloud),
                      messageId.peerId == destination.peerId,
                      data.message.timestamp == destination.time else {
                    return nil
                }
                return messageId.id
            })
            let count = scheduledIds.intersection(expectedIds).count
            if count == request.ids.count {
                return .scheduled
            }
            return .unconfirmed(scheduled: min(count, request.ids.count), expected: request.ids.count)
        }
        |> `catch` { error -> Signal<BroadcastForwardResult, NoError> in
            guard let code = error.errorDescription else {
                return .single(unconfirmed)
            }
            for prefix in ["FLOOD_WAIT_", "FLOOD_PREMIUM_WAIT_", "SLOWMODE_WAIT_"] where code.hasPrefix(prefix) {
                if let seconds = Int32(code.dropFirst(prefix.count)), seconds > 0 {
                    let uptime = ProcessInfo.processInfo.systemUptime
                    let untilUptime = uptime + TimeInterval(seconds)
                    let waits = broadcastFloodWaits.modify { previous in
                        var updated = previous.filter { $0.value > uptime }
                        updated[account.id] = max(untilUptime, updated[account.id] ?? 0)
                        return updated
                    }
                    return .single(.failed(.floodWait(untilUptime: waits[account.id] ?? untilUptime)))
                }
            }
            switch code {
            case "CHAT_ADMIN_REQUIRED", "CHAT_WRITE_FORBIDDEN", "USER_BANNED_IN_CHANNEL", "CHANNEL_PRIVATE":
                return .single(.failed(.noPermission))
            case "CHAT_FORWARDS_RESTRICTED", "MESSAGE_ID_INVALID", "MSG_ID_INVALID":
                return .single(.failed(.sourceUnavailable))
            case "SCHEDULE_TOO_MUCH":
                return .single(.failed(.scheduleFull))
            case "RANDOM_ID_DUPLICATE":
                return .single(unconfirmed)
            default:
                if error.errorCode >= 500 || error.errorCode < 400 || error.errorCode >= 420 {
                    return .single(unconfirmed)
                }
                return .single(.failed(.rpc(code)))
            }
        }
        |> timeout(confirmationTimeout, queue: Queue.concurrentDefaultQueue(), alternate: .single(unconfirmed))
    }
}
