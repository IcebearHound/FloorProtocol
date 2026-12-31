"""Read-only release evidence for interrupted, checkpoint-resumed campaigns.

Launch records are private. Read their command as data, never execute it.
Only the bounded segment summary returned by inspect_chain goes into the ZIP.
"""
import argparse
from collections import Counter
from datetime import datetime
import json
import math
from pathlib import Path
import re
import shlex
import subprocess
from typing import NamedTuple


class Launch(NamedTuple):
    folder: Path
    run: dict
    logfile: Path
    resume: str
    save: Path | None
    end: str
    compared: bool


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def launch(record, commit, exe):
    """Bind a retained Test-GamePlayer invocation to the process and its private report."""
    meta = read(record)
    script = Path(meta['file']).resolve(strict=True)
    kit = script.parent
    require(re.fullmatch('[a-f0-9]{40}', commit) and meta['commit'] == commit, 'Different candidate in launch record')
    commands = [line for line in script.read_text(encoding='utf-8-sig').splitlines()
                if re.match(r'^\s*(?:py|python)(?:\.exe)?\s', line)
                and 'Test-GamePlayer.py' in line and '--case route' in line]
    require(len(commands) == 1, 'Need one explicit route command per launch record')
    # Accept literal paths or the wrapper's $kit (= $PSScriptRoot), not expressions.
    args = [arg.strip('"\'').replace('$kit/', kit.as_posix() + '/')
            for arg in shlex.split(commands[0], posix=False)]

    def option(name, default=''):
        require(args.count(name) <= 1, f'Duplicate {name}')
        return args[args.index(name) + 1] if name in args else default

    at, = [i for i, arg in enumerate(args) if Path(arg).name == 'Test-GamePlayer.py']
    require(Path(args[at + 1]).resolve(strict=True) == exe and option('--case') == 'route',
            'Not this player or route')
    folder = Path(option('--output')).resolve(strict=True)
    run = read(folder / 'run.json')
    timing = run['processTiming']
    log = Path(run['args'][run['args'].index('--log-file') + 1])
    stdout = record.with_suffix('.stdout').read_text(encoding='utf-8-sig')
    pid = re.search(r'^route run pid ([1-9]\d*) log (.+)$', stdout, re.M)
    require(pid and Path(pid[2]) == log and log.name == 'run.log'
            and re.search(rf'^START route {commit} ', stdout, re.M)
            and script.stat().st_mtime_ns <= timing['createdUnixMs'] * 1_000_000
            and 0 < timing['createdUnixMs'] < timing['exitUnixMs']
            and Path(run['runner']) == log.parents[1] / 'observation' / exe.name
            and timing in [json.loads(row) for row in re.findall(r'^PLAYER_TIMING run (.+)$', stdout, re.M)]
            and int(option('--qa-speed', '1')) == run['qa_speed'], 'Launch and actual runner disagree')
    save = Path(option('--save')).resolve(strict=True) if '--save' in args else None
    receipt = record.with_suffix('.input.json')
    if receipt.exists():
        proof = read(receipt)
        verified = datetime.fromisoformat(proof['verified']).timestamp() * 1000
        require(save and timing['createdUnixMs'] <= verified <= timing['exitUnixMs']
                and proof['game'] == commit and proof['invocation'] == record.stem
                and proof['process'] == int(pid[1]) and proof['comparison'] == 'byte-for-byte'
                and (kit / proof['source']).resolve(strict=True) == save
                and kit / proof['copy'] == log.parents[1] / 'checkpoint.json'
                and (proof['size'], proof['stamp']) == (save.stat().st_size, save.stat().st_mtime_ns),
                'Input copy receipt does not match this launch or checkpoint')
        saved = read(save)
        require(proof['stage'] == saved['stage'] and proof['event'] == saved['five_day']['event'],
                'Wrong save in input comparison')
    return Launch(folder, run, log, option('--resume'), save, option('--end', 'facility'), receipt.exists())


