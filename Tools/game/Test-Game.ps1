[CmdletBinding()]
param(
    [string]$ProjectRoot = (Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot = (Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-1d0a6fe97-fp14/windows-editor/godot.windows.editor.x86_64.exe'),
    [switch]$Play,
    [ValidateSet('gl_compatibility','forward_plus')][string]$Renderer = 'gl_compatibility',
    [ValidateRange(0,2147483647)][int]$GpuIndex,
    [switch]$Loading,
    [switch]$Mapping,
    [switch]$HotPaths,
    [switch]$Guest,
    [ValidateNotNullOrEmpty()][string[]]$Only,
    [ValidateNotNullOrEmpty()][string]$From,
    [switch]$List
)
$ErrorActionPreference = 'Stop'
$pinAdapter = $PSBoundParameters.ContainsKey('GpuIndex')
if ($pinAdapter -and ((!$Play -and !$Loading) -or $Renderer -ne 'forward_plus')) {
    throw 'Use -GpuIndex only with -Play or -Loading and -Renderer forward_plus.'
}
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
. (Join-Path $PSScriptRoot 'Prepare-Game.Stage.ps1')

# Each check receives a private user://, including the simulated save failure.
# Return the failing lines to the terminal before removing the logs and captures.
function Test-Scene([string]$Name, [string]$Expected, [switch]$Window, [string[]]$GameArgs = @()) {
    Wait-EngineFence
    $profileRoot = Join-Path ([IO.Path]::GetTempPath()) ('FloorProtocol-prepare-user-' + [guid]::NewGuid().ToString('N'))
    $bakeLogs = [IO.Directory]::CreateDirectory((Join-Path $profileRoot 'logs')).FullName
    $options = @('--headless')
    if ($Window) {
        $options = @('--rendering-method',$Renderer,'--audio-driver','Dummy','--max-fps','60',
            '--unfocusable','--windowed','--resolution','1440x900','--position','-12000,-12000')
        if ($pinAdapter) { $options += @('--gpu-index',[string]$GpuIndex) }
        if ($Name -eq 'loading_route') { $options += '--disable-vsync' }
        # The editor reports Main::Cleanup using its internal monotonic clock.
        if ($Name -eq 'quality_close') { $options += '--benchmark' }
    }
    $options += @('--quit-after','36000','--script',"res://dev/qa_$Name.gd")
    if ($Window) { $options += @('--','--development','--five-day-dev','--skip-helper-digest') }
    elseif ($GameArgs) { $options += '--' }
    $options += $GameArgs
    if ($Name -eq 'loading_route' -and $GameArgs -contains '--from-home') { $options += '--profile-loading' }
    if ($Name -eq 'quality_close' -and $GameArgs -contains '--apartment') {
        $options += '--profile-loading'
        if (Test-Path -LiteralPath (Join-Path $ProjectRoot "assets/prepared/startup_$Renderer.res")) {
            $options += '--prepared'
        }
    }
    $settings = @{
        FLOOR_PROTOCOL_TEST_LOCAL_ONLY = '1'
        FLOOR_PROTOCOL_QA_DIR = $bakeLogs
        FLOOR_PROTOCOL_QA_TIMING = 'realtime'
        FLOOR_PROTOCOL_CONTINUOUS_MENU_START = '1'
        FLOOR_PROTOCOL_CONTINUOUS_STOP = 'D1-02'
        FLOOR_PROTOCOL_CONTINUOUS_RESULT = (Join-Path $bakeLogs 'route.json')
        FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP = $null
        FLOOR_PROTOCOL_CONTINUOUS_RESUME = $null
        FLOOR_PROTOCOL_CONTINUOUS_FILE = $null
        FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS = $null
    }
    $prior = @{}
    try {
        if ($Name -eq 'task_workflow') { $settings.FLOOR_WORKFLOW_QA = $bakeLogs }
        if ($Name -in @('sakura_tunnel','sakura_desk')) {
            # A disposable, offline stand-in. Never run a player's installed
            # client, read their profile or open a public tunnel during QA.
            $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
            & $compiler /nologo /target:exe "/out:$bakeLogs\frpc.exe" (Join-Path $PSScriptRoot 'FrpcFixture.cs')
            if ($LASTEXITCODE -ne 0) { throw 'Could not compile offline frpc fixture' }
            $probe = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0))
            try { $settings.FLOOR_RELAY_PORT = [string]$probe.Client.LocalEndPoint.Port }
            finally { $probe.Dispose() }
        }
        foreach ($key in $settings.Keys) {
            $prior[$key] = [Environment]::GetEnvironmentVariable($key)
            [Environment]::SetEnvironmentVariable($key,$settings[$key])
        }
        Invoke-Preparation $Name $options $Expected
        if ($Name -in 'registry_entry','quality_close') {
            # Joinery is freed after dressing the desk, so checking owner then is too late.
            $warning=Get-ChildItem -LiteralPath $bakeLogs -Filter '*.log' |
                Select-String -SimpleMatch "will make owner 'Joinery' inconsistent" | Select-Object -First 1
            if ($warning) { throw $warning.Line }
        }
        if ($Name -eq 'quality_close') {
            # _finalize() precedes engine and driver teardown. Use the real process exit.
            $out = Join-Path $bakeLogs "$Name.stdout.log"
            if ($GameArgs -contains '--apartment') {
                $entry = Select-String -LiteralPath $out -Pattern 'REGISTRY_ENTRY .*"errors":\[\].*"regressions":\[\]'
                if (!$entry) { throw 'Missing successful apartment entry' }
                Select-String -LiteralPath $out -Pattern '^ENTRY_FRAME ','^FIRST_SIGHT ','^LOAD_SPAN (entry_facility|startup_lighting|startup_media|home_fit|stage_setup|thermal|boot)/' | ForEach-Object Line
                Write-Host $entry.Line
            }
            $start = @(Select-String -LiteralPath $out -Pattern '^CLOSE_UNIX_MS (\d+)$')
            $tree = @(Select-String -LiteralPath $out -Pattern '^CLOSE_TREE_UNIX_MS (\d+)$')
            if ($start.Count -ne 1 -or $tree.Count -ne 1) { throw 'Missing or ambiguous close timestamps' }
            $ended = Get-Content -LiteralPath (Join-Path $bakeLogs "$Name.exit.json") -Raw | ConvertFrom-Json
            $beginMs = [long]$start[0].Matches[0].Groups[1].Value
            $treeMs = [long]$tree[0].Matches[0].Groups[1].Value
            if ($treeMs -lt $beginMs -or $treeMs -gt $ended.exitUnixMs) { throw 'Close timestamps out of order' }
            $elapsed = $ended.exitUnixMs - $beginMs
            $stage = if ($GameArgs -contains '--apartment') { 'apartment' } elseif ($GameArgs -contains '--during-read') { 'street_read' } else { 'menu' }
            Write-Host "CLOSE_PROCESS_MS $elapsed stage=$stage"
            Write-Host "CLOSE_AFTER_TREE_MS $($ended.exitUnixMs - $treeMs) stage=$stage"
            $cleanup = Select-String -LiteralPath $out -Pattern 'Main::Cleanup:\s+([\d.]+) msec\.' | Select-Object -Last 1
            if ($cleanup) { Write-Host "CLOSE_ENGINE_CLEANUP_MS $($cleanup.Matches[0].Groups[1].Value)" }
            Select-String -LiteralPath $out -Pattern 'FP8::([A-Za-z]+):\s+([\d.]+) msec\.' | ForEach-Object {
                Write-Host "CLOSE_NATIVE_MS $($_.Matches[0].Groups[1].Value)=$($_.Matches[0].Groups[2].Value)"
            }
            # An unchanged cache need not be written. Only use the isolated
            # profile's last write as a landmark, not as a write duration.
            $cache = @(Get-ChildItem -LiteralPath (Join-Path $profileRoot "$Name/appdata") -Filter 'pipelines.forward_plus.*.cache' -File -Recurse)
            if ($cache.Count -eq 1) {
                $stamp = ([DateTimeOffset]$cache[0].LastWriteTimeUtc).ToUnixTimeMilliseconds()
                if ($stamp -gt $treeMs -and $stamp -le $ended.exitUnixMs) {
                    Write-Host "CLOSE_PSO_STAMP since_tree_ms=$($stamp - $treeMs) until_exit_ms=$($ended.exitUnixMs - $stamp) bytes=$($cache[0].Length)"
                }
            }
        }
        Select-String -LiteralPath (Join-Path $bakeLogs "$Name.stdout.log") -Pattern $Expected,'^LOAD_METRICS ','^FITTING_PATTERNS ','^MATERIAL_QUEUE ','^LOAD_SPAN home_fit/','^PASS grid_','^SKYLINE_BATCHES ','^QUALITY_CLOSE ','^CLOSE_DESKTOP_MS ','^CLOSE_DEVICE ' | ForEach-Object Line
    } catch {
        Get-ChildItem -LiteralPath $bakeLogs -Filter '*.log' |
            Select-String -Pattern 'ERROR:|FAIL|Assertion failed|RID allocations|leaked at exit' |
            Select-Object -First 12 | ForEach-Object { Write-Warning $_.Line }
        $out = Join-Path $bakeLogs "$Name.stdout.log"
        if (Test-Path -LiteralPath $out) { Get-Content -LiteralPath $out -Tail 4 | Write-Host }
        throw "Check failed: $Name. Expected: $Expected"
    } finally {
        foreach ($key in $prior.Keys) { [Environment]::SetEnvironmentVariable($key,$prior[$key]) }
        # Once our own renderer exits, another session starting elsewhere
        # must not keep this test's save and shader cache alive.
        try { Wait-EngineFence -OwnedLog (Join-Path $bakeLogs "$Name.log") } finally { Remove-PreparationTemp $profileRoot }
    }
}

