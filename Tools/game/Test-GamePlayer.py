"""Exercise the Windows player, not the editor. Requires the matching checkout.

The direct boot never uses an override; --qa-speed 5 only passes --time-scale
to that process. In external cases 5x also uses 300 Hz, checks each fixed tick
and records simulated vs wall time. It cannot accelerate disk I/O or media.
Further cases use a disposable sibling of
the executable's folder, hard links to just its binaries, and an external
SceneTree driver. Never put override.cfg or test saves in the distribution.

PLAYER_TIMING uses Windows process timestamps for each side. The original
seconds field also includes waiting for peers and collecting their reports.
Use boot for WM_CLOSE to exit, or menu for the split at final render sync.
Use close-read to change quality during prefetch and close-home for the
same exercise in the apartment. Both require Forward+ and check teardown.
Use cancel for interrupted street assemblies followed by a real handoff.
Use entry for two immediate starts with separate saves and the same graphics
cache. It does not reset caches owned by the graphics driver.
Use clock to measure the first actual step, with an optional residential
checkpoint and a separate menu activity/idle trace on each launch.
The optional CPU sample starts delayMs after sync; it totals all threads
over wallMs, so CPU time may exceed wall time. See processTiming in --output.
"""
import argparse
import ctypes as ct
from ctypes import wintypes
from contextlib import ExitStack
from datetime import datetime, timezone
import heapq
import json
import os
from pathlib import Path
import random
import re
import select
import shutil
import socket
import subprocess
import tempfile
import time
import uuid


DRIVER = """extends Node

# Observe the engine, not the fixture's calls to step(). The internal node
# survives replacement of the SceneTree script and sees the entire run.
class Clock extends Node:
	var started=Time.get_ticks_usec()
	var ticks=0
	var invalid=0
	var simulated=0.0

	func _physics_process(delta):
		ticks+=1
		simulated+=delta
		if Engine.time_scale!=5.0 or Engine.physics_ticks_per_second!=300 or absf(delta-1.0/60.0)>0.000001:
			invalid+=1

	func _exit_tree():
		print("QA_CLOCK ",JSON.stringify({"side":OS.get_environment("FP_ISOLATED_SIDE"),
			"run":OS.get_environment("FP_ISOLATED_RUN"),"time_scale":Engine.time_scale,
			"physics_ticks_per_second":Engine.physics_ticks_per_second,"ticks":ticks,
			"invalid_ticks":invalid,"sim_seconds":simulated,"wall_us":Time.get_ticks_usec()-started}))

func _ready():
	call_deferred("begin")

func begin():
	var tree=get_tree()
	var fixture=OS.get_environment("FP_ISOLATED_TEST")
	if OS.get_environment("FLOOR_PROTOCOL_QA_TIMING")=="native_5x":
		if Engine.time_scale!=5.0 or Engine.physics_ticks_per_second!=300:
			push_error("Expected native 5x at 300 Hz before fixture startup")
			tree.quit(3)
			return
		var clock=Clock.new()
		clock.process_mode=Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(clock,false,Node.INTERNAL_MODE_BACK)
	if OS.has_environment("FP_ISOLATED_QUALITY"):
		var settings=ConfigFile.new()
		settings.set_value("graphics","quality",OS.get_environment("FP_ISOLATED_QUALITY").to_int())
		if settings.save("user://qa-five-day-continuous-preferences.cfg")!=OK:
			push_error("Could not set isolated graphics quality")
			tree.quit(3)
			return
	var script=load(fixture)
	if not script is Script or not script.can_instantiate() or script.get_instance_base_type()!=&"SceneTree":
		push_error("Cannot load external check "+fixture)
		tree.quit(3)
		return
	print("RELEASE_ENTRY ", OS.has_feature("template_release")," ",OS.has_feature("five-day-original-v6-preview")," ",ProjectSettings.get_setting("application/config/name")," ",fixture)
	tree.current_scene=null
	tree.root.remove_child(self)
	queue_free()
	tree.set_script(script)
	tree.call("_initialize")
"""
SCENE = """[gd_scene format=3]

[ext_resource type="Script" path="{path}/observer.gd" id="qa"]

[node name="Observation" type="Node"]
script = ExtResource("qa")
"""
FIXTURE = re.compile(r"""["'](?:res://dev/|\./)([a-zA-Z0-9_]+\.gd)["']""")
BAD = re.compile(r'^(?:ERROR:|SCRIPT ERROR:|FAIL\b|FATAL:|FLOOR_FAIL|CrashHandlerException)|'
                 r'leaked at exit|resources still in use at exit|RID allocations', re.M)
DIRECT = 'boot'
CLOSE_CASES = {'close-read': '--during-read', 'close-home': '--apartment'}
CASES = {**dict.fromkeys(CLOSE_CASES, 'quality_close'), 'cancel': 'loading_cancel_steps',
         'readers': 'pack_readers', 'catalog': 'runtime_catalog', 'menu': 'registry_entry', 'entry': 'registry_entry',
         'clock': 'entry_clock', 'hand': 'phone_in_hand', 'hall': 'hallway_hud', 'route': 'route_frames', 'front': 'front_walk',
         'facility': 'facility_walk', 'triage': 'triage_walk', 'train': 'last_carriage', 'retry': 'grip_retry', 'locker': 'shelter',
         'compass': 'live_compass', 'ward': 'ward_night', 'stamp': 'stamp', 'counter': 'counter_relay',
         'setting': 'setting_relay',
         'laundry': 'second_stride', 'laundrycrew': 'personal_kit_relay',
         'rain': 'rain_cards', 'rainwalk': 'rain_route', 'rainrelay': 'rain_relay', 'inbreath': 'inbreath_street',
         'lost': 'lost_street', 'lostrelay': 'lost_relay', 'guest': 'guest_negative',
         'rail': 'courtyard_rail', 'rides': 'watch_round', 'riders': 'patrol_seats_relay',
         'cabin': 'ride_cabin', 'roadcars': 'road_cars', 'carcrew': 'car_relay',
         'carpaint': 'paint_shop', 'carframes': 'car_performance',
         'doors': 'five_day_door_loop_continuous', 'false': 'five_day_false_return_continuous',
         'danger': 'five_day_danger_continuous', 'jump': 'jump_field_relay',
         'lobby': 'switchboard_relay', 'crew': 'crew_relay', 'kit': 'personal_kit_relay',
         'daily': 'daily_relay', 'echo': 'echo_relay', 'junction': 'night_relay', 'station': 'station_relay',
         'watch': 'camera_watch_party', 'juxin': 'juxin_relay', 'drone': 'drone_relay',
         'tunnel': 'sakura_tunnel', 'mapping': 'sakura_desk', 'slap': 'slap_relay',
         'lens': 'lens_relay', 'source': 'source_pair', 'records': 'archive_relay',
         'digest': 'bulletin_relay', 'pad': 'pad_shift', 'night': 'shift_live'}
