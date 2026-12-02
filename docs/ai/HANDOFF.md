# Продолжение работы

- Ветка `feature/multi-forward`, база официального клиента `4334a025cf`.
- Форк `Yadek/Telegram-iOS`, ветка опубликована. Remotes `origin` и `upstream` настроены.
- Функция в `d01db97e1a`, улучшение раскладки подписи в `bdb9dfdf8f`. Меню, выбор каналов, календарь и сетевой обработчик реализованы. Проверены синтаксис и пять тестов расчёта.
- Текущие правки отображаются в `git status --short --branch`. Проверки и остаток работ указаны в [PROGRESS.md](PROGRESS.md).
- Сборка для физического iPhone завершилась успешно после исправления опционального описания RPC в `d3e16eb579`. Подписанный артефакт доступен в `~/Library/Application Support/TelePost/Build/TelePost.app`.
- TelePost установлен рядом с официальным Telegram. iOS отклонила первый запуск. На iPhone подтверждено предупреждение `Untrusted Developer`. Проверьте вручную запрос доверия профилю, затем войдите в Telegram непосредственно на iPhone. Логи в `~/Library/Logs/TelePost/`.
- Следующая задача — повторить запуск в QA-01 и продолжить сценарии из [TESTS.md](TESTS.md). Согласованные каналы перечислены в локальном `~/Library/Application Support/TelePost/qa-channels.txt`. На Mac пока отсутствует среда iOS Simulator для покадровой проверки.

```sh
git status --short --branch
git log -5 --oneline
git diff --check
```
