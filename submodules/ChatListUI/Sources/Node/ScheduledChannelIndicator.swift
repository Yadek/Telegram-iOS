import Foundation
import Postbox
import SwiftSignalKit
import TelegramCore

final class ScheduledChannelIndicator {
    private struct Key: Hashable {
        let account: ObjectIdentifier
        let peerId: EnginePeer.Id
    }

    private final class Entry {
        weak var account: Account?
        let subscribers = CounterBag()
        let value = ValuePromise<Bool>(ignoreRepeated: true)
        var source: Disposable?
        var expiration: SwiftSignalKit.Timer?

        init(account: Account) {
            self.account = account
        }

        deinit {
            self.expiration?.invalidate()
            self.source?.dispose()
        }
    }

    private static let shared = ScheduledChannelIndicator()
    private let queue = Queue(name: "ScheduledChannelIndicator")
    private var entries: [Key: Entry] = [:]

    private init() {}

    static func signal(account: Account, peerId: EnginePeer.Id) -> Signal<Bool, NoError> {
        return Signal { [weak account] subscriber in
            guard let account else {
                subscriber.putCompletion()
                return EmptyDisposable
            }

            var disposable: Disposable = EmptyDisposable
            let pool = ScheduledChannelIndicator.shared
            pool.queue.sync {
                disposable = pool.observe(account: account, peerId: peerId, next: subscriber.putNext)
            }
            return disposable
        }
        |> deliverOnMainQueue
    }

    private func observe(account: Account, peerId: EnginePeer.Id, next: @escaping (Bool) -> Void) -> Disposable {
        let key = Key(account: ObjectIdentifier(account), peerId: peerId)
        let entry: Entry
        if let current = self.entries[key], current.account === account {
            entry = current
        } else {
            entry = Entry(account: account)
            self.entries[key] = entry
            entry.source = (account.viewTracker.scheduledMessagesViewForLocation(.peer(peerId: peerId, threadId: nil))
            |> map { view, _, _ in
                return view.entries.contains { $0.message.id.namespace == Namespaces.Message.ScheduledCloud }
            }
            |> deliverOn(self.queue)).start(next: { [weak entry] hasScheduledPosts in
                entry?.value.set(hasScheduledPosts)
            })
        }

        entry.expiration?.invalidate()
        entry.expiration = nil
        let subscriberId = entry.subscribers.add()
        let observation = entry.value.get().start(next: next)
        return ActionDisposable { [weak self, weak entry] in
            observation.dispose()
            guard let self, let entry else {
                return
            }
            self.queue.async { [self, entry] in
                entry.subscribers.remove(subscriberId)
                guard entry.subscribers.isEmpty, self.entries[key] === entry else {
                    return
                }

                // Retain Telegram's in-flight validation across short scrolls out of view.
                let expiration = SwiftSignalKit.Timer(timeout: 5.0, repeat: false, completion: { [weak self, weak entry] timer in
                    guard let self, let entry, self.entries[key] === entry, entry.expiration === timer else {
                        return
                    }
                    self.entries.removeValue(forKey: key)
                }, queue: self.queue)
                entry.expiration = expiration
                expiration.start()
            }
        }
    }
}
