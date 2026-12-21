(() => {
  const CTL = '/data/adb/modules/k618_kernel_tuning/bin/k618_ctl.sh';

  // Enable KernelSU edge-to-edge transparent system bars (keeps status bar & gesture pill visible with zero bars)
  try {
    if (window.ksu && typeof window.ksu.fullScreen === 'function') {
      window.ksu.fullScreen(true);
    }
  } catch (_) {}
  let lang = (navigator.language || '').toLowerCase().startsWith('zh') ? 'zh' : 'en';
  let theme = localStorage.getItem('k618_theme') || 'auto';
  const darkMq = window.matchMedia ? window.matchMedia('(prefers-color-scheme: dark)') : null;

  function applyTheme() {
    const root = document.documentElement;
    if (theme === 'dark' || theme === 'light') {
      root.setAttribute('data-theme', theme);
    } else {
      root.removeAttribute('data-theme');
    }
    const isDark = theme === 'dark' || (theme === 'auto' && darkMq && darkMq.matches);
    let meta = document.querySelector('meta[name="theme-color"]');
    if (!meta) {
      meta = document.createElement('meta');
      meta.name = 'theme-color';
      document.head.appendChild(meta);
    }
    meta.content = isDark ? '#000000' : '#f4f6f5';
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
  if (darkMq && typeof darkMq.addEventListener === 'function') {
    darkMq.addEventListener('change', () => {
      if (theme === 'auto') applyTheme();
    });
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
      hmbird: 'hmbird 调度',
      chg_mods: '快充与解容组件',
      credits: '鸣谢：palazik · walunt236 · nakixii · aapplle',
      sec_chg_stat: '充电功率与时长统计',
      chg_stat_title: '实时功率与历史回看',
      sess_live: '当前实时 ▾',
      st_peak: '峰值功率',
      st_avg: '平均功率',
      st_soc: '电量变化',
      chart_empty: '插电后每 10 秒自动记录功率曲线',
      axis_hint: '点击折线节点查看时刻详情',
      eta_idle: '未接入充电器 · 可点击右上角回看历史充电',
      eta_full: '已充满（100%）',
      refresh_chart: '刷新统计',
      export_csv: '导出记录',
      clear_history: '清空历史',
      pick_session: '选择充电记录',
      sec_logs: '运行记录与日志',
      log_title: '模块运行日志',
      refresh_log: '刷新日志',
      export_log: '导出日志',
      clear_log: '清空日志',
      exported_to: '已导出至',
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
      cv_cap_max_d: '按充电头功率自动封顶，默认 9100（一加 13 100W 档位）。',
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
      cv_master: '启用恒压快充接管',
      cv_master_d: '关闭后将停止恒压控温守护并清除接管，完全交还原厂充电策略。',
      uv_master: '启用电池解容',
      uv_master_d: '关闭后自动恢复原厂关机电压与电量策略。',
      watt_est: '估算充电功率：约',
      watt_stock: '原厂默认策略（不限流）',
      sec_hb: 'hmbird 调度（8E 专属）',
      hb_title: '游戏调度策略',
      hb_sub: '日常默认走系统 WALT 省电调度，游戏自动按负载走 hmbird 分档；也可在分档设置中为任意其他应用手动开启 hmbird。',
      hb_mode_lbl: '全局默认策略',
      hb_auto_t: '自动分档（推荐）',
      hb_auto_d: '按应用负载与场景自动匹配最佳档位，兼顾流畅与省电。',
      hb_daily_t: '日常流畅（省电 120Hz）',
      hb_heavy_t: '重载 3D 平衡（省电稳帧）',
      hb_heavy_d: '切场景与开仓库瞬间秒提频，稳定跑图自动回落甜点频，兼顾流畅与低温。',
      hb_bal_t: '高帧竞技省电（MOBA / FPS）',
      hb_bal_d: '90/120/144 帧一条直线，功耗压低更凉快。',
      hb_ext_t: '极致稳帧性能',
      hb_ext_d: '最激进的提频与响应曲线，适合超重度场景或极限测试（功耗略高）。',
      hb_apps_btn: '应用分档',
      hb_apps_title: '应用分档设置',
      close_sheet: '完成',
      sec_th: '温控与性能释放',
      th_title: '温控放宽',
      th_sub: '放宽主板与壳温降频限制，减少高负载与游戏锁帧；严格保留电池物理温度与 USB-C 端口过热保护，电池达 48°C 自动撤回。',
      th_enable: '启用温控放宽',
      th_enable_d: '对主板、PMIC、射频与壳温传感器写入温和参考值，关闭后立即恢复真实硬件读数（无需重启）。',
      th_horae: '关闭系统 Horae 温控限频',
      th_horae_d: '减少 ColorOS 后台温控守护进程触发的降帧与降亮。',
      th_gauge: '电量计 1 秒快速刷新',
      th_gauge_d: '将电量计轮询周期设为 1000ms，提升功耗与电量读数实时性。',
      sec_mc: '后台留存与 memcomp',
      tun_mc: 'memcomp 策略',
      tun_mc_sub: '内核级 zstd 内存压缩 Swap（按一加 13 内存自动分档：12GB→85% · 16GB→75% · 24GB→60%），比磁盘 Swap 更快且零闪存损耗。',
      t_ks: '后台内存压缩积极度 (0~200)',
      t_ks_d: '数值越高，系统越积极把不常用的后台内存压小腾出空间（自动推荐：12G→140 / 16G→120 / 24G→90）。',
      t_ds: '前台吃紧时压缩倾向 (0~200)',
      t_ds_d: '数值越低，前台打开大应用时越少等待压缩、跟手度更好（自动推荐：12G→50 / 16G→45 / 24G→35）。',
      t_mp: '允许压缩内存最大占比 (%)',
      t_mp_d: '限制逻辑压缩池占总内存的比例（自动推荐：12G→85% / 16G→75% / 24G→60%）。',
      tun_recomp: '冷数据二次深度压缩',
      tun_recomp_d: '对很久不用的压缩内存再压一遍省空间，但会增加一点耗电，日常建议关闭。',
      tun_dedup: '相同内存内容合并',
      tun_dedup_d: '查找并合并重复内存页省空间，会带来一定 CPU 开销，日常建议关闭。',
      sec_swap: 'Swap（按内存自动匹配）',
      swap_title: '扩展内存 Swap',
      swap_sub: '配合 memcomp 做二级冷页缓存，按一加 13 物理内存自动推荐容量（12GB → 8GB · 16GB → 8GB · 24GB → 6GB），卸载自动清理。',
      swap_ram: '物理内存',
      swap_cap: 'Swap 容量',
      swap_used: '当前已用',
      swap_enable: '启用 Swap',
      swap_enable_d: '关闭后立即停用并删除 /data/adb/k618_swapfile，不留存储残留。',
      swap_size_lbl: 'Swap 容量档位',
      swap_size_d: '自动匹配会按本机内存规格选择最均衡容量。',
      swap_sw: '换出积极度 swappiness (0=自动, 1~100)',
      swap_sw_d: '填 0 按内存自动设置（12G→60 / 16G→50 / 24G→30），数值越低越少写闪存。',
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
      restore_stock: '恢复默认',
      restart_svc: '重启服务',
      clear_forces: '清除接管',
      reset_default: '恢复默认',
      slider_unlocked: '滑块已解锁，可拖动调节',
      slider_locked: '滑块已锁定防误触',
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
      sec_chg_stat: 'Charging Power & Time Stats',
      chg_stat_title: 'Live Power & History',
      sess_live: 'Live Session ▾',
      st_peak: 'Peak Power',
      st_avg: 'Avg Power',
      st_soc: 'SOC Range',
      chart_empty: 'Records power every 10s while plugged in',
      axis_hint: 'Tap a point for details',
      eta_idle: 'Unplugged · Tap top-right to view history',
      eta_full: 'Fully charged (100%)',
      refresh_chart: 'Refresh',
      export_csv: 'Export CSV',
      clear_history: 'Clear History',
      pick_session: 'Select Charge Session',
      sec_logs: 'Runtime Logs',
      log_title: 'Module Log',
      refresh_log: 'Refresh Log',
      export_log: 'Export Log',
      clear_log: 'Clear Log',
      exported_to: 'Exported to',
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
      cv_cap_max_d: 'Upper current cap for UFCS chargers (default 9100 for OP13 100W).',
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
      cv_master: 'Enable Fast Charge Controller',
      cv_master_d: 'Turning off stops the daemon and clears overrides back to stock.',
      uv_master: 'Enable Battery Cutoff Unlock',
      uv_master_d: 'Turning off restores stock shutdown voltage and SOC behavior.',
      watt_est: 'Est. charging power: ~',
      watt_stock: 'Stock default (no cap)',
      sec_hb: 'HMBird Smart Scheduler (8 Elite)',
      hb_title: 'Game Scheduling Policy',
      hb_sub: 'Daily apps use stock WALT for best battery; games auto-match hmbird tiers. You can also manually enable hmbird for any other app.',
      hb_mode_lbl: 'Global Default Policy',
      hb_auto_t: 'Auto Tier (Recommended)',
      hb_auto_d: 'Automatically matches the best tier for each app based on workload.',
      hb_daily_t: 'Daily Smooth (120Hz Saver)',
      hb_heavy_t: 'Heavy 3D Balance',
      hb_heavy_d: 'Instant boost on scene/UI switches, settles to sweet-spot clocks during steady play.',
      hb_bal_t: 'High-FPS Competitive Saver',
      hb_bal_d: 'Steady 90/120/144 FPS with low power draw and cool thermals.',
      hb_ext_t: 'Extreme Performance',
      hb_ext_d: 'Most aggressive boost curve for extreme workloads (higher power).',
      hb_apps_btn: 'Per-App Rules',
      hb_apps_title: 'Per-App Profile Rules',
      close_sheet: 'Done',
      sec_th: 'Thermal & Performance',
      th_title: 'Thermal Relax',
      th_sub: 'Relaxes board & skin throttling to reduce gaming frame drops. Preserves physical battery & USB-C overheat protection; auto-reverts at 48°C battery.',
      th_enable: 'Enable Thermal Relax',
      th_enable_d: 'Applies mild reference values to board/PMIC/RF/skin sensors. Turning off immediately restores real readings without reboot.',
      th_horae: 'Disable Horae Thermal Daemon',
      th_horae_d: 'Reduces ColorOS background thermal frame/brightness throttling.',
      th_gauge: '1s Fast Battery Gauge Refresh',
      th_gauge_d: 'Sets gauge polling to 1000ms for more responsive power & SOC readings.',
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
      sec_swap: 'RAM-Adaptive Swap',
      swap_title: 'Swap Expansion',
      swap_sub: 'Secondary cold-page swap alongside memcomp, auto-sized for OnePlus 13 RAM tiers (12GB → 8GB · 16GB → 8GB · 24GB → 6GB).',
      swap_ram: 'Physical RAM',
      swap_cap: 'Swap Size',
      swap_used: 'Swap Used',
      swap_enable: 'Enable Swap',
      swap_enable_d: 'Disabling immediately stops swap and removes /data/adb/k618_swapfile.',
      swap_size_lbl: 'Swap Size Profile',
      swap_size_d: 'Auto selects the balanced size for your RAM tier.',
      swap_sw: 'Swappiness (0=Auto, 1~100)',
      swap_sw_d: '0 auto-tunes by RAM (12G→60 / 16G→50 / 24G→30); lower reduces UFS writes.',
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
      restore_stock: 'Reset Defaults',
      restart_svc: 'Restart Service',
      clear_forces: 'Release Control',
      reset_default: 'Reset Defaults',
      slider_unlocked: 'Slider unlocked',
      slider_locked: 'Slider locked',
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
      const pEl = document.getElementById('ov-power');
      const pVal = (b.power_mw / 1000).toFixed(2);
      if (b.ibat_ma < 0) {
        pEl.textContent = `+${pVal} W`;
        pEl.style.color = 'var(--coui-green, #16a34a)';
      } else if (b.ibat_ma > 0) {
        pEl.textContent = `-${pVal} W`;
        pEl.style.color = '';
      } else {
        pEl.textContent = '0.00 W';
        pEl.style.color = '';
      }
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

  function updateWattHint(numId, rangeId, hintId, allowZeroStock) {
    const numEl = document.getElementById(numId);
    const rangeEl = document.getElementById(rangeId);
    const hintEl = document.getElementById(hintId);
    if (!numEl || !hintEl) return;
    const ma = Number(numEl.value) || 0;
    if (rangeEl) rangeEl.value = Math.min(Number(rangeEl.max), Math.max(Number(rangeEl.min), ma));
    if (allowZeroStock && ma <= 0) {
      hintEl.textContent = t('watt_stock');
    } else {
      // OP13 2S dual-cell (~8.5V average pack voltage under fast charge)
      const w = Math.round((ma * 8.5) / 1000);
      hintEl.textContent = `${t('watt_est')} ${w} W`;
    }
  }

  function bindCurrentSlider(numId, rangeId, hintId, allowZeroStock) {
    const numEl = document.getElementById(numId);
    const rangeEl = document.getElementById(rangeId);
    if (!numEl || !rangeEl) return;
    rangeEl.addEventListener('input', () => {
      numEl.value = rangeEl.value;
      updateWattHint(numId, rangeId, hintId, allowZeroStock);
    });
    numEl.addEventListener('input', () => {
      updateWattHint(numId, rangeId, hintId, allowZeroStock);
    });
    updateWattHint(numId, rangeId, hintId, allowZeroStock);
  }

  const LOCK_SVG = '<svg viewBox="0 0 24 24"><rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/></svg>';
  const UNLOCK_SVG = '<svg viewBox="0 0 24 24"><rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 7.6-1.7"/></svg>';

  function setSliderLock(rangeId, unlocked) {
    const rangeEl = document.getElementById(rangeId);
    const btn = document.querySelector(`.slider-lock-btn[data-lock="${rangeId}"]`);
    if (!rangeEl || !btn) return;
    rangeEl.disabled = !unlocked;
    btn.classList.toggle('unlocked', unlocked);
    btn.innerHTML = unlocked ? UNLOCK_SVG : LOCK_SVG;
  }

  function lockAllSliders() {
    document.querySelectorAll('.slider-lock-btn').forEach((btn) => {
      setSliderLock(btn.getAttribute('data-lock'), false);
    });
  }

  document.querySelectorAll('.slider-lock-btn').forEach((btn) => {
    const id = btn.getAttribute('data-lock');
    setSliderLock(id, false);
    btn.addEventListener('click', () => {
      const next = !btn.classList.contains('unlocked');
      setSliderLock(id, next);
      toast(t(next ? 'slider_unlocked' : 'slider_locked'));
    });
  });

  bindCurrentSlider('cv-cap-max', 'cv-cap-max-range', 'cv-cap-max-watt', false);
  bindCurrentSlider('cv-pps-max', 'cv-pps-max-range', 'cv-pps-max-watt', false);
  bindCurrentSlider('sv-max-ma', 'sv-max-ma-range', 'sv-max-ma-watt', true);

  let currentSessId = 'live';

  function fmtHM(epochSec) {
    if (!epochSec) return '--:--';
    const d = new Date(epochSec * 1000);
    const pad = (n) => String(n).padStart(2, '0');
    return `${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }

  function fmtMDHM(epochSec) {
    if (!epochSec) return '--';
    const d = new Date(epochSec * 1000);
    const pad = (n) => String(n).padStart(2, '0');
    return `${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }

  async function loadChargeChart(sessId = currentSessId) {
    currentSessId = sessId || 'live';
    try {
      const d = await ctlJson(`chg_session_data ${currentSessId}`);
      if (!d || !d.ok) return;
      const box = document.getElementById('bar-chart');
      const tip = document.getElementById('chart-tip');
      tip.classList.remove('show');

      document.getElementById('st-peak').textContent = d.max_w10 ? `${(d.max_w10 / 10).toFixed(1)} W` : '--';
      document.getElementById('st-avg').textContent = d.avg_w10 ? `${(d.avg_w10 / 10).toFixed(1)} W` : '--';
      document.getElementById('st-soc').textContent = (d.points && d.points.length) ? `${d.start_soc}% → ${d.end_soc}%` : '--';

      const pickBtn = document.getElementById('btn-sess-picker');
      if (currentSessId === 'live' || d.is_live) {
        pickBtn.textContent = lang === 'zh' ? '当前实时 ▾' : 'Live Session ▾';
      } else {
        const firstTs = d.points && d.points.length ? d.points[0][0] : 0;
        pickBtn.textContent = `${fmtMDHM(firstTs)} ▾`;
      }

      const pts = d.points || [];
      const maxScale = Math.max(100, d.max_w10 || 0); // min 10.0W scale
      document.getElementById('bar-max-label').textContent = `${(maxScale / 10).toFixed(0)} W`;

      box.querySelectorAll('.line-svg, .bar-empty').forEach((el) => el.remove());
      if (!pts.length) {
        const emp = document.createElement('div');
        emp.className = 'bar-empty';
        emp.textContent = t('chart_empty');
        box.appendChild(emp);
        document.getElementById('axis-start').textContent = '--:--';
        document.getElementById('axis-end').textContent = '--:--';
      } else {
        const W = 320, H = 128, padX = 10, padTop = 14, padBot = 10;
        const innerW = W - padX * 2, innerH = H - padTop - padBot;
        const ns = 'http://www.w3.org/2000/svg';
        const svg = document.createElementNS(ns, 'svg');
        svg.setAttribute('class', 'line-svg');
        svg.setAttribute('viewBox', `0 0 ${W} ${H}`);
        svg.setAttribute('preserveAspectRatio', 'none');

        const defs = document.createElementNS(ns, 'defs');
        defs.innerHTML = `<linearGradient id="k618AreaGrad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="var(--coui-primary)" stop-opacity="0.34"/>
          <stop offset="100%" stop-color="var(--coui-primary)" stop-opacity="0.02"/>
        </linearGradient>`;
        svg.appendChild(defs);

        [0, 0.5, 1].forEach((r) => {
          const y = padTop + innerH * r;
          const gl = document.createElementNS(ns, 'line');
          gl.setAttribute('class', 'line-grid');
          gl.setAttribute('x1', padX); gl.setAttribute('x2', W - padX);
          gl.setAttribute('y1', y); gl.setAttribute('y2', y);
          svg.appendChild(gl);
        });

        const coords = pts.map((pt, idx) => {
          const x = pts.length === 1 ? W / 2 : padX + (idx / (pts.length - 1)) * innerW;
          const y = padTop + innerH - Math.max(0, Math.min(1, pt[2] / maxScale)) * innerH;
          return { x, y, pt };
        });

        if (coords.length >= 2) {
          const dLine = coords.map((c, i) => `${i === 0 ? 'M' : 'L'}${c.x.toFixed(1)},${c.y.toFixed(1)}`).join(' ');
          const dArea = `${dLine} L${coords[coords.length - 1].x.toFixed(1)},${(padTop + innerH).toFixed(1)} L${coords[0].x.toFixed(1)},${(padTop + innerH).toFixed(1)} Z`;
          const area = document.createElementNS(ns, 'path');
          area.setAttribute('d', dArea);
          area.setAttribute('fill', 'url(#k618AreaGrad)');
          svg.appendChild(area);

          const path = document.createElementNS(ns, 'path');
          path.setAttribute('class', 'line-path');
          path.setAttribute('d', dLine);
          svg.appendChild(path);
        }

        const showDots = coords.length <= 24;
        coords.forEach((c) => {
          const dot = document.createElementNS(ns, 'circle');
          dot.setAttribute('class', 'line-dot');
          dot.setAttribute('cx', c.x.toFixed(1));
          dot.setAttribute('cy', c.y.toFixed(1));
          dot.setAttribute('r', showDots ? '3.4' : '2.4');
          dot.addEventListener('click', () => {
            svg.querySelectorAll('.line-dot.active').forEach((el) => el.classList.remove('active'));
            dot.classList.add('active');
            const [ts, soc, w10, bt] = c.pt;
            document.getElementById('chart-tip-t').textContent = `${fmtHM(ts)} · ${soc}% · ${(bt / 10).toFixed(1)}°C`;
            document.getElementById('chart-tip-v').textContent = `${(w10 / 10).toFixed(1)} W`;
            tip.classList.add('show');
          });
          svg.appendChild(dot);
        });

        box.appendChild(svg);
        document.getElementById('axis-start').textContent = fmtHM(pts[0][0]);
        document.getElementById('axis-end').textContent = fmtHM(pts[pts.length - 1][0]);
      }

      const etaEl = document.getElementById('eta-banner');
      if (d.is_live && d.online) {
        if (d.eta_min === 0) {
          etaEl.textContent = lang === 'zh' ? `已充 ${d.elapsed_min} 分钟 · 已充满（100%）` : `Elapsed ${d.elapsed_min}m · Fully charged`;
        } else if (d.eta_min > 0) {
          etaEl.textContent = lang === 'zh'
            ? `已充 ${d.elapsed_min} 分钟 · 预计还需约 ${d.eta_min} 分钟充满`
            : `Elapsed ${d.elapsed_min}m · Est. ~${d.eta_min} min remaining`;
        } else if (d.eta_min === -2) {
          etaEl.textContent = lang === 'zh'
            ? `已插电 ${d.elapsed_min} 分钟 · 当前净放电/输入功率不足`
            : `Plugged ${d.elapsed_min}m · Net discharging (low input)`;
        } else {
          etaEl.textContent = lang === 'zh'
            ? `已充 ${d.elapsed_min} 分钟 · 正在估算剩余充满时间…`
            : `Elapsed ${d.elapsed_min}m · Estimating remaining time...`;
        }
      } else if (pts.length) {
        etaEl.textContent = lang === 'zh'
          ? `历史回看 · 时长 ${d.elapsed_min} 分钟 · ${d.start_soc}% → ${d.end_soc}%`
          : `History · ${d.elapsed_min} min · ${d.start_soc}% → ${d.end_soc}%`;
      } else {
        etaEl.textContent = t('eta_idle');
      }
    } catch (_) {}
  }

  function closeSessSheet() {
    document.getElementById('sess-scrim').classList.remove('open');
    document.getElementById('sess-sheet').classList.remove('open');
  }

  async function openSessSheet() {
    try {
      const d = await ctlJson('chg_sessions');
      const list = document.getElementById('sess-list');
      list.innerHTML = '';

      const addOpt = (id, title, desc, selected) => {
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'sheet-opt' + (selected ? ' selected' : '');
        btn.innerHTML = `<div><div class="sheet-opt-t">${title}</div><div class="sheet-opt-d">${desc}</div></div><span class="sheet-check"></span>`;
        btn.addEventListener('click', () => {
          closeSessSheet();
          loadChargeChart(id);
        });
        list.appendChild(btn);
      };

      addOpt(
        'live',
        lang === 'zh' ? '当前实时充电' : 'Live Session',
        lang === 'zh' ? '实时追踪本次插电功率与预估剩余时间' : 'Track live power & remaining time',
        currentSessId === 'live'
      );

      (d.sessions || []).forEach((s) => {
        const dur = Math.max(1, Math.round((s.end_ts - s.start_ts) / 60));
        const tag = s.active ? (lang === 'zh' ? '（进行中）' : ' (Active)') : '';
        const title = `${fmtMDHM(s.start_ts)}${tag}`;
        const desc = lang === 'zh'
          ? `${s.start_soc}% → ${s.end_soc}% · 时长 ${dur} 分钟 · 峰值 ${(s.max_w10 / 10).toFixed(1)}W · 均 ${(s.avg_w10 / 10).toFixed(1)}W`
          : `${s.start_soc}% → ${s.end_soc}% · ${dur}m · Peak ${(s.max_w10 / 10).toFixed(1)}W · Avg ${(s.avg_w10 / 10).toFixed(1)}W`;
        addOpt(s.id, title, desc, currentSessId === s.id);
      });

      document.getElementById('sess-scrim').classList.add('open');
      document.getElementById('sess-sheet').classList.add('open');
    } catch (e) { toast(e.message); }
  }

  document.getElementById('btn-sess-picker').addEventListener('click', openSessSheet);
  document.getElementById('sess-scrim').addEventListener('click', closeSessSheet);
  document.getElementById('btn-sess-refresh').addEventListener('click', () => loadChargeChart(currentSessId));
  document.getElementById('btn-sess-export').addEventListener('click', async () => {
    try {
      const r = await ctlJson(`chg_session_export ${currentSessId}`);
      if (!r || !r.ok) throw new Error((r && r.error) || 'Export failed');
      toast(`${t('exported_to')} ${r.path}`);
    } catch (e) { toast(e.message); }
  });
  document.getElementById('btn-sess-clear').addEventListener('click', async () => {
    try {
      await ctlJson('chg_sessions_clear');
      currentSessId = 'live';
      toast(t('restored'));
      loadChargeChart('live');
    } catch (e) { toast(e.message); }
  });

  async function loadLogs() {
    try {
      const d = await ctlJson('logs_get');
      if (d && d.ok) {
        const box = document.getElementById('log-box');
        box.textContent = (d.log && d.log.trim()) ? d.log.trim() : (lang === 'zh' ? '暂无日志' : 'No logs yet');
        box.scrollTop = box.scrollHeight;
      }
    } catch (_) {}
  }

  document.getElementById('btn-log-refresh').addEventListener('click', loadLogs);
  document.getElementById('btn-log-export').addEventListener('click', async () => {
    try {
      const r = await ctlJson('logs_export');
      if (!r || !r.ok) throw new Error((r && r.error) || 'Export failed');
      toast(`${t('exported_to')} ${r.path}`);
    } catch (e) { toast(e.message); }
  });
  document.getElementById('btn-log-clear').addEventListener('click', async () => {
    try {
      await ctlJson('logs_clear');
      toast(t('restored'));
      loadLogs();
    } catch (e) { toast(e.message); }
  });

  async function loadCharging() {
    loadChargeChart(currentSessId);
    try {
      const en = await ctlJson('cvchg_enabled');
      if (en && en.ok) document.getElementById('cv-master').checked = !!en.enabled;
    } catch (_) {}
    try {
      const sv = await ctlJson('svooc_get');
      if (sv.ok) {
        document.getElementById('sv-max-ma').value = sv.svooc_max_ma;
        updateWattHint('sv-max-ma', 'sv-max-ma-range', 'sv-max-ma-watt', true);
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
        if (cv.CFG_CAP_MAX) {
          document.getElementById('cv-cap-max').value = cv.CFG_CAP_MAX;
          updateWattHint('cv-cap-max', 'cv-cap-max-range', 'cv-cap-max-watt', false);
        }
        if (cv.CFG_PPS_CAP_MAX) {
          document.getElementById('cv-pps-max').value = cv.CFG_PPS_CAP_MAX;
          updateWattHint('cv-pps-max', 'cv-pps-max-range', 'cv-pps-max-watt', false);
        }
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
      document.getElementById('uv-master').checked = !!cfg.enabled;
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

  function setHbModeUI(val) {
    const v = ['auto', 'daily', 'light', 'heavy', 'balanced', 'extreme'].includes(val) ? val : 'auto';
    document.getElementById('hb-mode').value = v;
    const keyMap = { auto: 'hb_auto_t', daily: 'hb_daily_t', light: 'hb_bal_t', heavy: 'hb_heavy_t', balanced: 'hb_bal_t', extreme: 'hb_ext_t' };
    document.getElementById('hb-mode-label').textContent = t(keyMap[v]);
    document.getElementById('hb-mode-pill').textContent = t(keyMap[v]).split('（')[0].split(' (')[0];
    document.querySelectorAll('#hb-sheet .sheet-opt').forEach((opt) => {
      opt.classList.toggle('selected', opt.getAttribute('data-val') === v);
    });
  }

  function closeHbSheet() {
    document.getElementById('hb-scrim').classList.remove('open');
    document.getElementById('hb-sheet').classList.remove('open');
  }

  // Anchored glass popover menu (expands from trigger button, KernelSU style)
  function closePopover(fromPop) {
    const pop = document.getElementById('coui-popover');
    const wasOpen = pop.classList.contains('open');
    document.getElementById('pop-scrim').classList.remove('open');
    pop.classList.remove('open');
    if (wasOpen && !fromPop && navDepth > 0 && history.state && history.state.k618Nav === 'pop') {
      navDepth--;
      history.back();
    }
  }

  function openAnchoredPopover(anchorEl, options, currentVal, onSelect) {
    const pop = document.getElementById('coui-popover');
    const scrim = document.getElementById('pop-scrim');
    const alreadyOpen = pop.classList.contains('open');
    pop.innerHTML = '';
    options.forEach((opt) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'pop-item' + (opt.val === currentVal ? ' selected' : '');
      btn.innerHTML = `<span>${opt.label}</span><span class="pop-check">${opt.val === currentVal ? '✓' : ''}</span>`;
      btn.addEventListener('click', () => {
        closePopover(false);
        onSelect(opt.val);
      });
      pop.appendChild(btn);
    });

    scrim.classList.add('open');
    pop.style.left = '0px';
    pop.style.top = '0px';
    pop.classList.add('open');
    if (!alreadyOpen) pushNavState('pop');

    const rect = anchorEl.getBoundingClientRect();
    const pw = pop.offsetWidth || 180;
    const ph = pop.offsetHeight || 220;
    const vw = window.innerWidth;
    const vh = window.innerHeight;

    let left = rect.right - pw;
    if (left < 12) left = Math.max(12, rect.left);
    if (left + pw > vw - 12) left = vw - pw - 12;

    const spaceBelow = vh - rect.bottom;
    let top, originY;
    if (spaceBelow >= ph + 16 || spaceBelow >= rect.top) {
      top = Math.min(vh - ph - 12, rect.bottom + 6);
      originY = 'top';
    } else {
      top = Math.max(12, rect.top - ph - 6);
      originY = 'bottom';
    }
    pop.style.transformOrigin = `right ${originY}`;
    pop.style.left = `${Math.round(left)}px`;
    pop.style.top = `${Math.round(top)}px`;
  }

  document.getElementById('pop-scrim').addEventListener('click', closePopover);

  document.getElementById('hb-mode-trigger').addEventListener('click', (e) => {
    const cur = document.getElementById('hb-mode').value;
    openAnchoredPopover(
      e.currentTarget,
      [
        { val: 'auto', label: t('hb_auto_t') },
        { val: 'heavy', label: t('hb_heavy_t') },
        { val: 'balanced', label: t('hb_bal_t') },
        { val: 'extreme', label: t('hb_ext_t') }
      ],
      cur,
      (val) => setHbModeUI(val)
    );
  });
  document.getElementById('hb-scrim').addEventListener('click', closeHbSheet);

  document.getElementById('btn-hb-save').addEventListener('click', async () => {
    try {
      await ctlJson(`hmbird_set ${document.getElementById('hb-mode').value}`);
      toast(t('saved'));
      loadTuning();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-hb-reset').addEventListener('click', async () => {
    try {
      await ctlJson('hmbird_set auto');
      toast(t('restored'));
      loadTuning();
    } catch (e) { toast(e.message); }
  });

  let hbAppsCache = [];
  let hbAppsTab = 'enabled'; // 'enabled' | 'daily'
  function tierLabel(code) {
    const zh = { auto: '默认', daily: '日常流畅', light: '轻度省电', balanced: '竞技省电', heavy: '重载平衡', extreme: '极致性能', off: '已关闭' };
    const en = { auto: 'Default', daily: 'Daily Smooth', light: 'Light', balanced: 'Comp Saver', heavy: 'Heavy Bal', extreme: 'Extreme', off: 'Off' };
    return (lang === 'zh' ? zh : en)[code] || code;
  }

  function resolveAppLabels(apps) {
    // Use KernelSU native PackageManager API (v3.x WebUI) to fetch real app labels instantaneously
    const labelMap = {
      'com.tencent.mm': lang === 'zh' ? '微信' : 'WeChat',
      'com.oplus.camera': lang === 'zh' ? '相机' : 'Camera'
    };
    try {
      if (window.ksu && typeof window.ksu.getPackagesInfo === 'function') {
        const pkgs = apps.map((a) => a.pkg);
        const raw = window.ksu.getPackagesInfo(JSON.stringify(pkgs));
        const infos = typeof raw === 'string' ? JSON.parse(raw) : raw;
        if (Array.isArray(infos)) {
          infos.forEach((info) => {
            if (info && info.packageName && info.appLabel) {
              labelMap[info.packageName] = info.appLabel;
            }
          });
        }
      } else if (window.$packageManager && typeof window.$packageManager.getApplicationLabel === 'function') {
        apps.forEach((a) => {
          try {
            const lbl = window.$packageManager.getApplicationLabel(a.pkg);
            if (lbl) labelMap[a.pkg] = String(lbl);
          } catch (_) {}
        });
      }
    } catch (_) {}
    apps.forEach((a) => {
      a.label = labelMap[a.pkg] || a.pkg.split('.').pop() || a.pkg;
    });
  }

  function renderHbApps(filter = '') {
    const list = document.getElementById('hb-apps-list');
    const q = (filter || '').trim().toLowerCase();
    list.innerHTML = '';

    // Single unified list: Games first -> manually enabled non-game apps -> other non-game apps
    const rank = (a) => {
      if (a.is_game) return a.tier !== 'auto' ? 0 : (a.def === 'heavy' ? 1 : (a.def === 'balanced' ? 2 : 3));
      if (a.tier !== 'auto' && a.tier !== 'off') return 4;
      return 5;
    };

    const items = hbAppsCache
      .filter((a) => !q || a.label.toLowerCase().includes(q) || a.pkg.toLowerCase().includes(q))
      .sort((a, b) => rank(a) - rank(b) || a.label.localeCompare(b.label, 'zh'));

    if (!items.length) {
      list.innerHTML = `<div class="bar-empty" style="padding:32px 0;">${lang === 'zh' ? '未找到匹配的应用' : 'No matching apps found'}</div>`;
      return;
    }

    let hdrGames = false;
    let hdrOther = false;
    items.forEach((item) => {
      if (item.is_game && !hdrGames) {
        const hdr = document.createElement('div');
        hdr.className = 'section-label';
        hdr.textContent = lang === 'zh' ? '游戏' : 'Games';
        list.appendChild(hdr);
        hdrGames = true;
      } else if (!item.is_game && !hdrOther) {
        const hdr = document.createElement('div');
        hdr.className = 'section-label';
        hdr.textContent = lang === 'zh' ? '其他应用（默认走 WALT，可按需手动开启）' : 'Other Apps (Stock WALT by default)';
        list.appendChild(hdr);
        hdrOther = true;
      }

      const row = document.createElement('div');
      row.className = 'app-row';
      const effTier = item.tier === 'auto' ? item.def : item.tier;
      const isCustom = item.tier !== 'auto';
      const isActive = effTier !== 'off';
      let sub;
      if (isCustom) {
        sub = lang === 'zh' ? `已手动设置 · ${tierLabel(item.tier)}` : `Custom · ${tierLabel(item.tier)}`;
      } else if (item.is_game) {
        sub = lang === 'zh' ? `自动默认：${tierLabel(item.def)}` : `Auto: ${tierLabel(item.def)}`;
      } else {
        sub = lang === 'zh' ? '默认：走 WALT（关闭）' : 'Default: WALT (Off)';
      }
      const initial = (item.label || '?').slice(0, 1).toUpperCase();

      const iconWrap = document.createElement('div');
      iconWrap.className = 'app-icon-wrap';
      const img = document.createElement('img');
      img.loading = 'lazy';
      img.src = `ksu://icon/${item.pkg}`;
      img.onerror = () => { iconWrap.textContent = initial; };
      iconWrap.appendChild(img);

      const meta = document.createElement('div');
      meta.className = 'app-meta';
      meta.innerHTML = `<div class="app-name">${item.label}</div><div class="app-sub">${sub}</div>`;

      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'tier-btn' + (isCustom && isActive ? ' custom' : '');
      const btnText = item.tier === 'auto'
        ? (item.def === 'off' ? (lang === 'zh' ? '关闭' : 'Off') : tierLabel(item.def))
        : tierLabel(item.tier);
      btn.textContent = `${btnText} ▾`;
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const opts = item.is_game
          ? [
              { val: 'auto', label: lang === 'zh' ? `默认（${tierLabel(item.def)}）` : `Default (${tierLabel(item.def)})` },
              { val: 'light', label: tierLabel('light') },
              { val: 'balanced', label: tierLabel('balanced') },
              { val: 'heavy', label: tierLabel('heavy') },
              { val: 'extreme', label: tierLabel('extreme') },
              { val: 'off', label: lang === 'zh' ? '关闭（走 WALT）' : 'Off (WALT)' }
            ]
          : [
              { val: 'auto', label: lang === 'zh' ? '关闭（默认 WALT）' : 'Off (Default WALT)' },
              { val: 'light', label: tierLabel('light') },
              { val: 'balanced', label: tierLabel('balanced') },
              { val: 'heavy', label: tierLabel('heavy') },
              { val: 'extreme', label: tierLabel('extreme') }
            ];
        openAnchoredPopover(btn, opts, item.tier, async (val) => {
          try {
            await ctlJson(`hmbird_app_set ${item.pkg} ${val}`);
            item.tier = val;
            renderHbApps(document.getElementById('hb-apps-search').value);
            toast(`${item.label} · ${val === 'auto' ? (item.def === 'off' ? (lang === 'zh' ? '已关闭' : 'Off') : tierLabel(item.def)) : tierLabel(val)}`);
          } catch (err) { toast(err.message); }
        });
      });

      row.appendChild(iconWrap);
      row.appendChild(meta);
      row.appendChild(btn);
      list.appendChild(row);
    });
  }

  let navDepth = 0;
  function pushNavState(tag) {
    try {
      history.pushState({ k618Nav: tag }, '');
      navDepth++;
    } catch (_) {}
  }

  function closeHbAppsPage(fromPop) {
    closePopover();
    const el = document.getElementById('subpage-hb-apps');
    if (!el.classList.contains('open')) return;
    el.classList.remove('open');
    if (!fromPop && navDepth > 0 && history.state && history.state.k618Nav === 'hb-apps') {
      navDepth--;
      history.back();
    }
  }

  document.getElementById('btn-hb-apps').addEventListener('click', async () => {
    document.getElementById('hb-apps-search').value = '';
    const el = document.getElementById('subpage-hb-apps');
    if (!el.classList.contains('open')) {
      el.classList.add('open');
      pushNavState('hb-apps');
    }
    if (hbAppsCache.length) {
      renderHbApps('');
    } else {
      document.getElementById('hb-apps-list').innerHTML = `<div class="bar-empty" style="padding:32px 0;">${lang === 'zh' ? '加载中…' : 'Loading...'}</div>`;
    }
    try {
      const d = await ctlJson('hmbird_apps_list');
      hbAppsCache = (d && d.apps) || [];
      resolveAppLabels(hbAppsCache);
      renderHbApps(document.getElementById('hb-apps-search').value);
    } catch (e) { toast(e.message); }
  });
  document.getElementById('hb-apps-search').addEventListener('input', (e) => renderHbApps(e.target.value));
  document.getElementById('btn-hb-apps-back').addEventListener('click', () => closeHbAppsPage(false));
  document.getElementById('btn-hb-apps-reset').addEventListener('click', async () => {
    try {
      await ctlJson('hmbird_apps_reset');
      hbAppsCache.forEach((a) => { a.tier = 'auto'; });
      renderHbApps(document.getElementById('hb-apps-search').value);
      toast(t('restored'));
    } catch (e) { toast(e.message); }
  });

  async function loadTuning() {
    loadLogs();
    try {
      const hb = await ctlJson('hmbird_get');
      const wrap = document.getElementById('hb-card-wrap');
      if (hb && hb.ok && hb.avail) {
        wrap.style.display = '';
        setHbModeUI(hb.mode);
      } else {
        wrap.style.display = 'none';
      }
    } catch (_) {}
    try {
      const th = await ctlJson('thermal_get');
      if (th && th.ok) {
        document.getElementById('th-enable').checked = !!th.enabled;
        document.getElementById('th-horae').checked = !!th.disable_horae;
        document.getElementById('th-gauge').checked = !!th.gauge_fast;
        document.getElementById('th-state').textContent = th.enabled ? t('active') : t('inactive');
      }
    } catch (_) {}
    try {
      const sw = await ctlJson('swap_get');
      if (sw && sw.ok) renderSwapUI(sw);
    } catch (_) {}
    try {
      const d = await ctlJson('tuning_get');
      if (!d.ok) return;
      const tierEl = document.getElementById('tun-mc-tier');
      if (tierEl && d.ram_gb) {
        const capGb = ((d.ram_gb * Number(d.max_comp_pct || d.rec_mp || 75)) / 100).toFixed(1);
        tierEl.textContent = lang === 'zh'
          ? `${d.ram_gb}GB · ${capGb} GB 压缩池`
          : `${d.ram_gb}GB · ${capGb} GB Pool`;
      }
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

  function switchTab(tab, pushHistory = true) {
    const prevBtn = document.querySelector('.tab-btn.active');
    const prevTab = prevBtn ? prevBtn.getAttribute('data-tab') : 'overview';
    if (prevTab === tab) return;
    document.querySelectorAll('.tab-btn').forEach((b) => b.classList.toggle('active', b.getAttribute('data-tab') === tab));
    document.querySelectorAll('.tab-panel').forEach((p) => p.classList.toggle('active', p.id === 'tab-' + tab));
    if (pushHistory && tab !== 'overview') {
      pushNavState('tab:' + tab);
    }
    if (tab === 'overview') loadOverview();
    if (tab === 'charging') { lockAllSliders(); loadCharging(); }
    if (tab === 'uvctl') loadUvctl();
    if (tab === 'tuning') loadTuning();
  }

  document.querySelectorAll('.tab-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      switchTab(btn.getAttribute('data-tab'), true);
    });
  });

  window.addEventListener('popstate', () => {
    if (navDepth > 0) navDepth--;
    // 1. Close any open popover or bottom sheet first
    if (document.getElementById('coui-popover').classList.contains('open')) {
      closePopover(true);
      return;
    }
    const sessSheet = document.getElementById('sess-sheet');
    if (sessSheet && sessSheet.classList.contains('open')) {
      closeSessSheet();
      return;
    }
    const uvSheet = document.getElementById('uv-sheet');
    if (uvSheet && uvSheet.classList.contains('open')) {
      closeUvSheet();
      return;
    }
    // 2. Close per-app subpage back to Tuning tab
    if (document.getElementById('subpage-hb-apps').classList.contains('open')) {
      closeHbAppsPage(true);
      return;
    }
    // 3. Return to Overview tab from other tabs
    const curBtn = document.querySelector('.tab-btn.active');
    if (curBtn && curBtn.getAttribute('data-tab') !== 'overview') {
      switchTab('overview', false);
    }
  });

  document.getElementById('btn-theme').addEventListener('click', () => {
    theme = theme === 'auto' ? 'dark' : (theme === 'dark' ? 'light' : 'auto');
    localStorage.setItem('k618_theme', theme);
    applyTheme();
    const names = lang === 'zh'
      ? { auto: '跟随系统深浅色', dark: '深色模式', light: '浅色模式' }
      : { auto: 'Follow System Theme', dark: 'Dark Mode', light: 'Light Mode' };
    toast(names[theme]);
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

  let curSwapSizeMb = 0;
  let curSwapRecMb = 4096;

  function swapSizeLabel(mb, recMb) {
    if (!mb || mb <= 0) {
      const gb = Math.round((recMb || 4096) / 1024);
      return lang === 'zh' ? `自动（${gb} GB）` : `Auto (${gb} GB)`;
    }
    return `${Math.round(mb / 1024)} GB`;
  }

  function renderSwapUI(sw) {
    curSwapSizeMb = Number(sw.size_mb) || 0;
    curSwapRecMb = Number(sw.rec_size_mb) || 4096;
    const blocked = !!sw.memcomp_conflict;
    const swWrap = document.getElementById('swap-card-wrap');
    if (swWrap) swWrap.style.display = blocked ? 'none' : '';
    document.getElementById('swap-enable').checked = !blocked && !!sw.enabled;
    document.getElementById('swap-enable').disabled = blocked;
    document.getElementById('swap-sw').value = Number(sw.swappiness) || 0;
    document.getElementById('btn-swap-size').textContent = `${swapSizeLabel(curSwapSizeMb, curSwapRecMb)} ▾`;
    document.getElementById('swap-ram').textContent = `${sw.ram_gb || '--'} GB`;
    const capGb = sw.active && sw.total_kb > 0
      ? `${(sw.total_kb / 1048576).toFixed(1)} GB`
      : (!blocked && sw.enabled ? `${(sw.eff_size_mb / 1024).toFixed(1)} GB` : '--');
    document.getElementById('swap-cap').textContent = capGb;
    document.getElementById('swap-used').textContent = sw.active
      ? (sw.used_kb >= 1048576 ? `${(sw.used_kb / 1048576).toFixed(2)} GB` : `${Math.round(sw.used_kb / 1024)} MB`)
      : '--';
    const stEl = document.getElementById('swap-state');
    if (blocked) {
      stEl.textContent = lang === 'zh' ? '由 memcomp 接管' : 'Handled by memcomp';
      stEl.className = 'pill ok';
    } else if (sw.active) {
      stEl.textContent = lang === 'zh' ? `已启用 · ${capGb}` : `Active · ${capGb}`;
      stEl.className = 'pill ok';
    } else if (sw.enabled) {
      stEl.textContent = lang === 'zh' ? '准备中' : 'Pending';
      stEl.className = 'pill';
    } else {
      stEl.textContent = t('inactive');
      stEl.className = 'pill';
    }
    const recDesc = document.getElementById('swap-rec-desc');
    if (recDesc) {
      recDesc.textContent = blocked
        ? (lang === 'zh'
          ? '当前内核已启用 memcomp（zstd 内存压缩），与块设备 Swapfile 互斥，已自动禁用磁盘 Swap 防 SIGBUS。'
          : 'memcomp is active; disk swapfile is disabled automatically to avoid swap-in SIGBUS.')
        : (lang === 'zh'
          ? `识别到 ${sw.ram_gb}GB 内存，推荐 ${Math.round(sw.rec_size_mb / 1024)}GB Swap（swappiness ${sw.rec_swappiness}）。`
          : `Detected ${sw.ram_gb}GB RAM · Recommended ${Math.round(sw.rec_size_mb / 1024)}GB (swappiness ${sw.rec_swappiness}).`);
    }
  }

  document.getElementById('btn-swap-size').addEventListener('click', (e) => {
    e.stopPropagation();
    const btn = e.currentTarget;
    const recGb = Math.round(curSwapRecMb / 1024);
    const opts = [
      { val: '0', label: lang === 'zh' ? `自动匹配（推荐 ${recGb} GB）` : `Auto (Rec ${recGb} GB)` },
      { val: '4096', label: '4 GB' },
      { val: '6144', label: '6 GB' },
      { val: '8192', label: '8 GB' },
      { val: '12288', label: '12 GB' },
      { val: '16384', label: '16 GB' }
    ];
    openAnchoredPopover(btn, opts, String(curSwapSizeMb), (val) => {
      curSwapSizeMb = Number(val) || 0;
      btn.textContent = `${swapSizeLabel(curSwapSizeMb, curSwapRecMb)} ▾`;
    });
  });

  document.getElementById('btn-swap-save').addEventListener('click', async () => {
    try {
      toast(lang === 'zh' ? '正在配置 Swap…' : 'Applying Swap...');
      const en = document.getElementById('swap-enable').checked ? 1 : 0;
      const sw = Number(document.getElementById('swap-sw').value) || 0;
      const res = await ctlJson(`swap_set enabled=${en} size_mb=${curSwapSizeMb} swappiness=${sw}`);
      if (res && res.ok) renderSwapUI(res);
      toast(t('saved'));
      loadLogs();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-swap-reset').addEventListener('click', async () => {
    try {
      toast(lang === 'zh' ? '正在恢复自动推荐…' : 'Restoring auto defaults...');
      const res = await ctlJson('swap_reset');
      if (res && res.ok) renderSwapUI(res);
      toast(t('restored'));
      loadLogs();
    } catch (e) { toast(e.message); }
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

  document.getElementById('cv-master').addEventListener('change', async (e) => {
    try {
      await ctlJson(`cvchg_toggle ${e.target.checked ? 1 : 0}`);
      toast(e.target.checked ? t('saved') : t('restored'));
      loadCharging();
      loadOverview();
    } catch (err) { toast(err.message); }
  });

  document.getElementById('uv-master').addEventListener('change', async (e) => {
    try {
      if (e.target.checked) {
        const mode = document.getElementById('uv-mode').value;
        const mv = Number(document.getElementById('uv-target-mv').value) || '-';
        const nops = document.getElementById('uv-no-ps').checked ? 1 : 0;
        const rs = document.getElementById('uv-real-soc').checked ? 1 : 0;
        const res = await ctlJson(`uvctl save ${mode} ${mv} ${nops} ${rs}`);
        if (res && res.ok === false) throw new Error(res.error || 'Failed');
        toast(t('saved'));
      } else {
        await ctlJson('uvctl restore');
        toast(t('restored'));
      }
      loadUvctl();
      loadOverview();
    } catch (err) { toast(err.message); }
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
        `CAP_MAX=${Number(document.getElementById('cv-cap-max').value) || 9100}`,
        `PPS_CAP_MAX=${Number(document.getElementById('cv-pps-max').value) || 5000}`,
        `SETPOINT=${Number(document.getElementById('cv-setpoint').value) || 4560}`
      ].join(' ');
      const res = await ctlKv(`cvchg set_conf ${args}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(res.MSG || res.ERROR || 'Failed');
      toast(t('saved'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-cv-reset').addEventListener('click', async () => {
    try {
      const defaults = 'UFCS_ENABLE=1 PPS_ENABLE=1 SHELL_TEMP_INJECT=1 BYPASS_FORCE_BUCK=1 FULL_HOOK_ENABLE=1 LADDER_HOOK_ENABLE=1 THERMAL_TARGET=450 CAP_MAX=9100 PPS_CAP_MAX=5000 SETPOINT=4560';
      await ctlJson('cvchg_toggle 1');
      const res = await ctlKv(`cvchg set_conf ${defaults}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(res.MSG || res.ERROR || 'Failed');
      toast(t('restored'));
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

  document.getElementById('btn-th-save').addEventListener('click', async () => {
    try {
      const args = [
        `enabled=${document.getElementById('th-enable').checked ? 1 : 0}`,
        `disable_horae=${document.getElementById('th-horae').checked ? 1 : 0}`,
        `gauge_fast=${document.getElementById('th-gauge').checked ? 1 : 0}`
      ].join(' ');
      await ctlJson(`thermal_set ${args}`);
      toast(t('saved'));
      loadTuning();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-th-reset').addEventListener('click', async () => {
    try {
      await ctlJson('thermal_reset');
      toast(t('restored'));
      loadTuning();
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
    } else if (document.getElementById('tab-charging').classList.contains('active') && currentSessId === 'live') {
      loadChargeChart('live');
    }
  }, 5000);
})();
