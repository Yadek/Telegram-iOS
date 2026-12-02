import Foundation
import Display
import TelegramCore
import ChatScheduleTimeController

extension ChatControllerImpl {
    func presentBroadcastSchedule(peerIds: [EnginePeer.Id], messages: [EnqueueMessage], from controller: ViewController) {
        guard let peerId = peerIds.first, controller.navigationController?.topViewController === controller else {
            return
        }
        let network = self.context.account.network
        let now = max(Date().timeIntervalSince1970, network.globalTime)
        let firstMinute = Int32((floor((now + 30.0) / 60.0) + 1.0) * 60.0)
        let picker = ChatScheduleTimeScreen(
            context: self.context,
            mode: .scheduledMessages(peerId: peerId, sendWhenOnlineAvailable: false),
            currentTime: firstMinute,
            minimalTime: Int32(now + 30.0),
            isDark: false,
            broadcast: .init(submitSchedule: { [weak self, weak controller] time, intervalMinutes, silentPosting in
                guard let self, let controller else {
                    return false
                }
                return self.commitBroadcastSchedule(peerIds: peerIds, messages: messages, startTime: time, intervalMinutes: intervalMinutes, silentPosting: silentPosting, from: controller)
            })
        )
        controller.push(picker)
    }
}
