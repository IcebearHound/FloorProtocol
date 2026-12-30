# Interactive source previews only. Never start the game with a partially
# imported script graph: a failed preload can leave callable but broken scripts.
param(
    [Parameter(Mandatory)][string]$Godot,
    [string]$ProjectRoot
)
$ErrorActionPreference='Stop'
# Windows PowerShell 5.1 -File sets PSScriptRoot after binding script parameters.
if (!$PSBoundParameters.ContainsKey('ProjectRoot')) { $ProjectRoot=Join-Path $PSScriptRoot '../../Build/floor-protocol' }
$ProjectRoot=(Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot=(Resolve-Path -LiteralPath $Godot).Path

function Find-MissingImport {
    $cache=[IO.DirectoryInfo]::new("$ProjectRoot/.godot/imported")
    if (!$cache.Exists) { return $cache.FullName }
    $available=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $cache.EnumerateFiles()) {
        if ($file.Length) { $null=$available.Add($file.Name) }
    }
    # Reuse unchanged remaps without opening thousands of sidecars per launch.
    # Always check the actual output names, even if only one .ctex disappeared.
    $index="$ProjectRoot/.godot/preview-remaps.txt"
    $known=@{}
    if ([IO.File]::Exists($index)) {
        foreach ($line in [IO.File]::ReadLines($index)) {
            $key,$names=$line.Split('|')
            if ($names) { $known[$key]=$names }
        }
    }
    $updated=[Collections.Generic.List[string]]::new()
    $changed=$false
    foreach ($dir in 'assets','huaiyin_v6') {
        $base=[IO.DirectoryInfo]::new("$ProjectRoot/$dir")
        if (!$base.Exists) { continue }
        foreach ($file in $base.EnumerateFiles('*.import',[IO.SearchOption]::AllDirectories)) {
            $key=$file.FullName.Substring($ProjectRoot.Length)+':'+$file.LastWriteTimeUtc.Ticks+':'+$file.Length
            $names=$known[$key]
            if (!$names) {
                $changed=$true
                $settings=[IO.File]::ReadAllText($file.FullName)
                if ($settings -match '(?m)^valid=false\r?$') { return $file.FullName }
                $names=foreach ($path in [regex]::Matches($settings,'(?m)^path(?:\.[\w.]+)?="res://\.godot/imported/([^"/]+)"')) {
                    $path.Groups[1].Value
                }
                if (!$names) {
                    if ($settings -notmatch '(?m)^importer="(keep|skip)"\r?$') { return $file.FullName }
                    $names='-' # keep/skip does not generate an imported file.
                }
            }
            foreach ($name in $names) {
                if ($name -ne '-' -and !$available.Contains($name)) { return $file.FullName }
            }
            $updated.Add($key+'|'+($names -join '|'))
        }
    }
    if ($changed) { [IO.File]::WriteAllLines($index,$updated) }
}

# A second shortcut must not start in the middle of another import.
$bakeLogs=[IO.Directory]::CreateDirectory("$ProjectRoot/qa/preview-import").FullName
$lock=[IO.FileStream]::new("$bakeLogs/import.lock",[IO.FileMode]::OpenOrCreate,
    [IO.FileAccess]::Write,[IO.FileShare]::None,4096,[IO.FileOptions]::DeleteOnClose)
try {
    $missing=Find-MissingImport
    if (!$missing) { return }
    Write-Host "Missing Godot import: $missing"
    Write-Host 'Close any running preview or editor to let Godot update the cache.'
    . (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
    Wait-EngineFence
    $textures=Get-ReleaseTextures $ProjectRoot
    $profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
    try {
        Invoke-Preparation 'import' @('--headless','--editor','--import') ''
        # Import does not open the user's last scene tabs. Check the actual
        # game entry even on a clean checkout with no editor layout.
        Invoke-Preparation 'entry' @('--headless','--check-only','--script','res://scripts/game.gd') ''
    }
    finally {
        try { Assert-ReleaseTextures $textures }
        finally { Remove-PreparationTemp $profileRoot }
    }
    $missing=Find-MissingImport
    if ($missing) { throw "Still missing after import: $missing. Check Git LFS and $bakeLogs." }
} finally {
    $lock.Dispose()
}
