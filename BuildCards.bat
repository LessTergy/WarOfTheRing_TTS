@echo off
setlocal EnableExtensions DisableDelayedExpansion
for /f "tokens=2 delims=:" %%P in ('chcp') do set "oldCP=%%P"
chcp 65001 >nul
set "PYTHONUTF8=1"
set "result=1"
pushd "%~dp0" || goto folderError

echo Война Кольца — сборка карт
echo.
echo   1   Собрать локально без промокарт
echo   2   Собрать локально с промокартами
echo   3   Собрать с промокартами и показать план синхронизации
echo   4   Собрать с промокартами и обновить Google Диск
echo   0   Выход
echo.
choice /c 12340 /n /m "Выберите номер: "
if errorlevel 6 goto inputError
if errorlevel 5 goto cancel
if errorlevel 4 goto sync
if errorlevel 3 goto preview
if errorlevel 2 goto promos
if not errorlevel 1 goto cancel

call npm.cmd run atlases -- all
goto summary

:promos
call npm.cmd run atlases -- all --promos
goto summary

:preview
call npm.cmd run cards:sync -- --dry-run
goto summary

:sync
echo.
echo В папке «G:\Мой диск\Война Кольца Карты\Актуальные» отличающиеся PNG
echo будут заменены локальными версиями. Остальные файлы сохранятся.
choice /c 10 /n /m "1 — обновить, 0 — отменить: "
if errorlevel 3 goto inputError
if errorlevel 2 goto cancel
if not errorlevel 1 goto cancel
call npm.cmd run cards:sync

:summary
set "result=%errorlevel%"
echo.
if "%result%"=="0" (
    echo Готово. Итог и путь к результатам указаны выше.
) else (
    echo Операция не завершена. Код ошибки %result%. Подробности выше.
)
goto wait

:inputError
echo Не удалось прочитать выбор.
:wait
popd
echo Нажмите любую клавишу, чтобы закрыть окно.
pause >nul
goto finish

:folderError
echo Не удалось открыть папку проекта.
pause
goto finish

:cancel
popd
set "result=0"
:finish
if defined oldCP chcp %oldCP% >nul
exit /b %result%
