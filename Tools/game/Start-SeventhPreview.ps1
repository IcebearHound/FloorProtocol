param(
    [ValidateSet(2,3,4)][int]$Night=2,
    [switch]$Check,
    [string]$ProjectRoot,
    [string]$Godot
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
if (!$PSBoundParameters.ContainsKey('ProjectRoot')) { $ProjectRoot=Join-Path $PSScriptRoot '../../Build/floor-protocol' }
$project=(Resolve-Path -LiteralPath $ProjectRoot).Path
if (!$PSBoundParameters.ContainsKey('Godot')) { $Godot=Get-PreviewEditor -Check:$Check }
$engine=(Resolve-Path -LiteralPath $Godot).Path
if (!$Check) { & (Join-Path $PSScriptRoot 'Import-PreviewAssets.ps1') -ProjectRoot $project -Godot $engine }
elseif (!(Test-Path -LiteralPath "$project/.godot/imported")) { throw 'Import the project in the pinned editor first.' }
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
$prior=@($env:APPDATA,$env:LOCALAPPDATA,$env:FLOOR_PROTOCOL_SEVENTH_PREVIEW)
try {
    $env:APPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'appdata')).FullName
    $env:LOCALAPPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'localappdata')).FullName
    $env:FLOOR_PROTOCOL_SEVENTH_PREVIEW=[string]$Night
    $log=Join-Path $profileRoot 'preview.log'
    $display='--windowed'; $style='Normal'
    if ($Check) { $display='--headless --max-fps 90 --quit-after 24000'; $style='Hidden' }
    $argsLine='--log-file "'+$log+'" --path "'+$project+'" '+$display+' res://dev/preview_seventh.tscn -- --development --five-day-dev'
    if ($Check) { $argsLine+=' --preview-check' }
    $game=Start-Process -FilePath $engine -WorkingDirectory $project -ArgumentList $argsLine -WindowStyle $style -Wait -PassThru
    if ($game.ExitCode -ne 0 -or ($Check -and (@(Select-String -LiteralPath $log -SimpleMatch 'SEVENTH_PREVIEW_OK').Count -ne 3 -or (Select-String -LiteralPath $log -Pattern 'ERROR:|SCRIPT ERROR|leaked at exit')))) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 24 }
        throw 'Could not start the preview at the landing.'
    }
    if ($Check) { Select-String -LiteralPath $log -SimpleMatch 'SEVENTH_PREVIEW_OK' | ForEach-Object Line }
} finally {
    $env:APPDATA=$prior[0]; $env:LOCALAPPDATA=$prior[1]; $env:FLOOR_PROTOCOL_SEVENTH_PREVIEW=$prior[2]
    Remove-PreparationTemp $profileRoot
}
