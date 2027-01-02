import shutil
#!/usr/bin/env python3
"""Check the PJZ110 module selection, variant-specific code and required imports."""
import csv
from pathlib import Path
import os
import subprocess
import sys

work = Path(sys.argv[1]).resolve()
variant = os.environ.get('VARIANT', 'test2')
tree = work / 'media/vendor/qcom/opensource'
rel = '7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k' if variant == 'release' else f'7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k-{variant}'
stage = work / f'stage/lib/modules/{rel}/updates'


def check(ok, detail):
    if not ok:
        raise SystemExit(detail)


def objects(path):
    return {Path(line).name for line in (tree / path).read_text().splitlines()}


with (work / 'verified.tsv').open() as f:
    rows = {r['module']: r for r in csv.DictReader(f, delimiter='\t')}
soc = {Path(line).stem + '.ko' for line in (work / 'soc/modules.order').read_text().splitlines()}
added = set(rows) - soc
check(len(added) == 36 and soc <= rows.keys(), 'Unexpected media or SoC module set')
check('qrng_dlkm.ko' not in rows and 'qcom-rng.ko' in soc, 'Check RNG driver selection')
touch = 'oplus_bsp_synaptics_tcm2.ko'
aliases = subprocess.check_output(['modinfo', '-F', 'alias', stage / touch], text=True).splitlines()
check('of:N*T*Csynaptics,tcm-spi-hbp' in aliases, 'Missing Synaptics SPI device alias')
check({'oplus_bsp_tp_notify', 'panel_event_notifier', 'oplus_bsp_fw_update', 'oplus_bsp_tp_custom',
       'olc', 'device_info'} <= set(rows[touch]['dependencies'].split(',')), 'Touch dependency mismatch')
print(f"{touch}: {rows[touch]['imports']} imports, Synaptics SPI HBP alias present")
gpu = objects('graphics-kernel/msm_kgsl.mod')
display = objects('display-drivers/msm/msm_drm.mod')
hw_fence = objects('mm-drivers/hw_fence/msm_hw_fence.mod')
check({'adreno_gen8.o', 'adreno_gen8_gmu.o', 'adreno_gen8_hwsched.o', 'kgsl_timeline.o'} <= gpu,
      'Gen8 or timeline objects absent')
check({'msm_hw_fence_synx_translation.o', 'hw_fence_drv_interop.o'} <= hw_fence,
      'msm_hw_fence missing SYNX translation/interop objects')
hw_syms = {line.split()[1] for line in (tree / 'mm-drivers/hw_fence/Module.symvers').read_text().splitlines() if line.strip()}
req_hw_exports = {
    'synx_hwfence_init_interops', 'synx_hwfence_init_ops', 'synx_hwfence_initialize',
    'synx_hwfence_recover', 'synx_hwfence_enable_resources',
}
check(req_hw_exports <= hw_syms, f'msm_hw_fence missing exports: {req_hw_exports - hw_syms}')
hw_nm = subprocess.check_output([(shutil.which('llvm-nm') or '/usr/lib/llvm-22/bin/llvm-nm'), stage / 'msm_hw_fence.ko'], text=True).splitlines()
check(any(line.endswith(' D hw_fence_driver_enable') for line in hw_nm),
      'msm_hw_fence hw_fence_driver_enable must default to true (.data D, not .bss B)')
check('msm_hw_fence' in set(rows['synx-driver.ko']['dependencies'].split(',')),
      'synx-driver.ko must depend on msm_hw_fence')
print(f"msm_hw_fence.ko: {len(hw_fence)} objects, {len(req_hw_exports)} SYNX interop exports, default enabled")
check('kgsl_reclaim.o' not in gpu, 'Unexpected GPU memory reclaim')
cfg = (tree / 'graphics-kernel/gki_sun_gpuconf.h').read_text()
check('CONFIG_QCOM_KGSL_USE_SHMEM' not in cfg, 'Unexpected shmem configuration')
panel = {Path(p).name for p in (tree / 'display-drivers/msm/msm_drm.mod').read_text().splitlines()
         if '/oplus/SM8750/' in p}
check(len(panel) == 22 and {'oplus_adfr.o', 'oplus_display_bl.o', 'oplus_display_pwm.o',
      'oplus_onscreenfingerprint.o', 'oplus_display_notify_tp.o'} <= panel,
      'Missing OnePlus display extension')
for name, required in {
    touch: {'of_drm_find_panel', 'drm_panel_put'},
    'frpc-adsprpc.ko': {'pdr_handle_alloc', 'pdr_add_lookup', 'pdr_handle_release'},
    'synx-driver.ko': req_hw_exports,
    'msm_drm.ko': {'drm_dp_dpcd_read', 'drm_client_init', 'is_project',
                   'touchpanel_event_register_notifier', 'drm_atomic_helper_bridge_create_state',
                   '__devm_drm_bridge_alloc', 'devm_drm_bridge_add'},
    'msm_kgsl.ko': {'dma_fence_wait_any_timeout', 'dma_fence_wait_timeout', 'synx_signal'},
}.items():
    imports = subprocess.check_output(['modprobe', '--show-modversions', stage / name], text=True)
    missing = required - {line.split()[1] for line in imports.splitlines()}
    check(not missing, f'{name}: missing {missing}')
    print(f"{name}: {rows[name]['imports']} imports")
print(f'{len(gpu)} KGSL objects, {len(display)} display object names, {len(panel)} OnePlus SM8750 objects')
print(f"{len(added)} additional modules, {sum(int(rows[n]['imports']) for n in added)} imports")
(work / 'media.list').write_text(''.join(name + '\n' for name in sorted(added)))
