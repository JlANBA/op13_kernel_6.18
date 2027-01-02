#!/usr/bin/env python3
"""Offline checks for the PJZ110 7.3 unified bushi_addon package."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
REL = os.environ.get("OP13_RELEASE", "7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k")
OUT = ROOT / "out/power-7311-release"
ZIP = OUT / "addon" / f"bushi_addon-v1.0.0-{REL}.zip"
CERT = ROOT / "out/gki-7311-release/certs/signing_key.x509"
CHARGER = ROOT / "out/boot-release/stage/rd/lib/modules/oplus_chg_v2.ko"


def verify_ko(data, tmp):
    marker = b"~Module signature appended~\n"
    end = len(data) - len(marker) - 12
    size = int.from_bytes(data[end + 8:end + 12], "big")
    assert data.endswith(marker) and 0 < size < end and data[end + 2] == 2
    assert data[18:20] == b"\xb7\x00" and f"vermagic={REL} ".encode() in data
    (tmp / "sig").write_bytes(data[end - size:end])
    (tmp / "body").write_bytes(data[:end - size])
    subprocess.run(
        [
            "openssl", "cms", "-verify", "-binary", "-inform", "DER",
            "-nointern", "-noverify", "-certfile", tmp / "cert.crt",
            "-in", tmp / "sig", "-content", tmp / "body", "-out", os.devnull,
        ],
        check=True,
    )


def test_install(tmp, pkg):
    adb = tmp / "adb"
    live = adb / "modules"
    dest = adb / "modules_update/bushi_addon"
    env = dict(
        PATH="/usr/bin:/bin",
        DRY_RUN="1",
        CVCHG_DEVICE_MODEL="PJZ110",
        CVCHG_SOC_VENDOR="qcom",
        VOT=str(tmp / "vot"),
        BOOTMODE="true",
        MODPATH=str(dest),
        OSRELEASE_FILE=str(tmp / "release"),
    )
    (tmp / "release").write_text(REL + "\n")
    for vot in ("UFCS_CURR", "COOL_DOWN", "FV_MAX", "CHG_DISABLE"):
        (tmp / "vot" / vot).mkdir(parents=True)
    for rel in ("customize.sh", "bin/common.sh", "bin/bushi_ctl.sh", "post-fs-data.sh", "service.sh", "uninstall.sh"):
        path = pkg / rel
        text = path.read_text(encoding="utf-8").replace("/data/adb", str(adb))
        path.write_text(text.replace("/proc/sys/kernel/osrelease", str(tmp / "release")), encoding="utf-8")

    # Wrap ARM64 binaries with qemu-aarch64 so real cvchg/uvctl commands run offline.
    elf_dir = tmp / "elfs"
    elf_dir.mkdir(exist_ok=True)
    for part in ("cvchg", "uvctl"):
        binary = pkg / part / "bin" / part
        elf = elf_dir / f"{part}.elf"
        shutil.move(binary, elf)
        elf.chmod(0o755)
        binary.write_text(f'#!/bin/sh\nexec qemu-aarch64 "{elf}" "$@"\n')
        binary.chmod(0o755)

    def make_stub(krel):
        return f"""
