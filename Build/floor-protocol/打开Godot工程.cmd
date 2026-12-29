@echo off
setlocal EnableExtensions DisableDelayedExpansion
call "%~dp0..\..\Tools\game\Select-PreviewEditor.cmd" || exit /b 1
pushd "%~dp0"
start "" "%FLOOR_EDITOR%" --editor --path "%~dp0."
popd
