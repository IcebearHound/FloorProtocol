function Resolve-GameReleaseTemplate([string]$ProjectRoot,[string]$Godot,[string]$ExportPreset,[string]$Version) {
    $resolver=Join-Path $PSScriptRoot 'resolve_release_template.gd'
    $selection=@($ExportPreset)
    if ($Version) { $selection += @('--release-version',$Version) }
    $lines=@(& $Godot --headless --path $ProjectRoot --script $resolver -- @selection 2>&1)
    $code=$LASTEXITCODE
    $selected=@($lines | ForEach-Object { [string]$_ } | Where-Object { $_ -like 'RELEASE_TEMPLATE_SELECTED *' })
    if ($code -ne 0 -or $selected.Count -ne 1 -or (($lines -join "`n") -match 'ERROR:|leaked at exit')) {
        throw "Cannot resolve the actual release template for '$ExportPreset'. $($lines -join [Environment]::NewLine)"
    }
    return (Resolve-Path -LiteralPath $selected[0].Substring('RELEASE_TEMPLATE_SELECTED '.Length)).Path
}
