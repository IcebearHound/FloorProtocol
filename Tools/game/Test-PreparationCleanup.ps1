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
# Two renderers hand off to one another; neither is allowed to hide the
# next one. A remaining headless worker must not delay the next pass.
& {
    $calls=[Collections.Generic.List[int]]::new()
    $state=@{ round=0 }
    function Get-Process {
        foreach ($id in 11,12,13) {
            $proc=[pscustomobject]@{ Id=$id; ProcessName='FloorProtocol' }
            $proc | Add-Member ScriptMethod WaitForExit {
                param($delay)
                if ($delay -lt 1 -or $delay -gt 4000) { throw 'Unbounded retirement wait' }
                $calls.Add($this.Id)
                return $true
            }
            $proc
        }
    }
    function Get-CimInstance {
        param($ClassName,$Filter,$Property)
        if (++$state.round -gt 3) { throw 'Renderer fence did not retire' }
        foreach ($id in 11,12,13) {
            if ($id -lt 10+$state.round) { continue }
            $line=if ($id -eq 13) { 'FloorProtocol.exe --headless' } else { 'FloorProtocol.exe' }
            [pscustomobject]@{ Name='FloorProtocol.exe'; ProcessId=$id; CommandLine=$line }
        }
    }
    function Start-Sleep { throw 'Renderer exits should wake the fence' }
    $previous=$env:FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS
    try {
        $env:FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS='60'
        Wait-EngineFence
        if (($calls -join ',') -ne '11,12') { throw 'Missed renderer or waited on headless work' }
    } finally { $env:FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS=$previous }
}
function New-TestFolder {
    $path=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-'+[guid]::NewGuid().ToString('N'))
    return [IO.Directory]::CreateDirectory($path).FullName
}
# Only portable containers from the isolated template probe may reach the
# shader baker. Exercise the same filter against driver and broken data.
& {
    $temp=New-TestFolder
    try {
        $profile=Join-Path $temp 'profile'
        $dest=Join-Path $temp 'prepared'
        $key=('a'*64)+'/'+('0'*40)+'.vulkan.cache'
        $allowed='SceneForwardClusteredShaderRD','CanvasShaderRD','SkyShaderRD'
        $shader=[byte[]](71,68,83,67,4,0,0,0,2,0,0,0,0,0,0,0,5,0,0,0,71,82,83,67,7)
        foreach ($entry in @(($allowed+'UnknownShaderRD') | ForEach-Object { "shader_cache/$_/$key" })+@(
            "other/CanvasShaderRD/$key","shader_cache/CanvasShaderRD/bad/$key","vulkan/pipelines.vulkan.cache"
        )) {
            $path=Join-Path $profile $entry
            $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            [IO.File]::WriteAllBytes($path,$shader)
        }
        Save-PreparedShaders $profile $dest
        $manifest=Get-Content -LiteralPath (Join-Path $dest 'file_cache')
        if ($manifest.Count -ne 3 -or @(Get-ChildItem $dest -File -Recurse).Count -ne 4) { throw 'Nonportable shader copied' }
        foreach ($type in $allowed) {
            if ($manifest -cnotcontains "$type/$key") { throw "Missing shader: $type" }
        }
        $project=Join-Path $temp 'project'
        $existing=Join-Path $project ".godot/shader_cache/CanvasShaderRD/$key"
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($existing))
        [IO.File]::WriteAllText($existing,'original')
        Add-PreviewShaders $project $dest
        if ([IO.File]::ReadAllText($existing) -ne 'original' -or @(Get-ChildItem $project -File -Recurse -Force).Count -ne 3) {
            throw 'Preview cache must add only missing material programs'
        }
        [IO.File]::WriteAllText((Join-Path $dest 'file_cache'),'../profile/private.vulkan.cache')
        try {
            Add-PreviewShaders $project $dest
            throw 'Accepted unexpected shader name'
        } catch {
            if ($_.Exception.Message -notlike 'Invalid prepared shader name:*') { throw }
        }
        [IO.File]::WriteAllBytes((Join-Path $profile "shader_cache/SkyShaderRD/$key"),$shader[0..23])
        try {
            Save-PreparedShaders $profile (Join-Path $temp 'invalid')
            throw 'Accepted incomplete variant'
        } catch {
            if ($_.Exception.Message -notlike 'Incomplete shader:*') { throw }
        }
    } finally { Remove-PreparationTemp $temp }
}
# A plain local snapshot must not change when the original is edited.
# Run a stub probe in the snapshot and check cleanup on a failed reopen.
& {
    $source=New-TestFolder
    $stage=$null
    try {
        foreach ($folder in 'scripts','shaders','data','scenes','addons','huaiyin_v6','dev','.godot/imported','assets/prepared','assets/nested/art') {
            $null=[IO.Directory]::CreateDirectory("$source/$folder")
        }
        foreach ($file in 'project.godot','scripts/test.gd','.godot/.gdignore','.godot/uid_cache.bin','.godot/global_script_class_cache.cfg','.godot/extension_list.cfg','.godot/imported/test.ctex','assets/prepared/handset.scn','assets/prepared/interactions.res','assets/prepared/portraits.res','assets/nested/art/test.png','assets/prepared/obsolete.res') {
            [IO.File]::WriteAllText("$source/$file",'original')
        }
        $stage=New-PreparedAssetStage $source -CopyInputs
        $project=$stage.Project
        $stamp=[IO.File]::GetLastWriteTimeUtc("$source/scripts/test.gd")
        [IO.File]::WriteAllText("$source/scripts/test.gd",'edited')
        if ([IO.File]::ReadAllText("$project/scripts/test.gd") -ne 'original' -or
            [IO.File]::GetLastWriteTimeUtc("$project/scripts/test.gd") -ne $stamp -or
            !(Test-Path -LiteralPath "$project/.godot/imported/test.ctex") -or
            !(Test-Path -LiteralPath "$project/assets/nested/art/test.png") -or
            (Test-Path -LiteralPath "$project/assets/prepared/obsolete.res")) { throw 'Invalid staging snapshot' }
        Initialize-ReleaseProbe $stage "$source/project.godot"
        function Invoke-Preparation {
            if (!(Test-Path -LiteralPath "$project/override.cfg")) { throw 'Missing private probe override' }
            throw 'Simulated reopen failure'
        }
        try { Invoke-StagedReleaseProbe $stage test FloorThermalReopenProbe @() ''; throw 'Expected failure' }
        catch { if ($_.Exception.Message -ne 'Simulated reopen failure') { throw } }
        if ((Test-Path -LiteralPath "$project/override.cfg") -or (Test-Path -LiteralPath "$source/override.cfg")) { throw 'Probe override leaked' }
    } finally {
        if ($stage) { Remove-PreparationTemp $stage.Root }
        Remove-PreparationTemp $source
    }
}
$root=New-TestFolder
$work=New-TestFolder
try {
    # Match the shortcut's host and -File binding. Invoking with & in pwsh
    # would miss the empty PSScriptRoot in Windows PowerShell 5.1 defaults.
    if ($IsWindows) {
        $scripts=[IO.Directory]::CreateDirectory("$root/Tools/game").FullName
        $preview=[IO.Directory]::CreateDirectory("$root/Build/floor-protocol").FullName
        $null=[IO.Directory]::CreateDirectory("$preview/.godot/imported")
        $null=[IO.Directory]::CreateDirectory("$preview/assets")
        [IO.File]::WriteAllText("$preview/assets/plate.png.import",'path="res://.godot/imported/plate.ctex"')
        [IO.File]::WriteAllText("$preview/.godot/imported/plate.ctex",'cached')
        [IO.File]::WriteAllText("$root/unused-editor.cmd",'@exit /b 1')
        Copy-Item -LiteralPath "$PSScriptRoot/Import-PreviewAssets.ps1" -Destination $scripts
        powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$scripts/Import-PreviewAssets.ps1" -Godot "$root/unused-editor.cmd"
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath "$preview/.godot/preview-remaps.txt")) {
            throw 'Preview shortcut failed to find the default project.'
        }
    }
    $art=[IO.Directory]::CreateDirectory((Join-Path $root 'textures')).FullName
    $plate=Join-Path $art 'platform [7].png.import'
    $before='importer="texture"'+[Environment]::NewLine+'uid="uid://abc"'+"`nmipmaps/generate=true`ncompress/high_quality=false`n"
    [IO.File]::WriteAllText($plate,$before)
    $cache=[IO.Directory]::CreateDirectory((Join-Path $root '.godot/imported')).FullName
    $bptc=Join-Path $cache 'sheet.bptc.ctex'
    $sheet=Join-Path $art 'sheet.png.import'
    [IO.File]::WriteAllText($sheet,'importer="texture"'+[Environment]::NewLine+'path.bptc="res://.godot/imported/sheet.bptc.ctex"')
    $plan=Get-ReleaseTextures $root
    $texture=[byte[]]::new(68)
    [Text.Encoding]::ASCII.GetBytes('GST2').CopyTo($texture,0)
    $texture[4]=1
    foreach ($format in 4,22,23,24) {
        $texture[48]=$format
        [IO.File]::WriteAllBytes($bptc,$texture)
        $accepted=$true
        try { Assert-ReleaseTextures $plan } catch {
            if ($_.Exception.Message -notlike 'Invalid BPTC import*') { throw }
            $accepted=$false
        }
        if ($accepted -ne ($format -ne 4)) { throw "Unexpected BPTC check for format $format" }
    }
    'PREPARATION_BPTC raw_rejected=true bc7=true bc6=true'
    [IO.File]::WriteAllText($plate,$before+"compress/high_quality_mode=0`n")
    Assert-ReleaseTextures $plan
    foreach ($bad in $before.Replace('true','false'), $before.Replace('abc','def'), $before.Replace('high_quality=false','high_quality=true'), '') {
        [IO.File]::WriteAllText($plate,$bad)
        $rejected=$false
        try { Assert-ReleaseTextures $plan } catch {
            if ($_.Exception.Message -notlike 'Import changed 1 protected*') { throw }
            $rejected=$true
        }
        $original=Join-Path $plan.Recovery 'textures/platform [7].png.import.before'
        if (!$rejected -or [IO.File]::ReadAllText($original) -cne $before -or [IO.File]::ReadAllText($plate) -cne $bad) { throw 'Unsafe texture recovery' }
    }
    $rejected=$false
    try { Get-ReleaseTextures $root } catch {
        if ($_.Exception.Message -notlike 'Review the original texture settings*') { throw }
        $rejected=$true
    }
    if (!$rejected) { throw 'Unresolved loss accepted on retry' }
    'PREPARATION_TEXTURES additions=true mipmaps=true uid=true recovery=true'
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
