#!/usr/bin/env python3
"""Select 1-based ranges in the full OP13 batch, preserving order and dependencies."""
import argparse
import re
import shutil
from pathlib import Path


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("ranges", nargs="*", help="full-list positions, e.g. 161-164 175-185")
    p.add_argument("--base", default="core2", help="existing rd-NAME to extend")
    p.add_argument("--stage", help="create a new rd-NAME for repack_subset_7311.sh")
    p.add_argument("--live", type=Path, help="compare to saved /proc/modules or its first column")
    p.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1] / "out/boot-test4b/stage")
    args = p.parse_args()
    for name in (args.base, args.stage):
        if name is not None and not re.fullmatch(r"[A-Za-z0-9_-]+", name):
            p.error("invalid subset name")

    base = args.root / ("rd-" + args.base)
    mods = base / "lib/modules"
    batch = Path("lib/modules/k618_batch.load")
    full = args.root / "rd" / batch
    unfiltered = full.with_name("k618_batch.unfiltered")
    order = (unfiltered if unfiltered.is_file() else full).read_text().splitlines()
    initial = (base / batch).read_text().splitlines()
    if len(order) != len(set(order)) or [m for m in order if m in initial] != initial:
        p.error("base must be an ordered subset of the unique full list")
    deps = {}
    for line in (mods / "modules.dep").read_text().splitlines():
        key, values = line.split(":", 1)
        deps[Path(key).name] = {Path(v).name for v in values.split()}

    def closure(names):
        todo, result = list(names), set()
        while todo:
            name = todo.pop()
            if name in result:
                continue
            if name not in deps or not (mods / name).is_file():
                p.error(f"missing module or depmod entry: {name}")
            result.add(name)
            todo.extend(deps[name])
        return result

    requested = set(initial)
    for span in args.ranges:
        if not re.fullmatch(r"[0-9]+(-[0-9]+)?", span):
            p.error(f"invalid range: {span}")
        bounds = list(map(int, span.split("-")))
        if not 1 <= bounds[0] <= bounds[-1] <= len(order):
            p.error(f"range outside full batch: {span}")
        requested.update(order[bounds[0]-1:bounds[-1]])
    first = closure((mods / "modules.load").read_text().splitlines())
    wanted = closure(requested) - first
    selected = [m for m in order if m in wanted]
    seen = first.copy()
    for name in selected:
        if deps[name] - seen:
            p.error(f"{name} has missing or late dependencies: {sorted(deps[name] - seen)}")
        seen.add(name)
    if wanted - seen:
        p.error(f"dependencies outside batch: {sorted(wanted - seen)}")
    print(f"first={len(first)} batch={len(selected)} total={len(seen)} remaining={len(order)-len(selected)}")
    print("auto-added", *sorted(wanted - requested))
    if args.live:
        live = {line.split()[0] for line in args.live.read_text().splitlines() if line.strip()}
        expected = {m.removesuffix(".ko").replace("-", "_") for m in seen}
        print("missing", *sorted(expected - live))
        print("extra", *sorted(live - expected))
        if live != expected:
            return 1
    if args.stage:
        target = args.root / ("rd-" + args.stage)
        if target.exists():
            p.error(f"refusing to replace {target}")
        shutil.copytree(base, target)
        (target / batch).write_text("".join(m + "\n" for m in selected))
        print(target)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
