import Foundation
import XCTest
import TelegramCore

final class BroadcastScheduleTests: XCTestCase {
    private let now: TimeInterval = 1_800_000_000

    func testUsesFirstSlotAndSpacesRemainingChannelsInMinutes() {
        let start = Int32(now) + 60
        XCTAssertEqual(
            BroadcastSchedule.timestamps(peerCount: 5, startTime: start, intervalMinutes: 2, now: now),
            [start, start + 120, start + 240, start + 360, start + 480]
        )
    }

    func testRejectsEmptySelectionAndNonPositiveIntervals() {
        let start = Int32(now) + 60
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 0, startTime: start, intervalMinutes: 1, now: now))
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 1, startTime: start, intervalMinutes: 0, now: now))
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 1, startTime: start, intervalMinutes: -1, now: now))
    }

    func testRejectsImmediateSendWindowAndNonFiniteClock() {
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 1, startTime: Int32(now) + 10, intervalMinutes: 1, now: now))
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 1, startTime: Int32(now) - 60, intervalMinutes: 1, now: now))
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 1, startTime: Int32(now) + 60, intervalMinutes: 1, now: .nan))
    }

    func testValidatesTheEntireScheduleAndHandlesIntegerOverflow() {
        let start = Int32(now) + 60
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 2, startTime: start, intervalMinutes: 365 * 24 * 60, now: now))
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: 2, startTime: start, intervalMinutes: .max, now: now))
        XCTAssertNil(BroadcastSchedule.timestamps(peerCount: .max, startTime: start, intervalMinutes: 1, now: now))
        XCTAssertEqual(BroadcastSchedule.timestamps(peerCount: 1, startTime: start, intervalMinutes: .max, now: now), [start])
    }

    func testRejectsReservedTimestampEvenWhenWithinScheduleWindow() {
        let nearProtocolLimit = TimeInterval(Int32.max) - 600
        XCTAssertNil(BroadcastSchedule.timestamps(
            peerCount: 1,
            startTime: .max - 1,
            intervalMinutes: 1,
            now: nearProtocolLimit
        ))
    }
}
