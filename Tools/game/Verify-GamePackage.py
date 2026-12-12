"""Inspect actual Godot PCK v3/v4 settings, rather than trust release labels."""
import argparse
import hashlib
import json
import struct
from pathlib import Path


def packed_file(pack_path, wanted):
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


def exported_features(pack_path):
    data = packed_file(pack_path, 'project.binary')
    if data[:4] != b'ECFG':
        raise ValueError('Invalid packed project settings')
    count = struct.unpack_from('<I', data, 4)[0]
    cursor = 8
    features = []
    for _ in range(count):
        length = struct.unpack_from('<I', data, cursor)[0]
        cursor += 4
        name = data[cursor:cursor + length].decode()
        cursor += length
        length = struct.unpack_from('<I', data, cursor)[0]
        cursor += 4
        value = data[cursor:cursor + length]
        cursor += length
        if name == '_custom_features':
            kind, size = struct.unpack_from('<II', value)
            if kind != 4:
                raise ValueError('Custom features must be a string')
            features = value[8:8 + size].decode().split(',')
    return features


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('package', type=Path)
    parser.add_argument('--expected-feature', required=True)
    args = parser.parse_args()
    actual = exported_features(args.package)
    if args.expected_feature not in actual:
        raise SystemExit(f'Export rejected: missing {args.expected_feature}; actual features: {actual}')
    print(json.dumps({'package': str(args.package), 'exportedFeatures': actual, 'passed': True}))
