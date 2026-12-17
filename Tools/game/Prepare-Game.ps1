[CmdletBinding()]
param(
    [string]$ProjectRoot = (Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot = (Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-d7d1032fc-source/windows-editor/godot.windows.editor.x86_64.exe'),
    [string]$ReleaseTemplate
)
$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
if ($ReleaseTemplate) { $ReleaseTemplate = (Resolve-Path -LiteralPath $ReleaseTemplate).Path }
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
$bakeLogs = Join-Path $ProjectRoot 'qa/offline-preparation'
New-Item -ItemType Directory -Force -Path $bakeLogs | Out-Null
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))

Invoke-Preparation 'import' @('--headless','--editor','--import') ''
Invoke-Preparation 'scene-ownership' @('--headless','--script','res://dev/repair_scene_ownership.gd') 'SCENE_OWNERSHIP_COMPLETE.*failures=0'
Invoke-Preparation 'gate' @('--headless','--script','res://dev/build_gate_collision.gd') ''
Invoke-Preparation 'cuts' @('--headless','--script','res://dev/build_cabinet_cut_cache.gd') 'CUT_CACHE_BUILT.*result=0'
Invoke-Preparation 'cabinets' @('--headless','--script','res://dev/build_apartment_cabinets.gd') ''
Invoke-Preparation 'interactions' @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--minimized','--script','res://dev/build_prepared_interactions.gd') 'PREPARED_INTERACTIONS collisions=\d+ expressions=\d+ exact_sources=true result=0'
Invoke-Preparation 'ui' @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--minimized','--script','res://dev/build_prepared_ui.gd') 'PREPARED_UI portraits=10'

$stage=New-PreparedAssetStage $ProjectRoot
Write-Host "Isolated world/startup/thermal pairs: $($stage.Root)"
if ($ReleaseTemplate) {
    Initialize-ReleaseProbe $stage $ReleaseTemplate
    Invoke-StagedReleaseProbe $stage 'release-template-identity' FloorReleaseIdentityProbe @('--headless','--quit-after','8') 'RELEASE_TEMPLATE_IDENTITY template_release=true'
}
Invoke-MatchedPreparedAssets $stage $Godot $ReleaseTemplate
Wait-EngineFence
Publish-PreparedAssets $stage (Join-Path $ProjectRoot 'assets/prepared')
Write-Host "Offline preparation complete for Forward+ and Compatibility. Previous paired products: $($stage.Recovery)"

