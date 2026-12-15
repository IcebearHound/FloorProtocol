@echo off
cd /d "%~dp0Build\floor-protocol"
start "" "%~dp0Build\tools\godot-4.9-dev-2940f7956-source\windows-editor\godot.windows.editor.x86_64.exe" --editor --path "%~dp0Build\floor-protocol" res://scenes/metro_platform.tscn