def check_clock(driver, run, route, log):
    speed = run['qa_speed']
    args = run['args']
    flags = args[:args.index('--')] if '--' in args else args
    scheduler = route['qa_scheduler']
    require(type(speed) is int and speed in (1, 5) and flags.count('--time-scale') == int(speed == 5)
            and scheduler['suspended_game_ticks'] == 0 and route['steps'] > 0
            and route['time_scale'] == speed and route['physics_ticks_per_second'] == 60 * speed,
            'Unexpected route speed or suspended ticks')
    require(f"CONTINUOUS_TIMING {route['qa_timing']} physics_ticks_per_second={60 * speed} time_scale={speed}.0"
            in log.splitlines(), 'No matching engine timing')
    if speed == 1:
        require(route['qa_timing'] == 'realtime' and scheduler['mode'] == 'native_realtime_after_route_ready'
                and scheduler['game_physics_enabled'] is True and scheduler['chapter_process_enabled'] is True
                and 'QA_CLOCK ' not in log and not run.get('qa_clock'), 'Not a realtime run')
        return {}
    clock = driver['read_clock'](log)
    require(flags[flags.index('--time-scale') + 1] == '5' and driver['native_clock'](clock, 'run')
            and clock == run.get('qa_clock') and driver['native_route_scheduler'](route, clock),
            'Missing or inconsistent native 5x route clock')
    return dict(ticks=clock['ticks'], wallUs=clock['wall_us'], simSeconds=clock['sim_seconds'])


def endpoint(row):
    return row['stage'] if row['stage'] in ('intake', 'safe_night', 'morning', 'facility') else row['event']


MATERIAL_ERROR = 'ERROR: Parameter "material" is null.'
MATERIAL_QUERIES = (('material_casts_shadows', 2649), ('material_is_animated', 2636),
                    ('material_get_instance_shader_parameters', 2686), ('material_update_dependency', 2698))


def intake_material(record, launched, lines):
    """The runner coalesces identical stderr messages. Require the original four call sites."""
    stderr = record.with_suffix('.stderr.intake.log').read_bytes()
    expected = []
    for method, line in MATERIAL_QUERIES:
        expected.extend([MATERIAL_ERROR,
                         rf'   at: {method} (servers\rendering\renderer_rd\storage_rd\material_storage.cpp:{line})'])
    require(stderr.decode('utf-8-sig').splitlines() == expected, 'Unexpected stderr or material call site')
    final = record.with_suffix('.stderr.final.log')
    if final.exists():
        require(final.read_bytes() == stderr, 'Additional stderr after intake')
    timing = record.with_suffix('.timing.intake.log').read_text(encoding='utf-8-sig').splitlines()
    match = re.fullmatch(r'event (\S+) size=(\d+) lastwrite=(\S+) live=True bytes=(\d+)', timing[0])
    require(match and int(match[2]) == len(stderr), 'Missing live intake timing')
    created, observed = (datetime.fromisoformat(match[i]).timestamp() * 1000 for i in (3, 1))
    process = launched.run['processTiming']
    require(process['createdUnixMs'] <= created <= observed <= process['exitUnixMs'],
            'Material error not observed in this process')
    # The monitor retains the tail of the live stdout file. Bind its byte
    # offset and excerpt to this process, not merely a similarly named file.
    arrival = next(i for i, line in enumerate(lines) if line.startswith('EXPERIENCE_MILESTONE ')
                   and endpoint(json.loads(line.split(' ', 1)[1])) == 'intake')
    points = [endpoint(json.loads(row.split(' ', 1)[1])) for row in lines[:arrival]
              if row.startswith('EXPERIENCE_MILESTONE ')]
    require(points and points[-1] == 'E-02', 'Not the E-02 to reception crossing')
    sample = int(match[4])
    offsets = {len(('\r\n'.join(lines[:i+1]) + '\r\n').encode()): i
               for i in range(arrival, min(arrival + 6, len(lines)))}
    require(sample in offsets and any(len(part) >= 30 and lines[offsets[sample]].startswith(part)
                                      for part in timing[1:]), 'No live stdout evidence at the intake handoff')
    require('PASS original loading screen finishes before controller/UI route continues' in lines[arrival:]
            and 'PASS actual pause save returns to playable boundary: intake' in lines[arrival:],
            'Reception did not return control and save')
    return dict(runnerPassed=False, releaseDecision='non-blocking-intake-material',
                runnerError=MATERIAL_ERROR, materialQueries=len(MATERIAL_QUERIES))


