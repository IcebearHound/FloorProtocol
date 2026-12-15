@echo off
pushd "%~dp0Build\floor-protocol"
start "" "..\tools\godot-4.9-dev-2940f7956-source\windows-editor\godot.windows.editor.x86_64.exe" --path . -- --development --five-day-dev
popd
