# Сборка и установка TelePost

## Исходники и инструменты

Зафиксированная база `4334a025cf` задаёт Telegram 13.5, macOS 27, Xcode 27.1 и Bazel 9.2.0 в `versions.json`. На Mac проверены macOS 27.0.1, arm64, 8 ГиБ ОЗУ, Xcode 27.2 (27B52) и iOS SDK 27.2. `xcodebuild -checkFirstLaunchStatus` завершился успешно. После скачивания исходников оставалось около 50 ГиБ. Перед полной сборкой проверьте свободное место через `df -h .`.

Для компиляции шейдеров Telegram требуется отдельный компонент Xcode Metal Toolchain. При ошибке `cannot execute tool 'metal' due to missing Metal Toolchain` установите его через `xcodebuild -downloadComponent MetalToolchain` и проверьте `xcrun metal --version`.

В корне форка выполните команды ниже. Относительный URL tgcalls из `.gitmodules` иначе разрешается относительно форка. Команда задаёт официальный URL в локальном `.git/config`.

```sh
git config --local submodule.submodules/TgVoipWebrtc/tgcalls.url https://github.com/TelegramMessenger/tgcalls.git
git submodule update --init --recursive --depth 1 --jobs 2
git submodule status --recursive
git submodule foreach --recursive --quiet 'test -z "$(git status --porcelain)"'
```

Проверены 14 подмодулей с чистыми рабочими деревьями. При прерывании первого `submodule update` Git может оставить пустой worktree с корректным `HEAD`. Если `git status --porcelain` внутри только что скачанного подмодуля показывает только staged-удаления и в папке есть только `.git`, восстановите исходники через `git -C <путь> restore --source=HEAD --staged --worktree -- .`.

