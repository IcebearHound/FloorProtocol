[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '../../../Build/tools'),
    [string]$Go = (Join-Path $PSScriptRoot '../../../Build/tools/go1.26.12/bin/go.exe'),
    [switch]$Notices
)
$ErrorActionPreference = 'Stop'
$Go = (Resolve-Path -LiteralPath $Go).Path
$output = [IO.Directory]::CreateDirectory($OutputDirectory).FullName
$oldToolchain = $env:GOTOOLCHAIN
Push-Location $PSScriptRoot
try {
    $env:GOTOOLCHAIN = 'local'
    $version = & $Go version
    if ($LASTEXITCODE -or $version -ne 'go version go1.26.12 windows/amd64') {
        throw 'FloorSakura requires Go 1.26.12 for Windows amd64. See Tools/game/sakura/README.md.'
    }
    & $Go build -mod=readonly -trimpath -buildvcs=false -ldflags '-s -w' -o (Join-Path $output 'FloorSakura.exe') .
    if ($LASTEXITCODE) { throw 'Could not build the local SakuraFrp bridge.' }
    if ($Notices) {
        $dir = [IO.Directory]::CreateDirectory((Join-Path $output 'licenses/FloorSakura')).FullName
        Copy-Item -LiteralPath (Join-Path (& $Go env GOROOT) 'LICENSE') -Destination (Join-Path $dir 'Go.txt')
        $modules = & $Go list -mod=readonly -deps -f '{{if .Module}}{{if not .Module.Main}}{{.Module.Path}}|{{.Module.Dir}}{{end}}{{end}}' .
        if ($LASTEXITCODE -or !$modules) { throw 'Cannot enumerate FloorSakura dependencies.' }
        foreach ($line in ($modules | Sort-Object -Unique)) {
            $name,$folder = $line.Split('|')
            $notice = $name.Replace('/','-') + '.txt'
            Copy-Item -LiteralPath (Join-Path $folder 'LICENSE') -Destination (Join-Path $dir $notice)
        }
    }
} finally {
    Pop-Location
    $env:GOTOOLCHAIN = $oldToolchain
}
