# Interactive preview only. Never substitute a different editor for an
# explicit -Godot, an automated check, preparation or a release export.
function Get-PreviewEditor([switch]$Check) {
    $tools = Join-Path $PSScriptRoot '../../Build/tools'
    $editor = Join-Path $tools 'godot-4.9-dev-1d0a6fe97-fp14/windows-editor/godot.windows.editor.x86_64.exe'
    if (!$Check -and !(Test-Path -LiteralPath $editor -PathType Leaf)) {
        foreach ($generation in 13,12,11,10,9,8,7,6) {
            $prior = Join-Path $tools "godot-4.9-dev-1d0a6fe97-fp$generation/windows-editor/godot.windows.editor.x86_64.exe"
            if (Test-Path -LiteralPath $prior -PathType Leaf) {
                Write-Warning "Preview only: FP$generation lacks the FP14 loading optimizations. See Tools/game/GodotDevelopment.md."
                return $prior
            }
        }
    }
    return $editor
}

# On a shared build machine, let a running game finish between the
# preparation passes. Opt in per shell, e.g. $env:FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS='900'.
# This never extends the short retirement check for our own wrapper.
function Get-EngineFenceSeconds([string]$OwnedLog, [string]$Requested) {
    if ($OwnedLog -or !$Requested) { return 8 }
    if ($Requested -notmatch '^[0-9]{1,5}$' -or [int]$Requested -lt 8 -or [int]$Requested -gt 14400) {
        throw 'FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS must be 8 to 14400 seconds.'
    }
    return [int]$Requested
}