WALK_CASES = {'front', 'facility', 'triage'}
MAINTENANCE_CASES = WALK_CASES | {'retry', 'locker', 'compass', 'ward', 'stamp'}
SAVE_CASES = MAINTENANCE_CASES | {'train', 'station', 'lens', 'doors', 'false', 'source', 'records', 'digest', 'rainrelay', 'counter', 'setting'}
THREE_SIDES = {'crew', 'kit', 'laundrycrew'}
RELAY_CASES = {name for name, driver in CASES.items() if driver.endswith(('_relay', '_party'))}
ENDS = ['D%d-%02d' % (d, n) for d, count in enumerate([5, 4, 6, 4, 7], 1)
        for n in range(1, count + 1)] + ['E-01', 'E-02', 'intake', 'safe_night', 'morning', 'facility']

if os.name == 'nt':
    _get_process_times = ct.WinDLL('kernel32').GetProcessTimes
    _get_process_times.argtypes = [wintypes.HANDLE] + [wintypes.LPFILETIME] * 4
    _get_process_times.restype = wintypes.BOOL


class ProcessMemory(ct.Structure):
    _fields_ = [('cb', wintypes.DWORD), ('faults', wintypes.DWORD)] + [
        (key, ct.c_size_t) for key in ('peakWorking', 'working', 'peakPagedPool', 'pagedPool',
                                       'peakNonpagedPool', 'nonpagedPool', 'pagefile', 'peakPagefile', 'private')]


class SystemMemory(ct.Structure):
    _fields_ = [('cb', wintypes.DWORD)] + [
        (key, ct.c_size_t) for key in ('committed', 'limit', 'peak', 'total', 'available', 'cache',
                                       'kernel', 'paged', 'nonpaged', 'pageSize')
    ] + [(key, wintypes.DWORD) for key in ('handles', 'processes', 'threads')]


def memory_sample(jobs):
    # Same process handles and cadence as the player wait loop. Commit and
    # available counts are system-wide pages; the per-process counts are bytes.
    system = SystemMemory()
    system.cb = ct.sizeof(system)
    if not ct.windll.kernel32.K32GetPerformanceInfo(ct.byref(system), system.cb):
        raise ct.WinError()
    at = time.time_ns() // 1_000_000
    for side, (_, proc, _) in jobs.items():
        if proc.poll() is not None:
            continue
        data = ProcessMemory()
        data.cb = ct.sizeof(data)
        if not ct.windll.kernel32.K32GetProcessMemoryInfo(wintypes.HANDLE(int(proc._handle)), ct.byref(data), data.cb):
            if proc.poll() is not None:
                continue
            raise ct.WinError()
        yield (at, side, data.working, data.peakWorking, data.private, data.faults,
               system.committed * system.pageSize, system.limit * system.pageSize, system.available * system.pageSize)


def process_times(proc):
    # Use Popen's retained handle, not a PID lookup that could find a later player.
    fields = [wintypes.FILETIME() for _ in range(4)]
    if not _get_process_times(int(proc._handle), *(ct.byref(field) for field in fields)):
        return None
    created, exited, kernel, user = [((f.dwHighDateTime << 32) | f.dwLowDateTime) // 10_000 for f in fields]
    # Only the first two FILETIMEs measure time since 1601. CPU times are durations.
    epoch = 11_644_473_600_000
    return created - epoch, exited - epoch, kernel, user


def process_timing(times, log, posted=None, samples=()):
    if times is None:
        return {'error': 'GetProcessTimes failed'}
    created, exited, kernel, user = times
    if exited < created:
        return {'error': 'Process clock moved backwards'}
    result = dict(createdUnixMs=created, exitUnixMs=exited, durationMs=exited - created)
    if posted is not None and created <= posted <= exited:
        result['wmCloseToExitMs'] = exited - posted
    # A profiled close is printed to both stdout and the engine log. Never
    # substitute the last line's file time or a different close for this pair.
    clocks = set(re.findall(r'^CLOSE_CLOCK_UNIX_MS (\d+) (\d+)\r?$', log, re.M))
    if not clocks:
        return result
    if len(clocks) != 1:
        result['error'] = 'Ambiguous close timestamps'
        return result
    begin, synced = map(int, clocks.pop())
    if not created <= begin <= synced <= exited:
        result['error'] = 'Close timestamps outside process lifetime or out of order'
        return result
    result.update(closeToSyncMs=synced - begin, afterFinalSyncMs=exited - synced, closeToExitMs=exited - begin)
    # Sampled CPU covers only the observed suffix, summed across all threads.
    # A fast close can have no sample at all; that does not mean zero CPU work.
    for at, k, u in samples:
        if synced < at < exited and k <= kernel and u <= user:
            result['afterSyncSample'] = dict(delayMs=at - synced, wallMs=exited - at,
                                             kernelCpuMs=kernel - k, userCpuMs=user - u)
            break
    return result


def link_driver(exe, folder, dev, name, qa_speed=1):
    for source in exe.parent.rglob('*'):
        if source.suffix.lower() not in ('.dll', '.pck', '.exe') or not source.is_file():
            continue
        target = folder / source.relative_to(exe.parent)
        if source.resolve() != source:
            raise ValueError(f'Linked player file: {source}')
        target.parent.mkdir(parents=True, exist_ok=True)
        os.link(source, target)
    path = folder.as_posix()
    settings = f'[application]\nrun/main_scene="{path}/observer.tscn"\n'
    if qa_speed == 5:
        # Apply before the very first engine step. Keep the normal eight
        # frames of catch-up capacity (8/60 s == 40/300 s).
        settings += '[physics]\ncommon/physics_ticks_per_second=300\ncommon/max_physics_steps_per_frame=40\n'
    (folder / 'override.cfg').write_text(settings, encoding='utf8')
    (folder / 'observer.gd').write_text(DRIVER, encoding='utf8')
    (folder / 'observer.tscn').write_text(SCENE.format(path=path), encoding='utf8')
    fixtures = folder / 'fixtures'
    fixtures.mkdir()
    pending = {name + '.gd'}
    while pending:
        entry = pending.pop()
        if (fixtures / entry).exists():
            continue
        code = (dev / entry).read_text(encoding='utf-8-sig')
        pending.update(FIXTURE.findall(code))
        (fixtures / entry).write_text(code.replace('res://dev/', fixtures.as_posix() + '/'), encoding='utf8')
    return fixtures / (name + '.gd')


def request_close(proc):
    """Time the successful WM_CLOSE post to this player only; never force shutdown."""
    user = ct.WinDLL('user32')
    visit = ct.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    user.EnumWindows.argtypes = [visit, wintypes.LPARAM]
    user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ct.POINTER(wintypes.DWORD)]
    user.GetWindowTextLengthW.argtypes = [wintypes.HWND]
    user.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    posted = None

    @visit
    def close(window, _):
        nonlocal posted
        pid = wintypes.DWORD()
        user.GetWindowThreadProcessId(window, ct.byref(pid))
        if pid.value == proc.pid and proc.poll() is None and user.GetWindowTextLengthW(window):
            now = time.time_ns() // 1_000_000
            if user.PostMessageW(window, 0x0010, 0, 0):
                posted = now
        return posted is None

    user.EnumWindows(close, 0)
    return posted


