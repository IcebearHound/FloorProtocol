@echo off
setlocal EnableExtensions DisableDelayedExpansion
call "%~dp0Tools\game\Select-PreviewEditor.cmd" || exit /b 1
pushd "%~dp0Build\floor-protocol"
start "" "%FLOOR_EDITOR%" --path . -- --development --five-day-dev
popd
