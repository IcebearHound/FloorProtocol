[CmdletBinding()]
param(
    [string]$ProjectRoot = (Join-Path $PSScriptRoot '../../Build/floor-protocol'),
    [string]$Godot = (Join-Path $PSScriptRoot '../../Build/tools/godot-4.9-dev-1d0a6fe97-fp7/windows-editor/godot.windows.editor.x86_64.exe'),
    [switch]$Play,
    [ValidateSet('gl_compatibility','forward_plus')][string]$Renderer = 'gl_compatibility',
    [ValidateRange(0,2147483647)][int]$GpuIndex,
    [switch]$Loading,
    [switch]$Mapping,
    [switch]$HotPaths,
    [switch]$Guest
)
$ErrorActionPreference = 'Stop'
$pinAdapter = $PSBoundParameters.ContainsKey('GpuIndex')
if ($pinAdapter -and ((!$Play -and !$Loading) -or $Renderer -ne 'forward_plus')) {
    throw 'Use -GpuIndex only with -Play or -Loading and -Renderer forward_plus.'
}
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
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
    }
    $options += @('--quit-after','36000','--script',"res://dev/qa_$Name.gd")
    if ($Window) { $options += @('--','--development','--five-day-dev','--skip-helper-digest') }
    elseif ($GameArgs) { $options += '--' }
    $options += $GameArgs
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
        if ($Name -eq 'quality_close') {
            # _finalize() precedes engine and driver teardown. Use the real process exit.
            $out = Join-Path $bakeLogs "$Name.stdout.log"
            if ($GameArgs -contains '--apartment') {
                $entry = Select-String -LiteralPath $out -Pattern 'REGISTRY_ENTRY .*"errors":\[\].*"regressions":\[\]'
                if (!$entry) { throw 'Missing successful apartment entry' }
                Write-Host $entry.Line
            }
            $start = Select-String -LiteralPath $out -Pattern '^CLOSE_UNIX_MS (\d+)'
            if (!$start) { throw 'Missing close timestamp' }
            $ended = Get-Content -LiteralPath (Join-Path $bakeLogs "$Name.exit.json") -Raw | ConvertFrom-Json
            $elapsed = $ended.exitUnixMs - [long]$start.Matches[0].Groups[1].Value
            $stage = if ($GameArgs -contains '--apartment') { 'apartment' } elseif ($GameArgs -contains '--during-read') { 'street_read' } else { 'menu' }
            Write-Host "CLOSE_PROCESS_MS $elapsed stage=$stage"
        }
        Select-String -LiteralPath (Join-Path $bakeLogs "$Name.stdout.log") -Pattern $Expected,'^LOAD_METRICS ','^PASS grid_','^SKYLINE_BATCHES ','^QUALITY_CLOSE ','^CLOSE_DESKTOP_MS ' | ForEach-Object Line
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

