# Skills и инструкции агентов

Единая точка входа для проектных правил — [AGENTS.md](../../AGENTS.md). Codex и OpenCode используют этот файл. В Claude Code [CLAUDE.md](../../CLAUDE.md) ссылается на него. Для старых версий Claude Code откройте ссылку при старте задачи. [Доки Claude Code](https://code.claude.com/docs/en/memory) · [Доки OpenCode](https://opencode.ai/docs/instructions/)

| Skill | Источник и назначение | Подключение |
| --- | --- | --- |
| YadekSkill | Локальный `yadek-skill` содержит профиль русского языка и подачи. Версия v2 с инженерными стандартами не обнаружена в доступном каталоге | Используйте установленный пользовательский skill вместе с его STYLE.md и FACTS.md. Личные файлы не копируются в форк |
| Brainstorming, Writing Plans | Superpowers. Проверка требований, проектирование и план перед кодом | В Codex — установленный плагин. В других средах — локальная установка того же пакета, если он доступен |
| Dispatching Parallel Agents | Superpowers. Независимые работы по UI, доставке и сборке | Применяйте, если среда умеет запускать субагентов. Согласуйте владельца каждого редактируемого файла |
| Test-Driven Development, Systematic Debugging, Requesting Code Review, Verification Before Completion | Superpowers. Регрессии логики, диагностика сборки, ревью и проверка результата | При отсутствии плагина используйте проверяемые задачи из PLAN.md и сценарии из TESTS.md |

Проектные познания по Swift, Telegram API и Bazel сохранены в CODE_MAP.md, ARCHITECTURE.md и BUILD.md. Эти файлы можно использовать во всех трёх средах без дополнительных пакетов.
