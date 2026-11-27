@echo off
REM ========================================
REM  Iniciador Independiente - Vista Kiosco
REM  Digiturno - Diego Éxito
REM  Impresion directa (--kiosk-printing + perfil propio)
REM ========================================

title Digiturno - Vista Kiosco

echo.
echo ================================================
echo   DIGITURNO - VISTA KIOSCO
echo   Modo Pantalla Completa
echo ================================================
echo.

set "KIOSCO_URL=http://172.16.11.211:3000/kiosk"
set "KIOSK_PROFILE=%LOCALAPPDATA%\DigiturnoKiosk"

echo [*] Esperando que el servidor esté listo...
timeout /t 3 /nobreak > nul

echo [*] Detectando navegador compatible...

if exist "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe" (
    echo [OK] Brave Browser detectado
    echo [*] Impresion silenciosa habilitada
    start "" "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :opened
)

if exist "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe" (
    echo [OK] Brave Browser detectado
    echo [*] Impresion silenciosa habilitada
    start "" "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :opened
)

if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    echo [OK] Google Chrome detectado
    echo [*] Impresion silenciosa habilitada
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :opened
)

if exist "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" (
    echo [OK] Microsoft Edge detectado
    echo [*] Impresion silenciosa habilitada
    start "" "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :opened
)

if exist "C:\Program Files\Microsoft\Edge\Application\msedge.exe" (
    echo [OK] Microsoft Edge detectado
    echo [*] Impresion silenciosa habilitada
    start "" "C:\Program Files\Microsoft\Edge\Application\msedge.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :opened
)

echo [ERROR] No se encontró Brave, Chrome ni Edge instalado
echo.
echo   La impresion directa necesita uno de esos navegadores.
echo   Abriendo con el navegador predeterminado...
echo   URL: %KIOSCO_URL%
echo.
timeout /t 2 /nobreak > nul
start %KIOSCO_URL%
timeout /t 2 /nobreak > nul
exit /b 1

:opened
echo.
echo ================================================
echo   Kiosco abierto en modo pantalla completa
echo   URL: %KIOSCO_URL%
echo   Impresion directa a la impresora predeterminada
echo   Presiona ALT+F4 para salir
echo ================================================
timeout /t 2 /nobreak > nul
exit /b 0
