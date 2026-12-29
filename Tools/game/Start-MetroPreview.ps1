param(
    [ValidateSet('Dawn','Facility')][string]$Stage='Dawn',
    [switch]$Check,
    [switch]$CheckDoor,
    [switch]$CheckViews
)

$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
if ($CheckDoor -or $CheckViews) {
    if ($Stage -ne 'Dawn') { throw 'The B10 platform check requires the Dawn station.' }
    $Check=$true
    Wait-EngineFence
}
$build=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../Build')).Path
$project=Join-Path $build 'floor-protocol'
$engine=Join-Path $build 'tools/godot-4.9-dev-1d0a6fe97-fp6/windows-editor/godot.windows.editor.x86_64.exe'
if (!(Test-Path -LiteralPath $engine)) { throw 'Install the pinned editor with Tools/game/Install-GodotDevelopment.ps1 first.' }
if (!(Test-Path -LiteralPath "$project/.godot/imported")) { throw 'Import Build/floor-protocol in the editor first.' }

# A disposable user:// also keeps the slot list, profile and settings separate.
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
$oldApp=$env:APPDATA
$oldLocal=$env:LOCALAPPDATA
$oldStage=$env:FLOOR_PROTOCOL_METRO_PREVIEW
try {
    $env:APPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'appdata')).FullName
    $env:LOCALAPPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'localappdata')).FullName
    $env:FLOOR_PROTOCOL_METRO_PREVIEW=if ($Stage -eq 'Facility') { 'Facility' } else { 'Dawn' }
    $log=Join-Path $profileRoot 'preview.log'
    $options='--windowed'
    $style='Normal'
    if ($CheckDoor -or $CheckViews) {
        $style='Hidden'
        $options='--windowed --unfocusable --resolution 1152x720 --position -12000,-12000 --audio-driver Dummy --max-fps 90 --quit-after 16000'
    } elseif ($Check) {
        $style='Hidden'
        $options='--headless --max-fps 120 --quit-after 24000'
    }
    $arguments='--log-file "'+$log+'" --path "'+$project+'" '+$options+' res://dev/preview_metro.tscn -- --development --five-day-dev'
    if ($Check) { $arguments+=' --preview-check' }
    if ($CheckDoor) { $arguments+=' --preview-release' }
    if ($CheckViews) { $arguments+=' --preview-sightlines' }
    $game=Start-Process -FilePath $engine -WorkingDirectory $project -ArgumentList $arguments -WindowStyle $style -Wait -PassThru
    if ($game.ExitCode -ne 0) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 20 }
        throw "Metro preview exited with code $($game.ExitCode)."
    }
    if ($Check) {
        if ($CheckDoor -and !(Select-String -LiteralPath $log -SimpleMatch 'B10 open=true carried=evac_toolbox valid=true')) {
            Get-Content -LiteralPath $log -Tail 30
            throw 'The physical handoff and screen door check did not pass.'
        }
        if ($CheckViews) {
            $report=Select-String -LiteralPath $log -Pattern '^METRO_SIGHTLINES control=true views=\d+ failures=0$'
            if (!$report) {
                Get-Content -LiteralPath $log -Tail 30
                throw 'The B10 sky-leak check did not pass.'
            }
            Write-Host $report.Line
        }
        if (!(Select-String -LiteralPath $log -SimpleMatch 'METRO_PREVIEW_OK') -or (Select-String -LiteralPath $log -Pattern 'ERROR:|SCRIPT ERROR|leaked at exit')) {
            Get-Content -LiteralPath $log -Tail 30
            throw "Failed to enter the $Stage platform."
        }
        Write-Host "METRO_PREVIEW_OK $Stage"
    }
} finally {
    $env:APPDATA=$oldApp
    $env:LOCALAPPDATA=$oldLocal
    $env:FLOOR_PROTOCOL_METRO_PREVIEW=$oldStage
    Remove-PreparationTemp $profileRoot
}
