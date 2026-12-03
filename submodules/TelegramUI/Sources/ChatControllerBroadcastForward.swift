import Foundation
import AccountContext
import Display
import LocalizedPeerData
import OverlayStatusController
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

private struct BroadcastBatchState {
    var results: [BroadcastForwardResult?]
    var waitUntilUptime: TimeInterval = 0

    func canRetry(index: Int, time: Int32, now: TimeInterval) -> Bool {
        guard TimeInterval(time) >= now + BroadcastSchedule.minimumLeadTime,
              case let .failed(failure)? = self.results[index] else {
            return false
        }
        switch failure {
        case .offline, .noPermission, .scheduleFull, .floodWait, .rpc:
            return true
        case .sourceUnavailable, .dateExpired:
            return false
        }
    }
}

extension ChatControllerImpl {
    func commitBroadcastSchedule(
        peerIds: [EnginePeer.Id],
        messages: [EnqueueMessage],
        startTime: Int32,
        intervalMinutes: Int64,
        silentPosting: Bool,
        from controller: ViewController
    ) -> (() -> Void)? {
        guard let selector = controller as? PeerSelectionController else {
            return nil
        }
        if selector.inProgress {
            return nil
        }
        var seen = Set<EnginePeer.Id>()
        let uniquePeerIds = peerIds.filter { seen.insert($0).inserted }
        let now = max(self.context.account.network.globalTime, Date().timeIntervalSince1970)
        guard !messages.isEmpty,
              let dates = BroadcastSchedule.timestamps(peerCount: uniquePeerIds.count, startTime: startTime, intervalMinutes: intervalMinutes, now: now) else {
            return nil
        }

        let destinations = zip(uniquePeerIds.shuffled(), dates).map { peerId, time in
            BroadcastForwardDestination(peerId: peerId, time: time, messageCount: messages.count)
        }
        selector.inProgress = true
        return { [weak self, weak selector] in
            guard let self, let selector else {
                return
            }
            if let navigationController = selector.navigationController as? NavigationController {
                let controllers = navigationController.viewControllers.filter { $0 !== selector }
                navigationController.setViewControllers(controllers, animated: true, completion: {
                    self.runBroadcastSchedule(
                        destinations: destinations,
                        messages: messages,
                        silentPosting: silentPosting,
                        state: BroadcastBatchState(results: Array(repeating: nil, count: destinations.count)),
                        indices: Array(destinations.indices)
                    )
                })
            } else {
                selector.inProgress = false
            }
        }
    }

    private func runBroadcastSchedule(
        destinations: [BroadcastForwardDestination],
        messages: [EnqueueMessage],
        silentPosting: Bool,
        state: BroadcastBatchState,
        indices: [Int]
    ) {
        let context = self.context
        if state.waitUntilUptime > ProcessInfo.processInfo.systemUptime {
            self.presentBroadcastResults(destinations: destinations, messages: messages, silentPosting: silentPosting, state: state)
            return
        }

        let progress = OverlayStatusController(theme: self.presentationData.theme, type: .loading(cancelled: nil))
        context.sharedContext.presentGlobalController(progress, nil)
        let signal = indices.reduce(Signal<BroadcastBatchState, NoError>.single(state)) { previous, index in
            return previous
            |> mapToSignal { state -> Signal<BroadcastBatchState, NoError> in
                if state.waitUntilUptime > ProcessInfo.processInfo.systemUptime {
                    var updated = state
                    updated.results[index] = .failed(.floodWait(untilUptime: state.waitUntilUptime))
                    return .single(updated)
                }
                return scheduleBroadcastForward(
                    account: context.account,
                    destination: destinations[index],
                    messages: messages,
                    silentPosting: silentPosting
                )
                |> map { result in
                    var updated = state
                    updated.results[index] = result
                    if case let .failed(.floodWait(until)) = result {
                        updated.waitUntilUptime = until
                    }
                    return updated
                }
            }
        }

        let _ = (signal |> deliverOnMainQueue).startStandalone(next: { [weak self] state in
            progress.dismiss()
            self?.presentBroadcastResults(destinations: destinations, messages: messages, silentPosting: silentPosting, state: state)
        })
    }

