# Run with pwsh. Use tiny synthetic products, never a project or player profile.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
# Shared renderer queues must not turn a stuck wrapper into a long wait.
if ((Get-EngineFenceSeconds '' '') -ne 8 -or
    (Get-EngineFenceSeconds '' '900') -ne 900 -or
    (Get-EngineFenceSeconds 'test.log' '900') -ne 8) { throw 'Incorrect renderer wait policy' }
foreach ($value in '0','7','14401','-8','9.5','abc') {
    $rejected=$false
    try { Get-EngineFenceSeconds '' $value } catch {
        if ($_.Exception.Message -notlike 'FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS*') { throw }
        $rejected=$true
    }
    if (!$rejected) { throw "Invalid timeout accepted: $value" }
}
function New-TestFolder {
    $path=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-'+[guid]::NewGuid().ToString('N'))
    return [IO.Directory]::CreateDirectory($path).FullName
}
$root=New-TestFolder
$work=New-TestFolder
try {
    $current=[IO.Directory]::CreateDirectory((Join-Path $root 'prepared')).FullName
    $stage=@{Root=$work;Prepared=[IO.Directory]::CreateDirectory((Join-Path $work 'prepared')).FullName;Recovery=Join-Path $work 'previous-products'}
    $old=@(); $new=@()
    foreach ($renderer in 'forward_plus','gl_compatibility') {
        $old+=('startup_'+$renderer+'_pages_1_2')
        $new+=('startup_'+$renderer+'_pages_3_4')
        $discard=[IO.Directory]::CreateDirectory((Join-Path $current $old[-1])).FullName
        $keep=[IO.Directory]::CreateDirectory((Join-Path $stage.Prepared $new[-1])).FullName
        [IO.File]::WriteAllText((Join-Path $discard 'shared_001.res'),'old')
        [IO.File]::WriteAllText((Join-Path $keep 'page_001.res'),'new')
        foreach ($file in "world_$renderer.res","startup_$renderer.res","startup_$renderer.res.json","thermal_$renderer.res") {
            [IO.File]::WriteAllText((Join-Path $current $file),'old')
            [IO.File]::WriteAllText((Join-Path $stage.Prepared $file),'new')
        }
    }
    $rejected=$false
    try { Publish-PreparedAssets $stage $current { throw 'fixture rejected' } }
    catch { if ($_.Exception.Message -notmatch 'prior published paths restored.*fixture rejected') { throw }; $rejected=$true }
    if (!$rejected -or (Get-ChildItem -LiteralPath $current -Directory).Count -ne 2) { throw 'Failed publication retained its pages.' }
    foreach ($f in Get-ChildItem -LiteralPath $current -File) {
        if ([IO.File]::ReadAllText($f.FullName) -ne 'old') { throw "Rollback failed: $f" }
    }
    $stage.Recovery=Join-Path $work 'retry'
    Publish-PreparedAssets $stage $current {
        if ([IO.File]::ReadAllText((Join-Path $current 'world_forward_plus.res')) -ne 'new') { throw 'Not yet installed' }
    }
    $mixed='startup_forward_plus_pages_7_9'
    $extra=[IO.Directory]::CreateDirectory((Join-Path $current $mixed)).FullName
    $note=Join-Path $extra 'original.txt'
    [IO.File]::WriteAllText($note,'preserve')
    $link='startup_gl_compatibility_pages_8_6'
    $null=New-Item -ItemType Junction -Path (Join-Path $current $link) -Target $extra
    Remove-GeneratedPages $current ($old+@($mixed,$link)) -WarningAction SilentlyContinue
    foreach ($set in $old) { if (Test-Path -LiteralPath (Join-Path $current $set)) { throw 'Old pages not retired' } }
    foreach ($set in $new) { if (!(Test-Path -LiteralPath (Join-Path $current "$set/page_001.res"))) { throw 'Lost installed page' } }
    $null=New-Item -ItemType Junction -Path (Join-Path $work 'project') -Target $current
    $refused=$false
    try { Remove-PreparationTemp $extra } catch { $refused=$true }
    if (!$refused) { throw 'Accepted non-temporary path' }
    Remove-PreparationTemp $work
    if ([IO.Directory]::Exists($work) -or [IO.File]::ReadAllText($note) -ne 'preserve') { throw 'Link followed or scratch left behind' }
    'PREPARATION_CLEANUP installed=true rollback=true mixed_preserved=true junction_safe=true'
} finally {
    Remove-PreparationTemp $work
    Remove-PreparationTemp $root
}
