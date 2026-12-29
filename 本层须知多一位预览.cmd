@echo off
setlocal
chcp 65001 >nul
title 本层须知 · 多一位
echo.
echo      多 一 位      宅与街  /  同行人  /  随身行李
echo.
echo   按 1 到 7 选场，左右键或 Tab 翻页。游戏中按 F9 再次换场。
echo   同伴视角用临时替身演示，无需联机。退出自动清除本次进度。
echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\game\Start-InbreathPreview.ps1" -Guest
if errorlevel 1 pause
