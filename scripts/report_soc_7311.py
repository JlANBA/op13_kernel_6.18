#!/usr/bin/env python3
"""Account for every original target using a full, unfiltered QEMU run."""
import csv
from pathlib import Path
import sys

baseline, work, serial = map(Path, sys.argv[1:])
gki = Path(__file__).resolve().parents[1] / 'out/gki-7311'
native = {'cfg80211', 'mac80211', 'coresight', 'coresight-funnel', 'coresight-replicator'}
original = list(csv.DictReader(baseline.open(), delimiter='\t'))
verified = {row['module'] for row in csv.DictReader((work / 'verified.tsv').open(), delimiter='\t')}
in_tree = {Path(line).stem for line in (gki / 'modules.order').read_text().splitlines()}
loaded = {}
for line in serial.read_text().splitlines():
    if line.startswith(('SOC loaded ', 'SOC failed ')):
        _, status, name = line.split()
        if name in loaded:
            raise SystemExit(f'Duplicate guest result for {name}')
        loaded[name] = status
if set(loaded) != verified or not native <= in_tree or len(original) != 269:
    raise SystemExit('Baseline, ACK modules or guest results incomplete')

report = ['original\tprecheck\tprovider\tmodule\tguest']
for row in original:
    name = row['module']
    target = {'qcom-pm8008-regulator': 'qcom-pm8008-platform'}.get(name, name) + '.ko'
    if name in native:
        fields = ('ACK', target, 'not-tested')
    elif target in loaded:
        provider = 'ACK-source-external' if name == 'qcom-rng' else 'vendor'
        fields = (provider, target, loaded.pop(target))
    elif name.startswith('coresight-') or name in {'qti_thermal_vendor_hooks', 'mem-hooks'}:
        fields = ('deferred', '-', 'not-built')
    else:
        raise SystemExit(f'Unaccounted original target {name}')
    report.append('\t'.join((name, row['status'], *fields)))
if loaded:
    raise SystemExit(f'Unexpected modules {loaded}')
(work / 'targets.tsv').write_text('\n'.join(report) + '\n')