Test-Scene 'animation_import' 'ANIMATION_IMPORT sampled=8 failures=\[\]'
Test-Scene 'loader_handoff' 'LOADER_HANDOFF stages=8 reads=\d+ failures=0'
Test-Scene 'route_bearing' 'ROUTE_BEARING [1-9]\d* checks; failures=0'
if ($HotPaths) {
    Test-Scene 'remote_walk' 'REMOTE_WALK checks=[1-9]\d* failures=0'
    Test-Scene 'support_order' 'MOVING_JUMP checks=[1-9]\d* failures=0'
    # Verify the work we can skip without relying on machine-specific clocks.
    Test-Scene 'script_reuse' 'SCRIPT_REUSE passes=2 failures=0'
    Test-Scene 'aim_candidates' 'AIM_CANDIDATES [1-9]\d* checks 0 failures'
    Test-Scene 'second_wind' 'SECOND_WIND [1-9]\d* checks 0 failures'
    Test-Scene 'slat_record' 'SLAT_RECORD [1-9]\d* checks 0 failures'
    Test-Scene 'team_slap' 'TEAM_SLAP [1-9]\d* checks 0 failures'
    Test-Scene 'slap_pose' 'SLAP_POSE [1-9]\d* checks 0 failures'
    Test-Scene 'door_motion' 'DOOR_MOTION [1-9]\d* checks 0 failures'
    Test-Scene 'east_gate_party' 'EAST_GATE_PARTY [1-9]\d* checks 0 failures'
    Test-Scene 'static_shadow_batches' 'SHADOW_BATCH_QA checks=[1-9]\d* failures=0'
    Test-Scene 'lift_landings' 'LIFT_LANDINGS [1-9]\d* checks 0 failures'
    Test-Scene 'well_idle' 'WELL_IDLE [1-9]\d* checks 0 failures'
    Test-Scene 'board_idle' 'BOARD_IDLE [1-9]\d* checks 0 failures'
    Test-Scene 'task_workflow' 'TASK_WORKFLOW_RESULT [1-9]\d* checks; 0 failures'
    Test-Scene 'settings_search' 'SETTINGS_SEARCH [1-9]\d* checks 0 failures'
    Test-Scene 'inventory_projection' 'INVENTORY_PROJECTION [1-9]\d* checks 0 failures'
    Test-Scene 'equipment_binding' 'BINDING_COMPLETE checks=[1-9]\d* samples=[1-9]\d* failures=0'
    Test-Scene 'replay_motion' 'REPLAY_MOTION [1-9]\d* frames 0 failures'
    Test-Scene 'skyline_lods' 'SKYLINE_LODS [1-9]\d* checks 0 failures'
}
if ($Guest) {
    # One local ENet pair per case. The host must observe the gesture;
    # the public projection must not reveal private inventory or identity.
    foreach ($case in 'guest_enet','guest_links','guest_crease','guest_dawn') {
        Test-Scene $case 'CLOSE_CALL_ENET [1-9]\d* checks, failures=\[\]'
    }
}
if ($Mapping) {
    Test-Scene 'sakura_tunnel' 'SAKURA_FRP [1-9]\d* checks; failures=0'
    Test-Scene 'sakura_desk' 'RELAY_END side=host checks=[1-9]\d* failures=0' -Window -GameArgs '--relay-host'
}
if ($Play) {
    if ($Renderer -eq 'gl_compatibility') {
        Test-Scene 'local_light_sets' 'LOCAL_LIGHT_SETS 200 checks 0 failures' -Window
        Test-Scene 'registry_entry' 'REGISTRY_ENTRY .*"errors":\[\].*"regressions":\[\]' -Window
    } else {
        Test-Scene 'shadow_reuse' 'SHADOW_REUSE 11 checks 0 failures' -Window
        if (!$Loading) { Test-Scene 'quality_close' 'CLOSE_TREE_MS \d+ failures=0' -Window }
        # Extend the existing real entry rather than loading the apartment twice.
        Test-Scene 'quality_close' 'CLOSE_TREE_MS \d+ failures=0' -Window -GameArgs '--apartment'
    }
    Test-Scene 'deposit_imprint' 'IMPRINT \d+ failures=0' -Window
    Test-Scene 'five_day_continuous' 'FIVE_DAY_CONTINUOUS \d+ checks 0 failures event=D1-02' -Window
}
if ($Loading) {
    # Each call has its own user directory; no screenshot readback in timings.
    Test-Scene 'shutdown_save_guards' 'EXIT_NETWORK_LEAVE_GUARD passed=true'
    Test-Scene 'street_read' 'STREET_RESTART true'
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot 'assets/prepared/startup_forward_plus.res')) {
        Test-Scene 'street_read' 'STREET_RESTART true' -GameArgs '--prepared'
    }
    if ($Renderer -eq 'forward_plus') {
        Test-Scene 'quality_close' 'CLOSE_TREE_MS \d+ failures=0' -Window -GameArgs '--during-read'
    }
    Test-Scene 'night_windows' 'PASS loading sheet size and input' -Window
    Test-Scene 'registry_entry' 'PASS close before Main while room worker is active' -Window -GameArgs '--close-during-read'
    Test-Scene 'registry_entry' 'PASS closing during shared preload' -Window -GameArgs '--close-during-preload'
    Test-Scene 'loading_cancel_steps' 'CANCEL_STEPS checks=\d+ failures=0' -Window -GameArgs '--prepared'
    Test-Scene 'loading_route' 'TRAVEL_RESULT \[\]' -Window -GameArgs '--prepared','--grid'
    foreach ($destination in 'intake','facility') {
        Test-Scene 'loading_route' 'TRAVEL_RESULT \[\]' -Window -GameArgs '--prepared',"--from-$destination"
    }
}
Write-Host 'Floor Protocol checks passed.'
