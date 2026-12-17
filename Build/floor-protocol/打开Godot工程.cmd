@echo off
pushd "%~dp0"
start "" "..\tools\godot-4.9-dev-d7d1032fc-source\windows-editor\godot.windows.editor.x86_64.exe" --editor --path "%~dp0."
popd
