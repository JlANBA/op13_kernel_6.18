#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export VARIANT=${VARIANT:-test2}
root=$PWD
base=${VENDOR_BASE:-$root/../port/vendor}
soc_work=$(realpath "${1:?supply verified SoC work directory}")
media_work=$(realpath "${2:?supply verified media work directory}")
release=$([[ $VARIANT == release ]] && echo 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k || echo 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k-$VARIANT)

test -s "$soc_work/verified.tsv"
test -s "$media_work/verified.tsv"
test -d "$media_work/stage/lib/modules/$release"

vendor_base=09356f66c2c06bce50221ac82d0232955e648077
test "$(git -C "$base" rev-parse "${vendor_base}^{tree}")" = bc4d88af49290795b81b0126c9c48d15e1c5ae02

work=$(mktemp -d "$root/out/vendor-7311.XXXXXX")
echo "Vendor work: $work"
export SOC_WORK=$soc_work MEDIA_WORK=$media_work VENDOR_SRC=$work/vendor VENDOR_OUT=$work VENDOR_LOG=$work/logs
mkdir -p "$VENDOR_SRC" "$VENDOR_LOG"
git -C "$base" archive "$vendor_base" | tar -x -C "$VENDOR_SRC"
(cd "$VENDOR_SRC"
 export GIT_CEILING_DIRECTORIES="$work"
 git -c core.whitespace=cr-at-eol apply --check "$root/scripts/vendor-7311.patch"
 git -c core.whitespace=cr-at-eol apply "$root/scripts/vendor-7311.patch"
)
bash scripts/build_vendor_7311.sh
test "$(wc -l < "$VENDOR_LOG/modules.built")" = 59
bash scripts/stage_vendor_7311.sh "$work" "$media_work"
