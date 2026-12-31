"""Inspect actual Godot PCK v3/v4 settings, rather than trust release labels."""
import argparse
import hashlib
import json
import struct
from pathlib import Path


def packed_file(pack_path, wanted, *, entries=None):
    with Path(pack_path).open('rb') as stream:
        header = stream.read(104)
        if header[:4] != b'GDPC' or struct.unpack_from('<I', header, 4)[0] not in (3, 4):
            raise ValueError('Expected Godot PCK v3/v4')
        if struct.unpack_from('<I', header, 20)[0] & 5:
            raise ValueError('Encrypted or sparse packs are unsupported')
        base, directory = struct.unpack_from('<QQ', header, 24)
        stream.seek(directory)
        count = struct.unpack('<I', stream.read(4))[0]
        match = None
        for _ in range(count):
            length = struct.unpack('<I', stream.read(4))[0]
            if not 0 < length < 32768:
                raise ValueError('Invalid packed path length')
            name = stream.read(length).rstrip(b'\0').decode().removeprefix('res://')
            offset, size = struct.unpack('<QQ', stream.read(16))
            digest = stream.read(16)
            flags = struct.unpack('<I', stream.read(4))[0]
            if entries is not None:
                if name in entries or base + offset + size > directory:
                    raise ValueError(f'Invalid or duplicate packed file: {name}')
                entries.add(name)
            if name == wanted:
                match = (offset, size, digest, flags)
        if match is None:
            raise ValueError(f'Missing packed file: {wanted}')
        offset, size, digest, flags = match
        if flags:
            raise ValueError(f'Unsupported packed file flags: {flags}')
        stream.seek(base + offset)
        data = stream.read(size)
        if hashlib.md5(data).digest() != digest:
            raise ValueError(f'Packed file checksum mismatch: {wanted}')
        return data


def packed_identity(pack_path, *, entries=None):
    data = packed_file(pack_path, 'project.binary', entries=entries)
    if data[:4] != b'ECFG':
        raise ValueError('Invalid packed project settings')
    count = struct.unpack_from('<I', data, 4)[0]
    cursor = 8
    features, version = [], ''
    for _ in range(count):
        length = struct.unpack_from('<I', data, cursor)[0]
        cursor += 4
        name = data[cursor:cursor + length].decode()
        cursor += length
        length = struct.unpack_from('<I', data, cursor)[0]
        cursor += 4
        value = data[cursor:cursor + length]
        cursor += length
        if name in ('_custom_features', 'application/config/version'):
            kind, size = struct.unpack_from('<II', value)
            if kind != 4 or size > len(value) - 8:
                raise ValueError(f'Invalid string for {name}')
            text = value[8:8 + size].decode()
            if name == '_custom_features':
                features = text.split(',')
            else:
                version = text
    return features, version


def exported_features(pack_path, *, entries=None):
    return packed_identity(pack_path, entries=entries)[0]


def check_player_files(entries, project=None):
    # All-resources export will otherwise include every previous street bake.
    names = set(entries)
    required = {
        'assets/registry_boot.png',
        'assets/library/manifest.json',
        'assets/five-day/broadcast-v19/source-manifest.json',
        'assets/menu_registry/WindowWatcher/source.json',
        # registry_patina.gd preloads these via Godot's texture remaps, not raw PNGs.
        'assets/menu_registry/Desk/Desk_Roughness.png.import',
        'assets/menu_registry/Phone/PhoneBase_Roughness.png.import',
        'assets/menu_registry/Phone/PhoneHandset_Roughness.png.import',
        'assets/voice/qwen/manifest.json',
        'assets/prepared/interactions.res',
        'assets/prepared/handset.scn',
        'assets/prepared/portraits.res',
        'data/five_day_events.json',
        'data/five_day_broadcast.json',
    }
    for shader in ('SceneForwardClusteredShaderRD', 'CanvasShaderRD'):
        prefix = f'.godot/shader_cache/{shader}/'
        if not any(name.startswith(prefix) and name.endswith('.vulkan.cache') for name in names):
            raise ValueError(f'Missing Vulkan shaders: {shader}. Export with a rendering device.')
    pages = {}
    for renderer in ('forward_plus', 'gl_compatibility'):
        prefix = f'assets/prepared/startup_{renderer}_pages_'
        groups = {name.rsplit('/', 1)[0] for name in names if name.startswith(prefix) and name.endswith('.res')}
        if len(groups) != 1:
            raise ValueError(f'{renderer}: expected one current startup page set, got {len(groups)}')
        folder = groups.pop()
        available = {name for name in names if name.startswith(folder + '/') and name.endswith('.res')}
        if not any(name.startswith(folder + '/page_') for name in available):
            raise ValueError(f'{renderer}: missing startup pages')
        if project is not None:
            expected = {folder + '/' + p.name for p in (project / folder).glob('*.res')}
            if available != expected:
                raise ValueError(f'{renderer}: missing or unexpected startup assets')
        pages[renderer] = len(available)
        required.add(f'assets/prepared/startup_{renderer}.res.json')
        required.update(f'assets/prepared/{kind}_{renderer}.res' for kind in ('world', 'startup', 'thermal'))
    if required - names:
        raise ValueError(f'Missing release files: {sorted(required - names)}')
    forbidden = ('dev/', 'qa/', 'backups/', 'revisions/', 'assets/menu_registry/HospitalDrawer/',
                 'scenes/neighborhood/campaign_neighborhood.tscn', 'scenes/neighborhood/neighborhood.tscn')
    for name in names:
        if name.startswith(forbidden) or name.endswith('texture-repairs.json'):
            raise ValueError(f'Development asset in release: {name}')
    return pages


