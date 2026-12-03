import Foundation

public extension PresentationStrings {
    var telePostUsesRussian: Bool {
        let language = self.primaryComponent.languageCode.lowercased()
        return language == "ru" || language.hasPrefix("ru-") || language.hasPrefix("ru_")
    }

    var TelePost_Broadcast: String {
        return self.telePostUsesRussian ? "Рассылка" : "Broadcast"
    }

    var TelePost_UnsupportedForward: String {
        return self.telePostUsesRussian ? "Это сообщение нельзя запланировать для рассылки." : "This message can’t be scheduled for broadcast."
    }

    var TelePost_Interval: String {
        return self.telePostUsesRussian ? "Интервал между публикациями (мин)" : "Interval between posts (min)"
    }

    var TelePost_InvalidInterval: String {
        return self.telePostUsesRussian ? "Укажите целое число минут от 1." : "Enter a whole number of minutes, at least 1."
    }

    var TelePost_InvalidSchedule: String {
        return self.telePostUsesRussian ? "Выберите время позже или сократите интервал. Все публикации должны помещаться в доступный диапазон дат." : "Choose a later start or shorten the interval. All posts must fit within the available date range."
    }

    func TelePost_BroadcastResultSummary(_ scheduled: Int, _ total: Int) -> String {
        return self.telePostUsesRussian ? "Запланировано в \(scheduled) из \(total) каналов." : "\(scheduled) of \(total) channels scheduled."
    }

    var TelePost_BroadcastUnconfirmed: String {
        return self.telePostUsesRussian ? "Нет подтверждения. Проверьте отложенные сообщения." : "Could not confirm. Check Scheduled Messages."
    }

    func TelePost_BroadcastPartial(_ scheduled: Int, _ total: Int) -> String {
        return self.telePostUsesRussian ? "Запланировано \(scheduled) из \(total) сообщений. Проверьте отложенные сообщения." : "\(scheduled) of \(total) messages scheduled. Check Scheduled Messages."
    }

    func TelePost_BroadcastFloodWait(_ seconds: Int) -> String {
        return self.telePostUsesRussian ? "Повторите через \(seconds) сек." : "Try again in \(seconds) seconds."
    }

    var TelePost_BroadcastNoPermission: String {
        return self.telePostUsesRussian ? "У вас нет права публиковать в этом канале." : "You can’t post in this channel."
    }

    var TelePost_BroadcastSourceUnavailable: String {
        return self.telePostUsesRussian ? "Это сообщение нельзя переслать." : "This message can’t be forwarded."
    }

    var TelePost_BroadcastDateExpired: String {
        return self.telePostUsesRussian ? "Выберите более позднее время публикации." : "Choose a later publication time."
    }

    var TelePost_BroadcastOffline: String {
        return self.telePostUsesRussian ? "Нет подключения к интернету." : "No internet connection."
    }

    var TelePost_BroadcastRetry: String {
        return self.telePostUsesRussian ? "Повторить" : "Retry"
    }

    var TelePost_HasScheduledPost: String {
        return self.telePostUsesRussian ? "Есть отложенная публикация" : "Has a scheduled post"
    }
}
