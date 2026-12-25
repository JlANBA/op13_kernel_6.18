#!/usr/bin/env python3
"""Generate a depmod-ordered initramfs fragment for disposable virt guests."""
from pathlib import Path
import sys
import os

root = Path(sys.argv[1]).resolve() / ('lib/modules/7.3.11-bushi.love-' + os.environ.get('VARIANT', 'test1'))
work = Path(sys.argv[2]).resolve()
requested = sys.argv[3:]
if requested in (['all'], ['virt']):
    # virt lacks Qualcomm IMEM, IPCLite global partition, RPMH DT node, and CNSS WLAN DT nodes.
    skip = {
        'boot_stats', 'ipclite_test', 'oplus_rpmh_statics',
        'cnss_utils', 'cnss_prealloc', 'cnss_plat_ipc_qmi_svc',
        'wlan_firmware_service', 'cnss_nl', 'btpower', 'cnss2',
        'qca_cld3_peach_v2', 'bt_fm_swr', 'btfm_slim_codec',
    } if requested == ['virt'] else set()
    requested = sorted(p.stem for p in (root / 'updates').glob('*.ko') if p.stem not in skip)
if not requested:
    raise SystemExit('Select at least one module name')
deps = {}
for line in (root / 'modules.dep').read_text().splitlines():
    path, children = line.split(':')
    deps[path] = children.split()
seen = set()
order = []


def visit(path):
    if path in seen:
        return
    if path not in deps:
        raise SystemExit(f'Module absent from modules.dep: {path}')
    seen.add(path)
    for dep in reversed(deps[path]):
        visit(dep)
    order.append(path)


for name in requested:
    visit(f'updates/{name}.ko')
print('dir /soc 755 0 0')
print(f'file /bin/qrtr-test {work}/qrtr-test 755 0 0')
with (work / 'soc.list').open('w') as output:
    for name in order:
        path = root / name
        print(f'file /soc/{path.name} {path} 644 0 0')
        print(path.name, file=output)
print(f'file /soc/list {work}/soc.list 644 0 0')