    private func presentBroadcastResults(
        destinations: [BroadcastForwardDestination],
        messages: [EnqueueMessage],
        silentPosting: Bool,
        state: BroadcastBatchState
    ) {
        let peerIds = destinations.map(\.peerId)
        let _ = (self.context.engine.data.get(EngineDataMap(
            peerIds.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))
        ))
        |> deliverOnMainQueue).startStandalone(next: { [weak self] peers in
            guard let self else {
                return
            }
            let strings = self.presentationData.strings
            var scheduled = 0
            var failures: [String] = []
            let now = Date().timeIntervalSince1970
            let uptime = ProcessInfo.processInfo.systemUptime
            for (index, destination) in destinations.enumerated() {
                let reason: String
                switch state.results[index] {
                case .scheduled?:
                    scheduled += 1
                    continue
                case let .unconfirmed(confirmed, expected)? where confirmed > 0:
                    reason = strings.TelePost_BroadcastPartial(confirmed, expected)
                case .unconfirmed?, nil:
                    reason = strings.TelePost_BroadcastUnconfirmed
                case let .failed(failure)?:
                    switch failure {
                    case .noPermission:
                        reason = strings.TelePost_BroadcastNoPermission
                    case .sourceUnavailable:
                        reason = strings.TelePost_BroadcastSourceUnavailable
                    case .dateExpired:
                        reason = strings.TelePost_BroadcastDateExpired
                    case .offline:
                        reason = strings.TelePost_BroadcastOffline
                    case .scheduleFull:
                        reason = strings.Conversation_SendMessageErrorTooMuchScheduled
                    case let .floodWait(untilUptime):
                        let remaining = Int((untilUptime - uptime).rounded(.up))
                        reason = remaining > 0 ? strings.TelePost_BroadcastFloodWait(remaining) : strings.Login_CodeFloodError
                    case let .rpc(code):
                        reason = "\(strings.Login_UnknownError) (\(code))"
                    }
                }
                let name = (peers[destination.peerId] ?? nil)?.displayTitle(strings: strings, displayOrder: self.presentationData.nameDisplayOrder)
                failures.append("\(name ?? String(describing: destination.peerId))\n\(reason)")
            }

            let summary = strings.TelePost_BroadcastResultSummary(scheduled, destinations.count)
            let earliestRetryTime = max(self.context.account.network.globalTime, now) + max(0, state.waitUntilUptime - uptime)
            let canRetry = destinations.indices.contains { index in
                return state.canRetry(index: index, time: destinations[index].time, now: earliestRetryTime)
            }
            var didRetry = false
            let retry: (() -> Void)? = canRetry ? { [weak self] in
                guard let self, !didRetry else {
                    return
                }
                didRetry = true
                let now = max(self.context.account.network.globalTime, Date().timeIntervalSince1970)
                let indices = destinations.indices.filter { index in
                    return state.canRetry(index: index, time: destinations[index].time, now: now)
                }
                if !indices.isEmpty {
                    self.runBroadcastSchedule(destinations: destinations, messages: messages, silentPosting: silentPosting, state: state, indices: indices)
                } else {
                    self.presentBroadcastResults(destinations: destinations, messages: messages, silentPosting: silentPosting, state: state)
                }
            } : nil
            self.presentBroadcastResultsPage(summary: summary, failures: failures[...], retry: retry)
        })
    }

    private func presentBroadcastResultsPage(summary: String, failures: ArraySlice<String>, retry: (() -> Void)?) {
        let strings = self.presentationData.strings
        let page = failures.prefix(4)
        let remainder = failures.dropFirst(page.count)
        let text = ([summary] + page).joined(separator: "\n\n")
        var actions: [TextAlertAction] = []
        if !remainder.isEmpty {
            actions.append(TextAlertAction(type: .defaultAction, title: strings.Common_Next, action: { [weak self] in
                self?.presentBroadcastResultsPage(summary: summary, failures: remainder, retry: retry)
            }))
        } else {
            if let retry {
                actions.append(TextAlertAction(type: .genericAction, title: strings.TelePost_BroadcastRetry, action: retry))
            }
            actions.append(TextAlertAction(type: .defaultAction, title: strings.Common_OK, action: {}))
        }
        self.context.sharedContext.presentGlobalController(textAlertController(
            context: self.context,
            title: strings.TelePost_Broadcast,
            text: text,
            actions: actions,
            dismissOnOutsideTap: false
        ), nil)
    }
}
