[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$OutputExecutable,
    [string]$ExportPreset = 'Five Day Original v6 Preview',
    [string]$Python = 'python',
    [string]$ProjectRoot = (Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot = (Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-1d0a6fe97-fp13/windows-editor/godot.windows.editor.x86_64.exe'),
    [switch]$ReleaseBundle,
    [ValidateRange(0,2147483647)][int]$GpuIndex,
    [scriptblock]$WaitForTemplate,
    [switch]$CopyStageInputs
)
$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$OutputExecutable = [IO.Path]::GetFullPath($OutputExecutable)
$outputDir = [IO.Path]::GetDirectoryName($OutputExecutable)
if ($ReleaseBundle) {
    if ($ExportPreset -ne 'Five Day Original v6 Preview') { throw 'ReleaseBundle requires the five-day campaign preset.' }
    if ((Test-Path -LiteralPath $outputDir) -and (Get-ChildItem -LiteralPath $outputDir -Force | Select-Object -First 1)) {
        throw 'Choose a new, empty directory for the player and its notices.'
    }
    if ($OutputExecutable.StartsWith($ProjectRoot.TrimEnd('\','/')+'\',[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Keep the player outside the all-resources project.'
    }
}
if (Test-Path -LiteralPath $OutputExecutable) { throw 'Use a new output directory; this build command does not overwrite playable releases.' }
$prepare = @{ ExportPreset = $ExportPreset; CopyStageInputs = $CopyStageInputs }
if ($WaitForTemplate) { $prepare.WaitForTemplate = $WaitForTemplate }
if ($ReleaseBundle) {
    $source = Get-Content -LiteralPath (Join-Path $ProjectRoot 'scripts/game.gd') -Raw -Encoding UTF8
    if ($source -notmatch '(?m)^const VERSION = "((\d+\.\d+\.\d+)(?:-[a-zA-Z0-9.]+)?)"\s*$') { throw 'Missing release version in game.gd.' }
    $prepare.ReleaseVersion = $Matches[1]
    $windowsVersion = $Matches[2]+'.0'
    # Capture the original settings before even the first import on a new checkout.
    . (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
    $prepare.ReleaseTextures = Get-ReleaseTextures $ProjectRoot
}
if ($PSBoundParameters.ContainsKey('GpuIndex')) { $prepare.GpuIndex = $GpuIndex }
$shaderArgs = @()
if ($ReleaseBundle) {
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-'+[guid]::NewGuid().ToString('N'))
    $prepare.MaterialShaders = (New-Item -ItemType Directory -Path $folder).FullName
    $shaderArgs = @('--', "--prepared-shaders=$($prepare.MaterialShaders)")
}
try {
    & (Join-Path $PSScriptRoot 'Prepare-Game.ps1') -ProjectRoot $ProjectRoot -Godot $Godot @prepare
    # Prepare-Game only retires the previous pages after the new pair works.
    # A clean workspace can be reused for a retry. Mixed directories are never
    # removed here or silently bundled by the all-resources export.
    if ($ReleaseBundle) {
        $pageSets = @(Get-ChildItem -LiteralPath (Join-Path $ProjectRoot 'assets/prepared') -Directory -Filter 'startup_*_pages_*' -Force)
        if ($pageSets.Count -ne 2) { throw 'Unexpected old or mixed startup pages. Inspect assets/prepared before export.' }
        foreach ($renderer in 'forward_plus','gl_compatibility') {
            $current = @($pageSets | Where-Object Name -Match ("^startup_" + $renderer + "_pages_[0-9]+_[0-9]+$"))
            if ($current.Count -ne 1 -or ($current[0].Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "No single local startup page set for $renderer."
            }
        }
    }
    [IO.Directory]::CreateDirectory($outputDir) | Out-Null
    # The shader baker needs a rendering device; --headless silently skips it.
    $display = @('--headless')
    if ($ReleaseBundle) {
        $display = @('--rendering-method','forward_plus','--rendering-driver','vulkan',
                     '--audio-driver','Dummy','--unfocusable','--minimized')
        if ($prepare.ContainsKey('GpuIndex')) { $display += @('--gpu-index',[string]$GpuIndex) }
    }
    # A rendering or script error can still produce a PCK and exit code 0.
    $exportErrors = 0
    try {
        & $Godot @display --path $ProjectRoot --export-release $ExportPreset $OutputExecutable @shaderArgs 2>&1 | ForEach-Object {
            if ("$_" -match 'ERROR:|leaked at exit') { $exportErrors++ }
            $_
        }
    } finally {
        if ($ReleaseBundle) { Assert-ReleaseTextures $prepare.ReleaseTextures }
    }
    if ($LASTEXITCODE -ne 0 -or $exportErrors) {
        throw "Game export failed (exit $LASTEXITCODE, $exportErrors engine errors)."
    }
    if ($ExportPreset -eq 'Five Day Original v6 Preview') {
        $checks = @('--expected-feature','five-day-original-v6-preview')
        if ($ReleaseBundle) { $checks += @('--player-files', $ProjectRoot, '--prepared-shaders', $prepare.MaterialShaders) }
        & $Python (Join-Path $PSScriptRoot 'Verify-GamePackage.py') ([IO.Path]::ChangeExtension($OutputExecutable, '.pck')) @checks
        if ($LASTEXITCODE -ne 0) { throw 'Exported campaign could not be verified.' }
    }
} finally {
    if ($ReleaseBundle) { Remove-PreparationTemp $prepare.MaterialShaders }
}
if ($ReleaseBundle) {
    $pe = [Diagnostics.FileVersionInfo]::GetVersionInfo($OutputExecutable)
    if ($pe.FileVersion -ne $windowsVersion -or $pe.ProductVersion -ne $windowsVersion) {
        throw "Wrong Windows version: file '$($pe.FileVersion)', product '$($pe.ProductVersion)'; expected '$windowsVersion'."
    }
    $engineRoot = Split-Path -Parent (Split-Path -Parent $Godot)
    & $Python (Join-Path $PSScriptRoot 'Write-GameNotices.py') $ProjectRoot $engineRoot $outputDir
    if ($LASTEXITCODE -ne 0) { throw 'Cannot assemble the player notices.' }
}
& (Join-Path $PSScriptRoot 'sakura/Build.ps1') -OutputDirectory $outputDir -Notices:$ReleaseBundle
Write-Host 'Export ready for verification. Write build-manifest.json only after package tests pass.'

