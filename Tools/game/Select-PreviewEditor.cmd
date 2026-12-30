@echo off
rem Development shortcuts only. Builds, imports for release and QA require FP14.
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp14\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" exit /b 0
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp13\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP13 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp12\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP12 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp11\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP11 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp10\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP10 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp9\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP9 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp8\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP8 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp7\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP7 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
set "FLOOR_EDITOR=%~dp0..\..\Build\tools\godot-4.9-dev-1d0a6fe97-fp6\windows-editor\godot.windows.editor.x86_64.exe"
if exist "%FLOOR_EDITOR%" (
    echo Preview only: FP6 lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md.
    exit /b 0
)
echo Install FP14 first. See Tools/game/GodotDevelopment.md.
exit /b 1
