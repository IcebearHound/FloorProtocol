@echo off
setlocal EnableExtensions DisableDelayedExpansion
call "%~dp0..\..\Tools\game\Select-PreviewEditor.cmd" || exit /b 1
cd /d "%~dp0"
"%FLOOR_EDITOR%" --path "%~dp0." --rendering-method gl_compatibility res://scenes/neighborhood/playtest.tscn
