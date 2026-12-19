(() => {
  const CTL = '/data/adb/modules/k618_kernel_tuning/bin/k618_ctl.sh';
  let lang = (navigator.language || '').toLowerCase().startsWith('zh') ? 'zh' : 'en';
  let theme = localStorage.getItem('k618_theme') || 'auto';

  function applyTheme() {
    const root = document.documentElement;
    if (theme === 'dark' || theme === 'light') {
      root.setAttribute('data-theme', theme);
    } else {
      root.removeAttribute('data-theme');
    }
    const ico = document.getElementById('ico-theme');
    if (ico) {
      if (theme === 'dark') {
        ico.innerHTML = '<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>';
      } else if (theme === 'light') {
        ico.innerHTML = '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M4.93 19.07l1.41-1.41M17.66 6.34l1.41-1.41"/>';
      } else {
        ico.innerHTML = '<circle cx="12" cy="12" r="9"/><path d="M12 3a9 9 0 0 0 0 18z" fill="currentColor" stroke="none"/>';
      }
    }
  }

  const I18N = {
    zh: {
      app_title: '6.18 内核控制台',
      batt_live: '实时电池与充电',
      soc: '电量',
      power: '实时功率',
      voltage: '电芯电压',
      current: '实时电流',
      batt_temp: '电池温度',
      btb_temp: '排线座温度',
      shell_temp: '机身壳温',
      vcells: '双电芯电压',
      vdiff: '电芯压差',
      vbus: '总线电压',
      batt_health_card: '电池健康与容量',
      qmax: '最大容量 QMAX',
      fcc: '测算容量 FCC',
      rm: '剩余容量 RM',
      cycles: '循环次数',
      real_soc: '真实电量',
      hotspot: '热点温度',
      batt_type: '电池类型',
      manu_date: '生产日期',
      shutdown_v: '当前关机电压',
      m_a1_t: '温和软件模式（推荐）',
      m_a1_d: '仅调整软件关机电压门槛，零芯片写入、卸载无残留。',
      m_a2_t: '去锁容模式',
      m_a2_d: '恢复出厂 0 循环关机电压门槛，解除高循环后的渐进锁容。',
      m_b_t: '深度解容模式（一加 13 专用）',
      m_b_d: '按需加载 6.18 解容驱动进行深度解锁，恢复原厂时自动卸载还原。',
      memcomp_card: 'memcomp 状态',
      memcomp_desc: '把后台不常用的内存实时压缩存放，减少杀后台并省电。',
      mc_orig: '压缩前',
      mc_comp: '压缩后',
      mc_ratio: '压缩比',
      sys_status: '内核运行状态',
      kernel_ver: '内核版本',
      uptime: '开机时长',
      oplus_disp: '一加原生显示驱动',
      hmbird: '风驰游戏调度',
      chg_mods: '快充与解容组件',
      credits: '鸣谢：palazik · walunt236 · nakixii · aapplle',
      sec_cvchg: '融合快充与通用快充（UFCS / PPS）',
      cvchg_title: '恒压快充与智能温控',
      cvchg_sub: '一加官方默认走 UFCS 融合快充，也支持第三方 PPS 快充；自动平稳控温并防止高电量提前掉回慢充。',
      cv_ufcs: '允许 UFCS 融合快充',
      cv_ufcs_d: '一加官方默认主力快充协议，也兼容公版 UFCS 充电头（切换后重插生效）。',
      cv_pps: '允许 PPS 通用快充',
      cv_pps_d: '支持第三方 PD/PPS 充电头快充（切换后重插生效）。',
      cv_shell_inj: '解除机身温度降速（壳温覆写）',
      cv_shell_inj_d: '防止机身微热就掉回 5V 慢充；电池超过 50°C 会自动退出交还原厂保护。',
      cv_force_buck: '系统旁路时强制完全断充',
      cv_force_buck_d: '开启系统旁路供电玩游戏时彻底停止给电池涓流充电，进一步降低发热。',
      cv_full_hook: '防止高电量误判充满退回慢充',
      cv_full_hook_d: '推荐开启：避免 80%~95% 时过早掉回 5V，同时完整保留所有过温保护。',
      cv_ladder_hook: '提升高电量段快充电压上限',
      cv_ladder_hook_d: '推荐开启：让快充在高电量阶段保持更久的高速充电。',
      cv_thermal: '期望温控目标 (0.1°C)',
      cv_thermal_d: '把充电时的电池温度平稳控制在目标值附近（如 450 = 45.0°C，建议 400~450）。',
      cv_cap_max: 'UFCS 最大电流上限 (mA)',
      cv_cap_max_d: '按充电头功率自动封顶，默认 13700。',
      cv_pps_max: 'PPS 最大电流上限 (mA)',
      cv_pps_max_d: '限制第三方 PPS 充电头最高电流，默认 5000。',
      cv_setpoint: '恒压目标电芯电压 (mV)',
      cv_setpoint_d: '充电末期维持的最高单芯电压，默认 4560（不建议随意调高）。',
      sec_svooc: '旁路供电、停充上限与 SVOOC 控制',
      svooc_title: '旁路供电与补充限流',
      svooc_sub: '支持一键旁路供电、自定义停充百分比，以及使用 SVOOC 协议时的限流与壳温控制（48°C 或拔线自动还原）。',
      sv_max_ma: 'SVOOC 电流限制 (mA)',
      sv_max_ma_d: '仅在走 SVOOC 协议时生效；填 0 按默认，填 1000~11000 可手动限流降温。',
      sv_shell_c: 'SVOOC 壳温覆写 (0.1°C)',
      sv_shell_c_d: '填 0 关闭；填 350~440（如 370 = 37.0°C）减少边充边用降速，电池超 48°C 自动关闭。',
      sv_up_limit: '自定义停充上限 (%)',
      sv_up_limit_d: '充到设定百分比自动停充保护电池；填 0 或 100 恢复充满。',
      sv_plc: '一键旁路供电',
      sv_plc_d: '暂停给电池充电，改由电源直供机身，适合边插电边玩游戏降温。',
      sv_vooc_dis: '暂时禁用 SVOOC 协议',
      sv_vooc_dis_d: '关闭后不再握手 SVOOC（可强制回落到 UFCS 或普通充电）。',
      sec_uv: '电池可用容量与关机门槛',
      uv_title: '电池解容与关机电压',
      uv_sub: '释放硅碳电池被系统保守策略预留的底部可用电量，减少高循环后“还没用完就关机”的现象。',
      uv_range: '本机安全调节范围',
      uv_cur_mv: '当前生效关机电压',
      uv_mode: '工作模式',
      uv_mode_d: '日常推荐“温和软件模式”（不写芯片、随时无残留还原）；需要完整解锁低电量锁容再选深度模式。',
      uv_target_mv: '目标关机电压 (mV)',
      uv_target_mv_d: '数值越低，低电量时能坚持越久；请在上方本机安全范围内选择。',
      uv_no_ps: '禁止 1% 强制超级省电',
      uv_no_ps_d: '开启后电量掉到 1% 时不再强制弹黑屏省电，便于正常用完底部剩余电量。',
      uv_real_soc: '显示更贴近真实的电量',
      uv_real_soc_d: '让系统电量百分比更贴合电池真实剩余容量。',
      sec_mc: '后台留存与 memcomp',
      tun_mc: 'memcomp 策略',
      tun_mc_sub: '控制后台应用被压缩和回收的积极程度，默认参数已针对一加 13 做好平衡。',
      t_ks: '后台内存压缩积极度 (0~200)',
      t_ks_d: '数值越高，系统越积极把不常用的后台内存压小腾出空间，减少杀后台（默认 80）。',
      t_ds: '前台吃紧时压缩倾向 (0~200)',
      t_ds_d: '数值越低，前台打开大应用时越少等待压缩、跟手度更好（默认 40）。',
      t_mp: '允许压缩内存最大占比 (%)',
      t_mp_d: '限制压缩区最多占总内存的比例，建议 45%~65%（默认 55）。',
      tun_recomp: '冷数据二次深度压缩',
      tun_recomp_d: '对很久不用的压缩内存再压一遍省空间，但会增加一点耗电，日常建议关闭。',
      tun_dedup: '相同内存内容合并',
      tun_dedup_d: '查找并合并重复内存页省空间，会带来一定 CPU 开销，日常建议关闭。',
      sec_vm: '流畅度与读写缓冲',
      tun_vm: '系统内存与磁盘缓冲',
      t_wm: '预留空闲内存水位 (10~500)',
      t_wm_d: '数值越大越早提前腾出空闲内存，减少瞬时卡顿；过大则略降后台数（默认 50）。',
      t_vfs: '文件缓存回收倾向 (10~200)',
      t_vfs_d: '数值越低越偏向保留常用文件目录缓存，应用二次冷启更快（默认 60）。',
      t_dr: '写入缓冲上限 (%)',
      t_dr_d: '允许暂存在内存中待写入存储的数据最大比例（默认 20）。',
      t_dbr: '后台开始落盘阈值 (%)',
      t_dbr_d: '待写入数据达到该比例时开始在后台平滑写入存储，减少集中卡顿（默认 5）。',
      t_cp: '后台主动内存整理强度 (0~100)',
      t_cp_d: '设为 0 可关闭后台频繁整理碎片，降低日常待机耗电与掉帧（默认 0）。',
      save_apply: '保存并应用',
      restore_stock: '恢复原厂',
      restart_svc: '重启服务',
      clear_forces: '清除接管',
      reset_default: '恢复推荐默认',
      tab_overview: '总览',
      tab_charging: '快充',
      tab_uvctl: '解容',
      tab_tuning: '调优',
      saved: '已保存并生效',
      restored: '已恢复原厂设置',
      running: '运行正常',
      active: '已启用',
      inactive: '未启用',
      opensource: '开源版（不含闭源调度）',
      unplugged: '未插电',
      idle: '待机中'
    },
    en: {
      app_title: '6.18 Kernel Console',
      batt_live: 'Battery & Charging',
      soc: 'Battery',
      power: 'Power',
      voltage: 'Cell Voltage',
      current: 'Current',
      batt_temp: 'Battery Temp',
      btb_temp: 'BTB Temp',
      shell_temp: 'Body Temp',
      vcells: 'Cell Voltages',
      vdiff: 'Cell Delta',
      vbus: 'Bus Voltage',
      batt_health_card: 'Battery Health & Capacity',
      qmax: 'QMAX Capacity',
      fcc: 'Measured FCC',
      rm: 'Remaining RM',
      cycles: 'Cycle Count',
      real_soc: 'True SOC',
      hotspot: 'Hotspot Temp',
      batt_type: 'Battery Type',
      manu_date: 'Manufacture Date',
      shutdown_v: 'Shutdown Cutoff',
      m_a1_t: 'Software Mode (Recommended)',
      m_a1_d: 'Adjusts software cutoff only—zero chip writes, clean uninstall.',
      m_a2_t: 'Unlock Aging Cutoff',
      m_a2_d: 'Resets progressive cycle-aging cutoff back to factory 0-cycle level.',
      m_b_t: 'Deep Unlock Mode (OP13)',
      m_b_d: 'Loads 6.18 driver on demand for deep unlock; auto-restores on stock reset.',
      memcomp_card: 'memcomp Status',
      memcomp_desc: 'Compresses idle background apps in RAM to keep more apps alive and save power.',
      mc_orig: 'Before',
      mc_comp: 'After',
      mc_ratio: 'Ratio',
      sys_status: 'Kernel Status',
      kernel_ver: 'Kernel Version',
      uptime: 'Uptime',
      oplus_disp: 'OnePlus Native Display',
      hmbird: 'Game Scheduler (HMBird)',
      chg_mods: 'Charging & Battery Add-ons',
      credits: 'Credits: palazik · walunt236 · nakixii · aapplle',
      sec_cvchg: 'UFCS & PPS Fast Charge Control',
      cvchg_title: 'Constant-Voltage & Thermal Control',
      cvchg_sub: 'Official OnePlus chargers default to UFCS (also supports PPS). Smoothly regulates battery temp and prevents early drop to slow 5V.',
      cv_ufcs: 'Enable UFCS Fast Charge',
      cv_ufcs_d: 'Primary official OnePlus fast charge protocol and universal UFCS chargers (re-plug cable after changing).',
      cv_pps: 'Enable PPS Fast Charge',
      cv_pps_d: 'Allow third-party PD/PPS chargers (re-plug cable after changing).',
      cv_shell_inj: 'Prevent Body-Temp Throttling',
      cv_shell_inj_d: 'Keeps higher speed when warm; automatically hands back to stock at 50°C.',
      cv_force_buck: 'Force Zero-Trickle Bypass',
      cv_force_buck_d: 'Completely stops trickle charging during system bypass.',
      cv_full_hook: 'Prevent Early Drop to 5V',
      cv_full_hook_d: 'Recommended: stops false "full" detection around 80–95% while keeping thermal protection.',
      cv_ladder_hook: 'Raise High-SOC Fast Charge Ceiling',
      cv_ladder_hook_d: 'Recommended: maintains fast charging longer at higher battery levels.',
      cv_thermal: 'Target Battery Temp (0.1°C)',
      cv_thermal_d: 'Smoothly holds battery near this temperature (e.g. 450 = 45.0°C).',
      cv_cap_max: 'UFCS Max Current (mA)',
      cv_cap_max_d: 'Upper current cap for UFCS chargers (default 13700).',
      cv_pps_max: 'PPS Max Current (mA)',
      cv_pps_max_d: 'Upper current cap for PPS chargers (default 5000).',
      cv_setpoint: 'Target Cell Voltage (mV)',
      cv_setpoint_d: 'Constant-voltage target per cell (default 4560).',
      sec_svooc: 'Bypass Charging, Stop Limit & SVOOC',
      svooc_title: 'Bypass & Supplementary Controls',
      svooc_sub: 'One-tap bypass charging, custom stop percentage, plus SVOOC current/temp controls (auto-resets at 48°C or unplug).',
      sv_max_ma: 'SVOOC Current Limit (mA)',
      sv_max_ma_d: 'Applies when using SVOOC; 0 = stock speed, 1000–11000 limits speed.',
      sv_shell_c: 'SVOOC Body Temp Override (0.1°C)',
      sv_shell_c_d: '0 = off; 350–440 (e.g. 370 = 37.0°C) reduces early throttling. Auto-off above 48°C.',
      sv_up_limit: 'Charge Stop Limit (%)',
      sv_up_limit_d: 'Stop charging at this percentage. Set 0 or 100 for full charge.',
      sv_plc: 'One-Tap Bypass Charging',
      sv_plc_d: 'Pause battery charging and power the phone directly from USB.',
      sv_vooc_dis: 'Disable SVOOC Protocol',
      sv_vooc_dis_d: 'Prevents SVOOC handshake (falls back to UFCS or standard charging).',
      sec_uv: 'Usable Capacity & Shutdown Cutoff',
      uv_title: 'Battery Cutoff Unlock',
      uv_sub: 'Reclaims hidden bottom capacity on silicon-carbon batteries.',
      uv_range: 'Safe Voltage Range',
      uv_cur_mv: 'Active Shutdown Voltage',
      uv_mode: 'Mode',
      uv_mode_d: 'Software mode is recommended for daily use (zero chip writes).',
      uv_target_mv: 'Target Shutdown Voltage (mV)',
      uv_target_mv_d: 'Lower value extends runtime near low battery. Stay within safe range.',
      uv_no_ps: 'Disable 1% Forced Power Saving',
      uv_no_ps_d: 'Prevents forced black-screen power saver at 1%.',
      uv_real_soc: 'Show True Battery Percentage',
      uv_real_soc_d: 'Aligns displayed percentage closer to real remaining charge.',
      sec_mc: 'Background Apps & memcomp',
      tun_mc: 'memcomp Policy',
      tun_mc_sub: 'Controls how aggressively background RAM is compressed.',
      t_ks: 'Background Compression Aggressiveness',
      t_ks_d: 'Higher values compress idle apps sooner to keep more in memory (default 80).',
      t_ds: 'Foreground Compression Tendency',
      t_ds_d: 'Lower values keep foreground apps snappier (default 40).',
      t_mp: 'Max Compressed RAM Share (%)',
      t_mp_d: 'Max RAM percentage used for compression (default 55).',
      tun_recomp: 'Re-compress Cold Pages',
      tun_recomp_d: 'Saves slightly more RAM at a small battery cost (default off).',
      tun_dedup: 'Merge Duplicate RAM Pages',
      tun_dedup_d: 'Deduplicates identical pages at extra CPU cost (default off).',
      sec_vm: 'Smoothness & Storage Buffer',
      tun_vm: 'Memory & Writeback Tuning',
      t_wm: 'Free Memory Reserve Level',
      t_wm_d: 'Higher values reclaim memory earlier to reduce stutter (default 50).',
      t_vfs: 'File Cache Reclaim Tendency',
      t_vfs_d: 'Lower values keep more file index cache for faster app launches (default 60).',
      t_dr: 'Write Buffer Limit (%)',
      t_dr_d: 'Max RAM allowed for pending disk writes (default 20).',
      t_dbr: 'Background Flush Threshold (%)',
      t_dbr_d: 'Start smooth background flushing at this ratio (default 5).',
      t_cp: 'Background Defrag Intensity',
      t_cp_d: '0 disables proactive background compaction to save power (default 0).',
      save_apply: 'Save & Apply',
      restore_stock: 'Restore Stock',
      restart_svc: 'Restart Service',
      clear_forces: 'Release Control',
      reset_default: 'Reset Defaults',
      tab_overview: 'Overview',
      tab_charging: 'Charging',
      tab_uvctl: 'Battery',
      tab_tuning: 'Tuning',
      saved: 'Saved & applied',
      restored: 'Restored to stock',
      running: 'Running',
      active: 'Active',
      inactive: 'Off',
      opensource: 'Open-Source Edition',
      unplugged: 'Unplugged',
      idle: 'Standby'
    }
  };

  const t = (k) => (I18N[lang] && I18N[lang][k]) || k;

  function applyI18n() {
    document.getElementById('app-title').textContent = t('app_title');
    document.getElementById('btn-lang').textContent = lang === 'zh' ? 'EN' : '中';
    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const key = el.getAttribute('data-i18n');
      if (I18N[lang][key]) el.textContent = I18N[lang][key];
    });
  }

  function toast(msg) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(el._t);
    el._t = setTimeout(() => el.classList.remove('show'), 2200);
  }

  function execCmd(cmd) {
    return new Promise((resolve, reject) => {
      if (typeof window.ksu === 'undefined' || typeof window.ksu.exec !== 'function') {
        reject(new Error('KernelSU WebUI API unavailable'));
        return;
      }
      const cb = '_k618_cb_' + Date.now() + '_' + Math.floor(Math.random() * 10000);
      window[cb] = (errno, stdout, stderr) => {
        delete window[cb];
        resolve({ errno, stdout: stdout || '', stderr: stderr || '' });
      };
      window.ksu.exec(cmd, '{}', cb);
    });
  }

  async function ctlJson(args) {
    const res = await execCmd(`sh ${CTL} ${args}`);
    try {
      return JSON.parse(res.stdout.trim());
    } catch (e) {
      throw new Error(res.stderr || res.stdout || 'Invalid JSON');
    }
  }

  async function ctlKv(args) {
    const res = await execCmd(`sh ${CTL} ${args}`);
    const out = {};
    (res.stdout || '').split('\n').forEach((line) => {
      const idx = line.indexOf('=');
      if (idx > 0) out[line.slice(0, idx).trim()] = line.slice(idx + 1).trim();
    });
    return out;
  }

  function fmtBytes(b) {
    if (!b || b <= 0) return '0 MB';
    const gb = b / (1024 * 1024 * 1024);
    return gb >= 1 ? gb.toFixed(2) + ' GB' : (b / (1024 * 1024)).toFixed(0) + ' MB';
  }

  function fmtUptime(s) {
    const h = Math.floor(s / 3600);
    const m = Math.floor((s % 3600) / 60);
    return h > 0 ? `${h}h ${m}m` : `${m}m`;
  }

  function protoName(p, online) {
    if (!online) return t('unplugged');
    if (lang === 'zh') {
      const map = { 0: '普通充电', 1: 'VOOC 闪充', 2: 'SVOOC 超级闪充', 3: 'PD 快充', 4: 'QC 快充', 5: 'PPS 快充', 6: 'UFCS 融合快充', 7: 'PE20 快充' };
      return map[p] || `协议 #${p}`;
    }
    const map = { 0: 'Standard 5V', 1: 'VOOC', 2: 'SUPERVOOC', 3: 'PD', 4: 'QC', 5: 'PPS', 6: 'UFCS', 7: 'PE20' };
    return map[p] || `Proto #${p}`;
  }

  function phaseLabel(phase, pid) {
    if (!phase || phase === 'unsupported' || phase === 'idle') return Number(pid) > 0 ? t('idle') : t('inactive');
    if (phase === 'engaged') return t('active');
    return phase;
  }

  async function loadOverview() {
    try {
      const d = await ctlJson('overview');
      if (!d.ok) return;
      document.getElementById('ov-kver').textContent = (d.kver || '--').replace(/-ab\d+-4k$/, '');
      document.getElementById('ov-uptime').textContent = fmtUptime(d.uptime_s || 0);
      document.getElementById('ov-kstatus').textContent = t('running');
      document.getElementById('ov-disp').textContent = d.display_ok ? t('active') : t('inactive');
      document.getElementById('ov-hmbird').textContent =
        d.hmbird_mode === 'private' ? (d.hmbird_ok ? t('running') : t('inactive')) : t('opensource');

      const cvTxt = d.services.cvchg_running ? (lang === 'zh' ? '快充就绪' : 'Charge OK') : (lang === 'zh' ? '快充未启' : 'Charge Off');
      const uvTxt = lang === 'zh' ? (d.services.uvctl_ko ? '深度解容' : '解容就绪') : (d.services.uvctl_ko ? 'Unlock(Deep)' : 'Unlock OK');
      document.getElementById('ov-mods').textContent = `${cvTxt} · ${uvTxt}`;

      document.getElementById('ov-mc-algo').textContent = d.memcomp.ok ? d.memcomp.algo.toUpperCase() : t('inactive');
      document.getElementById('ov-mc-orig').textContent = fmtBytes(d.memcomp.orig_bytes);
      document.getElementById('ov-mc-comp').textContent = fmtBytes(d.memcomp.comp_bytes);
      document.getElementById('ov-mc-ratio').textContent =
        d.memcomp.comp_bytes > 0 ? (d.memcomp.orig_bytes / d.memcomp.comp_bytes).toFixed(2) + '×' : '--';

      const b = d.battery;
      document.getElementById('ov-proto').textContent = protoName(b.proto, b.usb_online);
      document.getElementById('ov-soc').textContent = `${b.soc}%`;
      document.getElementById('ov-power').textContent = `${(b.power_mw / 1000).toFixed(2)} W`;
      document.getElementById('ov-ibat').textContent = `${b.ibat_ma} mA`;
      document.getElementById('ov-vcells').textContent = `${b.vbat1_mv}/${b.vbat2_mv}`;
      document.getElementById('ov-vdiff').textContent = `${b.vdiff_mv} mV`;
      document.getElementById('ov-vbus').textContent = `${b.vbus_mv} mV`;
      document.getElementById('ov-btemp').textContent = `${(b.batt_temp_deci / 10).toFixed(1)}°C`;
      document.getElementById('ov-btb').textContent = b.btb_temp_deci > 0 ? `${(b.btb_temp_deci / 10).toFixed(1)}°C` : '--';
      document.getElementById('ov-stemp').textContent = `${(b.shell_temp_deci / 10).toFixed(1)}°C`;

      document.getElementById('ov-soh-pill').textContent = b.soh > 0 ? `${lang === 'zh' ? '寿命 ' : 'SOH '}${b.soh}%` : '--';
      document.getElementById('ov-qmax').textContent = b.qmax > 0 ? `${b.qmax} mAh` : '--';
      document.getElementById('ov-fcc').textContent = b.fcc > 0 ? `${b.fcc} mAh` : '--';
      document.getElementById('ov-rm').textContent = b.rm > 0 ? `${b.rm} mAh` : '--';
      document.getElementById('ov-cc').textContent = lang === 'zh' ? `${b.cc} 次` : `${b.cc}`;
      document.getElementById('ov-rsoc').textContent = b.real_soc_str ? `${b.real_soc_str}%` : `${b.chip_soc}%`;
      document.getElementById('ov-hot').textContent = b.hotspot_temp_deci > 0 ? `${(b.hotspot_temp_deci / 10).toFixed(1)}°C` : '--';
      document.getElementById('ov-btype').textContent = b.type || '--';
      document.getElementById('ov-manu').textContent = b.manu_date || '--';
      document.getElementById('ov-shutv').textContent = b.shutdown_mv > 0 ? `${b.shutdown_mv} mV` : '--';
    } catch (e) {
      toast(e.message);
    }
  }

  async function loadCharging() {
    try {
      const sv = await ctlJson('svooc_get');
      if (sv.ok) {
        document.getElementById('sv-max-ma').value = sv.svooc_max_ma;
        document.getElementById('sv-shell-c').value = sv.svooc_shell_emul_c;
        document.getElementById('sv-up-limit').value = sv.chg_up_limit;
        document.getElementById('sv-plc').checked = !!sv.plc_bypass;
        document.getElementById('sv-vooc-dis').checked = !!sv.vooc_disable;
      }
    } catch (_) {}
    try {
      const cv = await ctlKv('cvchg status');
      if (cv && cv.RESULT === 'ok') {
        document.getElementById('cv-state').textContent = phaseLabel(cv.CTL_PHASE, cv.SVC_PID);
        document.getElementById('cv-ufcs').checked = Number(cv.CFG_UFCS_ENABLE) === 1;
        document.getElementById('cv-pps').checked = Number(cv.CFG_PPS_ENABLE) === 1;
        document.getElementById('cv-shell-inj').checked = Number(cv.CFG_SHELL_TEMP_INJECT) === 1;
        document.getElementById('cv-force-buck').checked = Number(cv.CFG_BYPASS_FORCE_BUCK) === 1;
        document.getElementById('cv-full-hook').checked = Number(cv.CFG_FULL_HOOK_ENABLE) === 1;
        document.getElementById('cv-ladder-hook').checked = Number(cv.CFG_LADDER_HOOK_ENABLE) === 1;
        if (cv.CFG_THERMAL_TARGET) document.getElementById('cv-thermal').value = cv.CFG_THERMAL_TARGET;
        if (cv.CFG_CAP_MAX) document.getElementById('cv-cap-max').value = cv.CFG_CAP_MAX;
        if (cv.CFG_PPS_CAP_MAX) document.getElementById('cv-pps-max').value = cv.CFG_PPS_CAP_MAX;
        if (cv.CFG_SETPOINT) document.getElementById('cv-setpoint').value = cv.CFG_SETPOINT;
      }
    } catch (_) {}
  }

  function setUvModeUI(val) {
    const v = ['a1', 'a2', 'b'].includes(val) ? val : 'a1';
    document.getElementById('uv-mode').value = v;
    const keyMap = { a1: 'm_a1_t', a2: 'm_a2_t', b: 'm_b_t' };
    document.getElementById('uv-mode-label').textContent = t(keyMap[v]);
    document.querySelectorAll('#mode-sheet .sheet-opt').forEach((opt) => {
      opt.classList.toggle('selected', opt.getAttribute('data-val') === v);
    });
  }

  function closeModeSheet() {
    document.getElementById('mode-scrim').classList.remove('open');
    document.getElementById('mode-sheet').classList.remove('open');
  }

  document.getElementById('uv-mode-trigger').addEventListener('click', () => {
    setUvModeUI(document.getElementById('uv-mode').value);
    document.getElementById('mode-scrim').classList.add('open');
    document.getElementById('mode-sheet').classList.add('open');
  });
  document.getElementById('mode-scrim').addEventListener('click', closeModeSheet);
  document.querySelectorAll('#mode-sheet .sheet-opt').forEach((opt) => {
    opt.addEventListener('click', () => {
      setUvModeUI(opt.getAttribute('data-val'));
      closeModeSheet();
    });
  });

  async function loadUvctl() {
    try {
      const u = await ctlJson('uvctl status');
      if (!u || !u.ok) return;
      const cfg = u.config || {};
      const dev = u.device || {};
      document.getElementById('uv-state').textContent = cfg.enabled ? t('active') : t('inactive');
      if (dev.slider_min_mv && dev.slider_max_mv) {
        document.getElementById('uv-range').textContent = `${dev.slider_min_mv} ~ ${dev.slider_max_mv} mV`;
        document.getElementById('uv-target-mv').min = dev.slider_min_mv;
        document.getElementById('uv-target-mv').max = dev.slider_max_mv;
      }
      document.getElementById('uv-cur-mv').textContent = (u.active_mv || cfg.target_mv || '--') + ' mV';
      const modeMap = { shutdown_only: 'a1', ddrc_zero: 'a2', deep_calib: 'b', a1: 'a1', a2: 'a2', b: 'b' };
      setUvModeUI(modeMap[(cfg.mode || 'a1').toLowerCase()] || 'a1');
      if (cfg.target_mv) document.getElementById('uv-target-mv').value = cfg.target_mv;
      document.getElementById('uv-no-ps').checked = !!cfg.no_super_ps;
      document.getElementById('uv-real-soc').checked = !!cfg.real_soc;
    } catch (_) {}
  }

  async function loadTuning() {
    try {
      const d = await ctlJson('tuning_get');
      if (!d.ok) return;
      document.getElementById('tun-ks').value = d.kswapd_swappiness;
      document.getElementById('tun-ds').value = d.direct_swappiness;
      document.getElementById('tun-mp').value = d.max_comp_pct;
      document.getElementById('tun-rc').checked = Number(d.recomp) === 1;
      document.getElementById('tun-dd').checked = Number(d.dedup) === 1;
      document.getElementById('tun-wm').value = d.watermark_scale_factor;
      document.getElementById('tun-vfs').value = d.vfs_cache_pressure;
      document.getElementById('tun-dr').value = d.dirty_ratio;
      document.getElementById('tun-dbr').value = d.dirty_background_ratio;
      document.getElementById('tun-cp').value = d.compaction_proactiveness;
    } catch (_) {}
  }

  document.querySelectorAll('.tab-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('.tab-btn').forEach((b) => b.classList.remove('active'));
      document.querySelectorAll('.tab-panel').forEach((p) => p.classList.remove('active'));
      btn.classList.add('active');
      const tab = btn.getAttribute('data-tab');
      document.getElementById('tab-' + tab).classList.add('active');
      if (tab === 'overview') loadOverview();
      if (tab === 'charging') loadCharging();
      if (tab === 'uvctl') loadUvctl();
      if (tab === 'tuning') loadTuning();
    });
  });

  document.getElementById('btn-theme').addEventListener('click', () => {
    theme = theme === 'auto' ? 'dark' : (theme === 'dark' ? 'light' : 'auto');
    localStorage.setItem('k618_theme', theme);
    applyTheme();
  });

  document.getElementById('btn-lang').addEventListener('click', () => {
    lang = lang === 'zh' ? 'en' : 'zh';
    applyI18n();
    loadOverview();
  });

  document.getElementById('btn-refresh').addEventListener('click', () => {
    const btn = document.getElementById('btn-refresh');
    btn.classList.remove('spinning');
    void btn.offsetWidth;
    btn.classList.add('spinning');
    loadOverview(); loadCharging(); loadUvctl(); loadTuning();
  });

  document.getElementById('btn-sv-save').addEventListener('click', async () => {
    try {
      const args = [
        `svooc_max_ma=${Number(document.getElementById('sv-max-ma').value) || 0}`,
        `svooc_shell_emul_c=${Number(document.getElementById('sv-shell-c').value) || 0}`,
        `chg_up_limit=${Number(document.getElementById('sv-up-limit').value) || 0}`,
        `plc_bypass=${document.getElementById('sv-plc').checked ? 1 : 0}`,
        `vooc_disable=${document.getElementById('sv-vooc-dis').checked ? 1 : 0}`
      ].join(' ');
      await ctlJson(`svooc_set ${args}`);
      toast(t('saved'));
      loadOverview();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-sv-reset').addEventListener('click', async () => {
    try {
      await ctlJson('svooc_reset');
      toast(t('restored'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-cv-save').addEventListener('click', async () => {
    try {
      const args = [
        `UFCS_ENABLE=${document.getElementById('cv-ufcs').checked ? 1 : 0}`,
        `PPS_ENABLE=${document.getElementById('cv-pps').checked ? 1 : 0}`,
        `SHELL_TEMP_INJECT=${document.getElementById('cv-shell-inj').checked ? 1 : 0}`,
        `BYPASS_FORCE_BUCK=${document.getElementById('cv-force-buck').checked ? 1 : 0}`,
        `FULL_HOOK_ENABLE=${document.getElementById('cv-full-hook').checked ? 1 : 0}`,
        `LADDER_HOOK_ENABLE=${document.getElementById('cv-ladder-hook').checked ? 1 : 0}`,
        `THERMAL_TARGET=${Number(document.getElementById('cv-thermal').value) || 450}`,
        `CAP_MAX=${Number(document.getElementById('cv-cap-max').value) || 13700}`,
        `PPS_CAP_MAX=${Number(document.getElementById('cv-pps-max').value) || 5000}`,
        `SETPOINT=${Number(document.getElementById('cv-setpoint').value) || 4560}`
      ].join(' ');
      const res = await ctlKv(`cvchg set_conf ${args}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(res.MSG || res.ERROR || 'Failed');
      toast(t('saved'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-cv-restart').addEventListener('click', async () => {
    try {
      await ctlKv('cvchg restart_service');
      toast(t('saved'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-cv-clear').addEventListener('click', async () => {
    try {
      await ctlKv('cvchg clear_forces');
      toast(t('restored'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-uv-save').addEventListener('click', async () => {
    try {
      const mode = document.getElementById('uv-mode').value;
      const mv = Number(document.getElementById('uv-target-mv').value) || '-';
      const nops = document.getElementById('uv-no-ps').checked ? 1 : 0;
      const rs = document.getElementById('uv-real-soc').checked ? 1 : 0;
      const res = await ctlJson(`uvctl save ${mode} ${mv} ${nops} ${rs}`);
      if (res && res.ok === false) throw new Error(res.error || 'Failed');
      toast(t('saved'));
      loadUvctl();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-uv-restore').addEventListener('click', async () => {
    try {
      await ctlJson('uvctl restore');
      toast(t('restored'));
      loadUvctl();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-tun-save').addEventListener('click', async () => {
    try {
      const args = [
        `kswapd_swappiness=${Number(document.getElementById('tun-ks').value) || 80}`,
        `direct_swappiness=${Number(document.getElementById('tun-ds').value) || 40}`,
        `max_comp_pct=${Number(document.getElementById('tun-mp').value) || 55}`,
        `recomp=${document.getElementById('tun-rc').checked ? 1 : 0}`,
        `dedup=${document.getElementById('tun-dd').checked ? 1 : 0}`,
        `watermark_scale_factor=${Number(document.getElementById('tun-wm').value) || 50}`,
        `vfs_cache_pressure=${Number(document.getElementById('tun-vfs').value) || 60}`,
        `dirty_ratio=${Number(document.getElementById('tun-dr').value) || 20}`,
        `dirty_background_ratio=${Number(document.getElementById('tun-dbr').value) || 5}`,
        `compaction_proactiveness=${Number(document.getElementById('tun-cp').value) || 0}`
      ].join(' ');
      await ctlJson(`tuning_set ${args}`);
      toast(t('saved'));
      loadOverview();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-tun-reset').addEventListener('click', async () => {
    try {
      await ctlJson('tuning_reset');
      toast(t('restored'));
      loadTuning();
    } catch (e) { toast(e.message); }
  });

  applyTheme();
  applyI18n();
  loadOverview();
  setInterval(() => {
    if (document.getElementById('tab-overview').classList.contains('active')) {
      loadOverview();
    }
  }, 3000);
})();
