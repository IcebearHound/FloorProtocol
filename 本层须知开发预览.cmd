@echo off
pushd "%~dp0Build\floor-protocol"
start "" "..\tools\godot-4.9-dev-1c20993ef-fp1\windows-editor\godot.windows.editor.x86_64.exe" --path . -- --development --five-day-dev
popd
