@echo off
rem Development shortcuts only. Builds, imports for release and QA require FP8.
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp8\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" exit /b 0
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp7\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP7 lacks the FP8 quality and shutdown fixes. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp6\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP6 lacks the FP8 quality and shutdown fixes. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
echo Install FP8 first. See Tools/game/GodotDevelopment.md.
exit /b 1