def require_intake_progress(lines):
    checks = iter(lines)
    require(all(item in checks for item in (
        'PASS actual local arrival owns stable SAFE-07 profile',
        'PASS normal ray and real reach select SAFE-07 station: register',
        'PASS normal E starts real timed SAFE-07 work: register',
        'PASS real SAFE-07 timed work completes for same token: register',
        'PASS real SAFE-07 timed work completes for same token: medical',
        'PASS real SAFE-07 timed work completes for same token: eat',
        'PASS same personal identity completes care and owns an actual assigned bed',
        'PASS normal E at assigned bed begins real shared safe sleep',
        'PASS ordinary movement responds after SAFE-07 natural wake for same original player',
        'PASS the original actor enters the active facility')), 'Missing playable reception and onward progress')


def inspect_segment(driver, exe, stamp, engine, launched, final, material_record=None):
    folder, run, logfile, resume, save, end, _ = launched
    route = read(folder / 'route.json')
    log = (folder / 'run.log').read_text(encoding='utf-8-sig')
    lines = log.splitlines()
    require(run['case'] == 'qa_route_frames' and run['side'] == 'run' and run['code'] == 0
            and run['player'] == str(exe) and run['binaries'] == stamp
            and lines[0].startswith(f'Godot Engine v{engine} ') and 'RELEASE_ENTRY true true ' in log
            and (logfile.parents[1] / 'observation/fixtures/qa_route_frames.gd').as_posix() in log,
            'Unexpected player, fixture, engine, exit or pass status')
    clock = check_clock(driver, run, route, log)
    failures = route['failures']
    # Account for every BAD match. Never rewrite the log or pass a filtered
    # version to the standalone validator.
    bad = [m[0] for m in driver['BAD'].finditer(log)]
    decision = {}
    if material_record:
        require(run['passed'] is False and failures == [] and bad == ['ERROR:']
                and lines.count(MATERIAL_ERROR) == 1, 'Not an isolated material error')
        decision = intake_material(material_record, launched, lines)
    else:
        require(isinstance(failures, list) and bad == ['FAIL'] * len(failures)
                and run['passed'] is (not failures) and not (final and failures),
                'Unexpected engine error or failed runner')
    require(re.findall(r'^FAIL (.*)$', log, re.M) == failures
            and route['checks'] == sum(s.startswith(('PASS ', 'FAIL ')) for s in lines)
            and re.findall(r'^FIVE_DAY_CONTINUOUS .+$', log, re.M) == [
                f"FIVE_DAY_CONTINUOUS {route['checks']} checks {len(failures)} failures event={route['event']}"],
            'Unaccounted failure, engine error or inconsistent check counts')
    require(route['actual_menu_start'] is (not resume) and route['resume_checkpoint'] == resume
            and bool(resume) == bool(save) and route['stop_requested'] == end
            and (route['endpoint'] == 'facility') == final
            and route['failed_resume'] is False and not route['stop_after_task']
            and route['endpoint'] == endpoint(route) and not route['call_skip_inputs'],
            'Unexpected route start, stop, retry mode or dialogue skipping')
    if resume:
        local = (logfile.parents[1] / 'checkpoint.json').as_posix()
        require(route['resume_file'] == local and f'PASS load actual continuous route checkpoint: {local}' in lines
                and 'PASS actual checkpoint restores expected event/stage with original completed home map' in lines
                and "PASS loaded checkpoint contains the same host's actual pose and inventory" in lines
                and 'PASS actual saved pose restores within collision-safe tolerance' in lines
                and 'PASS actual personal inventory and equipped item survive loading' in lines
                and 'PASS retry through the saved story checkpoint:' not in log, 'Missing actual save restoration')
    else:
        require(not route['resume_file'] and 'PASS fresh run uses the actual interactive menu' in lines
                and 'PASS fresh five-day save loads original completed map' in lines, 'Missing new game from menu')
    timeline = route['experience_timeline']
    require(timeline and timeline == [json.loads(row) for row in re.findall(r'^EXPERIENCE_MILESTONE (.+)$', log, re.M)],
            'Milestones differ from the original log')
    order = driver['ENDS']
    trail = [endpoint(row) for row in timeline]
    # trace_experience only runs while the chapter is active. The lift hands
    # off synchronously, so the facility is proven by the rolling save below.
    last_active = 'morning' if final else route['endpoint']
    require(trail[0] == (resume or order[0]) and trail[-1] == last_active
            and all(order.index(b) - order.index(a) in (0, 1) for a, b in zip(trail, trail[1:]))
            and all(row['history'] == order[:min(order.index(point), order.index('intake'))]
                    for row, point in zip(timeline, trail))
            and timeline[-1]['history'] == route['history'], 'Skipped or inconsistent campaign history')
    if not failures:
        require(route['endpoint'] == end and route['checks'] > 0
                and 'PASS actual route reaches requested event/stage endpoint' in lines, 'Missing completed segment')
        if not decision:
            request = argparse.Namespace(case='route', qa_speed=run['qa_speed'], end=end, resume=resume, scopes=False)
            require(driver['validate'](request, 'run', run['code'], log, folder, False), 'Invalid route result')
        elif run['qa_speed'] == 5:
            require(driver['native_route'](route, run['qa_clock'], log, True), 'Missing native completion')
    if final:
        require(route['stage'] == 'facility' and 'PASS the original actor enters the active facility' in lines
                and 'PASS write the first post-trip rolling checkpoint' in lines
                and 'PASS same member and B1 lobby location saved after the trip' in lines, 'Facility not verified')
    return route, lines, dict(start=resume or 'menu', end=route['endpoint'], qaSpeed=run['qa_speed'],
                              checks=route['checks'], failures=len(failures), **clock, **decision)


