@echo off
setlocal
chcp 65001 >nul
title 本层须知 · 回潮
echo.
echo     1   停电以后       站在家门外，看看北面的窗户
echo     2   代签           开门看看那只保温箱
echo     3   负一层         去洗衣房取帆布
echo     4   牵线           给后巷的三盏路灯送电
echo     5   倒悬暴雨       雨点落回了天上
echo     6   空床调拨       站到黄线里，给空担架让路
echo     7   让路           往前走，迎面有人
echo     8   封窗           按住 E 拉下折帘
echo     9   心室           听听活地板下面的声音
echo.
echo     A   一楼半         第一晚，上楼回家
echo     B   下一站         沿街看看下一站叫什么
echo     C   第七根横档     从活地板下面爬回去
echo.
echo   游戏中按 F9 换场，按左方向键选迷路，按 Tab 看袭击。
echo   仅用临时存档，不影响正式进度。
echo.
choice /C 123456789ABC0 /N /M "  按 1 至 9 或 A、B、C 选择起点，按 0 退出："
if errorlevel 13 exit /b
if not errorlevel 1 exit /b
set "shot=%errorlevel%"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\game\Start-InbreathPreview.ps1" -Shot %shot%
if errorlevel 1 pause
