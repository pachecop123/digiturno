@echo off
REM ========================================
REM  Iniciador Kiosco Digiturno
REM  Abre la vista de kiosco en pantalla completa
REM  e imprime directo en la térmica (--kiosk-printing)
REM ========================================

echo.
echo ================================================
echo   DIGITURNO - VISTA KIOSCO
echo   Abriendo en modo pantalla completa...
echo ================================================
echo.

set "KIOSCO_URL=http://localhost:3000/kiosk"
set "KIOSK_PROFILE=%LOCALAPPDATA%\DigiturnoKiosk"

REM Esperar 2 segundos para asegurar que el servidor esté listo
timeout /t 2 /nobreak > nul

if exist "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe" (
    echo [OK] Abriendo con Brave...
    start "" "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :end
)

if exist "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe" (
    echo [OK] Abriendo con Brave...
    start "" "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :end
)

if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    echo [OK] Abriendo con Google Chrome...
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :end
)

if exist "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" (
    echo [OK] Abriendo con Microsoft Edge...
    start "" "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :end
)

if exist "C:\Program Files\Microsoft\Edge\Application\msedge.exe" (
    echo [OK] Abriendo con Microsoft Edge...
    start "" "C:\Program Files\Microsoft\Edge\Application\msedge.exe" --kiosk --kiosk-printing --user-data-dir="%KIOSK_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %KIOSCO_URL%
    goto :end
)

echo [ADVERTENCIA] Brave, Chrome o Edge no encontrado. Abriendo con navegador predeterminado...
echo [INFO] La impresion silenciosa requiere Brave, Chrome o Edge.
start %KIOSCO_URL%

:end
echo.
echo ================================================
echo   Kiosco abierto en modo pantalla completa
echo   Impresion directa a la impresora predeterminada
echo   Presiona ALT+F4 para salir
echo ================================================
echo.
timeout /t 2 /nobreak > nul
exit
