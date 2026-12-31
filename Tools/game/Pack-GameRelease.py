"""Stream one tested Windows build to GitHub-sized, byte-concatenable ZIP volumes.

Keep raw test output private. Include only bounded verification summaries,
build identity and player inventory. Never modify the tested folder or overwrite an archive.
"""
import argparse
import contextlib
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import runpy
import zipfile


DEFAULT_PART_BYTES = 1800 * 1024**2


def part_bytes(value):
    mib = int(value)
    if not 1 <= mib < 2048:
        raise argparse.ArgumentTypeError("Use 1 to 2047 MiB per volume")
    return mib * 1024**2


class Volumes:
    """Unseekable output: finish a part before opening its successor."""
    def __init__(self, path, limit=DEFAULT_PART_BYTES):
        self.path = path
        self.limit = limit
        self.part = 0
        self.output = None

    def close(self):
        if self.output:
            self.output.close()
            self.output = None

    def flush(self):
        if self.output:
            self.output.flush()

    def write(self, data):
        src = memoryview(data)
        while src:
            if self.output is None:
                self.part += 1
                target = self.path.with_name(f'{self.path.name}.{self.part:03d}')
                print(target, flush=True)
                self.output = target.open('xb')
            written = self.output.write(src[:self.limit - self.output.tell()])
            src = src[written:]
            if self.output.tell() == self.limit:
                self.close()
        return len(data)


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def require_pass(folder, side, fixture, exe, stamp, *, record=None):
    if record is None:
        record = read(folder / (side + '.json'))
    if (record['passed'] is not True or record['code'] != 0 or record['case'] != fixture
            or record['side'] != side or record.get('player') != str(exe) or record.get('binaries') != stamp):
        raise ValueError(f'{folder}: missing pass for this exact player ({side})')
    return (folder / (side + '.log')).read_text(encoding='utf8')


def inspect_tests(options, exe, files):
    stamp = {p.name: [p.stat().st_size, p.stat().st_mtime_ns]
             for p in files if p.suffix.lower() in ('.exe', '.pck', '.dll')}
    # Reapply the player gates to the retained logs, not just the summary
    # boolean. Old 1x reports predate qa_speed and contain no clock probe.
    driver = runpy.run_path(str(Path(__file__).with_name('Test-GamePlayer.py')))
    speed = getattr(options, 'qa_speed', 1)
    sessions = {}

    def inspect(case, side='run'):
        folder = getattr(options, case)
        record = read(folder / (side + '.json'))
        fixture = '' if case == 'boot' else 'qa_' + driver['CASES'][case]
        log = require_pass(folder, side, fixture, exe, stamp, record=record)
        args = record.get('args', [])
        flags = args[:args.index('--')] if '--' in args else args
        if record.get('qa_speed', 1) != speed or flags.count('--time-scale') != int(speed == 5):
            raise ValueError(f'{folder}: expected {speed}x on {side}')
        if speed == 5:
            at = flags.index('--time-scale')
            if flags[at:at + 2] != ['--time-scale', '5']:
                raise ValueError(f'{folder}: missing engine speed on {side}')
            if case == 'boot':
                if record['runner'] != str(exe) or 'RELEASE_ENTRY ' in log:
                    raise ValueError('Boot must use the unmodified standalone entry')
            else:
                clock = driver['read_clock'](log)
                if not clock or clock != record.get('qa_clock'):
                    raise ValueError(f'{folder}: missing or inconsistent clock on {side}')
                sessions[side] = clock['run']
        request = argparse.Namespace(case=case, qa_speed=speed, end='facility', resume='', scopes=False)
        if not driver['validate'](request, side, record['code'], log, folder, record.get('closeRequested') is True):
            raise ValueError(f'{folder}: invalid {case} evidence at {speed}x ({side})')
        return log

    boot = inspect('boot')
    engine = re.search(r'^Godot Engine v(\S+)', boot, re.M)
    if not engine or 'FLOOR_PROTOCOL_READY ' not in boot:
        raise ValueError('No standalone boot')
    if getattr(options, 'accept_intake_material', None) and not getattr(options, 'route_chain', None):
        raise ValueError('The intake exception requires an explicit checkpoint chain')
    if getattr(options, 'route_chain', None):
        evidence = runpy.run_path(str(Path(__file__).with_name('Route-Evidence.py')))
        campaign = evidence['inspect_chain'](options, driver, exe, stamp, engine[1])
    else:
        inspect('route')
        route = read(options.route / 'route.json')
        if route['resume_checkpoint'] or route['actual_menu_start'] is not True or route['endpoint'] != 'facility':
            raise ValueError('Need an uninterrupted playthrough from the menu to the facility')
        campaign = dict(freshCampaignToFacility=True, qaSpeed=speed,
                        routeTiming=route['qa_timing'], routeChecks=route['checks'])
    network = {}
    for side in ('host', 'guest'):
        log = inspect('lobby', side)
        match = re.search(rf'RELAY_END side={side} checks=([1-9]\d*) failures=0\b', log)
        if not match:
            raise ValueError(f'No completed switchboard run for {side}')
        network[side] = int(match[1])
    if speed == 5 and sessions['host'] != sessions['guest']:
        raise ValueError('Both lobby peers must come from the same reconnect session')
    return engine[1], dict(launch=True, fiveDayMenuStart=True, bootTiming='engine CLI only',
                           localNetwork=True, lanChecks=network, **campaign,
                           scope='Standalone boot; external QA drivers: solo, two local ENet clients through reconnect.')


