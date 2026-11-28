@echo off
REM ========================================
REM  Iniciador Digiturno - Diego Exito
REM  Un solo proceso (node server.js) y la pantalla en kiosco.
REM ========================================

if /i "%~1"=="--open-display" goto OpenDisplay

echo.
echo ================================================
echo   DIGITURNO - SISTEMA DE TURNOS
echo   Iniciando aplicacion...
echo ================================================
echo.

REM Cambiar al directorio del proyecto (la carpeta donde está este .bat)
cd /d "%~dp0"

REM Verificar que estamos en el directorio correcto
if not exist "package.json" (
    echo ERROR: No se encontro el archivo package.json
    echo Verifica que la ruta del proyecto sea correcta
    pause
    exit /b 1
)

echo [OK] Directorio: %CD%
echo.
echo ================================================
echo   INICIANDO SERVICIOS...
echo ================================================
echo.

if not exist "dist\index.html" (
    echo [*] No se encontro dist\index.html. Compilando una sola vez...
    call npm run build
    if errorlevel 1 (
        echo ERROR: npm run build fallo
        pause
        exit /b 1
    )
    echo.
)

REM El navegador espera 3 segundos en otra ventana. Este proceso solo corre node.
set "PORT=3000"
start "" /MIN "%~f0" --open-display

echo [*] Navegador se abrira automaticamente en 3 segundos...
echo [*] Pantalla Display: http://localhost:3000/display
echo [*] Servidor unico: http://localhost:3000
echo.
echo ================================================
echo   LOGS DEL SERVIDOR
echo ================================================
echo.

node server.js

echo.
echo ================================================
echo   SERVIDOR DETENIDO
echo ================================================
echo.
pause
exit /b 0

:OpenDisplay
timeout /t 3 /nobreak >nul
set "DISPLAY_URL=http://localhost:3000/display"
set "DISPLAY_PROFILE=%LOCALAPPDATA%\DigiturnoDisplay"

if exist "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe" (
    start "" "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe" --kiosk --user-data-dir="%DISPLAY_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %DISPLAY_URL%
    exit /b 0
)

if exist "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe" (
    start "" "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe" --kiosk --user-data-dir="%DISPLAY_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %DISPLAY_URL%
    exit /b 0
)

if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --kiosk --user-data-dir="%DISPLAY_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %DISPLAY_URL%
    exit /b 0
)

if exist "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" (
    start "" "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --kiosk --user-data-dir="%DISPLAY_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %DISPLAY_URL%
    exit /b 0
)

if exist "C:\Program Files\Microsoft\Edge\Application\msedge.exe" (
    start "" "C:\Program Files\Microsoft\Edge\Application\msedge.exe" --kiosk --user-data-dir="%DISPLAY_PROFILE%" --autoplay-policy=no-user-gesture-required --disable-infobars --disable-session-crashed-bubble --disable-restore-session-state --no-first-run --no-default-browser-check %DISPLAY_URL%
    exit /b 0
)

start "" %DISPLAY_URL%
exit /b 0
