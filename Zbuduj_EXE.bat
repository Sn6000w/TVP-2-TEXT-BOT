@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 65001 >nul
title Budowanie SylwesterTickerHunterPRO.exe (v7.2)
echo ==================================================================
echo   TVP-2-TEXT-BOT (v7.2) - BUDOWANIE PLIKU .EXE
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
set ELECTRON_BUILDER_ALLOW_UNRESOLVED_DEPENDENCIES=true

if exist "dist" rmdir /s /q "dist" >nul 2>nul

echo [1/2] Instalowanie Electron 32, FFmpeg-static i electron-builder...
call npm install --include=dev --no-audit --no-fund
if %errorlevel% neq 0 (
    echo [BLAD] npm install nie powiodl sie. Sprawdz internet lub antywirusa.
    pause
    exit /b 1
)

echo.
echo [2/2] Kompilowanie SylwesterTickerHunterPRO.exe (x64)...
call npx electron-builder --win portable --x64 --config.win.signAndEditExecutable=false --config.forceCodeSigning=false
if exist "dist\SylwesterTickerHunterPRO.exe" (
    echo.
    echo [SUKCES] Gotowy plik: dist\SylwesterTickerHunterPRO.exe
    start "" "dist"
    pause
    exit /b 0
)

echo [UWAGA] Tryb portable zablokowany przez system - buduje tryb zapasowy win-unpacked...
call npx electron-builder --win dir --x64 --config.win.signAndEditExecutable=false --config.forceCodeSigning=false
if exist "dist\win-unpacked\SylwesterTickerHunterPRO.exe" (
    echo [SUKCES] Gotowy plik: dist\win-unpacked\SylwesterTickerHunterPRO.exe
    start "" "dist\win-unpacked"
    pause
    exit /b 0
)

echo [BLAD] Budowa nie powiodla sie. Mozesz tez pobrac gotowy .EXE z GitHub Releases!
pause
exit /b 1
