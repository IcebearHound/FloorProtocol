# Run with pwsh. Exercise the real threaded importer, never the gameplay project.
param([string]$Godot)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
if (!$Godot) { $Godot=Get-PreviewEditor -Check }
$Godot=(Resolve-Path -LiteralPath $Godot).Path
$profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
$ProjectRoot=[IO.Directory]::CreateDirectory("$profileRoot/project").FullName
$bakeLogs=[IO.Directory]::CreateDirectory("$profileRoot/logs").FullName
try {
    $config=Join-Path $ProjectRoot 'project.godot'
    'config_version=5' | Set-Content -LiteralPath $config -Encoding ascii
    foreach ($name in 'hall','room') {
        $folder=[IO.Directory]::CreateDirectory("$ProjectRoot/$name").FullName
        '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><rect width="32" height="32" fill="#235470"/></svg>' |
            Set-Content -LiteralPath "$folder/wall.svg" -Encoding ascii
    }
    Invoke-Preparation 'seed' @('--headless','--editor','--import') ''
    $textures=Get-ReleaseTextures $ProjectRoot
    if ($textures.Files.Count -ne 2) { throw 'Expected two distinct texture imports.' }
    $times=@{}
    $bytes=@{}
    foreach ($file in $textures.Files.Keys) {
        $times[$file]=[IO.File]::GetLastWriteTimeUtc($file)
        $bytes[$file]=[IO.File]::ReadAllBytes($file)
    }
    $plugin=[IO.Directory]::CreateDirectory("$ProjectRoot/addons/probe").FullName
    @'
[plugin]
name="Import queue check"
description="One job per canonical source path."
author="Floor Protocol"
version="1.0"
script="probe.gd"
'@ | Set-Content -LiteralPath "$plugin/plugin.cfg" -Encoding ascii
    @'
@tool
extends EditorPlugin

func _enter_tree():
	run.call_deferred()

func run():
	var tree=get_tree()
	var fs=EditorInterface.get_resource_filesystem()
	for i in 3: await tree.process_frame
	while fs.is_scanning(): await tree.process_frame
	var hall="res://hall/wall.svg"
	var room="res://room/wall.svg"
	var uid=ResourceLoader.get_resource_uid(hall)
	if uid<0 or ResourceUID.get_id_path(uid)!=hall:
		push_error("Missing imported UID")
		tree.quit(1)
		return
	var before=[]
	var after=[]
	fs.resources_reimporting.connect(func(paths): before.append_array(paths))
	fs.resources_reimported.connect(func(paths): after.append_array(paths))
	fs.reimport_files(PackedStringArray([hall,room,ResourceUID.id_to_text(uid),hall,room]))
	var ok=true
	for paths in [before,after]:
		ok=ok and paths.size()==2 and hall in paths and room in paths
	print("IMPORT_QUEUE requested=5 before=",before," after=",after," passed=",ok)
	tree.quit(0 if ok else 1)
'@ | Set-Content -LiteralPath "$plugin/probe.gd" -Encoding ascii
    @'
[editor_plugins]
enabled=PackedStringArray("res://addons/probe/plugin.cfg")
'@ | Add-Content -LiteralPath $config -Encoding ascii
    try {
        Invoke-Preparation 'queue' @('--headless','--editor','--quit-after','600') 'IMPORT_QUEUE requested=5 .*passed=true'
    } finally {
        Select-String -LiteralPath "$bakeLogs/queue.log" -Pattern '^IMPORT_QUEUE |SCRIPT ERROR|ERROR:' |
            ForEach-Object Line
        Assert-ReleaseTextures $textures
    }
    foreach ($file in $textures.Files.Keys) {
        if (![Linq.Enumerable]::SequenceEqual($bytes[$file],[IO.File]::ReadAllBytes($file))) {
            throw "Identical import changed output: $file"
        }
        if ([IO.File]::GetLastWriteTimeUtc($file) -ne $times[$file]) {
            throw "Identical import rewrote timestamp: $file"
        }
    }

    # A noncanonical file still has to be rewritten. Only one input differs.
    $hall=[IO.Path]::GetFullPath("$ProjectRoot/hall/wall.svg.import")
    [IO.File]::AppendAllText($hall,"; importer must remove this comment`n")
    Invoke-Preparation 'rewrite' @('--headless','--editor','--quit-after','600') 'IMPORT_QUEUE requested=5 .*passed=true'
    Assert-ReleaseTextures $textures
    foreach ($file in $textures.Files.Keys) {
        if (![Linq.Enumerable]::SequenceEqual($bytes[$file],[IO.File]::ReadAllBytes($file))) {
            throw "Reimport did not restore canonical bytes: $file"
        }
        if (($file -ne $hall) -and ([IO.File]::GetLastWriteTimeUtc($file) -ne $times[$file])) {
            throw "Rewriting one sidecar also touched its neighbor: $file"
        }
    }
    Write-Host 'IMPORT_SIDECARS unchanged=2 rewritten=1 neighbor_unchanged=1'
} finally {
    Wait-EngineFence
    Remove-PreparationTemp $profileRoot
}
