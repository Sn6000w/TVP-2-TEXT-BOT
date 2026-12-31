@echo off
cd /d "%~dp0"
chcp 65001 >nul
title TVP-2-TEXT-BOT v1.1.0 (Localhost + MP4 + Auto-Updater)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"
pause
