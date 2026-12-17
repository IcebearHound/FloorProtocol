[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$OutputExecutable,
    [string]$ExportPreset = 'Five Day Original v6 Preview',
    [string]$Python = 'python',
    [string]$ProjectRoot = (Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot = (Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-d7d1032fc-source/windows-editor/godot.windows.editor.x86_64.exe')
)
$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$OutputExecutable = [IO.Path]::GetFullPath($OutputExecutable)
if (Test-Path -LiteralPath $OutputExecutable) { throw 'Use a new output directory; this build command does not overwrite playable releases.' }
. (Join-Path $PSScriptRoot 'Prepare-Game.ExportTemplate.ps1')
$releaseTemplate=Resolve-GameReleaseTemplate $ProjectRoot $Godot $ExportPreset
& (Join-Path $PSScriptRoot 'Prepare-Game.ps1') -ProjectRoot $ProjectRoot -Godot $Godot -ReleaseTemplate $releaseTemplate
[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($OutputExecutable)) | Out-Null
& $Godot --headless --path $ProjectRoot --export-release $ExportPreset $OutputExecutable
if ($LASTEXITCODE -ne 0) { throw 'Game export failed.' }
if ($ExportPreset -eq 'Five Day Original v6 Preview') {
    & $Python (Join-Path $PSScriptRoot 'Verify-GamePackage.py') ([IO.Path]::ChangeExtension($OutputExecutable, '.pck')) --expected-feature 'five-day-original-v6-preview'
    if ($LASTEXITCODE -ne 0) { throw 'Exported game is missing the five-day campaign feature.' }
}
Write-Host 'Export ready for verification. Write build-manifest.json only after package tests pass.'

