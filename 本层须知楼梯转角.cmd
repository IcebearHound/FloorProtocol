@echo off
setlocal
chcp 65001 >nul
title 本层须知 · 楼梯转角
echo.
echo    2   第二晚   喜门
echo    3   第三晚   白门
echo    4   第四晚   戏门
echo.
echo   从家中楼梯口开始。退出游戏后本次进度不会保留。
echo.
choice /C 2340 /N /M "  按 2、3 或 4 选一晚，按 0 退出："
if errorlevel 4 exit /b
if not errorlevel 1 exit /b
set /a night=%errorlevel%+1 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\game\Start-SeventhPreview.ps1" -Night %night%
if errorlevel 1 pause
