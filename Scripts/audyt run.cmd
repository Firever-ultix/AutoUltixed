@echo off
TITLE Audyt Konfiguracji ZTD
COLOR 0B

:: %~dp0 to magiczna zmienna oznaczajaca dokladna sciezke do tego pliku .cmd
set "SCRIPT_PATH=%~dp0audyt.ps1"

echo ========================================================
echo   Przygotowywanie srodowiska testowego...
echo ========================================================
echo.
echo Wywolywanie programu PowerShell z uprawnieniami Administratora...

:: Uruchamiamy PowerShell, odblokowujemy polityke i wymuszamy wyskoczenie okienka UAC (RunAs)
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell.exe -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File ""%SCRIPT_PATH%""' -Verb RunAs"

exit