def clean_boot(proc, output):
    limit = time.monotonic() + 240
    while proc.poll() is None and time.monotonic() < limit:
        if output.is_file() and b'FLOOR_PROTOCOL_READY ' in output.read_bytes():
            time.sleep(8)
            return request_close(proc)
        time.sleep(0.4)
    return None


def arguments(options, log, side):
    args = ['--log-file', str(log), '--rendering-method', options.renderer, '--max-fps', '60',
            '--audio-driver', 'Dummy', '--windowed', '--unfocusable', '--position', '-12000,-12000',
            '--resolution', '1440x900' if side == 'run' else '1280x800',
            '--quit-after', str(390000 if options.case == 'route' else 18000 if options.case == DIRECT else 68000)]
    if getattr(options, 'qa_speed', 1) == 5:
        args += ['--time-scale', '5']
    # Two rendered processes can share a test PC without queueing the
    # whole street twice on a single laptop adapter. Keep separate profiles,
    # identical match settings and the normal arrival deadlines.
    adapter = options.guest_gpu if side == 'guest' and options.guest_gpu is not None else options.gpu
    offline_mapping = options.case in ('tunnel', 'readers', 'catalog') or (options.case == 'mapping' and not options.captures)
    if offline_mapping or side == 'third' or (side == 'host' and options.headless_host):
        args += ['--headless']
    elif adapter is not None:
        args += ['--gpu-index', str(adapter)]
    if options.case in (DIRECT, 'tunnel'):
        return args
    if options.case in ('entry', 'clock', 'readers'):
        args += ['--verbose']  # PSO size at startup or idle reader count at remount.
    args += ['--', '--skip-helper-digest']
    if options.case != 'route':
        args += ['--development', '--five-day-dev', '--prepared']
    if options.case == 'slap' and '--headless' in args:
        # This relay listens for separate wind and contact streams on both peers.
        args += ['--audio-qa']
    if options.case == 'mapping':
        args += ['--relay-host']
    if side != 'run':
        args += ['--relay-' + side]
        if side == 'third':
            args += ['--relay-guest']
    if options.case in CLOSE_CASES:
        args += [CLOSE_CASES[options.case], '--profile-loading']
    elif options.case == 'entry':
        args += ['--controls', '--profile-loading']
    elif options.case == 'clock':
        args += ['--profile-loading']
        if options.traffic:
            args += ['--traffic']
        if options.linger_ms:
            args += [f'--linger-ms={options.linger_ms}']
        if options.captures:
            args += ['--clock-photo']
    elif options.case == 'menu':
        args += ['--exercise-exits', '--controls', '--profile-loading']
        if options.optics:
            args += ['--camera', '--profiles']
    elif options.profile_loading:
        args += ['--profile-loading']
    if options.case == 'catalog':
        # Only send the lookup keys. The expected values stay outside the player.
        args += ['--event-id=' + options.expect_catalog[0], '--item-id=' + options.expect_catalog[2]]
    if options.case == 'train':
        args += ['--check-legacy', '--check-new']
    if options.case == 'triage':
        args += ['--step']
    if options.case == 'locker':
        args += ['--miss']
    if options.case == 'inbreath':
        args += ['--episode=' + options.episode]
    if options.case == 'guest':
        args += ['--extra-tour']
    if options.case == 'roadcars':
        args += ['--all', '--full', '--pump']
    if options.case == 'carframes':
        args += ['--north']
    if options.captures and options.case in ('rides', 'riders', 'cabin', 'rail', 'roadcars', 'carpaint', 'carframes'):
        args += ['--photos']
    if options.case in ('cabin', 'roadcars') and options.full_fleet:
        args += ['--full-fleet']
    if options.case == 'cabin' and options.first_grip:
        args += ['--first-grip']
    return args


def read_clock(log):
    # Godot may mirror one print to stdout and --log-file. Different reports
    # from a single process are never interchangeable.
    lines = set(re.findall(r'^QA_CLOCK (.*)$', log, re.M))
    if len(lines) == 1:
        try:
            sample = json.loads(lines.pop())
            if isinstance(sample, dict):
                return sample
        except json.JSONDecodeError:
            pass
    return None


def native_clock(clock, side):
    if not clock or clock.get('side') != side or not re.fullmatch('[0-9a-f]{32}', str(clock.get('run', ''))):
        return False
    ticks = clock.get('ticks')
    seconds = clock.get('sim_seconds')
    return (clock.get('time_scale') == 5 and clock.get('physics_ticks_per_second') == 300
            and type(ticks) is int and ticks > 0 and clock.get('invalid_ticks') == 0
            and clock.get('wall_us', 0) > 0 and isinstance(seconds, (int, float))
            and abs(seconds / ticks - 1 / 60) < 1e-6)


def native_route_scheduler(route, clock):
    scheduler = route.get('qa_scheduler', {})
    return (route.get('qa_timing') == 'native_5x' and route.get('qa_run') == clock['run']
            and route.get('time_scale') == 5 and route.get('physics_ticks_per_second') == 300
            and scheduler.get('mode') == 'native_5x_from_entry' and scheduler.get('manual_game_steps') == 0
            and scheduler.get('game_physics_enabled') is True and scheduler.get('chapter_process_enabled') is True
            and 0 < route.get('steps', 0) <= scheduler.get('engine_physics_frames_since_switch', 0) <= clock['ticks'])


def native_route(route, clock, log, continuous):
    if not native_route_scheduler(route, clock):
        return False
    scheduler = route['qa_scheduler']
    # A parked-pose fixture may deliberately suspend a controller. The
    # uninterrupted route may not, even during setup or screenshot waits.
    if continuous and (scheduler.get('suspended_game_ticks') != 0
                       or route.get('failed_resume') is not False or route.get('stop_after_task') != ''
                       or route.get('stop_requested') != route['endpoint']
                       or (not route['resume_checkpoint'] and
                           (route.get('resume_file') != '' or 'PASS fresh run uses the actual interactive menu' not in log))):
        return False
    return bool(re.search(rf"^FIVE_DAY_CONTINUOUS {route['checks']} checks 0 failures event=", log, re.M))


