<#
.SYNOPSIS
重制 CAM 01 监控录像，或沿用旧流程从授权母版制作广播。
.DESCRIPTION
Windows x64、PowerShell 7，以下命令在仓库根目录执行。
只更新监控：按 Tools/game/GodotDevelopment.md 安装并首次导入 4.9.dev.floorprotocol11.1d0a6fe97；
确认 assets/menu_cg/cctv.mp4 已从 LFS 取回（复用其中 12 秒 AAC 原声）。首次安装命令行编码器：
  py -3.12 -m pip install --only-binary=:all: --no-deps --target Tools/broadcast-video/vendor imageio-ffmpeg==0.6.0
关闭游戏和编辑器，在有图形设备的桌面运行：
  pwsh -File Tools/game/Prepare-CGMedia.ps1 -MonitorOnly
完成后重新导入工程，核对主菜单电视和「昨夜 · 楼道监控」。本命令只替换
cctv.mp4、cctv_atlas.png、impostor_overlay.png 和 menu_cg/source-manifest.json，
不修改 .uid / .import，不需要广播母版，也不出包。
.PARAMETER RenderMonitor
旧全量入口：监控和四档广播一起做。无参数时仍只编码四档广播、保留监控。
这两种模式都要另备 Build/broadcast-video-v19 下四份已授权的 *_tv_4x3_clean.mp4。
.PARAMETER ProjectRoot
可选：已导入的独立工程目录。输出须为该工程自己的目录，不可用指向原工程的链接。
#>
[CmdletBinding(DefaultParameterSetName='Broadcast')]
param(
    [Parameter(ParameterSetName='Broadcast')][switch]$RenderMonitor,
    [Parameter(ParameterSetName='Monitor')][switch]$MonitorOnly,
    [string]$ProjectRoot=(Join-Path $PSScriptRoot '../../Build/floor-protocol')
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$ProjectRoot=(Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot=Join-Path $repo 'Build/tools/godot-4.9-dev-1d0a6fe97-fp11/windows-editor/godot.windows.editor.x86_64.exe'
$ffmpeg=Join-Path $repo 'Tools/broadcast-video/vendor/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v7.1.exe'
$assets=Join-Path $ProjectRoot 'assets'
$current=Join-Path $assets 'menu_cg/cctv.mp4'
$index=Join-Path $assets 'menu_cg/source-manifest.json'
$render=$MonitorOnly -or $RenderMonitor

function Invoke-Codec([string]$Label,[string[]]$Options) {
    & $ffmpeg -nostdin -hide_banner -loglevel error -xerror @Options
    if ($LASTEXITCODE -ne 0) { throw "$Label failed (FFmpeg exit $LASTEXITCODE)." }
}

function New-Monitor([string]$Movie) {
    # Probe the actual audio packets, not the duration of the video track.
    if ([IO.File]::Exists($current)) {
        $audio=Invoke-Codec 'CCTV audio' @('-progress','pipe:1','-i',$current,'-map','0:a:0','-c:a','copy','-f','null','-')
        if ($audio -notcontains 'out_time_us=12000000') { throw "Expected 12 s of original CCTV audio: $current" }
        $source=@('-i',$current,'-map','0:v:0','-map','1:a:0')
        $sound=@('-c:a','copy')
    } elseif ($MonitorOnly) {
        throw "Restore the original CCTV recording with its audio before using -MonitorOnly: $current"
    } else {
        # Legacy -RenderMonitor could bootstrap a missing clip from FilmSound.
        $source=@('-map','0:v:0','-map','0:a:0')
        $sound=@('-c:a','aac','-b:a','128k')
    }
    $avi=Join-Path $work 'cctv.avi'
    $bakeLogs=[IO.Directory]::CreateDirectory((Join-Path $work 'logs')).FullName
    $profileRoot=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-'+[guid]::NewGuid().ToString('N'))
    try {
        Invoke-Preparation 'cctv' @('--rendering-method','gl_compatibility','--audio-driver','Dummy',
            '--windowed','--unfocusable','--position','-10330,-10330','--disable-vsync','--resolution','960x540',
            '--fixed-fps','24','--write-movie',$avi,'--script','res://dev/render_menu_cctv.gd') '960.540 @ 24 FPS'
    } catch {
        foreach ($file in Get-ChildItem -LiteralPath $bakeLogs -Filter '*.log') {
            Get-Content -LiteralPath $file.FullName -Tail 12 | Write-Warning
        }
        throw
    } finally {
        Remove-PreparationTemp $profileRoot
    }
    Invoke-Codec 'CCTV encode' (@('-i',$avi)+$source+@('-t','12','-vf','scale=960:540:in_range=full:out_range=tv,setsar=1',
        '-color_range','tv','-c:v','libx264','-preset','medium','-crf','24','-g','24','-threads','4','-pix_fmt','yuv420p')+
        $sound+@('-movflags','+faststart',$Movie))
    $check=Invoke-Codec 'CCTV decode' @('-progress','pipe:1','-i',$Movie,'-map','0:v:0','-map','0:a:0','-f','null','-')
    if ($check -notcontains 'frame=288' -or $check -notcontains 'out_time_us=12000000') {
        throw 'CCTV must decode to 288 frames in 12 seconds.'
    }
    # Same 4:3 framing as the CRT shader. Always derive both from the final clip.
    Invoke-Codec 'CCTV atlas' @('-i',$Movie,'-t','12','-vf','fps=4,scale=256:144,crop=192:144,tile=8x6',
        '-frames:v','1',(Join-Path $work 'cctv_atlas.png'))
    Invoke-Codec 'CCTV ghost' @('-ss','4.75','-i',$Movie,'-vf','scale=640:360,crop=480:360',
        '-frames:v','1',(Join-Path $work 'impostor_overlay.png'))
}

function Publish-Media([string[]]$Paths) {
    # The temp volume need not be the project volume. Swap each completed
    # file with a sibling; keep the previous members until the index commits.
    $suffix='.'+[guid]::NewGuid().ToString('N')
    $installed=[Collections.Generic.Stack[string]]::new()
    try {
        foreach ($path in $Paths) {
            $from=Join-Path $work ([IO.Path]::GetFileName($path))
            $dest=Join-Path $assets $path
            if ([IO.FileInfo]::new($from).Length -lt 1) { throw "Empty product: $from" }
            $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            $temp=$dest+$suffix+'.tmp'
            try {
                [IO.File]::Copy($from,$temp)
                if ([IO.File]::Exists($dest)) { [IO.File]::Replace($temp,$dest,$dest+$suffix+'.bak') }
                else { [IO.File]::Move($temp,$dest) }
                $installed.Push($dest)
            } finally { [IO.File]::Delete($temp) }
        }
    } catch {
        $cause=$_
        $failed=@()
        foreach ($dest in $installed) {
            $backup=$dest+$suffix+'.bak'
            try {
                if ([IO.File]::Exists($backup)) { [IO.File]::Replace($backup,$dest,[NullString]::Value) }
                else { [IO.File]::Delete($dest) }
            } catch { $failed+="$dest (backup: $backup): $_" }
        }
        if ($failed.Count) { throw "Publication failed: $cause. Manual recovery required: $failed" }
        throw "Publication cancelled; previous products restored. Cause: $cause"
    }
    foreach ($dest in $installed) { [IO.File]::Delete($dest+$suffix+'.bak') }
}

if (!(Test-Path -LiteralPath $ffmpeg -PathType Leaf)) { throw "Install imageio-ffmpeg==0.6.0 as described in Get-Help $PSCommandPath." }
$directories=@($ProjectRoot,$assets,(Join-Path $assets 'menu_cg'))
if ($render) { $directories+=@((Join-Path $assets 'menu_registry'),(Join-Path $assets 'menu_registry/Television')) }
foreach ($dir in $directories) {
    if ([IO.Directory]::Exists($dir) -and [IO.File]::GetAttributes($dir).HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw "Refusing to write through an asset link: $dir"
    }
}
if ($MonitorOnly -or [IO.File]::Exists($index)) {
    $manifest=Get-Content -LiteralPath $index -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
} else { $manifest=[ordered]@{backend='EIRTeam.FFmpeg v1.1.4 / FFmpeg';clips=[ordered]@{}} }
if (!$render -and ![IO.File]::Exists($current)) { throw "Missing CG film: $current" }
if (!$MonitorOnly) {
    $broadcast=Get-Content -LiteralPath (Join-Path $assets 'five-day/broadcast-v19/source-manifest.json') -Raw -Encoding utf8 | ConvertFrom-Json
    $sources=[ordered]@{}
    foreach ($kind in 'main','night','correction','morning') {
        $sources[$kind]="Build/broadcast-video-v19/$($kind)_tv_4x3_clean.mp4"
        if (!(Test-Path -LiteralPath (Join-Path $repo $sources[$kind]) -PathType Leaf)) { throw "Missing source: $($sources[$kind])" }
    }
}

$work=Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-'+[guid]::NewGuid().ToString('N'))
$null=[IO.Directory]::CreateDirectory($work)
try {
    $outputs=@()
    if ($render -or !$manifest.clips.cctv.sha256) {
        $movie=$current
        if ($render) {
            $movie=Join-Path $work 'cctv.mp4'
            New-Monitor $movie
            $outputs+=@('menu_cg/cctv.mp4','menu_registry/Television/cctv_atlas.png','menu_registry/Television/impostor_overlay.png')
        }
        $manifest.clips.cctv=[ordered]@{duration=12;source='res://dev/render_menu_cctv.gd; existing repair_surveillance_cg and surveillance_impostor'
            file='cctv.mp4';sha256=(Get-FileHash -LiteralPath $movie -Algorithm SHA256).Hash
            operation='H.264 CRF 24, 24 fps, GOP 24; limited-range YUV420P; faststart'}
    }
    if (!$MonitorOnly) {
        foreach ($kind in $sources.Keys) {
            $source=Join-Path $repo $sources[$kind]
            $movie=Join-Path $work "$kind.mp4"
            Invoke-Codec $kind @('-i',$source,'-vf','fps=24','-c:v','libx264','-preset','medium','-crf','24','-g','48',
                '-threads','4','-pix_fmt','yuv420p','-c:a','copy','-movflags','+faststart',$movie)
            $manifest.clips[$kind]=[ordered]@{source=$sources[$kind];source_sha256=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
                operation='H.264 CRF 24, 24 fps, GOP 48; unchanged audio; faststart';file="$kind.mp4"
                duration=$broadcast.clips.$kind.duration;sha256=(Get-FileHash -LiteralPath $movie -Algorithm SHA256).Hash}
            $outputs+="menu_cg/$kind.mp4"
        }
    }
    [IO.File]::WriteAllText((Join-Path $work 'source-manifest.json'),($manifest | ConvertTo-Json -Depth 10),[Text.UTF8Encoding]::new($false))
    if ($render) { Wait-EngineFence }
    Publish-Media ($outputs+'menu_cg/source-manifest.json')
    Write-Output "CG prepared: $($outputs -join ', '). No game export."
} finally {
    Remove-PreparationTemp $work
}
