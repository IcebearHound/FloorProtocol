@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "FLOOR_EDITOR=%~dp0..\tools\godot-4.9-dev-d7d1032fc-source\windows-editor\godot.windows.editor.x86_64.exe"
set "FLOOR_MAP=%~dp0scenes\neighborhood\campaign_neighborhood.tscn"
if not exist "%FLOOR_EDITOR%" goto missing_editor
if not exist "%~dp0project.godot" goto missing_project
if not exist "%FLOOR_MAP%" goto missing_map
if /I "%~1"=="--check" (
    echo Ready: Godot 4.9-dev and latest campaign map found.
    echo Map: "%FLOOR_MAP%"
    exit /b 0
)
start "" "%FLOOR_EDITOR%" --editor --path "%~dp0." "res://scenes/neighborhood/campaign_neighborhood.tscn"
exit /b %errorlevel%
:missing_editor
echo Godot 4.9-dev was not found: "%FLOOR_EDITOR%"
goto failed
:missing_project
echo The project file was not found beside this launcher.
goto failed
:missing_map
echo The latest map was not found: "%FLOOR_MAP%"
:failed
if /I not "%~1"=="--check" pause
exit /b 1