def validate(options, side, code, log, folder, sent):
    if code or BAD.search(log):
        return False
    if options.case == DIRECT:
        return sent and 'FLOOR_PROTOCOL_READY ' in log
    if 'RELEASE_ENTRY true true ' not in log:
        return False
    speed = getattr(options, 'qa_speed', 1)
    clock = read_clock(log)
    if speed == 5:
        if not native_clock(clock, side):
            return False
        if options.case == 'lobby':
            milestones = (('departure halves requirement', 'resident returns with own place') if side == 'host'
                          else ('guest reconnects to running campaign', 'guest restores position'))
            if not all('PASS ' + label in log.splitlines() for label in (*milestones, 'together: done')):
                return False
    elif clock is not None:
        return False
    if options.case in CLOSE_CASES:
        # The same driver handles both settings panels. A menu-only close
        # cannot count for the in-game camera or the live street reader.
        sample = re.search(r'^QUALITY_CLOSE (\{[^\r\n]*\})\s*$', log, re.M)
        if not sample:
            return False
        result = json.loads(sample[1])
        key = 'apartment_2' if options.case == 'close-home' else 'preset_2'
        return (result.get('during_read') is (options.case == 'close-read')
                and not result['errors'] and len(result['times'].get(key, [])) == 2
                and bool(re.search(r'^CLOSE_DESKTOP_MS \d+ failures=0\s*$', log, re.M))
                and bool(re.search(r'^CLOSE_TREE_MS \d+ failures=0\b', log, re.M)))
    if options.case == 'cancel':
        return bool(re.search(r'^CANCEL_STEPS checks=[1-9]\d* failures=0\s*$', log, re.M))
    if options.case == 'lost':
        return bool(re.search(r'^LOST_STREET_END checks=[1-9]\d* failures=\[\]\s*$', log, re.M))
    if options.case == 'inbreath':
        return bool(re.search(rf'^INBREATH_MAP {options.episode} [1-9]\d* failures=\[\]\s*$', log, re.M))
    if options.case == 'guest':
        # The log is combined from engine and process streams. Count each
        # camera position only once, including both sides of four encounters.
        stops = set(re.findall(r'^PLUS_STREET (\w+) checks=[1-9]\d* failures=\[\]\s*$', log, re.M))
        return (len(stops) == 20 and 'PLUS_NEGATIVE_OK' in log and 'PLUS_OK' in log
                and 'INBREATH_FAIL' not in log)
    if options.case == 'tunnel':
        return bool(re.search(r'^SAKURA_FRP [1-9]\d* checks; failures=0\b', log, re.M))
    if options.case == 'catalog':
        event, title, item, price = options.expect_catalog
        sample = re.search(r'^RUNTIME_CATALOG (\{[^\r\n]*\})\s*$', log, re.M)
        if not sample:
            return False
        try:
            data = json.loads(sample[1])
        except json.JSONDecodeError:
            return False
        return (data == dict(event=event, title=title, item=item, price=int(price))
                and type(data['price']) is int)
    if options.case == 'readers':
        return ('Released 8 idle main PCK readers' in log
                and bool(re.search(r'^PACK_READERS pairs=[1-9]\d* remounted=true\s*$', log, re.M)))
    if options.case == 'mapping':
        return bool(re.search(r'^RELAY_END side=host checks=[1-9]\d* failures=0\b', log, re.M))
    if side != 'run':
        if options.case == 'laundrycrew' and f'LAUNDRY_RETURNS side={side} count=3' not in log:
            return False
        return bool(re.search(rf'RELAY_END side={side} checks=[1-9]\d* failures=0\b', log))
    if options.case == 'clock':
        sample = re.search(r'^ENTRY_CLOCK (\{[^\r\n]*\})\s*$', log, re.M)
        if not sample:
            return False
        result = json.loads(sample[1])
        data = result.get('times', {})
        if result.get('failures') != [] or not data.get('cache', '').startswith('res://assets/prepared/startup_'):
            return False
        # A drawn room, or a movement sample taken on the wrong entry
        # path, is not a completed Start/Continue measurement.
        if not (data.get('walk_m', 0) > .05 and data.get('moved_ms', 0) >= data.get('play_ms', 0) > data.get('menu_ms', 0) > 0):
            return False
        if options.save:
            if 'chooser_ms' not in data or data.get('spawn_error_m', 1) >= .8:
                return False
        elif data.get('event') != 'D1-01' or 'chooser_ms' in data:
            return False
        if options.traffic and not all(k in data for k in ('settings_0_ms', 'settings_1_ms', 'actions')):
            return False
        return not options.linger_ms or data.get('idle', {}).get('n', 0) > 0
    if options.case in ('entry', 'menu'):
        entry = re.search(r'^REGISTRY_ENTRY (\{[^\r\n]*\})\s*$', log, re.M)
        if not entry:
            return False
        data = json.loads(entry[1])
        return not data['errors'] and not data['regressions'] and data['times']['cache'].startswith('res://assets/prepared/startup_')
    if options.case in ('pad', 'night'):
        if options.case == 'night' and not re.search(r'^SHIFT_LIVE stop=\w+ orders=[1-6] count=[1-9]\d*\s*$', log, re.M):
            return False
        return bool(re.search(r'^PAD_SHIFT clicks=[1-9]\d* failures=0 ok=true\s*$', log, re.M))
    if options.case in ('hand', 'hall'):
        return bool(re.search(r'^HALLWAY [1-9]\d* checks; 0 failures', log, re.M))
    if options.case == 'cabin':
        # The short first-frame reproduction is never a whole-fleet receipt.
        marker = 'CABIN_FIRST_GRIP sampled=2' if options.first_grip else 'CABIN_SEATS cars='
        if marker not in log:
            return False
        for view in ('first-elva-0', 'first-take-wheel'):
            if not all(f'CABIN_GRIP {view} {hand} ' in log for hand in ('left', 'right')):
                return False
    if options.case == 'triage':
        # A completed supply run alone is not a departure. Keep the live
        # controller all the way to the result screen and its disk check.
        if not re.search(r'^FIELD CARE steps=\d+ shared=(?:true|false) hp=\S+', log, re.M):
            return False
        if not re.search(r'^WALK END \S+ elapsed \S+ hp \S+', log, re.M):
            return False
    if options.case in MAINTENANCE_CASES or options.case == 'train':
        marker = 'CARRIAGE' if options.case == 'train' else 'MAINTENANCE'
        return bool(re.search(rf'^{marker} [1-9]\d* checks; 0 failures', log, re.M))
    if options.case == 'route' and options.scopes:
        spans = folder / 'scopes.tsv'
        if not spans.is_file() or not any('\tinterval\t' in line for line in spans.read_text(encoding='utf-8-sig').splitlines()):
            return False
    if not (folder / 'route.json').is_file():
        return False
    route = json.loads((folder / 'route.json').read_text(encoding='utf-8-sig'))
    if not (route['checks'] > 0 and not route['failures'] and route['endpoint'] == options.end
            and route['actual_menu_start'] is (not options.resume) and route['resume_checkpoint'] == options.resume):
        return False
    if speed == 5:
        return native_route(route, clock, log, options.case == 'route')
    return route['qa_timing'] == 'realtime'


