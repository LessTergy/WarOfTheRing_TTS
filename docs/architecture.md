# Архитектура мода

Сверено 26.12.2026 по `master` на `dfe17b6`, исходникам и отчётам EN и RU. [Сборка](build-system.md) выбирает язык до запуска TTS. В игре каждый объект выполняет свой скрипт, а глобальный скрипт координирует действия на столе.

| Где искать | Ответственность и связи |
| --- | --- |
| [Манифест](../mod/src/WarOfTheRing.json) | Данные сохранения, Global и ссылки на верхний уровень [дерева объектов](object-model.md) |
| [Global](../mod/src/WarOfTheRing.lua#L149) | При загрузке ищет панель по `GamePanelID`, отключает `Scripting` при её отсутствии. Инициализирует карту и зоны. Обрабатывает события стола и вызовы объектов |
| [Game Panel](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L267) | Восстанавливает шаг и флаги, обновляет переменные Global, вызывает `UpdateIDs` и запускает корутину. Управляет меню и последовательностью действий |
| [IdController](../mod/src/includes/IdController.ttslua) | Подключён к Global. Сочетает заданные GUID и поиск по текущим именам и тегам. Скрипты объектов запрашивают таблицу через `Global.call("GetIDs")` |
| [Модули](../mod/src/includes) | Работают в контексте подключившего скрипта. Например, `MapController` подключён к Global, а `ArmySpawnController` и `CharacterSpawnController` — к панели |
| [Панель боя и Охоты](../mod/src/WarOfTheRing/Combat_Hunt_Roll_Panel.92a611.xml) | XML задаёт элементы и события. Кнопка `btnSelectGeneral` вызывает [uiSelectGeneral](../mod/src/WarOfTheRing/Combat_Hunt_Roll_Panel.92a611.lua#L229) в скрипте своего объекта |

## От объекта 6158a0 до выбора игроков

1. В [ObjectPaths](../mod/src/WarOfTheRing.json#L2402) найди `Game_Panel.6158a0.json`. [Поле LuaScript](../mod/src/WarOfTheRing/Game_Panel.6158a0.json#L55) подключает `#include ./Game_Panel.6158a0.lua`. GUID объекта совпадает со значением [GamePanelID](../mod/src/WarOfTheRing.lua#L9) в Global.
2. На новом столе [Description](../mod/src/WarOfTheRing/Game_Panel.6158a0.json#L17) содержит `Panel;Round:0;Phase:0;Turn:0;Step:BeginMenu;`. Панель читает теги в своём `onLoad`. У сохранённой партии шаг может отличаться. Порядок запуска двух `onLoad` при разборе не предполагаем.
3. `startLuaCoroutine(self, "MainCoroutine")` запускает [цикл панели](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L313). Когда `Step` пуст, `ProcessNextStep` принимает `NextStep`, записывает состояние в описание и для `BeginMenu` вызывает `CreateBeginMenu`.
4. У [Begin the Journey](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L3190) владелец функции — сама панель. [ClickBegin](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L3246) очищает кнопки, запрашивает звук через `Global.call("PlaySound", …)`, устанавливает `NextStep = StepType.PlayersMenu` и освобождает текущий шаг. Следующий проход открывает выбор игроков.

Если кнопка видна, но переход остановился, проверь владельца, активное меню, выполнение вызова Global, затем значения обоих шагов. У нескольких меню есть собственные функции `Continue`. Совпадения имени недостаточно для проверки текущего действия.

## Проверка связей

Из корня выполни `npm run analyze`. Открой отчёты в `docs/generated/en/` или `docs/generated/ru/`. Для повторной сверки на другом языке используй тот же GUID.

| Отчёт | Как проверить пример |
| --- | --- |
| `objects.json` | По `GUID = 6158a0` найди путь панели, тип `Custom_Token` и родителя `WarOfTheRing.json` |
| `dependencies.json` | Найди имя Lua-файла панели и проследи ссылки по `owner`, `from`, `to` и полю. Для общего модуля проверь всех владельцев |
| `handlers.json` | В `handlers` найди `ClickBegin` с видом `click_function`. Цель — JSON панели. Для `SetupBreakingOfTheFellowship` цель — `WarOfTheRing.json`. В `matches` проверь место объявления. [Пример с картой](object-model.md#карта-cruel-weather) |
| `assets.json` | Проверь использование ресурса по объекту и полю. Для локализованного адреса сверяй `profileKey` и URL своего издания. Доступность адресов проверяется [отдельно](../README.md) |

На этой ревизии у каждого профиля 724 объекта, 156 связей с 86 файлами, 964 связанных обработчика и 89 ссылок для ревью. [Анализатор](../src/handlerGraph.ts) сопоставляет владельца и имя статически. Для `review` прочитай причину и проверь вычисляемую цель в исходнике. Статус `linked` подтверждает наличие определения. Реальный переход проверяется вызовом обработчика и наблюдением за состоянием.
