@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\game\Start-MetroPreview.ps1" -Stage Dawn
if errorlevel 1 pause
