@echo off
setlocal EnableExtensions DisableDelayedExpansion
call "%~dp0Tools\game\Select-PreviewEditor.cmd" || exit /b 1
cd /d "%~dp0Build\floor-protocol"
start "" "%FLOOR_EDITOR%" --editor --path "%~dp0Build\floor-protocol" res://scenes/metro_platform.tscn