class ThirdLink:
    """A loopback-only detour for one guest. The ordinary runner pumps both directions."""
    def __init__(self, host):
        self.host = host
        self.guest = None
        self.inflight = []
        self.rng = random.Random(409)
        self.total = self.lost = 0
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(('127.0.0.1', 0))

    def pump(self):
        now = time.monotonic()
        while self.inflight and self.inflight[0][0] <= now:
            _, _, payload, address = heapq.heappop(self.inflight)
            self.sock.sendto(payload, address)
        timeout = max(0, self.inflight[0][0] - now) if self.inflight else .1
        if not select.select([self.sock], [], [], timeout)[0]:
            return
        try:
            payload, sender = self.sock.recvfrom(65535)
        except ConnectionResetError:
            return  # Windows can report a closed port as one side exits.
        if sender[0] != '127.0.0.1':
            return
        if not self.guest and sender != self.host:
            self.guest = sender
        if not self.guest or sender not in (self.guest, self.host):
            return
        self.total += 1
        # Let the initial handshake through; impair the actual game traffic.
        if self.total > 16 and self.rng.random() < .02:
            self.lost += 1
            return
        target = self.guest if sender == self.host else self.host
        due = time.monotonic() + self.rng.uniform(.030, .060)
        heapq.heappush(self.inflight, (due, self.total, payload, target))


def player_stamp(exe):
    # Retain the installed source of each side, not just its disposable links.
    files = [exe, exe.with_suffix('.pck'), *exe.parent.glob('*.dll')]
    if (exe.parent / 'FloorSakura.exe').is_file():
        files.append(exe.parent / 'FloorSakura.exe')
    return {p.name: [p.stat().st_size, p.stat().st_mtime_ns] for p in files}


def copy_graphics_cache(previous, profile):
    # Nothing from the real player profile. In particular a save, graphics
    # preference or last-session marker would change the second entry path.
    count = 0
    for path in previous.rglob('*.cache'):
        relative = path.relative_to(previous)
        room_views = path.match('vulkan/floor-room-views.cache')
        if 'shader_cache' not in relative.parts and not path.match('vulkan/pipelines.*.cache') and not room_views:
            continue
        if path.resolve() != path or not path.is_file():
            raise ValueError(f'Unexpected cache file: {path}')
        target = profile / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
        if not room_views:
            count += 1
    if not count:
        raise RuntimeError('No graphics cache found after the first entry')


def save_transition(profile, filename, output):
    """Keep just the isolated save and the review sheets produced by this run."""
    saves = list(profile.rglob(filename))
    if len(saves) != 1:
        raise RuntimeError(f'Expected one isolated {filename}, got {len(saves)}')
    primary = saves[0]
    if not primary.is_file() or primary.resolve() != primary:
        raise RuntimeError(f'Unexpected isolated save: {primary}')
    shutil.copyfile(primary, output / 'transition.json')
    for mark in ('night', 'route', 'desk', 'platform'):
        suffix = '.leaf-' + mark
        sheet = primary.with_name(filename + suffix)
        if sheet.is_file() and not sheet.is_symlink():
            shutil.copyfile(sheet, output / ('transition.json' + suffix))