abort() {{ echo "$*" >&2; exit 1; }}
ui_print() {{ echo "$*"; }}
getprop() {{ echo PJZ110; }}
uname() {{ if [ "$1" = "-r" ]; then echo "{krel}"; else echo aarch64; fi; }}
set_perm() {{ test -f "$1" && chmod "$4" "$1"; }}
set_perm_recursive() {{ test -d "$1" && find "$1" -type d -exec chmod "$4" {{}} + && find "$1" -type f -exec chmod "$5" {{}} +; }}
"""

    def install(krel=REL, expect_err=None):
        if dest.exists():
            shutil.rmtree(dest)
        shutil.copytree(pkg, dest)
        result = subprocess.run(
            ["sh", "-ec", make_stub(krel) + '\n. "$MODPATH/customize.sh"'],
            env=env,
            capture_output=True,
            text=True,
        )
        if expect_err is None:
            assert result.returncode == 0, result.stderr + result.stdout
        else:
            assert result.returncode != 0 and expect_err in (result.stderr + result.stdout), (
                f"expected {expect_err!r}, got rc={result.returncode}, out={result.stdout!r}, err={result.stderr!r}"
            )

    # 1. Fresh install on 7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k
    install()
    tuning = (dest / "bushi_tuning.conf").read_text()
    assert "PTSHARE_AUTO=1" in tuning and "WALT_OPT=1" in tuning and "DEEP_SLEEP_SYNC=1" in tuning
    status = json.loads(
        subprocess.check_output(
            ["qemu-aarch64", str(elf_dir / "uvctl.elf"), "webui", "status"],
            env={**env, "MODDIR": str(dest / "uvctl")},
        )
    )
    assert status["config"]["enabled"] is True, status
    assert status["config"]["mode"] in ("a1", "shutdown_only"), status
    assert int(status["config"]["target_mv"]) == 2800, status

    # 2. Migration preserves config & logs and strips hidden runtime files
    old = live / "bushi_addon"
    shutil.copytree(dest, old)
    conf = old / "uvctl/uvctl.conf"
    conf.write_text(conf.read_text().replace("2800", "2900"))
    logs = old / "cvchg/logs"
    logs.mkdir(exist_ok=True)
    (logs / "history").write_text("old")
    (logs / ".pid").write_text("stale")
    install()
    assert (dest / "uvctl/uvctl.conf").read_bytes() == conf.read_bytes()
    assert (dest / "cvchg/logs/history").read_text() == "old"
    assert not (dest / "cvchg/logs/.pid").exists()

    # 3. Dirty Mode B gauge blocks upgrade
    dirty = old / "uvctl/state.conf"
    dirty.write_text("HW_DIRTY=1\n")
    install(expect_err="恢复原厂")
    dirty.unlink()

    # 4. Wrong kernel (6.18) blocks install
    install(krel="6.18.70-bushi.love-exp4", expect_err="请先启动 7.3 内核")

    # 5. Conflict detection works for k618_kernel_tuning and bushi_power
    (live / "k618_kernel_tuning").mkdir(parents=True)
    out = subprocess.check_output(
        ["sh", "-ec", f'MODDIR="{dest}"; . "$MODDIR/bin/common.sh"; conflict cvchg'],
        env=env,
        text=True,
    ).strip()
    assert out == "k618_kernel_tuning", out
    shutil.rmtree(live / "k618_kernel_tuning")

    print("PASS: 7.3 bushi_addon ARM64 config (A1 2800mV enabled), PTShare default, migration, dirty guard, kernel guard, conflict guard")


with TemporaryDirectory() as folder, ZipFile(ZIP) as z:
    tmp = Path(folder)
    assert z.testzip() is None and len(set(z.namelist())) == len(z.namelist())
    assert sorted(n for n in z.namelist() if n.endswith(".ko")) == ["cvchg/bin/cvchg.ko", "uvctl/bin/uvctl.ko"]
    subprocess.run(["openssl", "x509", "-inform", "DER", "-in", CERT, "-out", tmp / "cert.crt"], check=True)
    for part in ("cvchg", "uvctl"):
        verify_ko(z.read(f"{part}/bin/{part}.ko"), tmp)
    verify_ko(CHARGER.read_bytes(), tmp)

    # Verify zero stale 6.18 references (except intentional k618_kernel_tuning conflict ID)
    for name in z.namelist():
        if name.endswith((".sh", ".prop", ".html", ".js", "modprobe")):
            text = z.read(name).decode("utf-8")
            cleaned = text.replace("k618_kernel_tuning", "")
            assert not re.search(r"6\.18", cleaned), f"stale 6.18 reference in {name}"
            if name.endswith(".sh") or name.endswith("modprobe"):
                assert "\r" not in text, f"CRLF found in {name}"

    assert REL.encode() in z.read("module.prop")
    assert b"ptshare_auto" in z.read("bin/bushi_ctl.sh")
    assert b"ov-ptshare" in z.read("webroot/index.html")
    assert b"tun-ptshare" in z.read("webroot/app.js")

    z.extractall(tmp / "pkg")
    test_install(tmp, tmp / "pkg")
    print(hashlib.sha256(ZIP.read_bytes()).hexdigest(), ZIP.name)