def campaign(data):
    return data['seed'], data['evidence_album'], set(data['members'])


def pause_frame(lines, location):
    wrote, = [i for i, line in enumerate(lines) if line == 'PASS wrote real route checkpoint: ' + location]
    expected = ['PASS normal pause menu opens for route checkpoint', 'PASS actual pause menu exposes Save',
                'PASS actual saved route contains host identity, pose and current event',
                'PASS can open route checkpoint: ' + location]
    # The Save click awaits physics frames. Its first rendered pause milestone
    # can land inside this transaction instead of just before the menu opens.
    start = max((i for i in range(wrote) if lines[i] == expected[0]), default=-1)
    block = lines[start:wrote]
    prefix = 'EXPERIENCE_MILESTONE '
    require([line for line in block if not line.startswith(prefix)] == expected, 'No real pause-menu save')
    if len(block) > len(expected):
        frame, = [json.loads(line[len(prefix):]) for line in block if line.startswith(prefix)]
        require(frame['paused'] is True and frame['modal'] == 'pause', 'Not a paused save frame')
        return frame
    return next(json.loads(line[len(prefix):]) for line in reversed(lines[:start]) if line.startswith(prefix))


def checkpoint(previous, before, current, after):
    folder, logfile = previous.folder, previous.logfile
    route, lines, _ = before
    resume, path = current.resume, current.save
    restored, log, _ = after
    require(path and path.parent == folder and resume == route['endpoint']
            and re.fullmatch(r'route(?:-[\w-]+)?-save\.json', path.name), 'Not the preceding checkpoint')
    save = read(path)
    story = save['five_day']
    first = restored['experience_timeline'][0]
    require(story['failed'] is False and save['stage'] == first['stage'] == route['stage']
            and story['event'] == first['event'] == route['event']
            and story['history'] == first['history'] == route['history']
            and set(story['done']) == set(first['done']) and story['done'].keys() <= route['done'].keys()
            and 0 <= first['model_seconds'] - save['total_time'] <= 2,
            'Wrong event, progress, history or restore time')
    host, = save['members'].values()
    location = (logfile.parent / path.name).as_posix()
    if resume == 'safe_night':
        require('PASS host committed the night autosave' in lines
                and 'PASS the original night autosave loads directly: ' + location in lines,
                'No original night autosave')
    else:
        pause = pause_frame(lines, location)
        xyz = list(host['position'][:3])
        xyz[0] -= 3000  # campaign ORIGIN; log positions are relative to the neighbourhood
        # A pause may begin and end between two rendered milestones. Without
        # a live input comparison require an exact paused frame as well.
        if not current.compared or pause['paused']:
            require(pause['paused'] and pause['modal'] == 'pause' and endpoint(pause) == resume
                    and set(pause['done']) == set(story['done']) and math.dist(xyz, pause['position']) < .01
                    and abs(pause['model_seconds'] - save['total_time']) < .01, 'Save and paused frame disagree')
        expected, = [line.split('expected=(', 1)[1].split(')', 1)[0] for line in log
                     if line.startswith('CONTINUOUS_RESTORE expected=(')]
        require(math.dist(xyz, list(map(float, expected.split(',')))) < .01, 'Different restored position')
    inventory, = [line.split('expected=', 1)[1].split(' actual=', 1)[0] for line in log
                  if line.startswith('CONTINUOUS_RESTORE_INVENTORY expected=')]
    original = json.loads(inventory)
    require(all(host['personal_inventory'][k] == original[k] for k in ('counts', 'equipped')),
            'Different restored inventory')
    return save


