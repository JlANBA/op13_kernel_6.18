#!/usr/bin/env python3
"""Bundle matching signed companion packages as a single optional KernelSU module."""
import argparse
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import re
import subprocess

root = Path(__file__).resolve().parents[1]
template = root / "tools/bushi_power"
base = "/data/adb/modules/bushi_power"
icons = {
    "cvchg": "M14 2 4 14h7l-1 8 10-13h-7z",
    "uvctl": "M3 6h15a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1z M22 10v4 M6 10v4m4-4v4",
}
pages = {"cvchg": ("index.html", "恒压充电"), "uvctl": ("battery.html", "电池解容")}


def tabs(active):
    nav = '<nav class="bp-tabs" aria-label="电池管理">'
    for key, (path, title) in pages.items():
        tag, attr = ("span", 'aria-current="page"') if key == active else ("a", f'href="{path}"')
        nav += (f'<{tag} {attr}><svg aria-hidden="true" viewBox="0 0 24 24" fill="none" '
                'stroke="currentColor" stroke-linejoin="round" stroke-linecap="round" '
                f'stroke-width="2"><path d="{icons[key]}"/></svg>{title}</{tag}>')
    return nav + "</nav>"


def once(s, old, new):
    if s.count(old) != 1:
        raise ValueError(f"Expected exactly once in upstream WebUI: {old}")
    return s.replace(old, new)


