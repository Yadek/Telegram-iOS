# Продолжение работы

- Ветка `feature/multi-forward`, база официального клиента `4334a025cf`.
- Форк `Yadek/Telegram-iOS`, ветка опубликована. Remotes `origin` и `upstream` настроены.
- Функция в `d01db97e1a`, улучшение раскладки подписи в `bdb9dfdf8f`. Меню, выбор каналов, календарь и сетевой обработчик реализованы. Проверены синтаксис и пять тестов расчёта.
- Текущие правки отображаются в `git status --short --branch`. Проверки и остаток работ указаны в [PROGRESS.md](PROGRESS.md).
- Локальная API-конфигурация заполнена, Xcode-проект сгенерирован. Устройство сопряжено. Metal Toolchain установлен. Профиль разработки включает iPhone и отдельную App Group. Инкрементальная сборка для iPhone повторяется после исправления Swift-ошибки с опциональным описанием RPC в `d3e16eb579`. Логи в `~/Library/Logs/TelePost/`.
- Следующая задача — TP-06, подпись и сборка по [BUILD.md](BUILD.md). Затем выполните QA-01–QA-10 из [TESTS.md](TESTS.md). Согласованные каналы указаны в локальном `~/Library/Application Support/TelePost/qa-channels.txt`.

```sh
git status --short --branch
git log -5 --oneline
git diff --check
```
