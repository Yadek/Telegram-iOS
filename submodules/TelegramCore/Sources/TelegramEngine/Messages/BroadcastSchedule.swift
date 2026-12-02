import Foundation

public enum BroadcastSchedule {
    // Telegram sends immediately when schedule_date is less than ten seconds away.
    // Keep an extra margin for transport and for cancelling an unanswered request.
    public static let minimumLeadTime: TimeInterval = 30
    static let cancellationLeadTime: TimeInterval = 25

    public static func timestamps(peerCount: Int, startTime: Int32, intervalMinutes: Int64, now: TimeInterval) -> [Int32]? {
        let start = Int64(startTime)
        let latest = min(now + 365 * 24 * 60 * 60, TimeInterval(Int32.max - 2))
        guard peerCount > 0, intervalMinutes > 0, start > 0, now.isFinite,
              TimeInterval(start) >= now + minimumLeadTime,
              TimeInterval(start) <= latest else {
            return nil
        }

        // Divide the available window before multiplying so arbitrary positive input cannot overflow.
        let steps = Int64(peerCount - 1)
        if steps == 0 {
            return [startTime]
        }
        let availableMinutes = Int64(latest.rounded(.down) - TimeInterval(start)) / 60
        guard intervalMinutes <= availableMinutes / steps else {
            return nil
        }
        let interval = intervalMinutes * 60
        return (0 ..< peerCount).map { Int32(start + Int64($0) * interval) }
    }
}
