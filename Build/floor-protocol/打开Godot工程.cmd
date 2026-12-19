@echo off
pushd "%~dp0"
start "" "..\tools\godot-4.9-dev-1c20993ef-fp1\windows-editor\godot.windows.editor.x86_64.exe" --editor --path "%~dp0."
popd