function Wait-EngineFence([string]$OwnedLog,[int]$WrapperId) {
    # On Windows the console wrapper can return while the child is still
    # retiring. Wait briefly, but never terminate or overlap another engine.
    $seconds=Get-EngineFenceSeconds $OwnedLog $env:FLOOR_PROTOCOL_PREPARE_WAIT_SECONDS
    $deadline=[DateTime]::UtcNow.AddSeconds($seconds)
    $announced=$false
    $engine='^(Godot.*|windows_release_x86_64|FloorProtocol.*)\.exe$'
    do {
        # Most launches have no engine. Use the local process table first:
        # WMI can be unavailable even when the last editor exited cleanly.
        # If one is present, still require a successful ownership/mode check.
        $running=@(Get-Process -ErrorAction Stop | Where-Object { ($_.ProcessName+'.exe') -match $engine })
        if (!$running.Count) { return }
        $filter="Name LIKE 'Godot%' OR Name LIKE 'FloorProtocol%' OR Name = 'windows_release_x86_64.exe'"
        $present=@(Get-CimInstance Win32_Process -Filter $filter -Property Name,ProcessId,ParentProcessId,CommandLine -ErrorAction Stop | Where-Object {
            if ($_.Name -notmatch $engine) { return $false }
            if ($OwnedLog) {
                return $_.ParentProcessId -eq $WrapperId -or ($_.CommandLine -and $_.CommandLine.Replace('/','\').Contains($OwnedLog.Replace('/','\')))
            }
            return !$_.CommandLine -or $_.CommandLine -notmatch '(^|[ "\t])--headless(?=[ "\t]|$)'
        })
        if (!$present.Count) { return }
        if ([DateTime]::UtcNow -ge $deadline) {
            throw "Need exclusive preparation; running engine PIDs: $($present.ProcessId -join ', '). No process was stopped."
        }
        if ($seconds -gt 8) {
            if (!$announced) {
                Write-Host "Waiting up to $seconds seconds for the renderer; active PIDs: $($present.ProcessId -join ', ')."
                $announced=$true
            }
            # A new pair of clients can start in the four seconds between
            # polls. Wake on exit, then recheck all renderers, not just this PID.
            $remaining=($deadline-[DateTime]::UtcNow).TotalMilliseconds
            # The preview shortcut also runs under Windows PowerShell 5.1.
            $delay=[int][Math]::Min(4000.0,[Math]::Max(1.0,$remaining))
            $active=$running | Where-Object Id -eq $present[0].ProcessId | Select-Object -First 1
            if (!$active) { continue }
            try { $null=$active.WaitForExit($delay) }
            catch [System.InvalidOperationException] { continue } # exited during the lookup
            catch [System.ComponentModel.Win32Exception] { Start-Sleep -Milliseconds $delay }
        } else { Start-Sleep -Milliseconds 250 }
    } while ($true)
}

function Invoke-Preparation([string]$Name,[string[]]$EngineArguments,[string]$SuccessMarker,[string]$Root=$ProjectRoot,[string]$Runner=$Godot,[switch]$ProjectEntry) {
    Wait-EngineFence
    $log = Join-Path $bakeLogs "$Name.log"
    $stdout = Join-Path $bakeLogs "$Name.stdout.log"
    $stderr = Join-Path $bakeLogs "$Name.stderr.log"
    $parameters=@('--log-file',$log)
    if (!$ProjectEntry) { $parameters+=@('--path',$Root) }
    $parameters+=$EngineArguments
    $line=($parameters | ForEach-Object { if ($_ -match '\s') {'"'+$_+'"'} else {$_} }) -join ' '
    $oldApp=$env:APPDATA; $oldLocal=$env:LOCALAPPDATA
    try {
        $env:APPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot "$Name/appdata")).FullName
        $env:LOCALAPPDATA=[IO.Directory]::CreateDirectory((Join-Path $profileRoot "$Name/localappdata")).FullName
        Write-Host "Preparing $Name"
        $proc=Start-Process -FilePath $Runner -WorkingDirectory $Root -ArgumentList $line -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
        $null=$proc.Handle
    } finally {
        $env:APPDATA=$oldApp; $env:LOCALAPPDATA=$oldLocal
    }
    $proc.WaitForExit()
    $exitCode=$proc.ExitCode
    @{name=$Name;processExit=$exitCode;exitUnixMs=([DateTimeOffset]$proc.ExitTime).ToUnixTimeMilliseconds();log=$log;stdout=$stdout;stderr=$stderr} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $bakeLogs "$Name.exit.json") -Encoding utf8
    Wait-EngineFence $log $proc.Id
    $bakeText=(@($log,$stdout,$stderr) | Where-Object {Test-Path -LiteralPath $_} | ForEach-Object {Get-Content -LiteralPath $_ -Raw}) -join "`n"
    if ($exitCode -ne 0 -or $bakeText -match 'ERROR:|SCRIPT ERROR|Parse Error|Assertion failed|Failed loading resource|Cannot open file|RID allocations|leaked at exit|resources still in use|never freed|Pages in use|Leaked instance dependency|Buffer with GL ID|Texture with GL ID|CrashHandlerException' -or ($SuccessMarker -and $bakeText -notmatch $SuccessMarker)) {
        throw "Preparation failed: $Name. Inspect $log. Export cancelled."
    }
}

# A failed parallel import can leave a valid-looking, default texture with
# a new UID and no mipmaps. Importers may ADD new settings, never replace
# existing art decisions. Keep originals outside the export for review.
function Get-ReleaseTextures([string]$Root) {
    $recovery=Join-Path $Root 'qa/offline-preparation/import-recovery'
    if (Test-Path -LiteralPath $recovery) {
        throw "Review the original texture settings in $recovery and move that folder aside before rebuilding."
    }
    $files=@{}
    foreach ($file in Get-ChildItem -LiteralPath $Root -File -Recurse -Filter '*.import') {
        $content=[IO.File]::ReadAllText($file.FullName)
        if ($content -cmatch '(?m)^importer="texture"\r?$') { $files[$file.FullName]=$content }
    }
    return @{ Root=$Root; Recovery=$recovery; Files=$files }
}

# A missing CVTT module can leave a correctly named .bptc.ctex containing
# raw RGB after a failed import. The next --import may reuse that file.
# Pinned Godot 1d0a6fe97: GST2 v1 header (36 bytes), DATA_FORMAT_IMAGE
# followed by dimensions, mip count and Image::FORMAT_BPTC_RGBA/RGBF/RGBFU.
function Test-BptcImport([string]$Path) {
    $header=[byte[]]::new(52)
    $file=[IO.File]::OpenRead($Path)
    try {
        if ($file.Read($header,0,$header.Length) -ne $header.Length -or $file.Length -le $header.Length) { return $false }
    } finally { $file.Dispose() }
    return [Text.Encoding]::ASCII.GetString($header,0,4) -ceq 'GST2' -and
        [BitConverter]::ToUInt32($header,4) -eq 1 -and
        [BitConverter]::ToUInt32($header,36) -eq 0 -and
        [BitConverter]::ToUInt32($header,48) -in 22,23,24
}

