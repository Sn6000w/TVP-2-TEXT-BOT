@echo off
cd /d "%~dp0"
chcp 65001 >nul
title Automatyczna Aktualizacja TVP-2-TEXT-BOT (v1.1.5)
taskkill /F /IM SylwesterTickerHunterPRO.exe >nul 2>nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0updater.ps1"
echo.
pause