def webui(files, archive, part):
    page = archive.read("webroot/index.html").decode()
    js = archive.read("webroot/app.js").decode()
    css = archive.read("webroot/style.css").decode()
    page = once(page, 'href="style.css?', f'href="{part}.css?')
    page = once(page, 'src="app.js?', f'src="{part}.js?')
    heading = re.findall('<h1 class="page-title">[^<]+</h1>', page)[0]
    page = once(page, heading, tabs(part))
    page = re.sub(r"<title>.*?</title>", "<title>bushi.love · " + pages[part][1] + "</title>", page)
    if part == "cvchg":
        # KSU moduleInfo() now points at the parent. Never use that directory as cvchg's root.
        js = once(js, "var moduleDir = resolveModuleDir();", "var moduleDir = DEFAULT_MODULE_DIR;")
        js = once(js, '"/bin/cvchg recon"', '"/bin/webui.sh --recon"')
        busy, dirty, toast = "state.busy", "state.dirty", "toast"
    else:
        busy, dirty, toast = "opBusy", "(lastData && isDraftDirty())", "showToast"
    js = js.replace("/data/adb/modules/" + part, base + "/" + part)
    guard = """
  document.querySelector(".bp-tabs a").addEventListener("click", function(e) {
    if (BUSY || DIRTY) {
      e.preventDefault();
      TOAST(BUSY ? "操作进行中，请稍候" : "请先应用或撤销修改");
    }
  });
"""
    js = once(js, '"use strict";', '"use strict";\n' + guard.replace("BUSY", busy)
              .replace("DIRTY", dirty).replace("TOAST", toast))
    files["webroot/" + pages[part][0]] = page.replace(part + "_theme", "bushi_power_theme").encode()
    files["webroot/" + part + ".js"] = js.replace(part + "_theme", "bushi_power_theme").encode()
    files["webroot/" + part + ".css"] = (css + "\n" + (template / "switch.css").read_text()).encode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ksu2", action="store_true", help="target PJZ110 ACK 7.3.11 test4b")
    parser.add_argument("--release", action="store_true", help="target PJZ110 ACK 7.3.11 release")
    args = parser.parse_args()
    ksu2 = args.ksu2
    rel73 = args.release
    is73 = ksu2 or rel73
    release = "7.3.11-bushi.love" if rel73 else ("7.3.11-bushi.love-test4b" if ksu2 else "6.18.70-bushi.love-exp3")
    cv = "v2.4.2" if is73 else "v2.4.1"
    bundle = "v1.1.0" if is73 else "v1.0.0"
    out = root / "out"
    if rel73:
        out /= "power-7311-release"
    elif ksu2:
        out /= "power-7311"
    meta = {
        "RELEASE": release,
        "LABEL": "7.3.11" if rel73 else ("test4b" if ksu2 else "EXP3"),
        "VERSION": bundle + ("-7.3.11" if rel73 else ("-test4b" if ksu2 else "-exp3")),
        "CODE": "10100" if is73 else "10000",
        "CVCHG": cv[1:],
        "DEFAULT": "首次安装解容默认关闭，升级保留原配置" if is73 else "首次安装默认 A1 2800 mV",
        "NOTICE": ("首次安装解容默认关闭。降低关机电压会增加深放风险" if is73
                   else "首次安装解容，默认 A1 2800 mV，使用系统电量显示"),
    }
    files = {}
    for name in ("module.prop", "customize.sh", "power.sh"):
        content = (template / name).read_text()
        files[name] = re.sub(r"@([A-Z]+)@", lambda m: meta[m[1]], content).encode()
    for event in ("post-fs-data", "service", "late-load", "uninstall"):
        files[event + ".sh"] = ('''#!/system/bin/sh
BP=$(cd "$(dirname "$0")" && pwd) || exit 1
. "$BP/power.sh" || exit 1
bp_event ''' + event + "\n").encode()
    for part, version in (("cvchg", cv), ("uvctl", "v13.0.0")):
        source = out / part / f"{part}-{version}-{release}.zip"
        with ZipFile(source) as z:
            if z.testzip() or [n for n in z.namelist() if n.endswith(".ko")] != [f"bin/{part}.ko"]:
                raise ValueError(source)
            ko = z.read(f"bin/{part}.ko")
            if (f"vermagic={release} ".encode() not in ko or
                    not ko.endswith(b"~Module signature appended~\n")):
                raise ValueError("Wrong kernel release or unsigned driver")
            if f"id={part}\n".encode() not in z.read("module.prop"):
                raise ValueError(part)
            if not re.search(rb"(?m)^version=v?" + re.escape(version[1:].encode()) + rb"-bushi$", z.read("module.prop")):
                raise ValueError(f"Unexpected {part} controller version")
            for name in z.namelist():
                if name.endswith("/"):
                    continue
                if name.startswith("META-INF/") and part == "cvchg":
                    files[name] = z.read(name)
                if name.startswith(("LICENSE", "THIRD-PARTY", "bin/")) or name in (
                        "module.prop", "BUILD.txt", part + ".conf", "README.md"):
                    files[part + "/" + name] = z.read(name)
            webui(files, z, part)
            print(source.name, sha256(source.read_bytes()).hexdigest())

    # Only the WebUI shims accept commands from the WebView. Limit them to the original UI verbs.
    shim = b'''#!/system/bin/sh
BP=$(cd "$(dirname "$0")/../.." && pwd) || exit 1
. "$BP/power.sh" || exit 1
'''
    files["uvctl/bin/uvctl"] = shim + b'''bp_web uvctl
[ "$1" = webui ] || exit 1
exec "$MODDIR/bin/uvctl.bin" "$@"
'''
    files["cvchg/bin/webui.sh"] = shim + b'''bp_web cvchg
if [ "$1" = --recon ]; then exec "$MODDIR/bin/cvchg" recon; fi
exec "$MODDIR/bin/cvchg" webui "$@"
'''
    if is73:
        files["uvctl/uvctl.conf"] = once(files["uvctl/uvctl.conf"].decode(), "ENABLED=1", "ENABLED=0").encode()
    destination = out / "power" / f"bushi_power-{bundle}-{release}.zip"
    destination.parent.mkdir(exist_ok=True)
    with ZipFile(destination.with_suffix(".tmp"), "w") as z:
        for name, data in sorted(files.items()):
            if data.startswith(b"#!/system/bin/sh"):
                subprocess.run(["sh", "-n"], input=data, check=True)
            executable = name.endswith((".sh", "update-binary")) or ("/bin/" in name and not name.endswith(".ko"))
            info = ZipInfo(name)
            info.external_attr = (0o100755 if executable else 0o100644) << 16
            z.writestr(info, data, ZIP_DEFLATED, compresslevel=9)
    destination.with_suffix(".tmp").replace(destination)
    print(destination, sha256(destination.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