function Assert-ReleaseTextures([hashtable]$Plan) {
    $lost=0
    $invalid=[Collections.Generic.List[string]]::new()
    foreach ($file in $Plan.Files.Keys) {
        $before=$Plan.Files[$file]
        $after=if ([IO.File]::Exists($file)) { [IO.File]::ReadAllText($file) } else { '' }
        if ($after -cmatch '(?m)^path\.bptc="res://\.godot/imported/([^"/\\:]+\.bptc\.ctex)"\r?$') {
            $texture=Join-Path $Plan.Root ('.godot/imported/'+$Matches[1])
            if ([IO.File]::Exists($texture) -and !(Test-BptcImport $texture)) { $invalid.Add($texture) }
        }
        if ($before -ceq $after) { continue }
        $lines=$after -split '\r?\n'
        foreach ($line in $before -split '\r?\n') {
            if ($line -cnotmatch '^(importer|uid|compress/mode|compress/high_quality|compress/high_quality_mode|compress/normal_map|mipmaps/generate|detect_3d/compress_to)=' -or $lines -ccontains $line) { continue }
            $relative=$file.Substring($Plan.Root.Length).TrimStart('\','/')
            $backup=Join-Path $Plan.Recovery ($relative+'.before')
            $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($backup))
            [IO.File]::WriteAllText($backup,$before)
            $lost++
            break
        }
    }
    if ($lost) { throw "Import changed $lost protected texture(s). Do not ship. Compare originals in $($Plan.Recovery)." }
    if ($invalid.Count) { throw "Invalid BPTC import. Check the editor CVTT module and reimport these textures: $($invalid -join ', ')" }
}

# Some Windows accounts can create junctions but cannot read through
# them. In copy mode use ordinary files with their original timestamps;
# never descend into a link or silently substitute a different input.
function Add-StageDirectory([string]$Source,[string]$Destination,[switch]$CopyInputs) {
    if (!$CopyInputs) {
        $null=New-Item -ItemType Junction -Path $Destination -Target $Source
        return
    }
    $dir=[IO.DirectoryInfo]::new($Source)
    if (!$dir.Exists -or $dir.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Copy mode requires a local directory: $Source"
    }
    $null=New-Item -ItemType Directory -Path $Destination -ErrorAction Stop
    foreach ($file in $dir.EnumerateFileSystemInfos()) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked staging input: $($file.FullName)" }
        $out=[IO.Path]::Combine($Destination,$file.Name)
        if ($file -is [IO.DirectoryInfo]) { Add-StageDirectory $file.FullName $out -CopyInputs }
        else { [IO.File]::Copy($file.FullName,$out) }
    }
}