def check_prepared_shaders(entries, root):
    """Require the baked names even when the standard scan handled some of them."""
    paths = (root / 'file_cache').read_text(encoding='ascii').splitlines()
    if not paths or len(paths) != len(set(paths)):
        raise ValueError('Missing or duplicate prepared shader entries')
    expected = {f'.godot/shader_cache/{name}' for name in paths}
    missing = expected - entries
    if missing:
        raise ValueError(f'Export lost {len(missing)} prepared Vulkan shaders, e.g. {min(missing)}')
    return len(paths)


def check_installed(package, features, pages, version=None):
    """Check a transferred release against the inventory created after playtesting."""
    root = package.resolve().parent
    data = json.loads((root / 'build-manifest.json').read_text(encoding='utf-8-sig'))
    if version is not None and (not version or data['version'] != version):
        raise ValueError('Manifest and packed application versions differ')
    return check_inventory(package, features, pages, data)


def check_playtests(checked):
    if not all(checked.get(key) is True for key in ('launch', 'fiveDayMenuStart', 'localNetwork')):
        raise ValueError('Incomplete playtest record')
    if 'routeMode' not in checked and 'routeSegments' not in checked:
        if checked.get('freshCampaignToFacility') is not True:
            raise ValueError('Incomplete uninterrupted playthrough')
        return
    rows = checked.get('routeSegments')
    if (checked.get('routeMode') != 'checkpoint-resumed' or checked.get('freshCampaignToFacility') is not False
            or not isinstance(rows, list) or len(rows) < 2):
        raise ValueError('Invalid checkpoint-resumed playthrough')
    # An installed player carries no raw logs, profile keys or filenames.
    order = ['menu'] + [f'D{day}-{n:02}' for day, count in enumerate((5, 4, 6, 4, 7), 1)
                        for n in range(1, count + 1)]
    order += ['E-01', 'E-02', 'intake', 'safe_night', 'morning', 'facility']
    start, outstanding, total = 'menu', 0, 0
    speeds = set()
    material = False
    for i, row in enumerate(rows):
        fields = {'start', 'end', 'qaSpeed', 'checks', 'failures'}
        speed = row['qaSpeed']
        if 'releaseDecision' in row:
            fields.update(('runnerPassed', 'releaseDecision', 'runnerError', 'materialQueries'))
            if row['end'] == 'facility' and row.get('terminalProof') == 'intake-morning-saves-and-live-rolling-checks':
                fields.add('terminalProof')
            if (material or row['runnerPassed'] is not False or row['failures'] != 0
                    or row['releaseDecision'] != 'non-blocking-intake-material'
                    or row['runnerError'] != 'ERROR: Parameter "material" is null.' or row['materialQueries'] != 4
                    or not order.index(start) < order.index('intake') <= order.index(row['end'])):
                raise ValueError('Invalid material error disposition')
            material = True
        if speed == 5:
            fields.update(('ticks', 'wallUs', 'simSeconds'))
            if (type(row['ticks']) is not int or row['ticks'] <= 0 or type(row['wallUs']) is not int
                    or row['wallUs'] <= 0 or not abs(row['simSeconds'] / row['ticks'] - 1/60) < 1e-6):
                raise ValueError('Invalid native route clock')
        if i:
            fields.update(('retested', 'checkpoint'))
            kinds = ('night-autosave',) if start == 'safe_night' else ('endpoint-save', 'event-save')
            if row['retested'] != outstanding or row['checkpoint'] not in kinds:
                raise ValueError('Missing checkpoint or unresolved failures')
        if (set(row) != fields or type(speed) is not int or speed not in (1, 5)
                or row['start'] != start or order.index(row['end']) < order.index(start)
                or row['end'] == 'menu' or (row['end'] == 'facility') != (i == len(rows) - 1)
                or type(row['checks']) is not int or type(row['failures']) is not int
                or not 0 <= row['failures'] < row['checks']):
            raise ValueError('Invalid campaign segment')
        speeds.add(speed)
        start, outstanding = row['end'], row['failures']
        total += row['checks'] - outstanding
    initial = rows[0]['qaSpeed']
    mode = 'mixed' if len(speeds) > 1 else 'realtime' if initial == 1 else 'native_5x'
    if (outstanding or total != checked['routeChecks'] or checked['routeTiming'] != mode
            or checked['qaSpeed'] != ('mixed' if mode == 'mixed' else initial)
            or checked['bootSpeed'] != initial or checked['lobbySpeed'] != initial):
        raise ValueError('Inconsistent route totals, speed or completion')


