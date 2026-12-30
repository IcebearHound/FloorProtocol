param([string]$GameDirectory = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Assert-Hash($Path, $Expected) {
    $reader = [IO.File]::OpenRead($Path)
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $actual = [BitConverter]::ToString($sha.ComputeHash($reader)).Replace('-', '')
    } finally {
        $reader.Dispose()
        $sha.Dispose()
    }
    if ($actual -ne $Expected) {
        throw "Wrong base or damaged patch: $Path"
    }
}

$manifest = Join-Path $PSScriptRoot 'patch.json'
$m = Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
if ($m.format -ne 1 -or $m.id -notmatch '^[a-z0-9][a-z0-9_-]{0,47}$') { throw 'Invalid patch' }
$root = (Get-Item -LiteralPath $GameDirectory).FullName
$parent = Split-Path -Parent $root
$dest = Join-Path $parent ("FloorProtocol-" + $m.id)
if (Test-Path -LiteralPath $dest) { throw "Already exists: $dest" }
$src = Join-Path $root 'FloorProtocol.pck'
if ([long]$m.cut -lt 104 -or [long]$m.cut -gt (Get-Item -LiteralPath $src).Length) {
    throw 'Invalid base size'
}
Write-Host "Checking FloorProtocol $($m.version) for patch $($m.id)..."
Assert-Hash $src $m.base
$stage = Join-Path $parent ('.fp-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -Path $stage -ItemType Directory
try {
    foreach ($item in $m.runtime) {
        $name = $item.path
        if ($name -notmatch '^(FloorProtocol\.exe|FloorSakura\.exe|ASSET_CREDITS\.md|[^/]+\.dll|licenses/.+)$' -or
            $name -match '[:\\]|(^|/)\.{1,2}(/|$)') { throw "Invalid runtime path: $name" }
        $target = [IO.Path]::GetFullPath((Join-Path $stage $name))
        if (!$target.StartsWith($stage + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid path' }
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy((Join-Path $root $name), $target)
        Assert-Hash $target $item.sha256
    }
    Write-Host 'Creating a separate playable copy...'
    $pack = Join-Path $stage 'FloorProtocol.pck'
    [IO.File]::Copy($src, $pack)
    [IO.File]::SetAttributes($pack, [IO.FileAttributes]::Normal)
    $stream = [IO.File]::OpenWrite($pack)
    try {
        $stream.Position = 32
        $stream.Write([BitConverter]::GetBytes([long]$m.directory), 0, 8)
        $stream.SetLength([long]$m.cut)
        $stream.Position = [long]$m.cut
        $delta = [IO.File]::OpenRead((Join-Path $PSScriptRoot 'delta.bin'))
        try { $delta.CopyTo($stream) } finally { $delta.Dispose() }
    } finally { $stream.Dispose() }
    Assert-Hash $pack $m.target
    [IO.File]::Copy($manifest, (Join-Path $stage 'patch-manifest.json'))
    [IO.Directory]::Move($stage, $dest)
    Write-Host "Ready: $dest\FloorProtocol.exe"
    Write-Host "Original kept at: $root"
} finally {
    if ([IO.Directory]::Exists($stage)) { [IO.Directory]::Delete($stage, $true) }
}
