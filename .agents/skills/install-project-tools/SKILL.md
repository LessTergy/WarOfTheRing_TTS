---
name: install-project-tools
description: Устанавливает недостающие инструменты разработчика мода Tabletop Simulator для Codex и Claude Code, регистрирует CodeGraph и Context7 и создаёт локальный индекс проекта. Используй при первичной настройке клона или восстановлении этой конфигурации.
---

# Установка инструментов проекта

## Перед установкой

1. Найди корень через `git rev-parse --show-toplevel`. Выполняй команды из этого каталога. Прочитай `AGENTS.md` и проверь наличие `package.json`, `mod/src/WarOfTheRing.json` и `codegraph.json` с сопоставлением `.ttslua` → `lua`.
2. Определи доступные `codex` и `claude` через `Get-Command` в PowerShell или `command -v` в POSIX-оболочке. По умолчанию настрой оба доступных клиента. Если в запросе указан один клиент, настрой только его. Если нужной CLI нет в PATH, продолжи независимые шаги и укажи, для какого клиента осталась регистрация.
3. Запускай команды установки только по запросу пользователя на настройку. Проверяй exit code после каждой команды. Ошибка проверки конфигурации требует диагностики перед добавлением записи. Сохраняй установленные версии, регистрации, учётные данные и пользовательские настройки. При сбое укажи его причину и выполни независимые шаги.

## Ponytail и зависимости

- Для Codex проверь `codex plugin list --marketplace ponytail --json`, для Claude Code — `claude plugin list --json`. Ищи `ponytail@ponytail` среди установленных плагинов, доступных в текущем проекте. Если плагин уже установлен, сохрани его состояние. Отдельно укажи, если он отключён.
- Для штатных хуков Ponytail нужен `node` в PATH. Для установки CodeGraph через npm нужен `npm`. Если нужного Node.js нет, установи Node.js LTS. На Windows используй `winget install --id OpenJS.NodeJS.LTS -e`. На macOS и Linux используй доступный пакетный менеджер или официальный способ для системы из [Node.js Downloads](https://nodejs.org/en/download). После установки обнови окружение оболочки и повтори проверки CLI.
- Если Ponytail отсутствует, проверь marketplace командами `codex plugin marketplace list --json` или `claude plugin marketplace list --json`. Если записи `ponytail` ещё нет, добавь её. Используй команды нужного клиента. Если имя уже занято другим источником, сообщи о конфликте.

  | Действие | Codex | Claude Code |
  | --- | --- | --- |
  | Добавить marketplace | `codex plugin marketplace add DietrichGebert/ponytail` | `claude plugin marketplace add DietrichGebert/ponytail` |
  | Установить плагин | `codex plugin add ponytail@ponytail` | `claude plugin install ponytail@ponytail --scope local` |

- Для Codex после установки предложи разработчику открыть `/hooks`, просмотреть два lifecycle hooks Ponytail, разрешить их по своему решению и открыть новый чат. Для Claude Code плагины можно перечитать через `/reload-plugins`. Не меняй настройки других плагинов. [Ponytail](https://github.com/dietrichgebert/ponytail/blob/main/INSTALL.md)

## CodeGraph и локальный индекс

1. Если `codegraph --version` подтверждает рабочую CLI, используй её. Если команды нет, установи `npm install -g @colbymchenry/codegraph` (в PowerShell используй `npm.cmd`, если доступен). При отсутствии npm можно воспользоваться официальным standalone-установщиком для ОС. После установки проверь доступность CLI в новом процессе оболочки.
2. Проверь индекс командой `codegraph status --json .`. Если статус сообщает `initialized: false` и `.codegraph/codegraph.db` отсутствует, выполни `codegraph init --yes .`. Если статус существующей базы показывает `fileCount: 0` или незавершённую индексацию, выполни `codegraph index .` для текущего клона. Если существующая база выдаёт ошибку или относится к другому рабочему дереву, сохрани её и сообщи причину. В итоговом `codegraph status --json .` проверь `projectPath`, `initialized: true` и `fileCount` больше нуля. Сверь пути Lua в `codegraph files --json` с отслеживаемыми файлами .lua и .ttslua. Проверь `codegraph query UpdateIDs` в IdController.ttslua. Если сопоставление расширений изменилось, выполни `codegraph index .` и повтори проверку.
3. Зарегистрируй MCP командами клиента из таблицы ниже. Это использует штатную точку входа `codegraph serve --mcp` и сохраняет инструкции проекта и разрешения клиента. [CodeGraph](https://github.com/colbymchenry/codegraph)

## Context7

- Для Context7 используй официальный HTTP endpoint с OAuth `https://mcp.context7.com/mcp/oauth`. При необходимости пользователь завершает вход Upstash в браузере. В Codex для повторного входа используй `codex mcp login context7`. В Claude Code пользователь выбирает Context7 в `/mcp`. Если есть рабочая конфигурация с API-ключом или Context7 уже подключён через плагин, используй её. Храни учётные данные в клиенте. [Context7](https://github.com/upstash/context7/blob/master/docs/howto/oauth.mdx)

## Регистрация MCP

Проверь `codex mcp list --json` и `claude mcp list` для выбранных клиентов. Считай сервер настроенным и при другом имени, если конфигурация или инструменты текущего чата подтверждают, что это тот же MCP. Сохраняй существующие записи, даже если сервер отключён, недоступен или ожидает авторизацию. Сообщай об этом отдельно. Выполняй команды только для отсутствующих регистраций. У Codex команды `mcp add` сохраняют настройки пользователя. У Claude Code `--scope local` ограничивает их текущим проектом.

| MCP | Codex | Claude Code |
| --- | --- | --- |
| CodeGraph | `codex mcp add codegraph -- codegraph serve --mcp` | `claude mcp add --scope local --transport stdio codegraph -- codegraph serve --mcp` |
| Context7 | `codex mcp add context7 --url https://mcp.context7.com/mcp/oauth` | `claude mcp add --scope local --transport http context7 https://mcp.context7.com/mcp/oauth` |

Регистрируй CodeGraph после подтверждения доступности его CLI. Если Codex открывает окно OAuth при добавлении Context7, продолжи остальные шаги и сообщи разработчику, что нужно завершить вход. [Codex MCP](https://developers.openai.com/codex/mcp) · [Claude Code MCP](https://code.claude.com/docs/en/mcp)

## Проверка

- Повторно проверь списки плагинов и MCP, версию CodeGraph и статус индекса. При повторном запуске уже установленные инструменты и заполненный индекс должны пройти проверки без переустановки, дублирования настроек или перестроения индекса. В итоговом ответе укажи, что установлено, что было готово и что ждёт действий разработчика.
