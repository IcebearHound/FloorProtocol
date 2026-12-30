[CmdletBinding()]
param(
    [string]$ProjectRoot = (Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot = (Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-1d0a6fe97-fp13/windows-editor/godot.windows.editor.x86_64.exe'),
    [string]$ReleaseTemplate,
    [ValidateRange(0,2147483647)][int]$GpuIndex,
    [hashtable]$ReleaseTextures,
    [ValidateNotNullOrEmpty()][string]$ExportPreset,
    [string]$ReleaseVersion,
    [scriptblock]$WaitForTemplate,
    [switch]$CopyStageInputs,
    [string]$MaterialShaders,
    [switch]$WarmPreview
)
$ErrorActionPreference = 'Stop'
if ($WarmPreview -and !$ExportPreset -and !$ReleaseTemplate) { $ExportPreset='Five Day Original v6 Preview' }
if ($WaitForTemplate -and !$ExportPreset) { throw 'Waiting for a template requires an export preset.' }
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
if ($ReleaseTemplate -and $ExportPreset) { throw 'Pass an export preset or a resolved release template, not both.' }
if ($ReleaseVersion -and !$ExportPreset) { throw 'Checking a release version requires an export preset.' }
if ($ReleaseTemplate) { $ReleaseTemplate = (Resolve-Path -LiteralPath $ReleaseTemplate).Path }
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
$bakeLogs = Join-Path $ProjectRoot 'qa/offline-preparation'
New-Item -ItemType Directory -Force -Path $bakeLogs | Out-Null
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))

$forwardArgs = @()
if ($PSBoundParameters.ContainsKey('GpuIndex')) { $forwardArgs = @('--gpu-index',[string]$GpuIndex) }
if ($MaterialShaders -and !$ExportPreset -and !$ReleaseTemplate) { throw 'Material preparation requires a release template.' }
$stage=$null
try {
    try { Invoke-Preparation 'import' @('--headless','--editor','--import') '' }
    finally { if ($ReleaseTextures) { Assert-ReleaseTextures $ReleaseTextures } }
    # The resolver starts a game script. On an LFS checkout without .godot,
    # the project theme cannot load its font until the editor import above.
    # Resolve before scene edits and baking, using the same preset as export.
    if ($ExportPreset) {
        # A finished editor can import while its matching template links.
        # The caller waits for installation only; the preset remains authoritative.
        if ($WaitForTemplate) { & $WaitForTemplate }
        . (Join-Path $PSScriptRoot 'Prepare-Game.ExportTemplate.ps1')
        Wait-EngineFence
        $ReleaseTemplate = Resolve-GameReleaseTemplate $ProjectRoot $Godot $ExportPreset -Version $ReleaseVersion
    }
    Invoke-Preparation 'scene-ownership' @('--headless','--script','res://dev/repair_scene_ownership.gd') 'SCENE_OWNERSHIP_COMPLETE.*failures=0'
    Invoke-Preparation 'gate' @('--headless','--script','res://dev/build_gate_collision.gd') ''
    Invoke-Preparation 'cuts' @('--headless','--script','res://dev/build_cabinet_cut_cache.gd') 'CUT_CACHE_BUILT.*result=0'
    Invoke-Preparation 'cabinets' @('--headless','--script','res://dev/build_apartment_cabinets.gd') ''
    Invoke-Preparation 'interactions' @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--minimized','--script','res://dev/build_prepared_interactions.gd') 'PREPARED_INTERACTIONS collisions=\d+ expressions=\d+ exact_sources=true result=0'
    Invoke-Preparation 'ui' @('--rendering-method','gl_compatibility','--audio-driver','Dummy','--minimized','--script','res://dev/build_prepared_ui.gd') 'PREPARED_UI portraits=10'

    $stage=New-PreparedAssetStage $ProjectRoot -CopyInputs:$CopyStageInputs
    Write-Host "Isolated world/startup/thermal pairs: $($stage.Root)"
    if ($ReleaseTemplate) {
        Initialize-ReleaseProbe $stage $ReleaseTemplate
        Invoke-StagedReleaseProbe $stage 'release-template-identity' FloorReleaseIdentityProbe @('--headless','--quit-after','8') 'RELEASE_TEMPLATE_IDENTITY template_release=true'
    }
    if ($WarmPreview -and !$MaterialShaders) { $MaterialShaders=Join-Path $stage.Root 'preview-shaders' }
    Invoke-MatchedPreparedAssets $stage $Godot $ReleaseTemplate -ForwardArgs $forwardArgs -MaterialShaders $MaterialShaders
    Wait-EngineFence
    $out=Join-Path $ProjectRoot 'assets/prepared'
    $oldPages=@(Get-ChildItem -LiteralPath $out -Directory -Force | Where-Object Name -Match '^startup_(forward_plus|gl_compatibility)_pages_\d+_\d+$' | ForEach-Object Name)
    Publish-PreparedAssets $stage $out -CheckInstalled {
        Invoke-Preparation 'published' (@('--rendering-method','forward_plus','--audio-driver','Dummy','--unfocusable') + $forwardArgs + @('--script','res://dev/verify_prepared_resources.gd')) 'PREPARED_RESOURCES_VERIFIED failures=0'
    }
    Wait-EngineFence
    Remove-GeneratedPages $out $oldPages
    if ($WarmPreview) { Add-PreviewShaders $ProjectRoot $MaterialShaders }
    Write-Host "Offline preparation verified for Forward+ and Compatibility."
} finally {
    # Keep evidence in qa/offline-preparation. Never tear down staging if the
    # engine may still be reading it, or if a rollback needs manual recovery.
    try {
        Wait-EngineFence
        Remove-PreparationTemp $profileRoot
        if ($stage -and !$stage.KeepRecovery) { Remove-PreparationTemp $stage.Root }
    } catch { Write-Warning "Preparation cleanup deferred: $_" }
}
