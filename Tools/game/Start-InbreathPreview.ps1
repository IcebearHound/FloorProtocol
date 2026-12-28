param(
    [ValidateRange(1,9)][int]$Shot=3,
    [switch]$Check,
    [string]$ProjectRoot=(Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot=(Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-1d0a6fe97-fp6/windows-editor/godot.windows.editor.x86_64.exe')
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
$project=(Resolve-Path -LiteralPath $ProjectRoot).Path
$engine=(Resolve-Path -LiteralPath $Godot).Path
if (!(Test-Path -LiteralPath "$project/.godot/imported")) { throw 'Import the project in the pinned editor first.' }
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
$prior=@($env:APPDATA,$env:LOCALAPPDATA,$env:FLOOR_PROTOCOL_INBREATH_PREVIEW,$env:TEMP,$env:TMP)
try {
    $env:APPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'appdata')).FullName
    $env:LOCALAPPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'localappdata')).FullName
    $env:TEMP=$profileRoot; $env:TMP=$profileRoot
    $env:FLOOR_PROTOCOL_INBREATH_PREVIEW=[string]$Shot
    $log=Join-Path $profileRoot 'preview.log'
    $display='--windowed'; $style='Normal'
    if ($Check) { $display='--headless --max-fps 90 --quit-after 24000'; $style='Hidden' }
    $argsLine='--log-file "'+$log+'" --path "'+$project+'" '+$display+' res://dev/preview_inbreath.tscn -- --development --five-day-dev'
    if ($Check) { $argsLine+=' --preview-check' }
    $game=Start-Process -FilePath $engine -WorkingDirectory $project -ArgumentList $argsLine -WindowStyle $style -Wait -PassThru
    if ($game.ExitCode -ne 0 -or ($Check -and (@(Select-String -LiteralPath $log -SimpleMatch 'INBREATH_PREVIEW_OK').Count -ne 10 -or
        @(Select-String -LiteralPath $log -SimpleMatch 'INBREATH_CONTACT_OK').Count -ne 18 -or
        (Select-String -LiteralPath $log -Pattern 'ERROR:|SCRIPT ERROR|leaked at exit')))) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Encoding UTF8 -Tail 35 }
        throw 'Could not visit all nine stops and replay all 18 attacks.'
    }
    if ($Check) { Select-String -LiteralPath $log -Pattern 'INBREATH_(PREVIEW|CONTACT)_OK' | ForEach-Object Line }
} finally {
    $env:APPDATA=$prior[0]; $env:LOCALAPPDATA=$prior[1]; $env:FLOOR_PROTOCOL_INBREATH_PREVIEW=$prior[2]
    $env:TEMP=$prior[3]; $env:TMP=$prior[4]
    Remove-PreparationTemp $profileRoot
}