def exercise(options, tmp, guest_tmp=None, *, previous=None):
    exe = options.player
    speed = getattr(options, 'qa_speed', 1)
    stamp = player_stamp(exe)
    guest = options.guest_player
    if guest:
        guest_stamp = player_stamp(guest)
        peer = guest_tmp / guest.name
        peer_fixture = link_driver(guest, guest_tmp, options.project / 'dev', 'qa_' + CASES[options.case], speed)
    output = tmp / 'report'
    output.mkdir()
    case = CASES.get(options.case, '')
    relay = options.case in RELAY_CASES
    link = None
    environment = {k: v for k, v in os.environ.items()
                   if not k.startswith(('FLOOR_', 'FIVE_DAY_', 'FP_ISOLATED_'))}
    if case:
        box = tmp / 'observation'
        fixture = link_driver(exe, box, options.project / 'dev', 'qa_' + case, speed)
        exe = box / exe.name
        environment.update(FP_ISOLATED_TEST=str(fixture.as_posix()),
                           FLOOR_PROTOCOL_TEST_LOCAL_ONLY='1', FLOOR_PROTOCOL_QA_DIR=output.as_posix(),
                           FP_ISOLATED_RUN=uuid.uuid4().hex,
                           FLOOR_PROTOCOL_QA_TIMING='native_5x' if speed == 5 else 'realtime',
                           FLOOR_PROTOCOL_CONTINUOUS_MENU_START='1',
                           FLOOR_PROTOCOL_CONTINUOUS_RESULT=(output / 'route.json').as_posix(),
                           FLOOR_PROTOCOL_CONTINUOUS_STOP=options.end,
                           FLOOR_PROTOCOL_CONTINUOUS_RESUME=options.resume,
                           FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS=options.checkpoints)
        if options.scopes:
            environment['FLOOR_PROTOCOL_ROUTE_SCOPES'] = '1'
        if options.case == 'laundrycrew':
            environment['FLOOR_PROTOCOL_KIT_LAUNDRY'] = '1'
        if options.danger_choice:
            environment['FLOOR_PROTOCOL_EARLY_DANGER_CHOICE'] = options.danger_choice
        if options.quality is not None:
            environment['FP_ISOLATED_QUALITY'] = str(options.quality)
        if options.save:
            local = tmp / 'checkpoint.json'
            shutil.copyfile(options.save, local)
            environment.update(FLOOR_RELAY_SAVE=local.as_posix(), FLOOR_PROTOCOL_CONTINUOUS_FILE=local.as_posix())
        if relay or options.case == 'mapping':
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
                sock.bind(('127.0.0.1', 0))
                environment['FLOOR_RELAY_PORT'] = str(sock.getsockname()[1])
                if options.lag_third:
                    # Reserve the host's port until the delayed link owns a different one.
                    link = ThirdLink(sock.getsockname())

    jobs = {}
    ok = True
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = subprocess.SW_HIDE
    try:
        sides = ['host', 'guest'] if relay else ['run']
        if options.case in THREE_SIDES:
            sides.append('third')
        for side in sides:
            user = tmp / side
            profile, cache = user / 'profile', user / 'local'
            profile.mkdir(parents=True)
            cache.mkdir()
            if previous is not None:
                copy_graphics_cache(previous, profile)
            env = dict(environment, APPDATA=str(profile), LOCALAPPDATA=str(cache), TEMP=str(cache), TMP=str(cache))
            if case:
                env['FP_ISOLATED_SIDE'] = side
            if link and side == 'third':
                env['FLOOR_RELAY_PORT'] = str(link.sock.getsockname()[1])
            if options.case in ('mapping', 'tunnel'):
                # Only this offline fixture may run. Isolate compiler temp files, too.
                env = {k: v for k, v in env.items() if not k.startswith('NATFRP_')}
                compiler = Path(os.environ['WINDIR']) / 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
                subprocess.run([compiler, '/nologo', '/target:exe', '/out:' + str(output / 'frpc.exe'),
                                Path(__file__).with_name('FrpcFixture.cs').resolve()],
                               cwd=user, env=env, check=True, creationflags=subprocess.CREATE_NO_WINDOW)
            runner = exe
            if guest and side == 'guest':
                # A ZIP host and a launcher guest may be on different volumes.
                runner = peer
                env['FP_ISOLATED_TEST'] = peer_fixture.as_posix()
            args = arguments(options, output / (side + '.log'), side)
            with (user / 'stdout').open('wb') as out, (user / 'stderr').open('wb') as err:
                started = datetime.now(timezone.utc)
                proc = subprocess.Popen([str(runner), *args], cwd=runner.parent, env=env, stdin=subprocess.DEVNULL,
                                        stdout=out, stderr=err, startupinfo=startup)
                jobs[side] = (started, proc, args)
                print(options.case, side, 'pid', proc.pid, 'log', output / (side + '.log'), flush=True)
        posted = clean_boot(proc, tmp / 'run' / 'stdout') if not case else None
        sent = posted is not None
        samples = []
        memory = []
        next_sample = 0.
        while any(proc.poll() is None for _, proc, _ in jobs.values()):
            if options.memory and time.monotonic() >= next_sample:
                next_sample = time.monotonic() + .5
                memory.extend(memory_sample(jobs))
            if options.case in ('entry', 'menu', 'clock') or options.case in CLOSE_CASES:
                # Reuse this single player's existing 500 ms wait, with no
                # extra renderer, log polling or profiler process.
                at = time.time_ns() // 1_000_000
                times = process_times(jobs['run'][1])
                if times and jobs['run'][1].poll() is None:
                    samples.append((at, times[2], times[3]))
            if relay and any(proc.poll() not in (None, 0) for _, proc, _ in jobs.values()):
                (output / 'abort').touch(exist_ok=True)
            if link:
                link.pump()
            else:
                time.sleep(.5)
    finally:
        if link:
            link.sock.close()
            print(f'Third client, 30–60 ms each way: {link.lost}/{link.total} datagrams dropped')
            ok = link.lost > 0
        for _, proc, _ in jobs.values():
            if proc.poll() is None:
                request_close(proc)
                proc.wait()

    if options.memory:
        # Faults include soft faults. This is not a count of disk reads.
        with (output / 'memory.tsv').open('w', encoding='utf8') as stream:
            print('unix_ms', 'side', 'working_bytes', 'peak_working_bytes', 'private_bytes', 'page_faults',
                  'system_commit_bytes', 'system_limit_bytes', 'available_bytes', sep='\t', file=stream)
            for row in memory:
                print(*row, sep='\t', file=stream)
    for side, (start, proc, args) in jobs.items():
        path = output / (side + '.log')
        # Stdout includes early boot messages and runs past the last log flush.
        channels = [f.read_text(encoding='utf8', errors='replace') if f.exists() else ''
                    for f in [path, tmp / side / 'stdout', tmp / side / 'stderr']]
        combined = '\n'.join(channels)
        log = channels[1] or channels[0]
        for source in [channels[0], channels[2]]:
            for line in source.splitlines():
                if (BAD.search(line) or 'WARNING:' in line or
                        line.startswith(('CLOSE_PROFILE ', 'CLOSE_CLOCK_UNIX_MS ', 'QA_CLOCK '))) and line not in log:
                    log += '\n' + line
        path.write_text(log, encoding='utf8')
        valid = validate(options, side, proc.returncode, combined, output, sent)
        other = guest and side == 'guest'
        result = dict(side=side, started=start.isoformat(), case='qa_' + case if case else '',
                      player=str(guest if other else options.player), binaries=guest_stamp if other else stamp,
                      seconds=round((datetime.now(timezone.utc) - start).total_seconds(), 3),
                      processTiming=process_timing(process_times(proc), combined, posted, samples),
                      code=proc.returncode, runner=str(peer if other else exe), args=args, closeRequested=sent, passed=valid)
        result['qa_speed'] = speed
        if speed == 5 and case:
            result['qa_clock'] = read_clock(log)
            if not result['qa_clock'] or result['qa_clock'].get('run') != environment['FP_ISOLATED_RUN']:
                valid = result['passed'] = False
        print(side, 'passed' if valid else 'FAILED', 'exit', proc.returncode, 'elapsed', result['seconds'],
              'qa-speed', speed, 'engine CLI only' if not case else '')
        print('PLAYER_TIMING', side, json.dumps(result['processTiming']))
        (output / (side + '.json')).write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf8')
        for line in log.splitlines():
            if BAD.search(line) or line.startswith(('QA_CLOCK ', 'FLOOR_PROTOCOL_READY ', 'REGISTRY_ENTRY ', 'ENTRY_CLOCK ', 'RUNTIME_CATALOG ', 'FIVE_DAY_CONTINUOUS ',
                                                   'SAKURA_FRP ', 'HALLWAY ', 'PHONE_GLASS ', 'RELAY_END ', 'CARRIAGE ', 'MAINTENANCE ', 'PAD_SHIFT ', 'SHIFT_LIVE ', 'INBREATH_MAP ',
                                                   'CLOSE_DESKTOP_MS ', 'CLOSE_TREE_MS ', 'CANCEL_STEPS ',
                                                   'CABIN_SEATS ', 'CABIN_OCCLUDER ', 'CABIN_GRIP ', 'CABIN_FIRST_GRIP ',
                                                   'PLUS_STREET ', 'PLUS_NEGATIVE_', 'PLUS_OK', 'INBREATH_FAIL ')):
                print(line[:420])
        if not valid:
            print(log[-700:])
        ok &= valid
    if options.output:
        for source in output.iterdir():
            if not source.is_file() or source.is_symlink():
                continue
            if source.suffix in ('.json', '.log', '.tsv') or (
                    options.captures and source.suffix in ('.webp', '.png', '.jpg')):
                shutil.copyfile(source, options.output / source.name)
        if ok and (options.case in WALK_CASES or options.case == 'route' and options.end == 'facility'):
            filename = 'qa-route.json' if options.case == 'route' else 'qa-maintenance.json'
            save_transition(tmp / 'run' / 'profile', filename, options.output)
    return ok


