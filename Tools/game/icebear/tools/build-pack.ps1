param([string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!$OutputDirectory) { $OutputDirectory = Join-Path $root 'dist' }
$target = Join-Path $OutputDirectory 'Pack.exe'
New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
& $compiler /nologo /utf8output /codepage:65001 /platform:x64 /optimize+ /target:exe "/out:$target" /r:System.Web.Extensions.dll /r:System.IO.Compression.dll (Join-Path $root 'tools\Pack.cs') (Join-Path $root 'src\Format.cs')
if ($LASTEXITCODE -ne 0) {throw 'Pack compilation failed.'}
Write-Output $target
