#!/usr/bin/env bash
# build_all.sh: full OnePlus 13 6.18 build pipeline with parallel KSU-LKM stage
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

START_ALL=$(date +%s)
run_step() {
	local name="$1"
	local t0
	t0=$(date +%s)
	echo "=== [$(date +%H:%M:%S)] $name ==="
	bash "scripts/$name"
	echo "--- [$(date +%H:%M:%S)] $name done in $(( $(date +%s) - t0 ))s ---"
}

# 1. GKI kernel (respects OP13_SKIP_PREP=1)
run_step build_gki.sh

# 2. Parallel stage: SoC modules + KSU-LKM (KSU-LKM only depends on out/gki)
echo "=== [$(date +%H:%M:%S)] parallel: build_soc.sh + build_ksu_lkm.sh ==="
T_PAR=$(date +%s)
bash scripts/build_soc.sh &
PID_SOC=$!
bash scripts/build_ksu_lkm.sh &
PID_KSU=$!

FAIL=0
wait "$PID_SOC" || { echo "build_soc.sh FAILED"; FAIL=1; }
wait "$PID_KSU" || { echo "build_ksu_lkm.sh FAILED"; FAIL=1; }
[ "$FAIL" -eq 0 ] || exit 1
echo "--- [$(date +%H:%M:%S)] parallel stage done in $(( $(date +%s) - T_PAR ))s ---"

# 3. Parallel independent small stages: build_tp.sh + build_oplus.sh + build_extra.sh
echo "=== [$(date +%H:%M:%S)] parallel: build_tp.sh + build_oplus.sh + build_extra.sh ==="
T_TP=$(date +%s)
bash scripts/build_tp.sh &
PID_TP=$!
bash scripts/build_oplus.sh &
PID_OPLUS=$!
bash scripts/build_extra.sh &
PID_EXTRA=$!

FAIL=0
wait "$PID_TP" || { echo "build_tp.sh FAILED"; FAIL=1; }
wait "$PID_OPLUS" || { echo "build_oplus.sh FAILED"; FAIL=1; }
wait "$PID_EXTRA" || { echo "build_extra.sh FAILED"; FAIL=1; }
[ "$FAIL" -eq 0 ] || exit 1
echo "--- [$(date +%H:%M:%S)] parallel tp/oplus/extra done in $(( $(date +%s) - T_TP ))s ---"

# 4. Vendor (includes WALT/HMBird II/HANS), Display, Boot image
for s in build_vendor.sh build_display.sh build_bootimg.sh; do
	run_step "$s"
done

echo "=== [$(date +%H:%M:%S)] ALL DONE in $(( $(date +%s) - START_ALL ))s ==="
