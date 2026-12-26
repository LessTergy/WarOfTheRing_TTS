# Объекты, контейнеры и игровые идентификаторы

Сверено 26.12.2026 по исходникам `dfe17b6`, отчётам `npm run analyze` и собранным EN/RU. Для воспроизведения примеров см. [команды сборки](build-system.md) и [поиск по отчётам](architecture.md#проверка-связей).

## Как прочитать дерево

| В исходниках | В готовом сохранении |
| --- | --- |
| [WarOfTheRing.json](../mod/src/WarOfTheRing.json), поле `Save` | Корень сохранения, включая скрипт Global |
| `ObjectPaths` манифеста | Массив `ObjectStates`. Пустой `Save.ObjectStates` в исходнике допустим |
| `Object` в отдельном JSON | Поля экземпляра, включая `GUID`, тип `Name`, видимое имя `Nickname`, описание и трансформацию |
| `ContainedObjectPaths` колоды или мешка | Массив `ContainedObjects` в порядке исходных ссылок |
| `StatesPaths` | Варианты `States` с сохранением ключей состояния. Поле `LuaScriptState` хранит данные скрипта |
| `#include` и `require('!/…')` | Собранное содержимое полей Lua и XML. Для поиска владельца общего модуля используй `dependencies.json` |

[readObjectTree](../src/objectTree.ts#L36) идёт от манифеста по ссылкам. В `objects.json` поле `path` отсчитывается от каталога манифеста, `parent` указывает на содержащий JSON, а `reference` хранит исходную запись пути. У варианта объекта есть ключ `state`. При поиске проверь все совпадения GUID и родителя. Отдельно лежащий файл попадает в сборку через ссылку в дереве.

## Карта Cruel Weather

В обоих изданиях карта находится в исходной колоде событий персонажей Тени. У неё пустой `LuaScript`. Действие с картой при подготовке BotF выполняет Global по запросу [панели 6158a0](architecture.md#от-объекта-6158a0-до-выбора-игроков).

1. Найди GUID `4cd9f8` в `objects.json`. Перейди по `parent` к [колоде 8c377e](../mod/src/WarOfTheRing/Shadow_Character_Event_Deck.8c377e.json#L97). Сама колода входит в [ObjectPaths](../mod/src/WarOfTheRing.json#L2396).
2. Десятая запись `ContainedObjectPaths` ведёт к [Cruel_Weather.4cd9f8.205628.json](../mod/src/WarOfTheRing/Shadow_Character_Event_Deck/Cruel_Weather.4cd9f8.205628.json#L43). Числовой суффикс устарел. Фактический `Object.CardID` равен **205609**, как и десятое значение [DeckIDs](../mod/src/WarOfTheRing/Shadow_Character_Event_Deck.8c377e.json#L54). Та же пара совпала в собранных EN и RU. Для сверки атласа используй значение поля, для поиска экземпляра — GUID.
3. В [SetupCompanionsStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L5406) при включённом BotF панель вызывает `Global.call("SetupBreakingOfTheFellowship", …)` и передаёт флаги LoME и WoME. В `handlers.json` у вызова цель `WarOfTheRing.json`. [Global](../mod/src/WarOfTheRing.lua#L3) подключает модуль через `require('!/BreakingOfTheFellowshipController')`.
4. [SetupBreakingOfTheFellowship](../mod/src/includes/BreakingOfTheFellowshipController.ttslua#L56) запускает `SetupBotFCoroutine`. Корутина вызывает [SetupBotFEventCards](../mod/src/includes/BreakingOfTheFellowshipController.ttslua#L16). Та получает `GetIDs().ShadowCharacterEventDeck` из [реестра](../mod/src/includes/IdController.ttslua#L37) и передаёт список названий, включая `Cruel Weather`, в `RemoveBotFEvents`.
5. [RemoveObjectFromGame](../mod/src/WarOfTheRing.lua#L583) ищет внутри указанной колоды по `Item.name` и фрагменту `Card;Event;` в `Item.description`. Затем достаёт совпавшую карту по `Item.guid` и кладёт в `GraveObj`. Если поиск не удался, модуль сообщает о проблеме в чат. После обработки событий [корутина освобождает шаг панели](../mod/src/includes/BreakingOfTheFellowshipController.ttslua#L1174).

На этой ревизии смена `Nickname` может нарушить отбор ещё до обращения к GUID. Пока действует поиск по названию, при разборе пропавшей карты сверяй и имя, и теги, и фактическую колоду на момент вызова. [Тест колод](../tests/event_decks.py) сверяет состав по GUID после подготовки. Для проверки на столе сравни два новых старта с одинаковыми остальными дополнениями. С BotF карта должна уйти из колоды, без BotF она входит в исходный состав. Учитывай уже розданные карты.

## Где хранится состояние

- У карты `Description` содержит `Card;Event;Character;Shadow;Init:3;#10;`. Разделители значимы для строковых проверок. Во вложенном объекте доступны поля записи контейнера, а после извлечения код работает с экземпляром.
- У панели в `Description` записаны раунд, фаза, ход, шаг и флаги. При восстановлении проверь и запись в `ProcessNextStep`, и чтение в `onLoad`.
- У настроек и маркеров часть данных живёт в `GMNotes`. Перед изменением проверь все места записи, включая очистку при выходе из зоны. [Примеры в контексте проекта](project-context.md#где-хранится-состояние).