STATION_CHARGER_FAILURE = 'low phone finds reachable real charger without leaving bedroom at night'
STATION_MAP_CHECKS = (
    'actual carried phone opens app: 地图',
    'actual phone security permits requested app',
    'actual panel exposes button: 地图',
    'station map uses the carried phone on its remaining charge',
    'actual station phone map selects real train doorway',
    'actual phone planner supplies a reachable current station leg',
    'HUD planner and phone agree on the safety waypoint',
    'closing train map restores actual movement',
    'controller physical lane: walk real phone route across standing platform',
    'controller walk: train_door',
    'wait for the open reception train at door 07',
    'native movement places injured passenger within actual carriage',
    'actual carriage occupancy closes the doors without confirmation',
)


def station_map_retest(route, save, passed):
    # The old residential 25% recharge check ran after the medical handoff.
    # Require that exact passenger and progress, before even selecting a train.
    member, = save['members']
    story = save['five_day']
    trip = story['world']['evacuation']
    phone = save['phone_profiles'][member]
    require(save['stage'] == 'home' and story['event'] == 'E-02'
            and story['done'] == route['done'] == dict.fromkeys(('answer', 'batch', 'medical', 'route', 'terminal'), True)
            and trip['medical']['token'] == member == story['injury']['token'] and trip['medical']['treated'] is True
            and trip['observed_train'] is False and trip['boarded'] is False and trip['departed'] is False
            and not trip['manifest'] and phone['source'] == '' and 0 < phone['level'] <= 25,
            'Not the low-charge station checkpoint before train selection')
    steps = iter(passed)
    for label in STATION_MAP_CHECKS:
        require(label in steps, f'Missing or out-of-order station retest: {label}')


def retest(before, after, save):
    route, _, _ = before
    _, lines, _ = after
    # Count only the resumed event, not an identically named check hours later.
    passed = []
    for line in lines:
        if line.startswith('EXPERIENCE_MILESTONE ') and endpoint(json.loads(line.split(' ', 1)[1])) != route['endpoint']:
            break
        if line.startswith('PASS '):
            passed.append(line[5:])
    failures = Counter(route['failures'])
    if 'actual scene completes without confirmation: D5-01/broadcast' in failures:
        receipts = save['five_day']['world']['broadcast']['receipts']
        require(not receipts[next(iter(save['members']))]['seen']
                and 'the current member has all twelve broadcast receipts' in passed
                and 'actual per-member broadcast evidence and programme duration accepted' in passed
                and all(f'actual broadcast record page: {i}' in passed and
                        f'the host credits the displayed segment before turning: {i}' in passed
                        for i in range(1, 13)), 'Missing complete broadcast reread')
    door = 'normal ray can operate closed door: bath_door'
    if route['endpoint'] == 'D5-07' and door in failures:
        # The failed generic walk tried to operate a locked door. The corrected
        # walk must reach the mat from inside, keep the lock and start the watch.
        steps = iter(passed)
        require(all(label in steps for label in (
            'start inside the locked bathroom',
            'controller physical lane: bathroom consent to rest after real medical care',
            'standing on the bathroom side of the blue mat', 'inner door stayed closed and locked',
            'normal ray selects the watch mat before E: bath', 'the mat offers the solo night watch',
            'E starts a seated solo watch',
            'holding F opens the lids onto the real door without changing standing aim; release closes them',
            'the pipe remains audible without a wound, receipt or wall panel over the view')), 'Missing real bedside mat and watch retest')
        failures[door] -= 1
    if route['endpoint'] == 'E-02' and STATION_CHARGER_FAILURE in failures:
        require(after[2]['checkpoint'] == 'endpoint-save', 'Use the original failed station save')
        station_map_retest(route, save, passed)
        failures[STATION_CHARGER_FAILURE] -= 1
    missing = failures - Counter(passed)
    require(not missing, f"Missing retest at {route['endpoint']}: {list(missing)}")


