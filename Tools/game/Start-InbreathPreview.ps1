param(
    [ValidateRange(1,21)][int]$Shot=3,
    [switch]$Check,
    [string]$ProjectRoot,
    [string]$Godot,
    [switch]$Guest,
    [switch]$Rendered
)
$ErrorActionPreference='Stop'
if (!$Guest -and $Shot -gt 12) { throw 'Use shots 1-12 or pass -Guest for the 21 extra stops.' }
if ($Rendered -and !($Check -and $Guest)) { throw 'Use -Rendered with -Guest -Check for the off-screen tour.' }
$choose=$Guest -and !$PSBoundParameters.ContainsKey('Shot')
if ($choose) { $Shot=1 }
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
if (!$PSBoundParameters.ContainsKey('ProjectRoot')) { $ProjectRoot=Join-Path $PSScriptRoot '../../Build/floor-protocol' }
$project=(Resolve-Path -LiteralPath $ProjectRoot).Path
if (!$PSBoundParameters.ContainsKey('Godot')) { $Godot=Get-PreviewEditor -Check:$Check }
$engine=(Resolve-Path -LiteralPath $Godot).Path
if (!$Check) { & (Join-Path $PSScriptRoot 'Import-PreviewAssets.ps1') -ProjectRoot $project -Godot $engine }
elseif (!(Test-Path -LiteralPath "$project/.godot/imported")) { throw 'Import the project in the pinned editor first.' }
if ($Rendered) { Wait-EngineFence }
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
$prior=@($env:APPDATA,$env:LOCALAPPDATA,$env:FLOOR_PROTOCOL_INBREATH_PREVIEW,$env:TEMP,$env:TMP,$env:FLOOR_PROTOCOL_TEST_LOCAL_ONLY,$env:FLOOR_PROTOCOL_QA_DIR)
try {
    $env:APPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'appdata')).FullName
    $env:LOCALAPPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot 'localappdata')).FullName
    $env:TEMP=$profileRoot; $env:TMP=$profileRoot
    $env:FLOOR_PROTOCOL_INBREATH_PREVIEW=[string]$Shot
    $log=Join-Path $profileRoot 'preview.log'
    $display='--windowed'; $style='Normal'
    if ($Check) {
        $env:FLOOR_PROTOCOL_TEST_LOCAL_ONLY='1'
        $env:FLOOR_PROTOCOL_QA_DIR=$profileRoot
        $display='--headless --max-fps 90 --quit-after 24000'
        $style='Hidden'
        if ($Rendered) {
            $display='--rendering-method gl_compatibility --unfocusable --windowed --resolution 1280x720 --position -12000,-12000 --audio-driver Dummy --max-fps 60 --quit-after 24000'
        }
    }
    $argsLine='--log-file "'+$log+'" --path "'+$project+'" '+$display+' res://dev/preview_inbreath.tscn -- --development --five-day-dev'
    if ($Guest) { $argsLine+=' --guest-preview' }
    if ($choose) { $argsLine+=' --guest-menu' }
    if ($Check) { $argsLine+=' --preview-check --skip-helper-digest' }
    $game=Start-Process -FilePath $engine -WorkingDirectory $project -ArgumentList $argsLine -WindowStyle $style -Wait -PassThru
    $failed=$game.ExitCode -ne 0
    if ($Check -and !$failed) {
        if ($Guest) {
            $failed=@(Select-String -LiteralPath $log -SimpleMatch 'EXTRA_PREVIEW_OK').Count -ne 22 -or
                !(Select-String -LiteralPath $log -SimpleMatch 'EXTRA_TOUR_OK')
        } else {
            $failed=@(Select-String -LiteralPath $log -SimpleMatch 'INBREATH_PREVIEW_OK').Count -ne 13 -or
                @(Select-String -LiteralPath $log -SimpleMatch 'INBREATH_CONTACT_OK').Count -ne 18
        }
        if (Select-String -LiteralPath $log -Pattern 'ERROR:|SCRIPT ERROR|leaked at exit') { $failed=$true }
    }
    if ($failed) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Encoding UTF8 -Tail 35 }
        if ($Guest) { throw 'Could not visit all 21 extra stops and return.' }
        throw 'Could not visit all 12 stops and replay all 18 attacks.'
    }
    if ($Check) { Select-String -LiteralPath $log -Pattern 'INBREATH_(PREVIEW|CONTACT)_OK|EXTRA_.*_OK' | ForEach-Object Line }
} finally {
    $env:APPDATA=$prior[0]; $env:LOCALAPPDATA=$prior[1]; $env:FLOOR_PROTOCOL_INBREATH_PREVIEW=$prior[2]
    $env:TEMP=$prior[3]; $env:TMP=$prior[4]
    $env:FLOOR_PROTOCOL_TEST_LOCAL_ONLY=$prior[5]; $env:FLOOR_PROTOCOL_QA_DIR=$prior[6]
    Remove-PreparationTemp $profileRoot
}
