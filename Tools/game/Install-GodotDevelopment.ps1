#Requires -Version 7.4
[CmdletBinding(DefaultParameterSetName='Pinned')]
param(
    [Parameter(ParameterSetName='Run', Mandatory)]
    [ValidateRange('Positive')][long]$RunId,
    [Parameter(ParameterSetName='Latest', Mandatory)]
    [switch]$Latest
)
$ErrorActionPreference='Stop'
$repo='godotengine/godot'
$workflow=33869182
$pinned='f2547cfeeaad81e43a4537c58ee5b27f2eaa19d7'
$tools=[IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot '../../Build/tools')).FullName

function Read-GodotCI([string]$Resource) {
    $data=gh api --hostname github.com "repos/$repo/actions/$Resource"
    if ($LASTEXITCODE) { throw "Cannot read $Resource. Check gh auth status --hostname github.com." }
    $data | ConvertFrom-Json
}

function Assert-Pair([string]$Folder,[string]$Revision) {
    foreach ($file in 'windows-editor/godot.windows.editor.x86_64.exe',
                      'windows-template/godot.windows.template_release.x86_64.exe',
                      'windows-template/godot.windows.template_release.x86_64.console.exe') {
        if (!(Test-Path -LiteralPath (Join-Path $Folder $file) -PathType Leaf)) {
            throw "Missing $file in $Folder. Existing installations are never overwritten."
        }
    }
    foreach ($entry in 'windows-editor/godot.windows.editor.x86_64.exe',
                       'windows-template/godot.windows.template_release.x86_64.console.exe') {
        $version=& (Join-Path $Folder $entry) --headless --version
        if ($LASTEXITCODE -or "$version".Trim() -ne "4.9.dev.gh.$Revision") {
            throw "Expected 4.9.dev.gh.$Revision; found '$version' in $Folder/$entry."
        }
    }
}

if ($PSCmdlet.ParameterSetName -eq 'Pinned') {
    $RunId=48828007627
    $local=Join-Path $tools "godot-4.9-dev-$($pinned.Substring(0,9))"
    if (Test-Path -LiteralPath $local) {
        Assert-Pair $local $pinned.Substring(0,9)
        return $local
    }
}
if ($Latest) {
    $runs=Read-GodotCI "workflows/$workflow/runs?branch=master&event=push&status=success&per_page=1"
    $RunId=$runs.workflow_runs[0].id
    if (!$RunId) { throw 'No successful master build.' }
}
$run=Read-GodotCI "runs/$RunId"
if ($run.id -ne $RunId -or $run.workflow_id -ne $workflow -or $run.path -ne '.github/workflows/runner.yml' -or
    $run.repository.full_name -ne $repo -or $run.head_repository.full_name -ne $repo -or
    $run.event -ne 'push' -or $run.head_branch -ne 'master' -or $run.conclusion -ne 'success' -or
    $run.status -ne 'completed' -or $run.head_sha -notmatch '^[0-9a-f]{40}$' -or
    ($PSCmdlet.ParameterSetName -eq 'Pinned' -and $run.head_sha -ne $pinned)) {
    throw "Run $RunId is not a successful official Godot master build ($($run.status) $($run.conclusion))."
}
$rev=$run.head_sha.Substring(0,9)
$target=Join-Path $tools "godot-4.9-dev-$rev"
if (Test-Path -LiteralPath $target) {
    Assert-Pair $target $rev
    return $target
}

$list=Read-GodotCI "runs/$RunId/artifacts?per_page=100"
$staging=New-Item -ItemType Directory -Path (Join-Path $tools ('.godot-setup-'+[guid]::NewGuid().ToString('N')))
try {
    foreach ($name in 'windows-editor','windows-template') {
        $items=@($list.artifacts | Where-Object { $_.name -eq $name })
        $item=$items[0]
        if ($items.Count -ne 1 -or $item.expired -or $item.workflow_run.id -ne $RunId -or
            $item.workflow_run.head_sha -ne $run.head_sha -or $item.digest -notmatch '^sha256:[0-9a-f]{64}$') {
            throw "No unexpired, verifiable $name for run $RunId. Reuse a matching local installation."
        }
        Write-Host "Downloading $name from $repo run $RunId ($rev)"
        $archive=Join-Path $staging.FullName "$name.zip"
        # PowerShell 7.4+ preserves native stdout bytes when redirecting to a file.
        gh api --hostname github.com "repos/$repo/actions/artifacts/$($item.id)/zip" > $archive
        if ($LASTEXITCODE -or "sha256:$((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash)" -ne $item.digest) {
            throw "Download or GitHub artifact integrity check failed: $name."
        }
        Expand-Archive -LiteralPath $archive -DestinationPath (Join-Path $staging.FullName $name)
        Remove-Item -LiteralPath $archive
    }
    Assert-Pair $staging.FullName $rev
    if ($staging.Parent.FullName -ne $tools -or [IO.Path]::GetDirectoryName($target) -ne $tools) {
        throw 'Unexpected engine directory.'
    }
    [IO.Directory]::Move($staging.FullName,$target)
    $target
} finally {
    if ($staging.Parent.FullName -eq $tools -and $staging.Name -match '^\.godot-setup-[0-9a-f]{32}$' -and
        (Test-Path -LiteralPath $staging.FullName)) {
        Remove-Item -LiteralPath $staging.FullName -Recurse -Force
    }
}