function New-PreparedAssetStage([string]$SourceRoot,[switch]$CopyInputs) {
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    $stage=Join-Path $temp ('FloorProtocol-prepare-'+[guid]::NewGuid().ToString('N'))
    $view=Join-Path $stage 'project'
    $prepared=Join-Path $view 'assets/prepared'
    $null=New-Item -ItemType Directory -Path @($prepared,(Join-Path $view '.godot'))
    try {
        if ($CopyInputs) {
            foreach ($path in 'assets','assets/prepared','.godot') {
                $dir=Get-Item -LiteralPath (Join-Path $SourceRoot $path) -Force -ErrorAction Stop
                if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Copy mode requires a local directory: $($dir.FullName)" }
            }
        }
        Copy-Item -LiteralPath (Join-Path $SourceRoot 'project.godot') -Destination $view
        foreach ($path in 'scripts','shaders','data','scenes','addons','huaiyin_v6','dev','.godot/imported') {
            Add-StageDirectory (Join-Path $SourceRoot $path) (Join-Path $view $path) -CopyInputs:$CopyInputs
        }
        foreach ($file in Get-ChildItem -LiteralPath (Join-Path $SourceRoot 'assets') -Force) {
            if ($file.Name -eq 'prepared') { continue }
            if ($file.PSIsContainer) {
                Add-StageDirectory $file.FullName (Join-Path $view ('assets/'+$file.Name)) -CopyInputs:$CopyInputs
            } else {
                Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $view 'assets')
            }
        }
        foreach ($name in '.gdignore','uid_cache.bin','global_script_class_cache.cfg','extension_list.cfg','scene_groups_cache.cfg') {
            $cache=Join-Path $SourceRoot ".godot/$name"
            # Godot 4.9 omits this index for a fresh project with no scene groups.
            if ($name -eq 'scene_groups_cache.cfg' -and !(Test-Path -LiteralPath $cache)) { continue }
            Copy-Item -LiteralPath $cache -Destination (Join-Path $view '.godot')
        }
        foreach ($name in 'handset.scn','interactions.res','portraits.res') {
            Copy-Item -LiteralPath (Join-Path $SourceRoot "assets/prepared/$name") -Destination $prepared
        }
        return @{Root=$stage; Project=$view; Prepared=$prepared; CopyInputs=[bool]$CopyInputs; Recovery=(Join-Path $stage 'previous-products')}
    } catch {
        Remove-PreparationTemp $stage
        throw
    }
}

# Official 4.9 templates run the project alongside the executable, without
# --path or --script. Share the private bake's data, including the exact
# project.godot used for cache validation, but keep QA entry settings local.
function Initialize-ReleaseProbe([hashtable]$Stage,[string]$Template) {
    if ($Stage.CopyInputs) {
        # All invocations are serial. Reuse the one private snapshot so the
        # native reader sees the exact pages written by the editor.
        $probe=$Stage.Project
    } else {
        $probe=Join-Path $Stage.Root 'native-probe'
        $null=New-Item -ItemType Directory -Path $probe -ErrorAction Stop
        foreach ($name in 'scripts','shaders','data','scenes','addons','huaiyin_v6','dev','.godot','assets') {
            $null=New-Item -ItemType Junction -Path (Join-Path $probe $name) -Target (Join-Path $Stage.Project $name)
        }
        Copy-Item -LiteralPath (Join-Path $Stage.Project 'project.godot') -Destination $probe
    }
    Copy-Item -LiteralPath $Template -Destination (Join-Path $probe 'FloorProtocolReleaseProbe.exe')
    @('[gd_scene format=3]','[node name="NativeProbe" type="Node"]') | Set-Content -LiteralPath (Join-Path $probe 'NativeProbe.tscn') -Encoding ascii
    $Stage.Probe=$probe
}

function Invoke-StagedReleaseProbe(
    [hashtable]$Stage,[string]$Name,
    [ValidateSet('FloorReleaseIdentityProbe','FloorThermalReopenProbe')][string]$Loop,
    [string[]]$Arguments,[string]$Marker
) {
    $root=$Stage.Probe
    $override=Join-Path $root 'override.cfg'
    if (Test-Path -LiteralPath $override) { throw "Unexpected probe override: $override" }
    try {
        @('[application]',('run/main_loop_type="'+$Loop+'"'),'run/main_scene="res://NativeProbe.tscn"') | Set-Content -LiteralPath $override -Encoding ascii
        Invoke-Preparation $Name $Arguments $Marker $root (Join-Path $root 'FloorProtocolReleaseProbe.exe') -ProjectEntry
    } finally {
        # Never let a native main loop override the next editor bake.
        if ([IO.File]::Exists($override)) { [IO.File]::Delete($override) }
    }
}

function Get-PreparedShaderPattern {
    return '(?:SceneForwardClusteredShaderRD|CanvasShaderRD|SkyShaderRD)/[a-f0-9]{64}/[a-f0-9]{40}\.vulkan\.cache'
}

