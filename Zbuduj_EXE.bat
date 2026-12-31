@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 65001 >nul
title Budowanie SylwesterTickerHunterPRO.exe (v1.2.0)
echo ==================================================================
echo   TVP-2-TEXT-BOT (v1.2.0) - BUDOWANIE PLIKU .EXE
echo ==================================================================
echo.

where node >nul 2>nul
if %errorlevel% neq 0 (
    echo [BLAD] Nie znaleziono Node.js na tym komputerze!
    echo Zainstaluj darmowy Node.js LTS (v20 lub v22): https://nodejs.org/
    echo LUB uruchom od razu bez budowania: Uruchom_Teraz_Bez_Budowania.bat
    pause
    exit /b 1
)

taskkill /F /IM SylwesterTickerHunterPRO.exe >nul 2>nul
set NODE_ENV=
set CSC_IDENTITY_AUTO_DISCOVERY=false
set WIN_CSC_LINK=

if exist "dist" rmdir /s /q "dist" >nul 2>nul

echo [1/2] Instalowanie Electron 32, FFmpeg-static, electron-builder 25 i @electron/packager...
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

echo [INFO] Probuje niezawodny tryb zapasowy (@electron/packager)...
call npx --no-install electron-packager . SylwesterTickerHunterPRO --platform=win32 --arch=x64 --out=dist\packaged --overwrite
if exist "dist\packaged\SylwesterTickerHunterPRO-win32-x64\SylwesterTickerHunterPRO.exe" (
    echo [SUKCES] Gotowy plik: dist\packaged\SylwesterTickerHunterPRO-win32-x64\SylwesterTickerHunterPRO.exe
    start "" "dist\packaged\SylwesterTickerHunterPRO-win32-x64"
    pause
    exit /b 0
)

echo [BLAD] Budowa nie powiodla sie. Pobierz gotowy .EXE z GitHub Releases!
pause
exit /b 1
