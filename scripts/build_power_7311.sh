#!/bin/bash
# Standalone KernelSU companion. Never repack boot or change the active device.
set -euo pipefail
cd "$(dirname "$0")/.."
exec 8>out/gki-7311-test4b/.buildlock
flock -n 8 || { echo "GKI build in progress" >&2; exit 1; }
export OP13_POWER_TARGET=ksu2 USE_CCACHE=0 JOBS=${JOBS:-6}
bash scripts/build_cvchg.sh
bash scripts/build_uvctl.sh
python3 -I scripts/build_power.py --ksu2
python3 -I scripts/check_power_7311.py