# Build the list first so a typo never launches the wrong tests. Arguments
# distinguish variants that share a driver, e.g. quality_close:apartment.
$checks = [ordered]@{}
function Add-Check([string]$Name, [string]$Expected, [switch]$Window, [string[]]$GameArgs = @()) {
    $id = (@($Name) + ($GameArgs -replace '^--','')) -join ':'
    $checks.Add($id, @{ Name=$Name; Expected=$Expected; Window=$Window; GameArgs=$GameArgs })
}

Add-Check 'animation_import' 'ANIMATION_IMPORT sampled=8 failures=\[\]'
Add-Check 'loader_handoff' 'LOADER_HANDOFF stages=8 reads=\d+ failures=0'
Add-Check 'route_bearing' 'ROUTE_BEARING [1-9]\d* checks; failures=0'
if ($HotPaths) {
    Add-Check 'remote_walk' 'REMOTE_WALK checks=[1-9]\d* failures=0'
    Add-Check 'support_order' 'MOVING_JUMP checks=[1-9]\d* failures=0'
    # Verify the work we can skip without relying on machine-specific clocks.
    Add-Check 'script_reuse' 'SCRIPT_REUSE passes=2 failures=0'
    Add-Check 'print_roll' 'PRINT_ROLL [1-9]\d* checks 0 failures'
    Add-Check 'aim_candidates' 'AIM_CANDIDATES [1-9]\d* checks 0 failures'
    Add-Check 'second_wind' 'SECOND_WIND [1-9]\d* checks 0 failures'
    Add-Check 'slat_record' 'SLAT_RECORD [1-9]\d* checks 0 failures'
    Add-Check 'team_slap' 'TEAM_SLAP [1-9]\d* checks 0 failures'
    Add-Check 'slap_pose' 'SLAP_POSE [1-9]\d* checks 0 failures'
    Add-Check 'door_motion' 'DOOR_MOTION [1-9]\d* checks 0 failures'
    Add-Check 'east_gate_party' 'EAST_GATE_PARTY [1-9]\d* checks 0 failures'
    Add-Check 'quality_stream' 'QUALITY_STREAM checks=[1-9]\d* failures=0'
    Add-Check 'static_shadow_batches' 'SHADOW_BATCH_QA checks=[1-9]\d* failures=0'
    Add-Check 'lift_landings' 'LIFT_LANDINGS [1-9]\d* checks 0 failures'
    Add-Check 'well_idle' 'WELL_IDLE [1-9]\d* checks 0 failures'
    Add-Check 'board_idle' 'BOARD_IDLE [1-9]\d* checks 0 failures'
    Add-Check 'task_workflow' 'TASK_WORKFLOW_RESULT [1-9]\d* checks; 0 failures'
    Add-Check 'settings_search' 'SETTINGS_SEARCH [1-9]\d* checks 0 failures'
    Add-Check 'inventory_projection' 'INVENTORY_PROJECTION [1-9]\d* checks 0 failures'
    Add-Check 'equipment_binding' 'BINDING_COMPLETE checks=[1-9]\d* samples=[1-9]\d* failures=0'
    Add-Check 'replay_motion' 'REPLAY_MOTION [1-9]\d* frames 0 failures'
    Add-Check 'skyline_lods' 'SKYLINE_LODS [1-9]\d* checks 0 failures'
}
if ($Guest) {
    # One local ENet pair per case. The host must observe the gesture;
    # the public projection must not reveal private inventory or identity.
    foreach ($case in 'guest_enet','guest_links','guest_crease','guest_dawn') {
        Add-Check $case 'CLOSE_CALL_ENET [1-9]\d* checks, failures=\[\]'
    }
}
if ($Mapping) {
    Add-Check 'sakura_tunnel' 'SAKURA_FRP [1-9]\d* checks; failures=0'
    Add-Check 'sakura_desk' 'RELAY_END side=host checks=[1-9]\d* failures=0' -Window -GameArgs '--relay-host'
}
if ($Play) {
    if ($Renderer -eq 'gl_compatibility') {
        Add-Check 'local_light_sets' 'LOCAL_LIGHT_SETS 200 checks 0 failures' -Window
        Add-Check 'registry_entry' 'REGISTRY_ENTRY .*"errors":\[\].*"regressions":\[\]' -Window
    } else {
        Add-Check 'shadow_reuse' 'SHADOW_REUSE 11 checks 0 failures' -Window
        if (!$Loading) { Add-Check 'quality_close' 'CLOSE_TREE_MS \d+ failures=0' -Window }
        # Extend the existing real entry rather than loading the apartment twice.
        Add-Check 'quality_close' 'CLOSE_TREE_MS \d+ failures=0' -Window -GameArgs '--apartment'
    }
    Add-Check 'deposit_imprint' 'IMPRINT \d+ failures=0' -Window
    Add-Check 'solo_clock' 'HALLWAY [1-9]\d* checks; 0 failures' -Window
    Add-Check 'five_day_continuous' 'FIVE_DAY_CONTINUOUS \d+ checks 0 failures event=D1-02' -Window
}
if ($Loading) {
    # Each call has its own user directory; no screenshot readback in timings.
    Add-Check 'shutdown_save_guards' 'EXIT_NETWORK_LEAVE_GUARD passed=true'
    Add-Check 'street_read' 'STREET_RESTART true'
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot 'assets/prepared/startup_forward_plus.res')) {
        Add-Check 'street_read' 'STREET_RESTART true' -GameArgs '--prepared'
    }
    if ($Renderer -eq 'forward_plus') {
        Add-Check 'shutdown_save_guards' 'EXIT_BEFORE_FIRST_DRAW passed=true' -Window -GameArgs '--before-first-draw'
        Add-Check 'quality_close' 'CLOSE_TREE_MS \d+ failures=0' -Window -GameArgs '--during-read'
    }
    Add-Check 'night_windows' 'PASS loading sheet size and input' -Window
    Add-Check 'registry_entry' 'PASS close before Main while room worker is active' -Window -GameArgs '--close-during-read'
    Add-Check 'registry_entry' 'PASS office close joined services without starting a round' -Window -GameArgs '--close-during-office'
    Add-Check 'registry_entry' 'PASS closing during shared preload' -Window -GameArgs '--close-during-preload'
    Add-Check 'loading_cancel_steps' 'CANCEL_STEPS checks=\d+ failures=0' -Window -GameArgs '--prepared'
    Add-Check 'loading_route' 'TRAVEL_RESULT \[\]' -Window -GameArgs '--prepared','--grid'
    Add-Check 'loading_route' 'TRAVEL_RESULT \[\]' -Window -GameArgs '--from-home'
    foreach ($destination in 'intake','facility') {
        Add-Check 'loading_route' 'TRAVEL_RESULT \[\]' -Window -GameArgs '--prepared',"--from-$destination"
    }
}

if ($Only -and $From) { throw 'Choose either -Only or -From.' }
$ids = @($checks.Keys)
foreach ($id in @($Only) + @($From)) {
    if ($id -and $id -notin $ids) { throw "Unknown check: $id. Use -List with the same switches and renderer." }
}
if ($Only) { $ids = @($ids | Where-Object { $_ -in $Only }) }
if ($From) {
    $first = $ids.IndexOf(($ids -eq $From)[0])
    $ids = @($ids[$first..($ids.Count - 1)])
}
if ($List) { $ids; return }
$Godot = (Resolve-Path -LiteralPath $Godot).Path
foreach ($id in $ids) {
    Write-Host "CHECK $id"
    $check = $checks[$id]
    Test-Scene @check
}
if ($Only -or $From) { Write-Host "Selected checks passed: $($ids.Count) of $($checks.Count)." }
else { Write-Host 'Floor Protocol checks passed.' }