def assemble(options, limit=DEFAULT_PART_BYTES):
    player = options.player.resolve(strict=True)
    exe = player / 'FloorProtocol.exe'
    pack = exe.with_suffix('.pck')
    project = options.project.resolve(strict=True)
    target = options.output.resolve()
    if target.is_relative_to(player) or target.is_relative_to(project):
        raise ValueError('Keep release volumes outside the player and project')
    if not re.fullmatch(r'[0-9a-f]{40}', options.commit):
        raise ValueError('Use the full tested source commit')
    verify = runpy.run_path(str(Path(__file__).with_name('Verify-GamePackage.py')))
    license_source = (project.parents[1] if getattr(options, 'route_chain', None)
                      else Path(__file__).resolve().parents[2]) / 'LICENSE'
    player_license = player / 'licenses/FloorProtocol-LICENSE.txt'
    if not player_license.is_file() or player_license.read_bytes() != license_source.read_bytes():
        raise ValueError('Missing or stale Floor Protocol license in the player notices')
    entries = set()
    features, embedded = verify['packed_identity'](pack, entries=entries)
    if 'five-day-original-v6-preview' not in features:
        raise ValueError('Wrong campaign preset')
    pages = verify['check_player_files'](entries, project)
    bridge = player / 'FloorSakura.exe'
    if not bridge.is_file() or not (player / 'licenses/FloorSakura/Go.txt').is_file():
        raise ValueError('Missing SakuraFrp bridge or notices; build the Windows bundle with Build-Game.ps1')
    files = []
    for path in sorted(player.rglob('*')):
        if path.resolve() != path:
            raise ValueError(f'Linked path: {path}')
        if path.is_dir():
            continue
        name = path.relative_to(player).as_posix()
        if not (path in (exe, bridge, pack, player / 'ASSET_CREDITS.md') or name.startswith('licenses/')
                or (path.parent == player and path.suffix.lower() == '.dll')):
            raise ValueError(f'Unexpected file in export: {name}')
        files.append(path)
    engine, checked = inspect_tests(options, exe, files)
    checked['startupPages'] = pages
    source = (project / 'scripts/game.gd').read_text(encoding='utf-8-sig')
    version = re.search(r'^const VERSION\s*=\s*"([0-9a-zA-Z.-]+)"', source, re.M)[1]
    protocol = int(re.search(r'^const NETWORK_PROTOCOL\s*=\s*(\d+)', source, re.M)[1])
    if embedded != version or f'config/version="{version}"' not in (project / 'project.godot').read_text(encoding='utf-8-sig'):
        raise ValueError('Packed, project and script versions disagree')
    inventory = [dict(file=p.relative_to(player).as_posix(), bytes=p.stat().st_size) for p in files]
    manifest = dict(version=version, protocol=protocol, commit=options.commit, engine=engine,
                    builtUtc=datetime.fromtimestamp(pack.stat().st_mtime, timezone.utc).isoformat(),
                    exportedFeatures=features, verification=checked, files=inventory)
    # Reuse installed-player checks before starting a multi-gigabyte write.
    verify['check_inventory'](pack, features, pages, manifest)
    target.mkdir(parents=True, exist_ok=False)
    name = target / f'FloorProtocol-{version}-Win64.zip'
    with contextlib.closing(Volumes(name, limit)) as stream:
        with zipfile.ZipFile(stream, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=5) as archive:
            for path, row in zip(files, inventory):
                archive.write(path, 'FloorProtocol/' + row['file'])
            archive.writestr('FloorProtocol/build-manifest.json', json.dumps(manifest, indent=2) + '\n')
    print(f'{stream.part} parts. Extract together and verify the installed player before publishing.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('player', type=Path, help='Directory from Build-Game.ps1 -ReleaseBundle')
    parser.add_argument('--project', type=Path, required=True, help='Actual source tree used for the export')
    parser.add_argument('--commit', required=True)
    parser.add_argument('--qa-speed', type=int, choices=(1, 5), default=1,
                        help='Require this speed on boot, initial route and both lobby peers')
    parser.add_argument('--route-chain', nargs='+', type=Path, metavar='RECORD',
                        help='Opt in to an ordered chain of original route launch records, including the menu run')
    parser.add_argument('--accept-intake-material', type=Path, metavar='RECORD',
                        help='Record one proven non-blocking E-02 intake material error; requires raw stderr and live timing')
    parser.add_argument('--check-evidence', action='store_true', help='Read test evidence only; do not package')
    for case in ('boot', 'route', 'lobby'):
        parser.add_argument('--' + case, type=Path, required=True,
                            help=f'Test-GamePlayer.py --case {case} results')
    parser.add_argument('--output', type=Path, help='New directory for the split ZIP')
    parser.add_argument('--part-mib', type=part_bytes, dest='limit', metavar='MIB', default=DEFAULT_PART_BYTES,
                        help='Maximum volume size in MiB (default: 1800); use smaller parts on slow links')
    options = parser.parse_args()
    if options.check_evidence:
        exe = (options.player / 'FloorProtocol.exe').resolve(strict=True)
        engine, checked = inspect_tests(options, exe, list(exe.parent.iterdir()))
        verify = runpy.run_path(str(Path(__file__).with_name('Verify-GamePackage.py')))
        verify['check_playtests'](checked)
        print(json.dumps(dict(engine=engine, verification=checked), indent=2))
    elif options.output is None:
        parser.error('--output is required unless using --check-evidence')
    else:
        assemble(options, options.limit)
