#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export VARIANT=${VARIANT:-test2}
work=$(realpath "$1")
media_work=$(realpath "$2")
out=$PWD/out/gki-7311-$VARIANT
release=$([[ $VARIANT == release ]] && echo 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k || echo 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k-$VARIANT)
source "$(dirname "${BASH_SOURCE[0]}")/toolchain_7311.sh"

rm -rf "$work/stage" "$work/soc" "$work/media"
cp -a "$media_work/stage" "$work/stage"
cp -a "$media_work/soc" "$work/soc"
cp "$media_work/media.dirs" "$work/media.dirs"
ln -sfn "$media_work/media" "$work/media"

dest=$work/stage/lib/modules/$release/updates
test -s "$work/logs/modules.built"
: > "$work/vendor.list"
: > "$work/vendor.dirs"
while IFS='|' read -r name ko; do
    test -s "$ko"
    base=${ko##*/}
    file=$dest/$base
    test ! -e "$file"
    llvm-strip --strip-debug -o "$file" "$ko"
    "$out/scripts/sign-file" sha256 "$out/certs/signing_key.pem" "$out/certs/signing_key.x509" "$file"
    echo "$base" >> "$work/vendor.list"
    echo "obj/$name" >> "$work/vendor.dirs"
done < "$work/logs/modules.built"

LC_ALL=C sort -u -o "$work/vendor.list" "$work/vendor.list"
depmod -b "$work/stage" -e -E "$out/Module.symvers" "$release" 2>"$work/depmod.log"
if [[ -s $work/depmod.log ]]; then
    head -40 "$work/depmod.log" >&2
    exit 1
fi
python3 -I scripts/verify_soc_7311.py "$work"
python3 -I scripts/check_vendor_7311.py "$work" "$media_work"
echo "Verified vendor stage: $work/stage"