def check_finish(launched, segment, identity):
    route, lines, summary = segment
    transition = launched.folder / 'transition.json'
    if launched.run['passed'] or transition.exists():
        end = read(transition)
        require(end['stage'] == 'facility' and campaign(end) == identity
                and end['five_day']['history'] == route['history'] and end['facility_snapshot']
                and set(end['facility_players']) == set(end['members']), 'Different final rolling save')
        return
    # A rejected runner never copies transition.json out of the sandbox.
    # Only the explicitly recorded intake issue can reach this branch. Link
    # both retained saves to this player and the live rolling-save assertions.
    require(summary.get('releaseDecision') == 'non-blocking-intake-material'
            and 'PASS meal decision and B-07 reach the first rolling facility save' in lines
            and 'PASS controller physical lane: step into the facility lobby' in lines
            and route['safe07']['morning']['same_token'] is True
            and route['safe07']['morning']['actual_movement_restored'] is True,
            'No original actor and facility progress after intake')
    for stage in ('intake', 'morning'):
        path = launched.folder / f'route-{stage}-save.json'
        data = read(path)
        location = (launched.logfile.parent / path.name).as_posix()
        require(data['stage'] == stage and campaign(data) == identity and route['safe07']['token'] in data['members']
                and data['five_day']['history'] == route['history']
                and 'PASS wrote real route checkpoint: ' + location in lines
                and 'PASS actual pause save returns to playable boundary: ' + stage in lines
                and any(m['stage'] == stage and m['paused'] and abs(m['model_seconds'] - data['total_time']) < .01
                        for m in route['experience_timeline']), f'Missing matching {stage} save')
    summary['terminalProof'] = 'intake-morning-saves-and-live-rolling-checks'


def inspect_chain(options, driver, exe, stamp, engine):
    records = options.route_chain
    project = options.project.resolve(strict=True)
    head = subprocess.check_output(['git', '-C', project, 'rev-parse', 'HEAD'], text=True).strip()
    require(head == options.commit, 'Use --project and --commit from the frozen game, not the QA checkout')
    require(len(records) >= 2, 'Need a menu run and at least one checkpoint resume')
    exception = getattr(options, 'accept_intake_material', None)
    if exception:
        exception = exception.resolve(strict=True)
        require(sum(p.resolve() == exception for p in records) == 1, 'Select exactly one intake record in the chain')
    segments = []
    onward = []
    previous = before = identity = None
    for index, record in enumerate(records):
        try:
            current = launch(record, options.commit, exe)
            folder, run, resume = current.folder, current.run, current.resume
            final = index == len(records) - 1
            selected = exception if exception and record.resolve() == exception else None
            after = inspect_segment(driver, exe, stamp, engine, current, final, selected)
            route, lines, summary = after
            if selected or onward:
                onward.extend(lines)
            if not index:
                require(folder == options.route.resolve(strict=True) and not resume
                        and run['qa_speed'] == options.qa_speed, 'Wrong initial route or speed')
            else:
                require(current.compared or index == 1, 'Missing live input comparison receipt')
                require(previous.run['processTiming']['exitUnixMs'] <= run['processTiming']['createdUnixMs'],
                        'Out-of-order processes')
                save = checkpoint(previous, before, current, after)
                if identity is None:
                    identity = campaign(save)
                require(identity == campaign(save), 'Different campaign or host')
                summary['checkpoint'] = 'night-autosave' if resume == 'safe_night' else (
                    'endpoint-save' if current.save.name == 'route-save.json' else 'event-save')
                retest(before, after, save)
                summary['retested'] = len(before[0]['failures'])
            if final:
                check_finish(current, after, identity)
            segments.append(summary)
            previous, before = current, after
        except (KeyError, IndexError, StopIteration, ValueError, OSError) as exc:
            raise ValueError(f'{record}: invalid route evidence: {exc}') from exc
    if exception:
        require_intake_progress(onward)
    mixed = len({row['qaSpeed'] for row in segments}) > 1
    return dict(freshCampaignToFacility=False, routeMode='checkpoint-resumed', routeSegments=segments,
                qaSpeed='mixed' if mixed else options.qa_speed, bootSpeed=options.qa_speed, lobbySpeed=options.qa_speed,
                routeTiming='mixed' if mixed else route['qa_timing'],
                routeChecks=sum(row['checks'] - row['failures'] for row in segments))
