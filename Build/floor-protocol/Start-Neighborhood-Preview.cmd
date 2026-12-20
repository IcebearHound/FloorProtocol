@echo off
cd /d "%~dp0"
"..\tools\godot-4.9-dev-1c20993ef-fp2\windows-editor\godot.windows.editor.x86_64.exe" --path "%~dp0." --rendering-method gl_compatibility res://scenes/neighborhood/playtest.tscn