# Read only Godot shader containers emitted by this run of the native
# template. A driver's pipeline cache is device-specific and never exported.
function Save-PreparedShaders([string]$Profile,[string]$Destination) {
    $paths=[Collections.Generic.List[string]]::new()
    $pattern='/shader_cache/('+(Get-PreparedShaderPattern)+')$'
    foreach ($file in Get-ChildItem -LiteralPath $Profile -Recurse -File -Filter '*.vulkan.cache') {
        if ($file.FullName.Replace('\','/') -cnotmatch $pattern) { continue }
        $entry=$Matches[1]
        $reader=[IO.BinaryReader]::new($file.OpenRead())
        try {
            # ShaderRD v4: GDSC, version, variant count; disabled variants
            # have length 0. Nonempty variants are GRSC containers.
            if ($reader.ReadUInt32() -ne 0x43534447 -or $reader.ReadUInt32() -ne 4) { throw "Not a Godot shader: $entry" }
            $count=$reader.ReadUInt32()
            $found=$false
            for ($i=0; $i -lt $count; $i++) {
                $size=$reader.ReadUInt32()
                if (!$size) { continue }
                if ($size -lt 4 -or $reader.ReadUInt32() -ne 0x43535247) { throw "Invalid shader variant: $entry" }
                $reader.BaseStream.Position += $size-4
                $found=$true
            }
            if (!$found -or $reader.BaseStream.Position -ne $file.Length) { throw "Incomplete shader: $entry" }
        } finally { $reader.Dispose() }
        $out=Join-Path $Destination $entry
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($out))
        [IO.File]::Copy($file.FullName,$out,$false)
        $paths.Add($entry)
    }
    foreach ($type in 'SceneForwardClusteredShaderRD','CanvasShaderRD','SkyShaderRD') {
        if (!($paths -clike "$type/*")) { throw "No Vulkan shader prepared for $type." }
    }
    $paths.Sort([StringComparer]::Ordinal)
    [IO.File]::WriteAllLines((Join-Path $Destination 'file_cache'),$paths,[Text.Encoding]::ASCII)
    Write-Host "Prepared $($paths.Count) runtime Vulkan shaders for export."
}

# Source previews also read res://.godot/shader_cache. Add only absent
# programs from our isolated probe, never replace the editor's own entries.
function Add-PreviewShaders([string]$Root,[string]$Prepared) {
    $cache=Join-Path $Root '.godot/shader_cache'
    $allowed='^'+(Get-PreparedShaderPattern)+'$'
    $added=0
    foreach ($entry in [IO.File]::ReadAllLines((Join-Path $Prepared 'file_cache'))) {
        if ($entry -cnotmatch $allowed) {
            throw "Invalid prepared shader name: $entry"
        }
        $path=Join-Path $cache $entry
        if ([IO.File]::Exists($path)) { continue }
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        $temp=$path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        try {
            [IO.File]::Copy((Join-Path $Prepared $entry),$temp,$false)
            [IO.File]::Move($temp,$path)
            $added++
        } finally {
            if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
        }
    }
    Write-Host "Added $added preview shaders to $cache."
}

function Invoke-MatchedPreparedAssets([hashtable]$Stage,[string]$Godot,[string]$Template,[string[]]$ForwardArgs=@(),[string]$MaterialShaders) {
    foreach ($renderer in 'forward_plus','gl_compatibility') {
        $native=@('--rendering-method',$renderer,'--audio-driver','Dummy','--unfocusable','--windowed','--resolution','640x400','--position','-12000,-12000')
        if ($renderer -eq 'forward_plus') { $native += $ForwardArgs }
        Invoke-Preparation "world-$renderer" ($native+@('--script','res://dev/build_offline_preparation.gd')) '(?s)OFFLINE_WORLD_BOUNDARY entry=static complete=true.*OFFLINE_PREPARATION_BUILT.*result=0.*OFFLINE_WORLD_SHUTDOWN complete=true' $Stage.Project $Godot
        Invoke-Preparation "startup-$renderer" ($native+@('--script','res://dev/verify_startup_world_use.gd')) ('(?s)OFFLINE_WORLD_CONSUMED renderer='+$renderer+' hits=\d+ expected=\d+ misses=0.*STARTUP_BAKE complete renderer='+$renderer+'\b') $Stage.Project $Godot
        $candidate=Join-Path $Stage.Root "thermal_$renderer.res"
        $destination=Join-Path $Stage.Prepared "thermal_$renderer.res"
        Invoke-Preparation "thermal-$renderer" ($native+@('--script','res://dev/build_thermal_preparation.gd','--',"--thermal-output=$candidate")) ("THERMAL_PREPARATION_BUILT renderer=$renderer maps=\d+ result=0 strict_binding=true") $Stage.Project $Godot
        if (!(Test-Path -LiteralPath $candidate -PathType Leaf)) { throw "No accepted thermal output: $candidate" }
        if (Test-Path -LiteralPath $destination) { throw "Private stage contained an unexpected thermal at $destination" }
        Move-Item -LiteralPath $candidate -Destination $destination
        if ($Template) {
            $probeArgs=$native
            $userArgs=@('--','--release-template')
            $marker="(?s)THERMAL_REOPEN_ENTRY template_release=true.*THERMAL_REOPEN_COMPLETE renderer=$renderer maps=\d+ result=0"
            $collect=$MaterialShaders -and $renderer -eq 'forward_plus'
            if ($collect) {
                $probeArgs+=@('--rendering-driver','vulkan')
                $userArgs+=@('--five-day-dev','--development','--prepare-materials')
                $marker+=".*STARTUP_MATERIALS_READY renderer=$renderer"
            }
            Invoke-StagedReleaseProbe $Stage "reopen-$renderer" FloorThermalReopenProbe ($probeArgs+$userArgs) $marker
            if ($collect) {
                Save-PreparedShaders (Join-Path $profileRoot "reopen-$renderer/appdata") $MaterialShaders
            }
        }
    }
    Invoke-Preparation 'verify' (@('--rendering-method','forward_plus','--audio-driver','Dummy','--unfocusable') + $ForwardArgs + @('--script','res://dev/verify_prepared_resources.gd')) 'PREPARED_RESOURCES_VERIFIED failures=0' $Stage.Project $Godot
}

function Publish-PreparedAssets([hashtable]$Stage,[string]$Destination,[scriptblock]$CheckInstalled) {
    $names=@(foreach ($renderer in 'forward_plus','gl_compatibility') {
        "world_$renderer.res"; "startup_$renderer.res"; "startup_$renderer.res.json"; "thermal_$renderer.res"
    })
    $null=New-Item -ItemType Directory -Path $Stage.Recovery
    foreach ($name in $names) {
        $from=Join-Path $Stage.Prepared $name
        $to=Join-Path $Destination $name
        if (!(Test-Path -LiteralPath $from -PathType Leaf)) { throw "Incomplete prepared pair, refusing publication: $from" }
        if (Test-Path -LiteralPath $to -PathType Leaf) { Copy-Item -LiteralPath $to -Destination (Join-Path $Stage.Recovery $name) }
    }
    $pages=Get-ChildItem -LiteralPath $Stage.Prepared -Directory | Where-Object Name -Match '^startup_(forward_plus|gl_compatibility)_pages_\d+_\d+$'
    foreach ($renderer in 'forward_plus','gl_compatibility') {
        if (@($pages | Where-Object Name -Like "startup_${renderer}_pages_*").Count -ne 1) { throw "Missing unique new page directory: $renderer" }
    }
    foreach ($page in $pages) {
        if (Test-Path -LiteralPath (Join-Path $Destination $page.Name)) { throw "New page path is already occupied: $($page.Name)" }
    }
    $installed=[Collections.Generic.List[string]]::new()
    $tempSuffix='.'+[guid]::NewGuid().ToString('N')+'.tmp'
    $copies=[Collections.Generic.List[string]]::new()
    try {
        foreach ($page in $pages) {
            $copies.Add($page.Name)
            Copy-Item -LiteralPath $page.FullName -Destination $Destination -Recurse
        }
        foreach ($name in $names) {
            $to=Join-Path $Destination $name
            $temporary=$to+$tempSuffix
            Copy-Item -LiteralPath (Join-Path $Stage.Prepared $name) -Destination $temporary
            if ([IO.File]::Exists($to)) {
                [IO.File]::Replace($temporary,$to,[NullString]::Value)
            } else {
                [IO.File]::Move($temporary,$to)
            }
            $installed.Add($name)
        }
        if ($CheckInstalled) { & $CheckInstalled }
    } catch {
        $failure=$_
        $rollbackFailures=@()
        foreach ($name in $installed) {
            try {
                $to=Join-Path $Destination $name
                $prior=Join-Path $Stage.Recovery $name
                if (Test-Path -LiteralPath $prior -PathType Leaf) {
                    $temporary=$to+$tempSuffix+'.restore'
                    Copy-Item -LiteralPath $prior -Destination $temporary
                    [IO.File]::Replace($temporary,$to,[NullString]::Value)
                } else {
                    Remove-Item -LiteralPath $to
                }
            } catch { $rollbackFailures+= $name+': '+$_ }
        }
        if ($rollbackFailures.Count) {
            $Stage.KeepRecovery=$true
            throw "Prepared publication failed; restore $($Stage.Recovery). Rollback: $rollbackFailures. Cause: $failure"
        }
        Remove-GeneratedPages $Destination $copies.ToArray()
        foreach ($name in $names) {
            $scratch=(Join-Path $Destination $name)+$tempSuffix
            if ([IO.File]::Exists($scratch)) { [IO.File]::Delete($scratch) }
        }
        throw "Prepared publication failed; prior published paths restored. Cause: $failure"
    }
}

# Only the unique workspaces created for this invocation are disposable.
# A staged project contains junctions into the real game. Unlink the directory
# entries themselves, never enumerate (or recursively remove) their targets.
function Remove-PreparationTemp([string]$Path) {
    $parent=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')
    $root=[IO.DirectoryInfo]::new($Path)
    if ($root.Parent.FullName -ne $parent -or $root.Name -notmatch '^FloorProtocol-prepare-(?:user-)?[a-f0-9]{32}$') {
        throw "Not a private preparation directory: $Path"
    }
    if (!$root.Exists) { return }
    if (($root.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Resolve-Path -LiteralPath $root.FullName).Path -ne $root.FullName) {
        throw "Unexpected preparation root: $Path"
    }
    $folders=[Collections.Generic.Queue[IO.DirectoryInfo]]::new()
    $folders.Enqueue($root)
    while ($folders.Count) {
        $folder=$folders.Dequeue()
        foreach ($child in $folder.EnumerateFileSystemInfos()) {
            if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                if (!$child.FullName.StartsWith($root.FullName+'\',[StringComparison]::OrdinalIgnoreCase) -or
                    !$child.Attributes.HasFlag([IO.FileAttributes]::Directory) -or
                    (Get-Item -LiteralPath $child.FullName -Force).LinkType -ne 'Junction') {
                    throw "Unexpected link in the preparation workspace: $($child.FullName)"
                }
                [IO.Directory]::Delete($child.FullName,$false)
            } elseif ($child -is [IO.DirectoryInfo]) {
                $folders.Enqueue($child)
            }
        }
    }
    $root.Delete($true)
}

# A directory name alone is not proof of ownership. Leave other contents,
# links, and any directories created after the publication began untouched.
function Remove-GeneratedPages {
    [CmdletBinding()]
    param([string]$Destination,[string[]]$Names)
    $base=[IO.DirectoryInfo]::new($Destination)
    if ($base.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Prepared folder is a link: $Destination" }
    foreach ($name in $Names) {
        if ($name -notmatch '^startup_(?:forward_plus|gl_compatibility)_pages_[0-9]+_[0-9]+$') { throw "Not a page set: $name" }
        $folder=[IO.DirectoryInfo]::new([IO.Path]::Combine($base.FullName,$name))
        if (!$folder.Exists) { continue }
        if ($folder.Parent.FullName -ne $base.FullName -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            (Resolve-Path -LiteralPath $folder.FullName).Path -ne $folder.FullName) { continue }
        $entries=@($folder.EnumerateFileSystemInfos())
        $owned=$true
        foreach ($entry in $entries) {
            if ($entry.Attributes -band ([IO.FileAttributes]::Directory -bor [IO.FileAttributes]::ReparsePoint) -or
                $entry.Name -notmatch '^(?:shared|page)_[0-9]+\.res$') { $owned=$false; break }
        }
        if (!$owned) { Write-Warning "Keeping mixed page directory: $($folder.FullName)"; continue }
        foreach ($entry in $entries) { $entry.Delete() }
        $folder.Delete($false)
    }
}
