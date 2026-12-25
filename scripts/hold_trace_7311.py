#!/usr/bin/env python3
"""Keep the test4b trace drivers available but out of automatic boot loading."""
import sys
from pathlib import Path

TRACE = {
    "coresight.ko", "coresight-funnel.ko", "coresight-replicator.ko",
    "stm_core.ko", "stm_p_ost.ko", "stm_console.ko", "stm_heartbeat.ko",
    "stm_ftrace.ko",
}


def main(modules, report):
    batch = modules / "k618_batch.load"
    order = batch.read_text().splitlines()
    held = [m for m in order if m in TRACE]
    selected = [m for m in order if m not in TRACE]
    if not held:
        return
    first = set((modules / "modules.load").read_text().splitlines())
    if first & TRACE:
        raise SystemExit(f"Trace driver in first stage: {sorted(first & TRACE)}")
    # modules.dep from depmod includes transitive dependencies.
    for line in (modules / "modules.dep").read_text().splitlines():
        path, deps = line.split(":", 1)
        name = Path(path).name
        if name in first or name in selected:
            missing = TRACE.intersection(Path(d).name for d in deps.split())
            if missing:
                raise SystemExit(f"{name} requires held drivers: {sorted(missing)}")
    report.mkdir(parents=True, exist_ok=True)
    (report / "trace-held.txt").write_text("".join(m + "\n" for m in held))
    batch.with_name("k618_batch.unfiltered").write_bytes(batch.read_bytes())
    batch.write_text("".join(m + "\n" for m in selected))
    print(f"test4b: {len(held)} trace drivers held, {len(selected)} in batch")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
