@echo off
cd /d "%~dp0Build\floor-protocol"
start "" "%~dp0Build\tools\godot-4.9-dev-1c20993ef-fp1\windows-editor\godot.windows.editor.x86_64.exe" --editor --path "%~dp0Build\floor-protocol" res://scenes/metro_platform.tscn
