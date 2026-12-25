# Проверка связей и повторных GUID

25.12.2026 по решению владельца исправлены 12 повторов в исходниках. Для проверки уникальности достаточно статического обхода. В таблице приведены GUID до и после исправления, исходные контейнеры и номера из описаний карт. При сверке используй поля JSON, поскольку имена файлов сохраняют старые идентификаторы.

| Прежний GUID | Текущий GUID | Контейнер | № | Карта | CardID |
|---|---|---|---:|---|---:|
| 1ae5d2 | 1ae5d2 | Фракции Тени f8a472 | 4 | Ships of Great Draught | 206603 |
| 1ae5d2 | 2793bb | f8a472 | 10 | Armed by Saruman | 206609 |
| 1ae5d2 | a79c20 | f8a472 | 14 | Huge and Horrible | 206613 |
| 1ae5d2 | 0f5d0b | f8a472 | 18 | Servants of Sauron | 206617 |
| 647b1f | 647b1f | Фракции Свободных народов 6897dc | 1 | The Stone of Erech | 206700 |
| 647b1f | f01ff5 | 6897dc | 9 | We Only Need Wings | 206708 |
| 647b1f | 72bac1 | 6897dc | 14 | March of the Ents | 206713 |
| 647b1f | 442897 | 6897dc | 16 | The Union of All Our Strength | 206715 |
| 647b1f | 867b57 | 6897dc | 19 | By Chance or by Foresight | 206718 |
| 73da40 | 73da40 | Стратегия Тени 6508fd | 4 | The Day Without Dawn | 206903 |
| 73da40 | 897585 | 6508fd | 7 | Shadows Gather | 206906 |
| 73da40 | 9cf33c | 6508fd | 9 | The Shadow is Moving | 206908 |
| 73da40 | 11fb7a | События Тени WoME 8abdc7 | 10 | Strongly Guarded | 209326 |
| 73da40 | 81d2c1 | Призыв к бою Тени 501b50 | 5 | Webs of Shadow | 209530 |
| c6b2ab | c6b2ab | Персонажи Тени 8c377e | 17 | Balrog of Moria | 205616 |
| c6b2ab | ba7928 | Призыв к бою Тени 501b50 | 2 | The Last Stroke of Doom | 209430 |

## Как используются карты

