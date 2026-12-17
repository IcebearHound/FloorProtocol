@echo off
pushd "%~dp0Build\floor-protocol"
start "" "..\tools\godot-4.9-dev-d7d1032fc-source\windows-editor\godot.windows.editor.x86_64.exe" --path . -- --development --five-day-dev
popd
