@echo off
cd /d "%~dp0Build\floor-protocol"
start "" "%~dp0Build\tools\godot-4.9-dev-1d0a6fe97-fp5\windows-editor\godot.windows.editor.x86_64.exe" --editor --path "%~dp0Build\floor-protocol" res://scenes/metro_platform.tscn
