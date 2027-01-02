"""Offline checks for the combined PJZ110 KernelSU companion. No live driver loading."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
TARGET = os.environ.get("OP13_POWER_TARGET", "ksu2")
REL = "7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k" if TARGET == "release" else "7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k-test4b"
LABEL = "7.3.11" if TARGET == "release" else "test4b"
OUT = ROOT / ("out/power-7311-release" if TARGET == "release" else "out/power-7311")
ZIP = OUT / "power" / f"bushi_power-v1.1.1-{REL}.zip"
CERT = ROOT / ("out/gki-7311-release/certs/signing_key.x509" if TARGET == "release" else "out/gki-7311-test4b/certs/signing_key.x509")
CHARGER = ROOT / ("out/boot-release/stage/rd/lib/modules/oplus_chg_v2.ko" if TARGET == "release" else "out/boot-test4b/stage/rd-ksu2/lib/modules/oplus_chg_v2.ko")


def verify(data, tmp):
    marker = b"~Module signature appended~\n"
    end = len(data) - len(marker) - 12
    size = int.from_bytes(data[end + 8:end + 12], "big")
    assert data.endswith(marker) and 0 < size < end and data[end + 2] == 2
    assert data[18:20] == b"\xb7\x00" and f"vermagic={REL} ".encode() in data
    (tmp / "sig").write_bytes(data[end-size:end])
    (tmp / "body").write_bytes(data[:end-size])
    subprocess.run(["openssl", "cms", "-verify", "-binary", "-inform", "DER",
                    "-nointern", "-noverify", "-certfile", tmp / "cert.crt",
                    "-in", tmp / "sig", "-content", tmp / "body", "-out", os.devnull], check=True)


def test_install(tmp, pkg):
    adb = tmp / "adb"
    live = adb / "modules"
    dest = adb / "modules_update/bushi_power"
    env = dict(PATH="/usr/bin:/bin", DRY_RUN="1", CVCHG_DEVICE_MODEL="PJZ110",
               CVCHG_SOC_VENDOR="qcom", VOT=str(tmp / "vot"), BOOTMODE="true",
               MODPATH=str(dest), OSRELEASE_FILE=str(tmp / "release"))
    (tmp / "release").write_text(REL + "\n")
    for vot in ("UFCS_CURR", "COOL_DOWN", "FV_MAX", "CHG_DISABLE"):
        (tmp / "vot" / vot).mkdir(parents=True)
    for name in ("customize.sh", "power.sh"):
        path = pkg / name
        text = path.read_text().replace("/data/adb", str(adb))
        path.write_text(text.replace("/proc/sys/kernel/osrelease", str(tmp / "release")))
    # Exercise the real ARM64 init-conf, check-platform and check-conf commands.
    binary = pkg / "cvchg/bin/cvchg"
    binary.rename(binary.with_suffix(".elf"))
    binary.write_text('#!/bin/sh\nexec qemu-aarch64 "$0.elf" "$@"\n')
    binary.chmod(0o755)
    stub = """
abort() { echo "$*" >&2; exit 1; }
ui_print() { echo "$*"; }
getprop() { echo PJZ110; }
uname() { echo aarch64; }
set_perm() { test -f "$1" && chmod "$4" "$1"; }
set_perm_recursive() { test -d "$1" && chmod "$5" "$1"/*; }
"""
    def run_event(name, reason):
        result = subprocess.run(["sh", "-c", stub + '\n. "$0"', dest / (name + ".sh")],
                                env=env, check=True, capture_output=True, text=True)
        assert reason in result.stderr and not (dest / ".started").exists(), result.stderr

    def install(error=None):
        if dest.exists():
            shutil.rmtree(dest)
        shutil.copytree(pkg, dest)
        result = subprocess.run(["sh", "-ec", stub + '\n. "$MODPATH/customize.sh"'],
                                env=env, capture_output=True, text=True)
        if error is None:
            assert result.returncode == 0, result.stderr
        else:
            assert result.returncode != 0 and error in result.stderr, result.stderr

    install()
    status = subprocess.check_output(["qemu-aarch64", dest / "uvctl/bin/uvctl.bin", "webui", "status"],
                                     env={**env, "MODDIR": str(dest / "uvctl")})
    assert json.loads(status)["config"]["enabled"] is False
    old = live / "bushi_power"
    shutil.copytree(dest, old)
    conf = old / "uvctl/uvctl.conf"
    conf.write_text(conf.read_text().replace("ENABLED=0", "ENABLED=1").replace("2800", "2900"))
    logs = old / "cvchg/logs"
    logs.mkdir(exist_ok=True)
    (logs / "history").write_text("old")
    (logs / ".pid").write_text("stale")
    install()
    assert (dest / "uvctl/uvctl.conf").read_bytes() == conf.read_bytes()
    assert (dest / "cvchg/logs/history").read_text() == "old"
    assert not (dest / "cvchg/logs/.pid").exists()
    dirty = old / "uvctl/state.conf"
    dirty.write_text("HW_DIRTY=1\n")
    install("恢复原厂")
    dirty.unlink()
    (tmp / "release").write_text("6.18.70-bushi.love-exp3\n")
    install("请先启动")
    for event in ("post-fs-data", "service", "late-load"):
        run_event(event, f"请启动 PJZ110 的 {LABEL} 内核")
    (tmp / "release").write_text(REL + "\n")
    (live / "cvchg").mkdir()
    run_event("service", "请先停用或卸载独立模块 cvchg")
    (tmp / "vot/CHG_DISABLE").rmdir()
    install("充电平台校验失败")
    print("PASS: ARM64 config, fresh install, migration, dirty gauge, rollback, conflicts, platform guard")


with TemporaryDirectory() as folder, ZipFile(ZIP) as z:
    tmp = Path(folder)
    assert z.testzip() is None and len(set(z.namelist())) == len(z.namelist())
    assert sorted(n for n in z.namelist() if n.endswith(".ko")) == ["cvchg/bin/cvchg.ko", "uvctl/bin/uvctl.ko"]
    subprocess.run(["openssl", "x509", "-inform", "DER", "-in", CERT, "-out", tmp / "cert.crt"], check=True)
    for part in ("cvchg", "uvctl"):
        verify(z.read(f"{part}/bin/{part}.ko"), tmp)
        js = z.read(f"webroot/{part}.js")
        assert f"/data/adb/modules/bushi_power/{part}".encode() in js
        assert f"/data/adb/modules/{part}".encode() not in js
    verify(CHARGER.read_bytes(), tmp)
    assert "versionCode=10101" in z.read("module.prop").decode()
    for name in ("module.prop", "customize.sh", "power.sh"):
        assert REL.encode() in z.read(name) and b"6.18.70" not in z.read(name)
    z.extractall(tmp / "pkg")
    test_install(tmp, tmp / "pkg")
    print(hashlib.sha256(ZIP.read_bytes()).hexdigest(), ZIP.name)
