#!/usr/bin/env python3
"""Verify the raw ARM64 Image, compare embedded config, and check staged modules."""
import hashlib
from pathlib import Path
import subprocess
import sys
import os
import zlib

variant = os.environ.get('VARIANT', 'test1')
if variant not in ('test1', 'test2', 'test4', 'test4b', 'release'):
    raise SystemExit('Unknown kernel variant')
out = Path(__file__).resolve().parents[1] / (f'out/gki-7311-{variant}' if variant != 'test1' else 'out/gki-7311')
release = '7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k' if variant == 'release' else '7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k-' + variant
stage = Path(sys.argv[1]) / 'lib/modules' / release / 'kernel'


def check(condition, detail):
    if not condition:
        raise SystemExit(detail)


image = (out / 'arch/arm64/boot/Image').read_bytes()
check(image[56:60] == b'ARM\x64', 'Incorrect ARM64 Image header')
check(f'Linux version {release} '.encode() in image, 'Wrong version')
config = zlib.decompress(image[image.index(b'IKCFG_ST') + 8:], 31)
check(config == (out / '.config').read_bytes(), 'Embedded config differs')
print('Image', len(image), hashlib.sha256(image).hexdigest())
symbols = {}
for line in (out / 'Module.symvers').read_text().splitlines():
    crc, name, *_ = line.split()
    symbols[name] = int(crc, 16)
ordered = {str(Path(name).with_suffix('.ko')) for name in (out / 'modules.order').read_text().splitlines()}
staged = {str(p.relative_to(stage)) for p in stage.rglob('*.ko')}
check(ordered and staged == ordered, f'Module list mismatch: {ordered ^ staged}')
count = 0
for name in sorted(staged):
    p = stage / name
    data = p.read_bytes()
    check(data[18:20] == b'\xb7\0', f'Wrong architecture: {name}')
    check(f'vermagic={release} '.encode() in data, f'Wrong vermagic: {name}')
    check(data.endswith(b'~Module signature appended~\n'), f'No signature: {name}')
    imports = subprocess.check_output(['modprobe', '--show-modversions', str(p)], text=True)
    check(imports.strip(), f'No symbol versions: {name}')
    for line in imports.splitlines():
        crc, sym = line.split()
        check(symbols.get(sym) == int(crc, 16), f'{name}: {sym} CRC differs or missing')
        count += 1
print(f'{len(staged)} signed ARM64 modules, {count} matching versioned imports')