def check_inventory(package, features, pages, data):
    root = package.resolve().parent
    checked = data['verification']
    if data['exportedFeatures'] != features or checked['startupPages'] != pages:
        raise ValueError('Manifest does not describe this set of campaign resources')
    check_playtests(checked)
    listed = set()
    for row in data['files']:
        name = row['file']
        path = root / name
        if not path.resolve().is_relative_to(root) or name.casefold() in listed or path.relative_to(root).as_posix() != name:
            raise ValueError(f'Invalid inventory path: {name}')
        if not path.is_file() or row['bytes'] <= 0 or path.stat().st_size != row['bytes']:
            raise ValueError(f'Incomplete or missing file: {name}')
        listed.add(name.casefold())
    required = {package.name, package.with_suffix('.exe').name, 'ASSET_CREDITS.md',
                'licenses/Godot-LICENSE.txt', 'licenses/ffmpeg/NOTICE.txt',
                'avcodec-60.dll', 'avfilter-9.dll', 'avformat-60.dll', 'avutil-58.dll',
                'swresample-4.dll', 'swscale-7.dll'}
    missing = {name for name in required if name.casefold() not in listed}
    if missing:
        raise ValueError(f'Missing player or notices in inventory: {sorted(missing)}')
    if not any(Path(name).name == 'libgdffmpeg.windows.template_release.x86_64.dll' for name in listed):
        raise ValueError('Missing video decoder in player inventory')
    if (root / 'override.cfg').exists() or (root / 'project.godot').exists():
        raise ValueError('Unexpected test override or source project in the player directory')
    return {'version': data['version'], 'commit': data['commit'], 'files': len(listed)}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('package', type=Path)
    parser.add_argument('--expected-feature', required=True)
    parser.add_argument('--player-files', type=Path, metavar='PROJECT')
    parser.add_argument('--prepared-shaders', type=Path, metavar='DIRECTORY')
    parser.add_argument('--installed', action='store_true', help='Check the extracted player against build-manifest.json')
    args = parser.parse_args()
    if args.prepared_shaders and not args.player_files:
        parser.error('--prepared-shaders requires --player-files')
    names = set() if args.player_files or args.installed else None
    actual, version = packed_identity(args.package, entries=names)
    if args.expected_feature not in actual:
        raise SystemExit(f'Export rejected: missing {args.expected_feature}; actual features: {actual}')
    result = {'package': str(args.package), 'exportedFeatures': actual, 'passed': True}
    if names is not None:
        result['startupAssets'] = check_player_files(names, args.player_files)
    if args.prepared_shaders:
        result['preparedShaders'] = check_prepared_shaders(names, args.prepared_shaders)
    if args.installed:
        result['installation'] = check_installed(args.package, actual, result['startupAssets'], version)
    print(json.dumps(result))
