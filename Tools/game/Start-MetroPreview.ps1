param(
    [ValidateSet('Dawn','Arrival','Facility')][string]$Stage='Dawn',
    [switch]$Check,
    [switch]$CheckDoor,
    [switch]$CheckViews,
    [switch]$CheckSkip
)

$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
if ($CheckSkip) {
    if ($Stage -ne 'Arrival') { throw 'Use -Stage Arrival to test skipping the film.' }
    $CheckViews=$true
}
if ($CheckDoor -or $CheckViews) {
    if ($CheckDoor -and $Stage -ne 'Dawn') { throw 'The B10 platform check requires the Dawn station.' }
    if ($Stage -eq 'Facility') { throw 'Use Dawn for B10 sightlines or Arrival for the SAFE-07 film.' }
    $Check=$true
    Wait-EngineFence
}
$build=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../Build')).Path
$project=Join-Path $build 'floor-protocol'
$engine=Get-PreviewEditor -Check:$Check
if (!(Test-Path -LiteralPath $engine)) { throw 'Install the pinned editor per Tools/game/GodotDevelopment.md first.' }
if (!$Check) { & (Join-Path $PSScriptRoot 'Import-PreviewAssets.ps1') -ProjectRoot $project -Godot $engine }
elseif (!(Test-Path -LiteralPath "$project/.godot/imported")) { throw 'Import Build/floor-protocol in the editor first.' }

# A disposable user:// also keeps the slot list, profile and settings separate.
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
$oldApp=$env:APPDATA
$oldLocal=$env:LOCALAPPDATA
$oldStage=$env:FLOOR_PROTOCOL_METRO_PREVIEW
try {
    $env:APPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'appdata')).FullName
    $env:LOCALAPPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'localappdata')).FullName
    $env:FLOOR_PROTOCOL_METRO_PREVIEW=@{ Dawn='Dawn'; Arrival='Arrival'; Facility='Facility' }[$Stage]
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
    if ($CheckSkip) { $arguments+=' --preview-skip' }
    if ($CheckViews -and $Stage -eq 'Dawn') { $arguments+=' --preview-sightlines' }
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
        if ($CheckViews -and $Stage -eq 'Dawn') {
            $report=Select-String -LiteralPath $log -Pattern '^METRO_SIGHTLINES control=true views=\d+ failures=0$'
            if (!$report) {
                Get-Content -LiteralPath $log -Tail 30
                throw 'The B10 sky-leak check did not pass.'
            }
            Write-Host $report.Line
        }
        if ($CheckViews -and $Stage -eq 'Arrival') {
            $report=Select-String -LiteralPath $log -Pattern '^ARRIVAL_FILM ok=true '
            if (!$report) {
                Get-Content -LiteralPath $log -Tail 30
                throw 'The arrival film did not cover the map change and return control.'
            }
            Write-Host $report.Line
        }
        if (!(Select-String -LiteralPath $log -SimpleMatch 'METRO_PREVIEW_OK') -or (Select-String -LiteralPath $log -Pattern 'ERROR:|SCRIPT ERROR|leaked at exit')) {
            Get-Content -LiteralPath $log -Tail 30
            throw "Metro preview failed: $Stage."
        }
        Write-Host "METRO_PREVIEW_OK $Stage"
    }
} finally {
    $env:APPDATA=$oldApp
    $env:LOCALAPPDATA=$oldLocal
    $env:FLOOR_PROTOCOL_METRO_PREVIEW=$oldStage
    Remove-PreparationTemp $profileRoot
}