До исправления у четырёх GUID было 16 вхождений, из них 12 сверх первого в каждой группе. Во всех трёх ревизиях совпадают пути, имена, описания, контейнеры, GUID и CardID этих 16 карт. Позиции в DeckIDs совпали с CardID. [Извлечение](../src/sourceLayout.ts#L17) различает карты по паре GUID и CardID. [Тест мода](../tests/mod.test.ts) проверяет уникальность GUID, соответствие CardID слотам колоды и привязку Балрога.

- [DrawFromDeck](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L6361) выдаёт карту через deal по колоде, при необходимости ищет её на месте колоды. [Global](../mod/src/WarOfTheRing.lua#L325) создаёт кнопки по контейнеру, [сброс](../mod/src/WarOfTheRing.lua#L2934) использует метки описания. Прямых обращений к 1ae5d2, 647b1f и 73da40 в Lua и XML нет.
- [Подготовка WoME](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L4716) переносит 8abdc7 в 6508fd. [Панель призыва Тени](../mod/src/WarOfTheRing/Shadow_Call_to_Battle_Cards_go_here.9e8059.lua#L10) раздаёт колоду целиком, при возврате отбирает карты в руке по типу и стороне.
- [BalrogOfMoriaCard](../mod/src/includes/IdController.ttslua#L39) сохраняет c6b2ab за Balrog of Moria. Чтений этого поля по имени не найдено. [LoME](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L4624) передаёт колоду 8c377e, имя и описание. [RemoveObjectFromGame](../mod/src/WarOfTheRing.lua#L552) ищет совпадение внутри колоды и извлекает по Item.guid. The Last Stroke of Doom теперь имеет GUID ba7928.
- **Ошибка подготовки BotF подтверждена в TTS.** При всех шести включённых дополнениях владелец нашёл Cruel Weather (№10, GUID `4cd9f8`) в колоде событий персонажей Тени после подготовки. Для Foul Thing from the Deep результат неизвестен.
- [Сценарий](../mod/src/includes/BreakingOfTheFellowshipController.ttslua#L1147) передаёт только имя. [RemoveObjectFromGame](../mod/src/WarOfTheRing.lua#L552) подставляет пустые строки в ID и BagID. Поиск внутри колоды требует её GUID. Последний поиск проверяет уже заполненный ID на nil и охватывает только объекты на столе. Сообщение об удалении появляется до вызова функции.

В той же партии владелец увидел в колоде только одну карту про Балрога и передал название как «Balrog is here». Вероятное совпадение — A Balrog is Come! (LoME, №17, GUID 5c4b2d). [Подготовка LoME](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L4607) добавляет события и отдельно убирает базовую Balrog of Moria по имени и колоде.

## Сверка с исходной выборкой

Один анализатор запущен на трёх деревьях mod/src из Git. Для повторения передай путь к манифесту каждого дерева в `npm run analyze -- <путь>`. Сравнивай отчёты до следующего запуска.

| Метрика | f5d8c48 | master b01034f | lang-ru 8d85702 |
|---|---:|---:|---:|
| JSON / объекты | 735 / 732 | 727 / 724 | 735 / 732 |
| Подключения из JSON / импорты !/ | 157 / 7 | 149 / 7 | 157 / 7 |
| Разные имена Global.call / событий XML | 24 / 38 | 24 / 38 | 24 / 38 |
| Связано / ревью / ошибки | 1016 / 109 / 0 | 965 / 89 / 0 | 1016 / 109 / 0 |

Три дополнительных JSON — манифест и два файла состояния панелей боя. В master после 99b0bdf отсутствуют четыре альтернативные панели и четыре кубика вместе с восемью подключениями Lua. Из 51 исчезнувшей связанной ссылки 44 приходятся на эти объекты, 5 на Game Panel и 2 на Preferences Panel. Русская ревизия ещё содержит старый вариант. Числа описывают срез проекта и не ограничивают будущий состав стола.

## Что означают пометки review

| Количество | Где проверять | Почему оставляем для ревью |
|---:|---|---|
| 75 | Nothing, в том числе 64 в Game Panel | Надписи нулевого размера или шаблон [CreateButton](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L424). Для активных кнопок имя присваивается позднее. |
| 2 | ApplyPreferences, [702](../mod/src/WarOfTheRing/Preferences_Panel.c35be9.lua#L702) и [894](../mod/src/WarOfTheRing/Preferences_Panel.c35be9.lua#L894) | Надписи Please Wait с нулевыми размерами. |
| 2 | [FuncName](../mod/src/WarOfTheRing.lua#L1392) | Ветви осады выбирают StartSiege или EndSiege в Global. Обе функции определены. |
| 3 | GamePanelID и GamePanel | InPlay, ShowInformationText и AddFreePeopleDiceToHunt определены у 6158a0. |
| 2 | SoundCubeID | Обе панели вызывают [Menu](../mod/src/WarOfTheRing/Sound_Cube.74cc15.lua#L5) у 74cc15. |
| 1 | [roller_guid](../mod/src/WarOfTheRing.lua#L3796) | switchToCombat есть у 4b6f4c и 92a611. |
| 4 | ROLLER_SA | Обе панели находят 92a611, где определена [sendFPCombatState](../mod/src/WarOfTheRing/Combat_Hunt_Roll_Panel.92a611.lua#L809). |
| 20 только в f5d8c48 и RU | Старые панели и кубики | 4 Roll на кубиках, 4 DeleteRoll, 8 InsertRoll и 4 ReportRoll на панелях. Владелец определяется через Die или PanelID. |

Возможные цели найдены по исходникам. Наличие объекта в нужный момент зависит от режима и состояния партии. Сохраняем пометки в отчёте. Исключения по имени для всех будущих кнопок или объектов не вводим.

## Инструмент подготовки расстановки

[UnitPositionCopyController](../mod/src/includes/UnitPositionCopyController.ttslua#L113) оставлен по решению владельца как отдельный инструмент разработчика. В проверенных версиях не подключён к столу. Его onLoad регистрирует Get Army Units Positions, Get Characters Units Positions и Get Faction Units Positions. После ручной расстановки фигур инструмент читает объекты стола, фильтрует их по конфигурациям и формирует текст Lua с координатами, округлёнными до двух знаков.

[CopyToClipboard](../mod/src/includes/UnitPositionCopyController.ttslua#L355) заменяет Lua-скрипт объекта cf0214 через setLuaScript. В трёх деревьях такого объекта нет. Для использования понадобится отдельная тестовая копия, собственный объект для запуска инструмента и пустой объект-приёмник с проверенным GUID в clipboardId. После вызова нужной команды проверь текст в скрипте приёмника и сравни расстановку с картой выбранного языка. Автоматического переноса в исходники нет. Исторический порядок работы владельца неизвестен.