def entry_diagnostics(log, times):
    # Driver compilation runs in parallel with other work. Report the actual
    # time spent draining each queue, not a sum of compiler CPU times. Old
    # players did not label phases; never guess from the order of the lines.
    fields = {}
    services = re.search(r'^BOOT_SERVICE_WAIT_MS (\d+(?:\.\d+)?)\r?$', log, re.M)
    if services:
        fields['boot_service_wait_ms'] = float(services[1])
    # These readers begin only after the first interactive draw. Their wall
    # time can include idle and input pauses; only the final join is a wait.
    catalog = re.search(r'^ENTRY_CATALOG engine_ms=(\d+) target=(\w+)\r?$', log, re.M)
    if catalog:
        fields['catalog_engine_ms'] = int(catalog[1])
        fields['catalog_stage'] = catalog[2]
    span = re.search(r'^LOAD_SPAN desk_services/scripts (\d+(?:\.\d+)?) ms\r?$', log, re.M)
    if span:
        fields['desk_reader_span_ms'] = float(span[1])
    story = re.search(r'^ENTRY_STORY_JOIN wait_ms=(\d+(?:\.\d+)?) scripts=(\d+)\r?$', log, re.M)
    if story:
        fields['story_join_ms'] = float(story[1])
    queues = re.findall(r'^MATERIAL_QUEUE count=(\d+) ms=(\d+)(?: stage=(\w+))?\r?$', log, re.M)
    if queues:
        fields['material_waits'] = [dict(stage=stage or None, peak_pending=int(count), wait_ms=int(ms))
                                    for count, ms, stage in queues]
    if 'room_views' in times:
        fields['room_views'] = times['room_views']
        fields['street_solids'] = times['street_solids']
    shadow = times.get('shadow_batches', {})
    if shadow:
        fields['shadow_batches'] = {k: shadow[k] for k in ('prepared_batches', 'prepared_meshes', 'surface_reads')
                                    if k in shadow}
    close = re.search(r'^CLOSE_PROFILE (\{[^\r\n]*\})\r?$', log, re.M)
    if close:
        stages = json.loads(close[1])
        if 'desktop_and_render_stop' in stages:
            fields['desktop_and_render_stop_ms'] = stages['desktop_and_render_stop']
    return fields


