# Как Game Panel ведёт партию

Сверено 26.12.2026 по исходникам `master` на `ccb78b0`. Здесь описано поведение Lua. Для сверки с книгами см. [правила](rules-context.md), для действий за столом — [инвентаризацию](feature-inventory.md).

## Загрузка и смена шага

У [Global](../mod/src/WarOfTheRing.lua#L149) и [панели 6158a0](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L267) отдельные `onLoad`. Global ищет панель, инициализирует карту и зоны. При отсутствии панели он выключает `Scripting`. Порядок запуска двух объектов при отладке следует проверять на столе.

1. Панель читает из `self.getDescription()` значения `Round`, `Phase`, `Turn`, сохранённый `Step` и [флаги](expansions.md). Сохранённый шаг попадает в `NextStep`. Звук восстанавливается из описания Sound Cube. Для Compact панель меняет позиции в таблицах `Spots`.
2. После `UpdateFlags()` и `Global.call("UpdateIDs")` панель запускает [MainCoroutine](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L313). Цикл уступает управление и при пустом `Step` запускает корутину `ProcessNextStep` на этом же объекте.
3. [Диспетчер](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L324) переносит `NextStep` в `Step`, записывает описание и выбирает обработчик. При пустом значении назначает `BeginMenu` на следующий проход.
4. Обработчик назначает следующий шаг. Для возобновления цикла требуется также освободить текущий, установив `Step = StepType.Empty`. Это может сделать кнопка, таймер или другая корутина. Например, в BotF шаг панели освобождает [Global после подготовки сценария](../mod/src/includes/BreakingOfTheFellowshipController.ttslua#L1174).

## Подготовка

| Шаг | Что переводит панель дальше |
| --- | --- |
| [BeginMenu](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L3049) | `ClickBegin` ведёт к выбору игроков. `ClickNoScripting` назначает `KillGamePanel`, выключает автоматизацию через диспетчер и удаляет панель |
| [PlayersMenu](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L3281) → [ExpansionMenu](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L3417) | Выбор обновляет своё меню. Подтверждение режима убирает лишние зоны рук. Подтверждение дополнений назначает `SetupUnits` |
| [SetupUnits](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L446) | Создаются базовые персонажи и армии, обновляются ID. Затем идут меню HftR, TFoE, Древоборода и при LoME стартового проводника. Неактивные варианты пропускаются |
| [SetupExpansions](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L4367) | По умолчанию дальше `SetupCompanions`. При LoME добавляется `AlternateCompanionsMenu`. При BotF выбор альтернативных спутников пропускается |
| [SetupCompanions](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L5084) | Панель собирает Братство, применяет раскладку Compact при её выборе и назначает `SetupCompleteMenu`. При BotF ждёт окончания подготовки в Global |
| [SetupCompleteMenu](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L457) | Панель перемешивает мешки, четыре колоды событий и при WoME колоды фракций. Сбрасывает `Turn` в 0 и обновляет флаги. `FullScripts` выбирает `StartTurn`, `BasicScripts` выбирает `EndTurn` |

## Ход с полной автоматизацией

[StartTurnStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L542) увеличивает `Round` и `Turn`, обнуляет `Phase`, публикует счётчики в Global и повторно записывает описание. Игрок видит треки и очки. По кнопке [StartTurn](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L601) панель определяет ведущих и готовит переход к первой фазе.

| Фаза и обработчик | Действие и выход |
| --- | --- |
| 1. [Phase1_Step](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L714) | `PerformPhase1` запускает `GatherActionDiceCoroutine` и выдаёт карты либо передаёт управление [меню выбора колод](expansions.md#раздача). После выбора идёт `Phase2`. Прямой `Continue` пропускает автоматический сбор и раздачу |
| 2. [Phase2_FellowshipStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L2396) | Запрашивает `FellowshipMenu` у Global. `Continue` назначает `Phase3`. На первом ходу LoME учитывается отделение спутников и выбор жетонов Тени. BotF исключает их выдачу |
| 3. [Phase3_HuntAllocationStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L2594) | Определяет предел по спутникам и обязательный кубик по `FreePeoplesHuntDiceCount`. Тень завершает распределение вручную и подтверждает переход к `Phase4` |
| 4. [Phase4_ActionRollStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L2690) | `PerformPhase4` запускает `RollActionDiceCoroutine` и ставит таймер на две секунды для освобождения шага. Прямой `Continue` сразу открывает путь к `Phase5` |
| 5. [Phase5_ActionResolutionStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L2753) | Действия, движение и бои выполняют игроки с помощью объектов стола. Кнопка `Continue` назначает `Phase6` |
| 6. [Phase6_VictoryCheckStep](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L2790) | Выводит треки и очки. Сначала проверяет 10 очков Тени, затем 4 очка Свободных народов. Исход по Кольцу проверяют игроки. Даже после объявления победы `Continue` ведёт к `EndTurn`, затем к `StartTurn` |

## Возврат после сохранения

Ищи в JSON описание панели, например `Panel;Round:0;Phase:0;Turn:0;Step:BeginMenu;`. При загрузке скрипт повторно входит в сохранённый шаг. Диспетчер пишет описание **до** вызова обработчика, а обработчик фазы присваивает её номер уже при входе. Поэтому в сохранении на экране действий можно встретить `Step:Phase5;` вместе с номером предыдущей фазы. Для определения открываемого меню сначала проверь `Step`.

Для проверки сравни две копии партии в фазе 5. Первую продолжи сразу, вторую сохрани под отдельным именем и загрузи. Сопоставь меню, номер хода, цвета игроков, ведущих и адресатов следующей раздачи. Повтори для 1v2 и 2v2 с WoME. При загрузке непосредственно на `StartTurn` отдельно проверь счётчики — вход в этот шаг сам увеличивает их.

## Известные расхождения

- **Basic Scripts Only, P4.2–P4.3.** В [диспетчере](../mod/src/WarOfTheRing/Game_Panel.6158a0.lua#L395) две ветви `EndTurn`. Первая переводит в `StartTurn`, вторая с `CreateBasicMenu` недостижима. Значение `BasicMenu` объявлено отдельно. На тестовом столе сравни меню сбора и броска с появлением кнопки начала полного хода.
- **Командная игра, P4.4–P4.9.** У BotF неверный обработчик Сарумана. Режим и ведущие отсутствуют в описании панели. Подробности и контрольные сценарии приведены в [раздаче](expansions.md#раздача).

Наблюдения относятся к исходникам. Результаты ручного воспроизведения ведутся в [основном плане](../REFACTORING_PLAN.md#маршрут).