На этом Mac локальный Bazel получен из [официального релиза Bazel 9.2.0](https://github.com/bazelbuild/bazel/releases/tag/9.2.0). SHA-256 ARM64-бинарника сверена с `versions.json`. Исполняемый файл находится в `~/Library/Application Support/TelePost/bazel-9.2.0-darwin-arm64`. Обёртка `~/Library/Caches/TelePost/bazel-low-memory` ограничивает сборку двумя задачами, одним экземпляром рабочего процесса на тип и 4096 МБ доступной Bazel памяти. Запускайте одну сборку за раз.

## Локальная конфигурация

На этом Mac подготовлен `~/Library/Application Support/TelePost/development.json` с правами `0600`, отдельными Bundle ID и URL scheme и Team ID локального сертификата Apple Development. Заполните строковые поля `api_id` и `api_hash` собственными значениями из [Telegram API development tools](https://my.telegram.org/apps). Для другого Mac возьмите `build-system/template_minimal_development_configuration.json`, скопируйте его за пределы репозитория и укажите свой Team ID, отдельные Bundle ID и URL scheme. Инструкции Telegram требуют собственный `api_id`. [Telegram API Terms](https://core.telegram.org/api/terms)

Имя TelePost, отдельная иконка и пояснение в первом экране входа отличают сборку от официального клиента. Разные Bundle ID и группы приложения позволяют установить обе версии одновременно. iOS регистрирует за TelePost указанный в конфигурации URL scheme, поэтому системные ссылки `tg://` остаются за официальным клиентом. Конфигурация, сгенерированный `build-input`, логи и файлы подписи остаются локальными.

## Генерация и подпись

Официальная команда использует `generateProject --xcodeManagedCodesigning`. Установленный Xcode 27.2 требует `--overrideXcodeVersion`, поскольку база закрепляет 27.1. Путь к кэшу должен быть без пробелов. Генератор пишет его без экранирования в `xcodeproj.bazelrc`. Сохраните работу в Xcode и закройте его перед генерацией, поскольку скрипт закрывает Xcode и после успеха открывает созданный проект. [Официальная инструкция](https://github.com/TelegramMessenger/Telegram-iOS/blob/4334a025cfdfcbf10ed5d98d5f07914797e7c19f/README.md#quick-compilation-guide)

```sh
telepost_config="$HOME/Library/Application Support/TelePost/development.json"
telepost_cache="$HOME/Library/Caches/TelePost"
umask 077
python3 build-system/Make/Make.py --overrideXcodeVersion \
  --bazel="$telepost_cache/bazel-low-memory" \
  --cacheDir="$telepost_cache/bazel-build-cache" \
  generateProject --configurationPath="$telepost_config" --xcodeManagedCodesigning
```

На другом Mac можно опустить `--bazel`, чтобы `Make.py` скачал версию из `versions.json` и сверил контрольную сумму. Для Xcode, совпадающего с `versions.json`, опустите `--overrideXcodeVersion`. `--xcodeManagedCodesigning` генерирует проект без расширений. Шаблон отключает iCloud и Siri. Основное приложение объявляет App Groups с `group.<bundle-id>`. Проверить совместимую provisioning profile и доступ команды к требуемым entitlements нужно на этапе подписи.

На этом Mac генерация с локальной конфигурацией завершилась успешно. Файл проекта — `Telegram/Telegram.xcodeproj/project.pbxproj`, лог — `~/Library/Logs/TelePost/generate-device.log`.

В Xcode откройте `Telegram/Telegram.xcodeproj`. Выберите схему `Telegram`, Team и физический iPhone. Разрешите Xcode зарегистрировать идентификатор приложения и создать профиль при запросе. Проверены действительный сертификат Apple Development, сопряжённый iPhone 15 Pro и включённый Developer Mode. Xcode создал профиль разработки с точным идентификатором TelePost, разрешением на этот iPhone и требуемой группой приложения. При необходимости авторизуйтесь в Xcode → Settings → Accounts и выберите Apple Developer Team с правами на подпись для iPhone.

Команда для Debug-сборки из терминала использует UDID из `xcrun devicectl list devices` и ограничивает параллелизм Xcode двумя задачами. Перед CLI-сборкой закройте автоматически открытый проект в графическом Xcode. На Mac с 8 ГиБ его параллельная индексация создала сильную нагрузку на swap.

```sh
xcodebuild -project Telegram/Telegram.xcodeproj -scheme Telegram -configuration Debug \
  -destination 'platform=iOS,id=<UDID>' \
  -derivedDataPath "$HOME/Library/Caches/TelePost/DerivedData" -jobs 2 \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration COMPILER_INDEX_STORE_ENABLE=NO build
```

На этом Mac Debug-сборка для физического iPhone завершилась с `BUILD SUCCEEDED`. Проверены платформа iOS, архитектура arm64, подпись, entitlements, соответствие сертификата встроенному профилю и разрешение профиля на iPhone. Подписанный артефакт доступен в `~/Library/Application Support/TelePost/Build/TelePost.app`. Лог — `~/Library/Logs/TelePost/device-build.log`.

На устройстве можно установить подписанную `.app` через Run в Xcode или через `xcrun devicectl`:

```sh
xcrun devicectl list devices
xcrun devicectl device install app --device <UDID> <путь-к-Telegram.app>
xcrun devicectl device process launch --device <UDID> <bundle-id>
```

Внутреннее имя продукта Xcode — `Telegram.app`. На устройстве отображается имя TelePost. Перед запуском проверьте Bundle ID через `plutil -extract CFBundleIdentifier raw <путь-к-Telegram.app>/Info.plist` и entitlements через `codesign -d --entitlements :- <путь-к-Telegram.app>`. Оставьте устройство разблокированным во время первой установки.

Установка через `devicectl` прошла успешно. В инвентаре iPhone 15 Pro видны TelePost и официальный Telegram. При первой попытке запуска iOS отклонила запрос с `CoreDeviceError 10002` и причиной `Security`. Откройте TelePost на iPhone. Если iOS просит доверять профилю, откройте «Настройки» → «Основные» → «VPN и управление устройством» и подтвердите доверие своему сертификату разработчика. [Документация Apple](https://developer.apple.com/library/archive/documentation/Xcode/Conceptual/RN-Xcode-Archive/Chapters/xc7_release_notes.html)

После запуска войдите в Telegram на iPhone и используйте согласованные тестовые каналы. Сценарии и записи фактических проверок приведены в [TESTS.md](TESTS.md).


Профиль этой локальной сборки действует до 9 декабря 2026 года, 20:14 UTC. После истечения срока создайте свежий профиль через Xcode и соберите TelePost с тем же Bundle ID.
