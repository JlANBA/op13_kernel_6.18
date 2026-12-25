#!/usr/bin/env python3
"""Reconcile the full 341-module run with the virt-compatible 330-module run."""
import csv
from pathlib import Path
import re
import sys

work, full, virt = map(Path, sys.argv[1:])
with (work / 'verified.tsv').open() as source:
    expected = {row['module'] for row in csv.DictReader(source, delimiter='\t')}
extra = set((work / 'vendor.list').read_text().splitlines())
# Modules requiring QEMU-absent Qualcomm/OnePlus hardware DT nodes (and their CNSS dependents)
skip = {
    'boot_stats.ko', 'ipclite_test.ko', 'oplus_rpmh_statics.ko',
    'cnss_utils.ko', 'cnss_prealloc.ko', 'cnss_plat_ipc_qmi_svc.ko',
    'wlan_firmware_service.ko', 'cnss_nl.ko', 'btpower.ko',
    'cnss2.ko', 'qca_cld3_peach_v2.ko',
}
release = '7.3.11-bushi.love-test2'
bad_common = r'Kernel panic|BUG: |Oops:|WARNING:|disagrees about version|BTF: .*Invalid|module verification failed|CFI failure'
bad_virt = bad_common + r'|Unknown symbol'


def check(ok, message):
    if not ok:
        raise SystemExit(message)


def verify(path, excluded, failures, gki_deps):
    serial = path.read_text(errors='replace')
    bad = bad_common if failures else bad_virt
    check(release in serial and 'Power down' in serial and not re.search(bad, serial), f'{path}: kernel error/warning')
    for token in ('PJZ110 bitmap and DMA fence tests passed', 'ICC debugfs string read/write OK',
                  'tcp_bbr inserted and removed', 'QRTR datagram OK',
                  'mdmfeature_init ret = 0 done', 'oplus_chg_ic_class init',
                  'RNDIS_IPA module is loaded.'):
        check(token in serial, f'{path}: missing {token}')
    for name in ('binder', 'hwbinder', 'vndbinder'):
        check(f'/dev/binderfs/{name} protocol 8' in serial, f'{path}: {name}')
    wanted_all = (expected - excluded) | gki_deps
    for action, wanted in [('loading', wanted_all), ('failed', failures),
                           ('loaded', wanted_all - failures)]:
        names = re.findall(rf'^SOC {action} ([A-Za-z0-9_.-]+\.ko)', serial, re.M)
        check(set(names) == wanted and len(names) == len(wanted),
              f'{path}: {action} mismatch {set(names) ^ wanted}')
    state = 'FAIL' if failures else 'PASS'
    check(set(re.findall(r'^GKI7311: (\w+)$', serial, re.M)) == {state}, f'{path}: {state}')
    if failures:
        check("'/soc/boot_stats.ko': No such device" in serial, 'Unexpected boot_stats failure')
        check('Unable to load global partition information' in serial and
              "'/soc/ipclite_test.ko': Invalid argument" in serial, 'Unexpected IPCLite failure')
        check('oplus_rpmh_statics_init rpmh_node is null' in serial, 'Unexpected oplus_rpmh_statics failure')
        check('cnss_utils: device node not found!' in serial, 'Unexpected cnss_utils failure')
    print(f'{path.name}: {len(wanted_all - failures)}/{len(wanted_all)} loaded '
          f'(incl. {len(gki_deps)} GKI deps), guest {state}')


check(len(expected) == 341 and len(extra) == 56 and extra <= expected, 'Unexpected module manifest')
verify(full, set(), skip, {'rfkill.ko', 'cfg80211.ko'})
verify(virt, skip, set(), set())
rows = ['module\tgroup\tall\tvirt']
for name in sorted(expected):
    group = 'vendor-test3' if name in extra else 'soc-media'
    status = 'failed\texcluded' if name in skip else 'loaded\tloaded'
    rows.append(f'{name}\t{group}\t{status}')
(work / 'load-results.tsv').write_text('\n'.join(rows) + '\n')
print('Load results reconciled (341 modules). This does not test hardware probe or Android userspace.')
