#!/usr/bin/env python3
"""Package the PJZ110 7.3 unified addon (WebUI + tuning + guards + cvchg + uvctl)."""
import argparse
from hashlib import sha256
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
from zipfile import BadZipFile, ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / 'tools/bushi_addon'
VERSIONS = {'cvchg': 'v2.4.3', 'uvctl': 'v13.0.0'}
EXECUTABLES = {
    'system/vendor/bin/modprobe',
    'cvchg/bin/cvchg',
    'uvctl/bin/uvctl',
    'META-INF/com/google/android/update-binary',
}


def find_shell():
    shell = shutil.which('sh')
    if shell:
        return shell
    if os.name == 'nt':
        git = shutil.which('git')
        if git:
            for directory in ('bin', 'usr/bin'):
                candidate = Path(git).resolve().parents[1] / directory / 'sh.exe'
                if candidate.is_file():
                    return str(candidate)
    raise ValueError('sh is required to validate the addon scripts (install Git Bash on Windows)')


def add_companion(files, out, release, part, version):
    source = out / part / f'{part}-{version}-{release}.zip'
    driver = f'bin/{part}.ko'
    binary = f'bin/{part}'
    with ZipFile(source) as z:
        names = z.namelist()
        if len(names) != len(set(names)) or z.testzip() is not None:
            raise ValueError(f'{source}: duplicate or corrupt entries')
        if [n for n in names if n.endswith('.ko')] != [driver]:
            raise ValueError(f'{source}: expected only {driver}')
        ko = z.read(driver)
        if f'vermagic={release} '.encode() not in ko:
            raise ValueError(f'{driver}: wrong vermagic, expected {release}')
        if not ko.endswith(b'~Module signature appended~\n'):
            raise ValueError(f'{driver}: unsigned driver')
        props = z.read('module.prop').decode().splitlines()
        if f'id={part}' not in props or f'Kernel {release}' not in z.read('BUILD.txt').decode().splitlines():
            raise ValueError(f'{source}: unexpected module identity or kernel')
        if part == 'uvctl' and 'bin/uvctl.bin' in names:
            binary = 'bin/uvctl.bin'
        payload = z.read(binary)
        if not payload.startswith(b'\x7fELF'):
            raise ValueError(f'{part}/{binary}: expected an ELF executable')
        files[f'{part}/bin/{part}'] = payload
        files[f'{part}/{driver}'] = ko
        for name in ('BUILD.txt', f'{part}.conf'):
            files[f'{part}/{name}'] = z.read(name)
        for name in names:
            if name.endswith('/'):
                continue
            path = PurePosixPath(name)
            if (path.is_absolute() or '..' in path.parts or '\\' in name or
                    path.as_posix() != name or ':' in name):
                raise ValueError(f'{source}: unsafe entry {name}')
            if name.startswith(('LICENSE', 'THIRD-PARTY')):
                files[f'{part}/{name}'] = z.read(name)
            elif part == 'cvchg' and name.startswith('META-INF/'):
                files[name] = z.read(name)
    # Keep uvctl fresh-install default enabled (A1 2800mV).
    if part == 'uvctl':
        conf = files['uvctl/uvctl.conf'].decode('utf-8')
        if 'ENABLED=0' in conf:
            conf = conf.replace('ENABLED=0', 'ENABLED=1', 1)
            files['uvctl/uvctl.conf'] = conf.encode('utf-8')
    print(source.name, sha256(source.read_bytes()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--release', action='store_true', help='target PJZ110 ACK 7.3.11 release')
    parser.add_argument('--out', type=Path, help='power output root containing cvchg/ and uvctl/')
    parser.add_argument('--kernel-release', help='override gki kernel.release for offline tests')
    args = parser.parse_args()

    out = args.out or (ROOT / 'out/power-7311-release')
    rel_file = ROOT / 'out/gki-7311-release/include/config/kernel.release'
    release = args.kernel_release or (rel_file.read_text().strip() if rel_file.is_file() else '7.3.11-bushi.love')
    if not re.fullmatch(r'7\.3\.[0-9]+[A-Za-z0-9._+-]*', release):
        raise ValueError(f'Unexpected kernel release: {release!r}')

    shell = find_shell()
    files = {}
    for path in TEMPLATE.rglob('*'):
        if path.is_file():
            name = path.relative_to(TEMPLATE).as_posix()
            text = path.read_text(encoding='utf-8').replace('\r\n', '\n').replace('@RELEASE@', release)
            files[name] = text.encode('utf-8')
    for part, version in VERSIONS.items():
        add_companion(files, out, release, part, version)

    destination = out / 'addon' / f'bushi_addon-v1.0.0-{release}.zip'
    destination.parent.mkdir(parents=True, exist_ok=True)
    staging = destination.with_suffix('.tmp')
    try:
        with ZipFile(staging, 'w') as z:
            for name, data in sorted(files.items()):
                executable = name.endswith('.sh') or name in EXECUTABLES
                if name.endswith('.sh') or (executable and data.startswith(b'#!')):
                    if b'\r' in data:
                        raise ValueError(f'CRLF found in shell script: {name}')
                    if subprocess.run([shell, '-n'], input=data).returncode:
                        raise ValueError(f'Shell syntax check failed: {name}')
                info = ZipInfo(name)
                info.create_system = 3
                info.external_attr = (0o100755 if executable else 0o100644) << 16
                z.writestr(info, data, ZIP_DEFLATED, compresslevel=9)
        staging.replace(destination)
    finally:
        staging.unlink(missing_ok=True)
    print(destination, sha256(destination.read_bytes()).hexdigest())


if __name__ == '__main__':
    try:
        main()
    except (BadZipFile, KeyError, OSError, ValueError) as error:
        raise SystemExit(f'build_addon_7311: {error}') from error
