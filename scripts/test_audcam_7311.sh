#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export VARIANT=${VARIANT:-test2}
root=$PWD
base=${AUDCAM_BASE:-$root/../port/audcam}
soc_work=$(realpath "${1:?supply verified SoC work directory}")
vendor_work=$(realpath "${2:?supply verified vendor work directory}")
release=$([[ $VARIANT == release ]] && echo 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k || echo 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k-$VARIANT)

test -s "$soc_work/verified.tsv"
test -s "$vendor_work/verified.tsv"
test -d "$vendor_work/stage/lib/modules/$release"

audcam_base=9765eb5c8c3059e4e2dcd9ea77665314597ae92e
test "$(git -C "$base" rev-parse "${audcam_base}^{tree}")" = 129795a8ccb43103264c03a82f4d67f75198a109

work=$(mktemp -d "$root/out/audcam-7311.XXXXXX")
echo "Audcam work: $work"
export SOC_WORK=$soc_work VENDOR_WORK=$vendor_work AUDCAM_SRC=$work/audcam AUDCAM_OUT=$work AUDCAM_LOG=$work/logs
mkdir -p "$AUDCAM_SRC" "$AUDCAM_LOG"
git -C "$base" archive "$audcam_base" | tar -x -C "$AUDCAM_SRC"
(cd "$AUDCAM_SRC"
 export GIT_CEILING_DIRECTORIES="$work"
 git -c core.whitespace=cr-at-eol apply --check "$root/scripts/audcam-7311.patch"
 git -c core.whitespace=cr-at-eol apply "$root/scripts/audcam-7311.patch"
)
bash scripts/build_audcam_7311.sh
test "$(wc -l < "$AUDCAM_LOG/modules.built")" = 64
bash scripts/stage_audcam_7311.sh "$work" "$vendor_work"
