@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 65001 >nul
title Budowanie SylwesterTickerHunterPRO.exe (v1.3.0)
echo ==================================================================
echo   TVP-2-TEXT-BOT (v1.3.0) - BUDOWANIE PLIKU .EXE
echo ==================================================================
echo.

where node >nul 2>nul
if %errorlevel% neq 0 (
    echo [BLAD] Nie znaleziono Node.js na tym komputerze!
    echo Zainstaluj darmowy Node.js LTS (v22 lub v24): https://nodejs.org/
    echo LUB uruchom od razu bez budowania: Uruchom_Teraz_Bez_Budowania.bat
    pause
    exit /b 1
)

taskkill /F /IM SylwesterTickerHunterPRO.exe >nul 2>nul
set NODE_ENV=
set CSC_IDENTITY_AUTO_DISCOVERY=false
set WIN_CSC_LINK=
set FORCE_CODE_SIGN=false

if exist "dist" rmdir /s /q "dist" >nul 2>nul

echo [1/2] Instalowanie Electron 32, FFmpeg-static oraz electron-builder 25...
call npm install --include=dev --no-audit --no-fund
if %errorlevel% neq 0 (
    echo [BLAD] npm install nie powiodl sie. Sprawdz internet lub antywirusa.
    pause
    exit /b 1
)

echo.
echo [2/2] Kompilowanie SylwesterTickerHunterPRO.exe (x64)...
call npx --no-install electron-builder --win portable --x64 --publish never
if exist "dist\SylwesterTickerHunterPRO.exe" (
    echo.
    echo [SUKCES] Gotowy plik: dist\SylwesterTickerHunterPRO.exe
    start "" "dist"
    pause
    exit /b 0
)

echo [INFO] Probuje tryb bez edycji zasobow (signAndEditExecutable=false)...
if exist "dist" rmdir /s /q "dist" >nul 2>nul
call npx --no-install electron-builder --win portable --x64 --publish never -c.win.signAndEditExecutable=false
if exist "dist\SylwesterTickerHunterPRO.exe" (
    echo.
    echo [SUKCES] Gotowy plik: dist\SylwesterTickerHunterPRO.exe
    start "" "dist"
    pause
    exit /b 0
)

echo [INFO] Probuje niezawodny tryb zapasowy (@electron/packager)...
call npx --yes @electron/packager . SylwesterTickerHunterPRO --platform=win32 --arch=x64 --out=dist/packaged --overwrite --icon=build\icon.ico --ignore="^/(dist|assets/banner\.png|assets/badges|\.github)"
if exist "dist\packaged\SylwesterTickerHunterPRO-win32-x64\SylwesterTickerHunterPRO.exe" (
    echo [SUKCES] Gotowy plik: dist\packaged\SylwesterTickerHunterPRO-win32-x64\SylwesterTickerHunterPRO.exe
    start "" "dist\packaged\SylwesterTickerHunterPRO-win32-x64"
    pause
    exit /b 0
)

echo [BLAD] Budowa nie powiodla sie. Pobierz gotowy .EXE z GitHub Releases!
pause
exit /b 1