def entry_pair(options, tmp):
    previous = None
    report = {}
    for label in ('fresh', 'restart'):
        work, output = tmp / label, options.output / label
        work.mkdir()
        output.mkdir()
        args = argparse.Namespace(**vars(options))
        args.output = output
        if not exercise(args, work, previous=previous):
            return False
        log = (output / 'run.log').read_text(encoding='utf8')
        pso = re.search(r'^Startup PSO cache \(([0-9.]+) MiB\)', log, re.M)
        marker = 'ENTRY_CLOCK' if options.case == 'clock' else 'REGISTRY_ENTRY'
        entry = re.search(r'^' + marker + r' (\{[^\r\n]*\})', log, re.M)
        if not entry or not pso:
            raise RuntimeError('Missing entry timing or Vulkan cache diagnostics')
        times = json.loads(entry[1])['times']
        proc = json.loads((output / 'run.json').read_text(encoding='utf8'))['processTiming']
        if options.case == 'clock':
            row = times.copy()
            row['engine_move_ms'] = times['engine_play_ms'] + times['moved_ms'] - times['play_ms']
        else:
            row = {name: times[name] for name in ('menu_ms', 'start_ms', 'engine_ms', 'longest_frame_ms', 'cache')}
            # menu_ms starts at the launcher card. Include engine initialization
            # separately, using the same monotonic origin as the playable frame.
            row['engine_menu_ms'] = times['engine_ms'] - times['play_ms'] + times['menu_ms']
        row.update(startup_pso_mib=float(pso[1]), close_ms=proc['closeToExitMs'])
        row.update(entry_diagnostics(log, times))
        report[label] = row
        print('ENTRY_TIMING', label, json.dumps(row))
        previous = work / 'run' / 'profile'
    (options.output / 'entry.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    if report['fresh']['startup_pso_mib'] or not report['restart']['startup_pso_mib']:
        print('Expected an empty first PSO cache and a nonempty restart cache')
        return False
    # A cache hit still has to pass both entrance probes. New compiler
    # activity legitimately keeps all eight real draws behind the curtain.
    first = report['fresh'].get('room_views')
    again = report['restart'].get('room_views')
    if first is not None or again is not None:
        if not (first and again and first['candidate'] == 'cold' and first['saved']
                and (first['drawn'], first['reused']) == (8, 0)
                and again['startup_pso'] and again['candidate'] == 'disk'
                and again['required'] == first['through'] and again['drawn'] >= again['required']
                and (again['drawn'], again['reused']) in ((2, 6), (4, 4), (6, 2), (8, 0))):
            print('Expected a completed cold sweep and a compatible disk profile on restart')
            return False
    if report['fresh']['cache'] != report['restart']['cache']:
        print('Prepared scene changed between the two entries')
        return False
    return True


class PlayerDirectory(tempfile.TemporaryDirectory):
    def cleanup(self):
        # Windows can briefly retain an image section after GetExitCodeProcess
        # reports success. Retry only that sharing violation, outside the clock.
        for delay in (0.05, 0.1, 0.2, 0.4, 0.8):
            try:
                return super().cleanup()
            except PermissionError as error:
                if getattr(error, 'winerror', None) != 32:
                    raise
                time.sleep(delay)
        super().cleanup()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('player', type=Path, help='Unpacked FloorProtocol.exe')
    parser.add_argument('--case', choices=[DIRECT, *CASES], default=DIRECT)
    parser.add_argument('--qa-speed', type=int, choices=(1, 5), default=1,
                        help='Native game time multiplier; boot only passes the engine CLI flag, without overrides')
    parser.add_argument('--expect-catalog', nargs=4, metavar=('EVENT', 'TITLE', 'ITEM', 'PRICE'),
                        help='For --case catalog: check event data and a compiled item price in the running player')
    parser.add_argument('--episode', choices=['Blackout', 'Receipt', 'Laundry', 'Alley', 'Storm', 'Ward', 'Procession', 'Windows', 'Pulse'],
                        help='For --case inbreath: visit one anomaly in the actual loaded neighbourhood')
    parser.add_argument('--danger-choice', choices=['accuse', 'speaker', 'enter', 'retreat'],
                        help='For --case danger: enter exercises the physical wrist hold and release')
    parser.add_argument('--project', type=Path, default=Path(__file__).resolve().parents[2] / 'Build/floor-protocol')
    parser.add_argument('--renderer', choices=['forward_plus', 'gl_compatibility'], default='forward_plus')
    parser.add_argument('--gpu', type=int)
    parser.add_argument('--guest-player', type=Path,
                        help='Multiplayer: run the second client from another installation of this release')
    parser.add_argument('--guest-gpu', type=int, help='Separate Forward+ adapter for the second player')
    parser.add_argument('--scopes', action='store_true',
                        help='Save per-phase CPU scopes alongside route frames; implies --profile-loading')
    parser.add_argument('--profile-loading', action='store_true', help='Record asset and activation spans')
    parser.add_argument('--traffic', action='store_true', help='Clock: move across desk controls and operate settings twice')
    parser.add_argument('--linger-ms', type=int, default=0, help='Clock: idle at the desk before Start, 0 to 120000 ms')
    parser.add_argument('--optics', action='store_true', help='In menu case, also exercise album, sensors and quality profiles')
    parser.add_argument('--quality', type=int, choices=range(3), help='Test a saved quality preset on a route (default: first launch)')
    parser.add_argument('--memory', action='store_true', help='Sample Windows memory counters every 500 ms into --output/memory.tsv')
    parser.add_argument('--headless-host', action='store_true')
    parser.add_argument('--lag-third', action='store_true',
                        help='Three-player cases: simulate 30-60 ms one-way delay and 2%% packet loss for the third player')
    parser.add_argument('--save', type=Path, help='Use only a matching test checkpoint; station needs route-before-call-save.json from route --checkpoints before-call')
    parser.add_argument('--resume', choices=ENDS, default='')
    parser.add_argument('--end', choices=ENDS)
    parser.add_argument('--checkpoints', default='', help='Comma separated route stops for subsequent tests')
    parser.add_argument('--output', type=Path, help='New folder for results and follow-up test saves; default: discard')
    parser.add_argument('--captures', action='store_true', help='Keep captures in --output for visual review')
    parser.add_argument('--full-fleet', action='store_true', help='Require every catalogued car for cabin or roadcars, including licensed models')
    parser.add_argument('--first-grip', action='store_true', help='Cabin: only check Elva first-person entry and passenger takeover')
    options = parser.parse_args()
    if os.name != 'nt':
        parser.error('Windows player required')
    if bool(options.expect_catalog) != (options.case == 'catalog'):
        parser.error('--case catalog requires --expect-catalog EVENT TITLE ITEM PRICE and vice versa')
    if options.expect_catalog and not re.fullmatch(r'[0-9]+', options.expect_catalog[3]):
        parser.error('Expected a nonnegative integer item price')
    if bool(options.episode) != (options.case == 'inbreath'):
        parser.error('--case inbreath requires --episode and vice versa')
    if options.danger_choice and options.case != 'danger':
        parser.error('--danger-choice requires --case danger')
    if options.guest_player and options.case not in RELAY_CASES:
        parser.error('--guest-player requires a multiplayer case')
    if options.gpu is not None and (options.renderer != 'forward_plus' or options.gpu < 0):
        parser.error('--gpu requires Forward+ and a nonnegative adapter index')
    if options.guest_gpu is not None and (options.renderer != 'forward_plus' or options.guest_gpu < 0
                                          or options.case not in RELAY_CASES):
        parser.error('--guest-gpu requires Forward+, a nonnegative index and a multiplayer case')
    if options.scopes:
        if options.case != 'route' or not options.output:
            parser.error('--scopes requires --case route and --output')
        options.profile_loading = True
    if options.profile_loading and options.case == DIRECT:
        parser.error('Use --profile-loading with a QA driver, not standalone boot')
    if options.case in ('entry', 'clock') and (not options.output or options.renderer != 'forward_plus'):
        parser.error('Use Forward+ and --output for the two startup traces')
    if (options.traffic or options.linger_ms) and options.case != 'clock':
        parser.error('--traffic and --linger-ms require --case clock')
    if not 0 <= options.linger_ms <= 120000:
        parser.error('Use --linger-ms between 0 and 120000')
    if options.case in CLOSE_CASES and options.renderer != 'forward_plus':
        parser.error('Use Forward+ to check quality switches and shutdown')
    if options.optics and options.case != 'menu':
        parser.error('--optics requires --case menu')
    if options.quality is not None and options.case != 'route':
        parser.error('--quality requires --case route')
    if options.lag_third and options.case not in THREE_SIDES:
        parser.error('--lag-third requires --case crew, kit or laundrycrew')
    if options.headless_host and options.case == 'digest':
        parser.error('The two TVs in digest both need a renderer')
    if options.headless_host and options.case == 'watch':
        parser.error('Use a rendered host for the full fourth-night camera handoff')
    if options.headless_host and options.case not in RELAY_CASES:
        parser.error('--headless-host requires a multiplayer case')
    if options.memory and not options.output:
        parser.error('--memory requires --output')
    if options.captures and not options.output:
        parser.error('Select a new --output directory for captured frames')
    if options.full_fleet and options.case not in ('cabin', 'roadcars'):
        parser.error('--full-fleet requires --case cabin or roadcars')
    if options.first_grip and (options.case != 'cabin' or options.full_fleet):
        parser.error('--first-grip requires --case cabin without --full-fleet')
    if options.save:
        options.save = options.save.resolve(strict=True)
    if not options.save and (options.case in SAVE_CASES or options.resume):
        parser.error('This case requires a QA --save')
    if options.resume and options.case not in ('route', 'danger', 'doors', 'false', 'source', 'rain', 'rainwalk', 'laundry'):
        parser.error('Only a continuous route accepts --resume')
    if options.case == 'laundry':
        if not options.save or options.resume not in ('', 'D2-02') or options.end not in (None, 'D2-04'):
            parser.error('Laundry requires a fresh D2-02 QA --save and ends at D2-04')
        options.resume, options.end = 'D2-02', 'D2-04'
    if options.case == 'rain':
        if not options.save or options.resume not in ('', 'D1-02') or options.end not in (None, 'D1-02'):
            parser.error('The rain case requires a D1-02 QA --save and ends at the same checkpoint')
        options.resume = options.end = 'D1-02'
    if options.case == 'rainwalk':
        next_stop = {'D1-05': 'D2-01', 'D2-03': 'D2-04'}.get(options.resume)
        if not options.save or not next_stop or options.end not in (None, next_stop):
            parser.error('Use --save with --resume D1-05 or D2-03 for one complete walk home')
        options.end = next_stop
    if options.case in ('route', 'danger') and options.save and not options.resume:
        parser.error('Set --resume to the actual start event')
    options.resume = options.resume or {'doors': 'D1-03', 'false': 'D5-05', 'source': 'D5-05'}.get(options.case, '')
    options.end = options.end or {'doors': 'D1-04', 'false': 'D5-06', 'danger': 'D1-03', 'source': 'D5-06',
                                  'rail': 'D1-01', 'rides': 'D1-01', 'cabin': 'D1-01', 'roadcars': 'D1-01',
                                  'carpaint': 'D1-01', 'carframes': 'D1-01'}.get(options.case, 'facility')
    options.project = options.project.resolve(strict=True)
    options.player = options.player.resolve(strict=True)
    if options.output:
        options.output = options.output.resolve()
    players = [options.player]
    if options.guest_player:
        options.guest_player = options.guest_player.resolve(strict=True)
        players.append(options.guest_player)
    for exe in players:
        if exe.name != 'FloorProtocol.exe' or not exe.is_file() or not exe.with_suffix('.pck').is_file():
            parser.error('Missing FloorProtocol.exe or FloorProtocol.pck')
        if any((exe.parent / path).exists() for path in ('override.cfg', 'project.godot', 'dev')):
            parser.error('Use a standalone build, not the development tree')
        if options.output and (options.output.is_relative_to(exe.parent) or options.output.is_relative_to(options.project)):
            parser.error('Keep test output outside the player and source project')
    if options.output:
        options.output.mkdir(parents=True, exist_ok=False)
    # NTFS hard links stay on the source drive, even when TEMP is elsewhere.
    with ExitStack() as stack:
        folders = [Path(stack.enter_context(PlayerDirectory(dir=p.parent.parent, prefix='fp-player-check-')))
                   for p in players]
        if options.case in ('entry', 'clock'):
            return 0 if entry_pair(options, folders[0]) else 1
        return 0 if exercise(options, *folders) else 1


if __name__ == '__main__':
    raise SystemExit(main())
