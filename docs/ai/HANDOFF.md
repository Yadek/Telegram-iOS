# Продолжение работы

- Ветка `feature/multi-forward`, база официального клиента `4334a025cf`.
- Форк `Yadek/Telegram-iOS`. Remotes `origin` и `upstream` настроены.
- Идёт интеграция штатного меню, селектора и календаря. Расчёт и серверная отправка находятся в TelegramCore.
- Текущие правки отображаются в `git status --short --branch`. Проверки и остаток работ указаны в [PROGRESS.md](PROGRESS.md).
- API ID и API Hash пользователь вводит в локальный конфиг, указанный в [BUILD.md](BUILD.md). Устройство сопряжено. Согласованные каналы нужны до реальных тестов.
- Откройте [CODE_MAP.md](CODE_MAP.md) и [TESTS.md](TESTS.md). Следующая задача — закончить TP-05 и TP-06, после чего провести QA-01.

```sh
git status --short --branch
git log -5 --oneline
git diff --check
```
