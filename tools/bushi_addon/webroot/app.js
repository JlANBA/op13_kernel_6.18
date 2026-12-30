(() => {
  const CTL = '/data/adb/modules/bushi_addon/bin/bushi_ctl.sh';

  // Keep system status bar visible with transparent edge-to-edge insets (matches KernelSU / NoMount WebUI)
  try {
    if (window.ksu && typeof window.ksu.enableInsets === 'function') {
      window.ksu.enableInsets(true);
    }
  } catch (_) {}
  let lang = (navigator.language || '').toLowerCase().startsWith('zh') ? 'zh' : 'en';
  let theme = localStorage.getItem('bushi_theme') || 'auto';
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
      app_title: 'bushi.love 7.3',
      mc_note: '二次压缩与去重仅在实际运行于 LZ4 直压模式时生效（不会仅因预选下次启动算法而开放）。',
      paused: '已暂停',
      ptshare_stat: 'PTShare 页表共享',
      ptshare_auto: 'PTShare 自动页表共享（立即生效）',
      ptshare_auto_d: '自动共享跨进程只读映射的末级页表，节省内存并降低缺页开销。',
      deep_sleep_sync: '深度休眠投票释放（重启生效）',
      deep_sleep_sync_d: '开机完成 45 秒后，通过 state_synced 释放选定设备的启动投票（仅释放前提，不等同于硬件深睡）。重启生效。',
      ov_sleep_label: '休眠同步与深睡',
      sec_sleep: '休眠同步与深睡实测',
      sleep_title: '休眠同步与深睡状态',
      sleep_sub: 'state_synced 13 项同步仅代表启动代理投票释放前提，不代表已进入硬件深睡；AOSD 为开机累计硬件深睡记录（不代表本次息屏），内核挂起 (suspend) 与 CXSD 均独立展示。',
      sleep_sync_label: '投票同步 (state_synced)',
      sleep_aosd_label: '硬件深睡累计 (AOSD)',
      sleep_cxsd_label: 'CX 休眠累计 (CXSD)',
      sleep_susp_label: '内核挂起 (suspend)',
      sleep_refresh: '刷新休眠状态',
      shell_temp_hal: '机身壳温 (HAL)',
      art_isa_opt: 'Oryon ART 指令集加速（重启生效）',
      art_isa_opt_d: '为 ART 启用 LSE、CRC、FP16 和 DotProd。重启生效。',
      ov_walt_label: 'WALT 日用调度',
      sec_walt: '日用调度策略',
      walt_title: 'WALT 日用调度',
      walt_sub: '四档温和日用调度（立即生效，不锁频、不强限后台、不改动温控和充电）；切换档位不会重置其他调优项，切回系统接管仅恢复本次启动由模块修改且未被系统覆盖的参数。',
      walt_m_system: '系统接管',
      walt_m_system_d: '停止模块干预，完全交由 ColorOS 策略',
      walt_m_powersave: '续航',
      walt_m_powersave_d: '关预测负载、快降频，降低日常刷流功耗',
      walt_m_balanced: '均衡（推荐）',
      walt_m_balanced_d: '120Hz 温和跟手，保守预测负载与平滑驻留',
      walt_m_performance: '性能',
      walt_m_performance_d: '更积极提频与前台保底，保持动态调频',
      walt_cfg_label: '已选策略',
      walt_eff_label: '实际生效情况',
      walt_gov_label: '当前调频器 (簇0 / 簇6)',
      walt_apply: '应用调度策略',
      walt_reapply: '重新应用当前策略',
      walt_refresh: '刷新状态',
      walt_pending: '待应用',
      walt_saved: '调度策略已应用（不影响其他调优项）',
      walt_sys_done: '已交由系统接管',
      mc_cur_algo: '当前实际算法',
      mc_next_algo: '下次启动选择',
      mc_algo_title: '启动压缩算法（重启生效）',
      mc_algo_desc: '仅保存下次启动所选算法，不会在线切换或自动重启；保存算法不影响调度与其他调优参数。',
      mc_opt_lz4: 'LZ4（默认）',
      mc_opt_lz4_d: '速度优先，低延迟响应，支持重压缩与去重',
      mc_opt_zstd: 'Zstd',
      mc_opt_zstd_d: '压缩率优先，更高后台留存空间',
      mc_unsupported_note: '当前内核未提供 boot_compressor 节点，仅显示当前算法，暂不支持切换。',
      mc_reboot_note: '已保存的下次启动算法与当前已启用算法不同；手动重启后将按此配置提交，若存在显式启动参数或内核回退仍以实际启动结果为准（不会在线切换或自动重启）。',
      mc_algo_save: '保存算法选择（重启生效）',
      mc_algo_saved_reboot: '已保存下次启动配置，手动重启后将按此提交（受显式启动参数或内核回退约束）',
      mc_algo_saved_same: '已保存下次启动配置（与当前已启用算法一致）',
      mc_algo_saved_pending: '已保存下次启动配置；当前 memcomp 仍在启动初始化中，请稍后刷新查看实际状态',
      mc_algo_saved_disabled: '已保存下次启动配置；当前 memcomp 未启用，受启动参数或回退影响重启后仍可能保持未启用',
      mc_algo_saved_unreadable: '已保存下次启动配置；当前内核状态不可读，无法确认重启后是否切换成功',
      tun_scope_note: '“保存并应用”立即应用 memcomp 数值、VM 与 PTShare（深度休眠与 ART 需重启生效），不影响 WALT 档位或 memcomp 算法；“恢复默认”会重置上述调优与 WALT 为默认，不影响启动压缩算法选择。',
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
      m_b_d: 'B 模式会加载专用驱动，可能写入电量计。卸载或切换内核前请先恢复原厂。',
      memcomp_card: 'memcomp 状态',
      memcomp_desc: '把后台不常用的内存实时压缩存放，减少杀后台并省电。',
      mc_orig: '压缩前',
      mc_comp: '压缩后',
      mc_ratio: '压缩比',
      sys_status: '内核运行状态',
      kernel_ver: '内核版本',
      uptime: '开机时长',
      oplus_disp: '一加原生显示驱动',
      chg_mods: '快充与解容组件',
      credits: '鸣谢：palazik · walunt236 · nakixii · aapplle',
      sec_chg_stat: '充电功率与时长统计',
      chg_stat_title: '实时功率与历史回看',
      sess_live: '当前实时 ▾',
      st_peak: '峰值功率',
      st_avg: '平均功率',
      st_soc: '电量变化',
      chart_empty: '插电后每 15 秒自动记录功率曲线',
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
      cv_shell_inj_d: '由 cvchg 按充电协议和电池温度控制壳温注入，高温时退回原厂策略。',
      cv_force_buck: '系统旁路时强制完全断充',
      cv_force_buck_d: '开启系统旁路供电玩游戏时彻底停止给电池涓流充电，进一步降低发热。',
      cv_full_hook: '防止高电量误判充满退回慢充',
      cv_full_hook_d: '推荐开启：避免 80%~95% 时过早掉回 5V，同时完整保留所有过温保护。',
      cv_ladder_hook: '提升高电量段快充电压上限',
      cv_ladder_hook_d: '推荐开启：让快充在高电量阶段保持更久的高速充电。',
      cv_thermal: '期望温控目标 (0.1°C)',
      cv_thermal_d: '把充电时的电池温度平稳控制在目标值附近（如 450 = 45.0°C，建议 400~450）。',
      cv_cap_max: 'UFCS 最大电流上限 (mA)',
      cv_cap_max_d: '填 0 不限制（按充电头自动满血，上限 13700mA / 约 150W）；也可填 500~13700 手动限流。',
      cv_pps_max: 'PPS 最大电流上限 (mA)',
      cv_pps_max_d: '填 0 不限制（按充电头自动满血，上限 6000mA / 约 66W）；也可填 500~6000 手动限流。',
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
      watt_unlimited: '不限制（按充电头自动满血，上限约',
      close_sheet: '完成',
      sec_th: '温控与性能释放',
      th_title: '温控放宽',
      th_sub: '仅在充电时放宽主板与壳温限制，拔线、温度读数异常或电池达到 48°C 时自动恢复。',
      th_enable: '启用温控放宽',
      th_enable_d: '对主板、PMIC、射频与壳温传感器写入温和参考值，关闭后立即恢复真实硬件读数（无需重启）。',
      th_horae: '关闭系统 Horae 温控限频',
      th_horae_d: '减少 ColorOS 后台温控守护进程触发的降帧与降亮。',
      th_gauge: '电量计 1 秒快速刷新',
      th_gauge_d: '将电量计轮询周期设为 1000ms，提升功耗与电量读数实时性。',
      sec_mc: '后台留存与 memcomp',
      tun_mc: 'memcomp 策略',
      tun_mc_sub: '按内存规格自动分档（12GB→85% · 16GB→75% · 24GB→60%），可按需手动微调；以下压缩参数立即生效，算法切换需重启生效。',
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
      t_walt: '日常 WALT 调速优化',
      t_walt_d: '关闭预测负载，限制提频速度并加快降频，降低日常功耗。',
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
      unplugged: '未插电',
      idle: '待机中'
    },
    en: {
      app_title: 'bushi.love 7.3',
      mc_note: 'Recompression and deduplication are only enabled when the kernel is actually running LZ4 direct mode (not merely selected for next boot).',
      paused: 'Paused',
      ptshare_stat: 'PTShare Page Table Sharing',
      ptshare_auto: 'PTShare Auto Sharing (Immediate)',
      ptshare_auto_d: 'Automatically share read-only leaf page tables across processes to save RAM.',
      deep_sleep_sync: 'Deep Sleep Vote Release (Reboot)',
      deep_sleep_sync_d: 'Release selected boot votes via state_synced 45 seconds after boot (prerequisite only, not hardware deep sleep). Takes effect on reboot.',
      ov_sleep_label: 'Sleep Sync & Deep Sleep',
      sec_sleep: 'Sleep Sync & Hardware Sleep',
      sleep_title: 'Sleep Sync & Deep Sleep',
      sleep_sub: '13/13 state_synced only reflects boot proxy vote release, not hardware deep sleep. AOSD shows cumulative hardware deep sleep since boot (not the latest screen-off); kernel suspend and CXSD are shown separately.',
      sleep_sync_label: 'Vote Sync (state_synced)',
      sleep_aosd_label: 'HW Deep Sleep (AOSD)',
      sleep_cxsd_label: 'CX Sleep (CXSD)',
      sleep_susp_label: 'Kernel Suspend',
      sleep_refresh: 'Refresh Sleep Status',
      shell_temp_hal: 'Skin (HAL)',
      art_isa_opt: 'Oryon ART Instruction Extensions (Reboot)',
      art_isa_opt_d: 'Enable LSE, CRC, FP16 and DotProd for ART. Takes effect on reboot.',
      ov_walt_label: 'WALT Daily Scheduler',
      sec_walt: 'Daily Scheduling Policy',
      walt_title: 'WALT Daily Scheduler',
      walt_sub: 'Four mild daily profiles (immediate effect; no frequency cap, background throttle, or thermal/charging changes). Switching tiers keeps all other settings intact; System mode restores only untouched parameters modified in this boot.',
      walt_m_system: 'System Managed',
      walt_m_system_d: 'Stop intervention; let ColorOS manage WALT',
      walt_m_powersave: 'Power Save',
      walt_m_powersave_d: 'PL off & quick downscale for daily battery life',
      walt_m_balanced: 'Balanced (Default)',
      walt_m_balanced_d: 'Smooth 120Hz feel with conservative PL & hold',
      walt_m_performance: 'Performance',
      walt_m_performance_d: 'Snappier ramp & higher foreground floor, dynamic freq',
      walt_cfg_label: 'Selected Policy',
      walt_eff_label: 'Actual Runtime State',
      walt_gov_label: 'Active Governor (P0 / P6)',
      walt_apply: 'Apply Policy',
      walt_reapply: 'Re-apply Current Policy',
      walt_refresh: 'Refresh State',
      walt_pending: 'Pending',
      walt_saved: 'Scheduling policy applied (other tuning preserved)',
      walt_sys_done: 'Handed back to system',
      mc_cur_algo: 'Active Algorithm',
      mc_next_algo: 'Next-Boot Selection',
      mc_algo_title: 'Boot Compressor (Reboot Required)',
      mc_algo_desc: 'Saves next-boot choice only—never switches online or auto-reboots. Does not change scheduler or other tuning.',
      mc_opt_lz4: 'LZ4 (Default)',
      mc_opt_lz4_d: 'Speed-first, low latency, supports recomp & dedup',
      mc_opt_zstd: 'Zstd',
      mc_opt_zstd_d: 'Ratio-first, keeps more background apps in RAM',
      mc_unsupported_note: 'Current kernel does not expose boot_compressor; displaying active algorithm only (switching disabled).',
      mc_reboot_note: 'Saved next-boot algorithm differs from the active algorithm. Manual reboot will submit this choice, subject to explicit kernel boot parameters or fallback (no online switch or auto-reboot).',
      mc_algo_save: 'Save Algorithm (Reboot)',
      mc_algo_saved_reboot: 'Saved next-boot choice; manual reboot will submit it (subject to boot params/fallback)',
      mc_algo_saved_same: 'Saved next-boot choice (matches active enabled algorithm)',
      mc_algo_saved_pending: 'Saved next-boot choice; memcomp is still initializing on this boot, refresh shortly',
      mc_algo_saved_disabled: 'Saved next-boot choice; memcomp is currently disabled and may stay disabled if gated by boot params or fallback',
      mc_algo_saved_unreadable: 'Saved next-boot choice; current kernel state is unreadable, reboot result cannot be confirmed',
      tun_scope_note: '"Save & Apply" updates memcomp ratios, VM and PTShare immediately (Deep Sleep & ART on reboot) without changing WALT mode or memcomp algorithm; "Reset Defaults" resets those tuning items and WALT to defaults while keeping your memcomp boot algorithm.',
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
      m_b_d: 'Mode B loads a driver and can write to the fuel gauge. Restore factory settings before uninstalling or switching kernels.',
      memcomp_card: 'memcomp Status',
      memcomp_desc: 'Compresses idle background apps in RAM to keep more apps alive and save power.',
      mc_orig: 'Before',
      mc_comp: 'After',
      mc_ratio: 'Ratio',
      sys_status: 'Kernel Status',
      kernel_ver: 'Kernel Version',
      uptime: 'Uptime',
      oplus_disp: 'OnePlus Native Display',
      chg_mods: 'Charging & Battery Add-ons',
      credits: 'Credits: palazik · walunt236 · nakixii · aapplle',
      sec_chg_stat: 'Charging Power & Time Stats',
      chg_stat_title: 'Live Power & History',
      sess_live: 'Live Session ▾',
      st_peak: 'Peak Power',
      st_avg: 'Avg Power',
      st_soc: 'SOC Range',
      chart_empty: 'Records power every 15s while plugged in',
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
      cv_shell_inj_d: 'cvchg manages shell temperature injection according to protocol and battery temperature. Stock limits return at high temperatures.',
      cv_force_buck: 'Force Zero-Trickle Bypass',
      cv_force_buck_d: 'Completely stops trickle charging during system bypass.',
      cv_full_hook: 'Prevent Early Drop to 5V',
      cv_full_hook_d: 'Recommended: stops false "full" detection around 80–95% while keeping thermal protection.',
      cv_ladder_hook: 'Raise High-SOC Fast Charge Ceiling',
      cv_ladder_hook_d: 'Recommended: maintains fast charging longer at higher battery levels.',
      cv_thermal: 'Target Battery Temp (0.1°C)',
      cv_thermal_d: 'Smoothly holds battery near this temperature (e.g. 450 = 45.0°C).',
      cv_cap_max: 'UFCS Max Current (mA)',
      cv_cap_max_d: '0 = unlimited (follows charger up to 13700 mA / ~150 W); or set 500–13700 to cap.',
      cv_pps_max: 'PPS Max Current (mA)',
      cv_pps_max_d: '0 = unlimited (follows charger up to 6000 mA / ~66 W); or set 500–6000 to cap.',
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
      watt_unlimited: 'Unlimited (follows charger up to ~',
      close_sheet: 'Done',
      sec_th: 'Thermal & Performance',
      th_title: 'Thermal Relax',
      th_sub: 'Only while charging. Stock limits return on unplug, invalid telemetry or a battery temperature of 48°C.',
      th_enable: 'Enable Thermal Relax',
      th_enable_d: 'Applies mild reference values to board/PMIC/RF/skin sensors. Turning off immediately restores real readings without reboot.',
      th_horae: 'Disable Horae Thermal Daemon',
      th_horae_d: 'Reduces ColorOS background thermal frame/brightness throttling.',
      th_gauge: '1s Fast Battery Gauge Refresh',
      th_gauge_d: 'Sets gauge polling to 1000ms for more responsive power & SOC readings.',
      sec_mc: 'Background Apps & memcomp',
      tun_mc: 'memcomp Policy',
      tun_mc_sub: 'Auto-tiered by RAM (12GB→85% · 16GB→75% · 24GB→60%). Ratios apply immediately; algorithm switch requires reboot.',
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
      t_walt: 'Daily WALT Governor Tuning',
      t_walt_d: 'Disable predicted load, slow frequency increases and speed up downscaling to save power.',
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
      const cb = '_bushi_cb_' + Date.now() + '_' + Math.floor(Math.random() * 10000);
      window[cb] = (errno, stdout, stderr) => {
        delete window[cb];
        resolve({ errno, stdout: stdout || '', stderr: stderr || '' });
      };
      window.ksu.exec(cmd, '{}', cb);
    });
  }

  function parseKv(raw) {
    const out = {};
    raw.split('\n').forEach((line) => {
      const idx = line.indexOf('=');
      if (idx > 0) out[line.slice(0, idx).trim()] = line.slice(idx + 1).trim();
    });
    return out;
  }

  function kvError(out, fallback) {
    const code = out.MSG || out.ERROR || out.ERR || out.CODE || '';
    const detail = out.DETAIL ? ` (${out.DETAIL})` : '';
    return code ? `${code}${detail}` : (fallback || 'Failed');
  }

  async function request(args) {
    const res = await execCmd(`sh ${CTL} ${args}`);
    const raw = res.stdout.trim();
    if (raw.startsWith('{')) {
      const data = JSON.parse(raw);
      if (data.ok === false) throw new Error(data.error || 'Failed');
    } else if (raw.includes('RESULT=err')) {
      throw new Error(kvError(parseKv(raw), res.stderr || raw));
    }
    if (Number(res.errno)) throw new Error(res.stderr || raw || 'Command failed');
    return raw;
  }

  async function ctlJson(args) {
    return JSON.parse(await request(args));
  }

  async function ctlKv(args) {
    const raw = await request(args);
    const out = parseKv(raw);
    if (out.RESULT && out.RESULT !== 'ok') throw new Error(kvError(out, 'Failed'));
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

  function fmtTempDeci(v, minDeci = -200, maxDeci = 1250) {
    if (v === null || v === undefined || v === '') return '--';
    const n = Number(v);
    if (!Number.isFinite(n) || n < minDeci || n > maxDeci) return '--';
    return `${(n / 10).toFixed(1)}°C`;
  }

  function fmtDurationMs(ms) {
    if (ms === null || ms === undefined || ms === '') return '--';
    const n = Number(ms);
    if (!Number.isFinite(n) || n < 0) return '--';
    const totalSec = Math.floor(n / 1000);
    if (totalSec < 60) return `${totalSec}s`;
    const h = Math.floor(totalSec / 3600);
    const m = Math.floor((totalSec % 3600) / 60);
    const s = totalSec % 60;
    if (h > 0) return `${h}h ${m}m`;
    return `${m}m ${s}s`;
  }

  function fmtHMS(epochSec) {
    const n = Number(epochSec);
    if (!Number.isFinite(n) || n <= 0) return '--:--:--';
    const d = new Date(n * 1000);
    const pad = (x) => String(x).padStart(2, '0');
    return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
  }

  function isPageVisible() {
    return !(document.hidden || document.visibilityState === 'hidden');
  }

  function protoName(p, online) {
    if (!online) return t('unplugged');
    if (lang === 'zh') {
      const map = { 0: '普通充电', 1: 'VOOC 闪充', 2: 'SVOOC 超级闪充', 3: 'PD 快充', 4: 'QC 快充', 5: 'PPS 快充', 6: 'UFCS 融合快充', 7: 'PE20 快充', 8: 'PPS 快充', 14: 'SVOOC 超级闪充', 15: 'UFCS 融合快充' };
      return map[p] || `协议 #${p}`;
    }
    const map = { 0: 'Standard 5V', 1: 'VOOC', 2: 'SUPERVOOC', 3: 'PD', 4: 'QC', 5: 'PPS', 6: 'UFCS', 7: 'PE20', 8: 'PPS', 14: 'SUPERVOOC', 15: 'UFCS' };
    return map[p] || `Proto #${p}`;
  }

  function phaseLabel(phase, pid) {
    if (!phase || phase === 'unsupported' || phase === 'idle') return Number(pid) > 0 ? t('idle') : t('inactive');
    if (phase === 'engaged') return t('active');
    return phase;
  }

  let scriptActiveGlobal = true;
  let waltConfiguredMode = 'balanced';
  let waltSelectedMode = 'balanced';
  let waltLastData = null;
  let mcActualAlgo = '';
  let mcBootSupported = false;
  let mcSavedAlgo = 'lz4';
  let mcSelectedAlgo = 'lz4';
  let mcLastData = null;
  let sleepLastData = null;
  let sleepLastTs = 0;
  let cachedShellHal = null;
  let overviewInFlight = false;
  let overviewPendingFull = false;
  let sleepInFlight = false;
  let chargeChartInFlight = false;
  let initialOverviewFullDone = false;

  function sleepBadge(s) {
    if (!s) return { text: '--', cls: 'pill muted' };
    const act = s.actual_state || 'unavailable';
    if (act === 'aosd_recorded') {
      return { text: lang === 'zh' ? '有 AOSD 累计记录' : 'AOSD Recorded', cls: 'pill ok' };
    }
    if (act === 'no_aosd_yet') {
      return { text: lang === 'zh' ? '尚无 AOSD 记录' : 'No AOSD Yet', cls: 'pill warn' };
    }
    return { text: lang === 'zh' ? 'AOSD 不可用' : 'AOSD Unavailable', cls: 'pill muted' };
  }

  function sleepOverviewText(s, ts = sleepLastTs) {
    if (!s) return '--';
    const syncTot = Number(s.sync_total) || 13;
    const syncOk = Number(s.sync_ok) || 0;
    const syncMiss = Number(s.sync_missing) || 0;
    let syncPart = lang === 'zh' ? `投票 ${syncOk}/${syncTot}` : `Sync ${syncOk}/${syncTot}`;
    if (syncMiss > 0) {
      syncPart += lang === 'zh' ? `(缺${syncMiss})` : `(-${syncMiss})`;
    }
    const act = s.actual_state || 'unavailable';
    let aosdPart = '';
    if (act === 'aosd_recorded' && s.aosd_count !== null && s.aosd_count !== undefined) {
      aosdPart = lang === 'zh' ? `AOSD 累计 ${s.aosd_count} 次` : `AOSD ${s.aosd_count} (cumul)`;
    } else if (act === 'no_aosd_yet') {
      aosdPart = lang === 'zh' ? 'AOSD 0 次' : 'AOSD 0';
    } else {
      aosdPart = lang === 'zh' ? 'AOSD 不可用' : 'AOSD N/A';
    }
    const parts = [syncPart, aosdPart];
    if (Number(s.suspend_fail_avail) === 1 && s.suspend_fail !== null && Number(s.suspend_fail) > 0) {
      parts.push(lang === 'zh' ? `挂起失败 ${s.suspend_fail}` : `Susp fail ${s.suspend_fail}`);
    }
    if (ts > 0) {
      parts.push(fmtHM(ts));
    }
    return parts.join(' · ');
  }

  function renderSleepState(s, ts = sleepLastTs) {
    if (!s) return;
    sleepLastData = s;
    if (ts > 0) sleepLastTs = ts;

    const pill = document.getElementById('sleep-eff-pill');
    const badge = sleepBadge(s);
    if (pill) {
      pill.textContent = badge.text;
      pill.className = badge.cls;
    }

    const syncTot = Number(s.sync_total) || 13;
    const syncOk = Number(s.sync_ok) || 0;
    const syncUn = Number(s.sync_unsynced) || 0;
    const syncMiss = Number(s.sync_missing) || 0;
    const regTot = Number(s.reg_total) || 7;
    const regOk = Number(s.reg_ok) || 0;
    const regUn = Number(s.reg_unsynced) || 0;
    const regMiss = Number(s.reg_missing) || 0;
    const busTot = Number(s.bus_total) || 6;
    const busOk = Number(s.bus_ok) || 0;
    const busUn = Number(s.bus_unsynced) || 0;
    const busMiss = Number(s.bus_missing) || 0;

    const syncEl = document.getElementById('sleep-sync-val');
    if (syncEl) {
      if (syncOk === syncTot && syncUn === 0 && syncMiss === 0) {
        syncEl.textContent = lang === 'zh'
          ? `${syncOk}/${syncTot} 已同步（仅投票前提）`
          : `${syncOk}/${syncTot} synced (vote prereq only)`;
      } else {
        syncEl.textContent = lang === 'zh'
          ? `已同步 ${syncOk}/${syncTot} · 未同步 ${syncUn} · 缺失 ${syncMiss}`
          : `${syncOk}/${syncTot} synced · ${syncUn} unsynced · ${syncMiss} missing`;
      }
    }

    const aosdAvail = Number(s.aosd_avail) === 1 && s.aosd_count !== null && s.aosd_count !== undefined && s.aosd_ms !== null && s.aosd_ms !== undefined;
    const aosdEl = document.getElementById('sleep-aosd-val');
    if (aosdEl) {
      if (!aosdAvail) {
        aosdEl.textContent = lang === 'zh' ? '不可用' : 'Unavailable';
      } else if (Number(s.aosd_count) > 0) {
        aosdEl.textContent = lang === 'zh'
          ? `开机累计 ${s.aosd_count} 次 (${fmtDurationMs(s.aosd_ms)}) · 非本次息屏`
          : `Cumul. ${s.aosd_count} (${fmtDurationMs(s.aosd_ms)}) · since boot`;
      } else {
        aosdEl.textContent = lang === 'zh'
          ? '开机累计 0 次（尚无硬件深睡记录）'
          : '0 since boot (no HW deep sleep yet)';
      }
    }

    const cxsdAvail = Number(s.cxsd_avail) === 1 && s.cxsd_count !== null && s.cxsd_count !== undefined && s.cxsd_ms !== null && s.cxsd_ms !== undefined;
    const cxsdEl = document.getElementById('sleep-cxsd-val');
    if (cxsdEl) {
      if (!cxsdAvail) {
        cxsdEl.textContent = lang === 'zh' ? '不可用' : 'Unavailable';
      } else {
        cxsdEl.textContent = lang === 'zh'
          ? `开机累计 ${s.cxsd_count} 次 (${fmtDurationMs(s.cxsd_ms)})`
          : `Cumul. ${s.cxsd_count} (${fmtDurationMs(s.cxsd_ms)})`;
      }
    }

    const suspOkAvail = Number(s.suspend_ok_avail) === 1 && s.suspend_success !== null && s.suspend_success !== undefined;
    const suspFailAvail = Number(s.suspend_fail_avail) === 1 && s.suspend_fail !== null && s.suspend_fail !== undefined;
    const suspEl = document.getElementById('sleep-susp-val');
    if (suspEl) {
      if (!suspOkAvail && !suspFailAvail) {
        suspEl.textContent = lang === 'zh' ? '不可用' : 'Unavailable';
      } else {
        const okTxt = suspOkAvail ? String(s.suspend_success) : (lang === 'zh' ? '不可用' : 'N/A');
        const failTxt = suspFailAvail ? String(s.suspend_fail) : (lang === 'zh' ? '不可用' : 'N/A');
        suspEl.textContent = lang === 'zh'
          ? `成功 ${okTxt} · 失败 ${failTxt}（独立于 AOSD）`
          : `ok=${okTxt} · fail=${failTxt} (separate from AOSD)`;
      }
    }

    const detailEl = document.getElementById('sleep-detail-box');
    if (detailEl) {
      const lines = [];
      const uartTxt = Number(s.uart_present) === 1
        ? (Number(s.uart_bound) === 1 ? 'bound' : 'unbound')
        : 'absent';
      lines.push(
        lang === 'zh'
          ? `投票 7+6 明细: 调节器 ${regOk}/${regTot}(未同步${regUn}/缺${regMiss}) · 互连/时钟 ${busOk}/${busTot}(未同步${busUn}/缺${busMiss}) · qup_uart=${uartTxt} · 开关=${Number(s.sync_enabled) === 1 ? '开' : '关'}`
          : `Votes 7+6: reg ${regOk}/${regTot}(un=${regUn}/miss=${regMiss}) · bus ${busOk}/${busTot}(un=${busUn}/miss=${busMiss}) · qup_uart=${uartTxt} · flag=${Number(s.sync_enabled) === 1 ? 'on' : 'off'}`
      );
      const srcLine = `AOSD=${s.aosd_src || 'none'} · CXSD=${s.cxsd_src || 'none'}`;
      lines.push(
        lang === 'zh'
          ? `来源: ${srcLine} · 采样时间 ${fmtHMS(sleepLastTs)}`
          : `Source: ${srcLine} · Sampled ${fmtHMS(sleepLastTs)}`
      );
      if (suspFailAvail && Number(s.suspend_fail) > 0) {
        const dev = s.last_failed_dev || '-';
        const step = s.last_failed_step || '-';
        const err = (s.last_failed_errno !== undefined && s.last_failed_errno !== null) ? s.last_failed_errno : 'N/A';
        lines.push(
          lang === 'zh'
            ? `最近挂起失败: dev=${dev} · step=${step} · errno=${err}`
            : `Last suspend fail: dev=${dev} · step=${step} · errno=${err}`
        );
      }
      detailEl.textContent = lines.join('\n');
    }
  }

  function renderShellTempUI(b, sampleTs) {
    const valEl = document.getElementById('ov-stemp');
    const lblEl = document.getElementById('ov-stemp-label');
    if (!valEl) return;
    const src = (b && b.shell_temp_src) || 'none';
    const formatted = fmtTempDeci(b && b.shell_temp_deci, 5, 900);
    if (src === 'shell_back' || src === 'shell_frame' || src === 'shell_front') {
      cachedShellHal = null;
      valEl.textContent = formatted;
      if (lblEl) lblEl.textContent = t('shell_temp');
      return;
    }
    if (src === 'skin_hal' && formatted !== '--') {
      cachedShellHal = { deci: Number(b.shell_temp_deci), ts: sampleTs };
      valEl.textContent = formatted;
      if (lblEl) lblEl.textContent = `${t('shell_temp_hal')} ${fmtHM(sampleTs)}`;
      return;
    }
    if (src === 'skipped_hal' && cachedShellHal) {
      valEl.textContent = fmtTempDeci(cachedShellHal.deci, 5, 900);
      if (lblEl) lblEl.textContent = `${t('shell_temp_hal')} ${fmtHM(cachedShellHal.ts)}`;
      return;
    }
    if (src === 'none') {
      cachedShellHal = null;
    }
    valEl.textContent = '--';
    if (lblEl) lblEl.textContent = t('shell_temp');
  }

  function waltModeName(mode) {
    const zh = { system: '系统接管', powersave: '续航', balanced: '均衡', performance: '性能' };
    const en = { system: 'System Managed', powersave: 'Power Save', balanced: 'Balanced', performance: 'Performance' };
    return (lang === 'zh' ? zh : en)[mode] || mode || '--';
  }

  function waltEffBadge(w) {
    const st = (w && w.effective_state) || 'system';
    const av = Number(w && w.available) || 0;
    const mt = Number(w && w.matched) || 0;
    if (st === 'system') {
      return { text: lang === 'zh' ? '系统接管' : 'System', cls: 'pill muted' };
    }
    if (st === 'applied') {
      return { text: lang === 'zh' ? `已完整生效 (${mt}/${av})` : `Active (${mt}/${av})`, cls: 'pill ok' };
    }
    if (st === 'partial') {
      return { text: lang === 'zh' ? `部分生效 (${mt}/${av})` : `Partial (${mt}/${av})`, cls: 'pill warn' };
    }
    if (st === 'overridden') {
      return { text: lang === 'zh' ? '已被系统覆盖' : 'System Override', cls: 'pill warn' };
    }
    return { text: lang === 'zh' ? '非 WALT 调频' : 'Non-WALT', cls: 'pill err' };
  }

  function waltOverviewText(w) {
    if (!w) return '--';
    const cfg = waltModeName(w.configured);
    const st = w.effective_state || 'system';
    const av = Number(w.available) || 0;
    const mt = Number(w.matched) || 0;
    if (st === 'system') {
      return lang === 'zh' ? `${cfg} · 模块不干预` : `${cfg} · No Intervention`;
    }
    if (st === 'applied') {
      return lang === 'zh' ? `${cfg} · 已生效 (${mt}/${av})` : `${cfg} · Active (${mt}/${av})`;
    }
    if (st === 'partial') {
      return lang === 'zh' ? `${cfg} · 部分被系统接管 (${mt}/${av})` : `${cfg} · Partial (${mt}/${av})`;
    }
    if (st === 'overridden') {
      return lang === 'zh' ? `${cfg} · 已被系统覆盖` : `${cfg} · Overridden by OS`;
    }
    return lang === 'zh' ? `${cfg} · 非 WALT 调频` : `${cfg} · Non-WALT`;
  }

  function fmtMhz(khz) {
    const n = Number(khz);
    if (!Number.isFinite(n) || n <= 0) return '--';
    return `${Math.round(n / 1000)}MHz`;
  }

  function renderWaltState(w, syncSelection = true) {
    if (!w) return;
    waltLastData = w;
    waltConfiguredMode = ['system', 'powersave', 'balanced', 'performance'].includes(w.configured) ? w.configured : 'balanced';
    if (syncSelection) waltSelectedMode = waltConfiguredMode;

    document.querySelectorAll('#walt-mode-grid .mode-opt').forEach((btn) => {
      const m = btn.getAttribute('data-walt-mode');
      const sel = m === waltSelectedMode;
      btn.classList.toggle('selected', sel);
      btn.setAttribute('aria-checked', sel ? 'true' : 'false');
    });

    const pill = document.getElementById('walt-eff-pill');
    const badge = waltEffBadge(w);
    if (pill) {
      pill.textContent = badge.text;
      pill.className = badge.cls;
    }

    const cfgEl = document.getElementById('walt-cfg-val');
    if (cfgEl) {
      if (waltSelectedMode !== waltConfiguredMode) {
        cfgEl.textContent = `${waltModeName(waltConfiguredMode)} → ${t('walt_pending')}: ${waltModeName(waltSelectedMode)}`;
      } else {
        cfgEl.textContent = waltModeName(waltConfiguredMode);
      }
    }

    const effEl = document.getElementById('walt-eff-val');
    if (effEl) {
      const st = w.effective_state || 'system';
      const av = Number(w.available) || 0;
      const mt = Number(w.matched) || 0;
      const dyn = Number(w.perf_hal_managed) || 0;
      const rest = Number(w.last_restored) || 0;
      const skip = Number(w.last_skipped) || 0;
      if (st === 'system') {
        if (rest > 0 || skip > 0) {
          effEl.textContent = lang === 'zh'
            ? `系统接管中（已恢复 ${rest} 项，保留系统覆盖 ${skip} 项）`
            : `System managed (restored ${rest}, kept ${skip} OS-overridden)`;
        } else {
          effEl.textContent = lang === 'zh' ? '系统接管中（模块不干预）' : 'System managed (no module intervention)';
        }
      } else if (st === 'applied') {
        if (dyn > 0) {
          effEl.textContent = lang === 'zh'
            ? `已完整生效（${mt}/${av} 个稳态节点一致，另有 ${dyn} 项由系统 Perf HAL 动态接管）`
            : `Fully applied (${mt}/${av} steady-state nodes match; ${dyn} managed dynamically by Perf HAL)`;
        } else {
          effEl.textContent = lang === 'zh'
            ? `已完整生效（${mt}/${av} 个节点与策略一致）`
            : `Fully applied (${mt}/${av} nodes match)`;
        }
      } else if (st === 'partial') {
        effEl.textContent = lang === 'zh'
          ? `部分生效（${mt}/${av} 一致，其余已由系统接管）`
          : `Partially active (${mt}/${av} match; rest owned by OS)`;
      } else if (st === 'overridden') {
        effEl.textContent = lang === 'zh'
          ? `未生效 / 已被系统覆盖（0/${av} 一致）`
          : `Overridden by system (0/${av} match)`;
      } else {
        effEl.textContent = lang === 'zh'
          ? '调频器非 WALT，模块未写入节点'
          : 'Non-WALT governor; no nodes modified';
      }
    }

    const govEl = document.getElementById('walt-gov-val');
    if (govEl) {
      govEl.textContent = `${w.gov_p0 || '--'} / ${w.gov_p6 || '--'}`;
    }

    const liveEl = document.getElementById('walt-live-box');
    if (liveEl) {
      const lv = w.live || {};
      const lines = [];
      if (w.gov_p0 === 'walt') {
        lines.push(`P0: PL=${lv.p0_pl || '-'} · HL=${lv.p0_hl || '-'}% · RTG=${fmtMhz(lv.p0_rtg)} · up/dn=${lv.p0_up || '-'}/${lv.p0_down || '-'}us`);
      }
      if (w.gov_p6 === 'walt') {
        lines.push(`P6: PL=${lv.p6_pl || '-'} · HL=${lv.p6_hl || '-'}%@${fmtMhz(lv.p6_hf)} · RTG=${fmtMhz(lv.p6_rtg)} · up/dn=${lv.p6_up || '-'}/${lv.p6_down || '-'}us`);
      }
      const misc = [];
      if (lv.cons_pl !== undefined && lv.cons_pl !== '') misc.push(`cons_pl=${lv.cons_pl}`);
      if (lv.input_ms !== undefined && lv.input_ms !== '') misc.push(`input=${lv.input_ms}ms`);
      if (lv.uclamp_min !== undefined && lv.uclamp_min !== '') misc.push(`top-app=${lv.uclamp_min}%/ls=${lv.uclamp_ls || '-'}`);
      if (lv.disp_ls !== undefined && lv.disp_ls !== '') misc.push(`display_ls=${lv.disp_ls}`);
      if (misc.length) lines.push(misc.join(' · '));
      liveEl.textContent = lines.length ? lines.join('\n') : (lang === 'zh' ? '当前无可读 WALT 节点' : 'No readable WALT nodes');
    }

    const applyBtn = document.getElementById('btn-walt-apply');
    if (applyBtn) {
      applyBtn.disabled = !scriptActiveGlobal;
      if (waltSelectedMode === waltConfiguredMode && (w.effective_state === 'partial' || w.effective_state === 'overridden')) {
        applyBtn.textContent = t('walt_reapply');
      } else {
        applyBtn.textContent = t('walt_apply');
      }
    }
  }

  function resolveMcBootState(mc) {
    const raw = (mc && mc.boot_state) || '';
    if (['unsupported', 'unreadable', 'pending', 'disabled', 'matched', 'mismatch'].includes(raw)) return raw;
    if (!mc || Number(mc.boot_compressor_supported) !== 1) return 'unsupported';
    const bc = (mc.boot_compressor || '').toLowerCase();
    const next = (mc.next_compressor === 'zstd') ? 'zstd' : 'lz4';
    if (bc === 'pending') return 'pending';
    if (bc === 'disabled') return 'disabled';
    if (bc === 'lz4' || bc === 'zstd') return bc === next ? 'matched' : 'mismatch';
    return 'unreadable';
  }

  function mcAlgoDisplay(raw, bootComp, bootState) {
    const st = bootState || '';
    const bc = (bootComp || '').toLowerCase();
    const a = (raw || '').toLowerCase();
    if (st === 'pending' || bc === 'pending') {
      return lang === 'zh' ? '启动中 (pending)' : 'Starting (pending)';
    }
    if (st === 'disabled' || bc === 'disabled') {
      return lang === 'zh' ? '未启用 (disabled)' : 'Disabled';
    }
    if (st === 'unreadable') {
      return lang === 'zh' ? '不可读' : 'Unreadable';
    }
    if (bc === 'lz4' || bc === 'zstd') return bc.toUpperCase();
    if (a === 'lz4' || a === 'zstd') return a.toUpperCase();
    if (!a || a === 'none') return t('inactive');
    return raw.toUpperCase();
  }

  function isActualMemcompLz4(algo, bootComp, bootState) {
    const st = bootState || '';
    const bc = (bootComp || '').toLowerCase();
    if (st === 'pending' || st === 'disabled' || st === 'unreadable') return false;
    if (bc === 'pending' || bc === 'disabled') return false;
    if (bc === 'lz4' || bc === 'zstd') return bc === 'lz4';
    return (algo || '').toLowerCase() === 'lz4';
  }

  function applyMemcompLz4Protection(algo, bootComp, bootState) {
    const isLz4 = isActualMemcompLz4(algo, bootComp, bootState);
    const note = document.getElementById('mc-note');
    if (note) note.hidden = isLz4;
    const rc = document.getElementById('tun-rc');
    const dd = document.getElementById('tun-dd');
    if (rc) rc.disabled = !isLz4;
    if (dd) dd.disabled = !isLz4;
  }

  function renderMemcompState(mc, syncSelection = true) {
    if (!mc) return;
    mcLastData = mc;
    mcActualAlgo = mc.algo || 'none';
    mcBootSupported = Number(mc.boot_compressor_supported) === 1;
    mcSavedAlgo = (mc.next_compressor === 'zstd') ? 'zstd' : 'lz4';
    if (syncSelection) mcSelectedAlgo = mcSavedAlgo;
    const bootComp = mc.boot_compressor || '';
    const bootState = resolveMcBootState(mc);
    const canSelect = mcBootSupported && bootState !== 'unsupported' && bootState !== 'unreadable';

    applyMemcompLz4Protection(mcActualAlgo, bootComp, bootState);

    const curText = mcAlgoDisplay(mcActualAlgo, bootComp, bootState);
    let nextText = '';
    if (bootState === 'unsupported') {
      nextText = lang === 'zh' ? '当前内核不支持切换' : 'Unsupported on current kernel';
    } else if (bootState === 'unreadable') {
      nextText = lang === 'zh' ? `${mcSavedAlgo.toUpperCase()}（当前状态不可读）` : `${mcSavedAlgo.toUpperCase()} (State unreadable)`;
    } else if (bootState === 'pending') {
      nextText = lang === 'zh' ? `${mcSavedAlgo.toUpperCase()}（本次启动初始化中）` : `${mcSavedAlgo.toUpperCase()} (Boot initializing)`;
    } else if (bootState === 'disabled') {
      nextText = lang === 'zh' ? `${mcSavedAlgo.toUpperCase()}（当前未启用）` : `${mcSavedAlgo.toUpperCase()} (Currently disabled)`;
    } else if (bootState === 'matched') {
      nextText = lang === 'zh' ? `${mcSavedAlgo.toUpperCase()}（与当前已启用算法一致）` : `${mcSavedAlgo.toUpperCase()} (Matches active)`;
    } else {
      nextText = lang === 'zh' ? `${mcSavedAlgo.toUpperCase()}（与当前不同，重启后按此提交）` : `${mcSavedAlgo.toUpperCase()} (Differs; submits on reboot)`;
    }

    const ovCur = document.getElementById('ov-mc-cur');
    if (ovCur) ovCur.textContent = curText;
    const ovNext = document.getElementById('ov-mc-next');
    if (ovNext) ovNext.textContent = nextText;

    const tunCur = document.getElementById('mc-cur-algo');
    if (tunCur) tunCur.textContent = curText;
    const tunNext = document.getElementById('mc-next-algo');
    if (tunNext) {
      if (canSelect && mcSelectedAlgo !== mcSavedAlgo) {
        tunNext.textContent = `${mcSavedAlgo.toUpperCase()} → ${t('walt_pending')}: ${mcSelectedAlgo.toUpperCase()}`;
      } else {
        tunNext.textContent = nextText;
      }
    }

    const bootPill = document.getElementById('mc-boot-pill');
    if (bootPill) {
      if (bootState === 'unsupported') {
        bootPill.textContent = lang === 'zh' ? '仅显示' : 'Read-only';
        bootPill.className = 'pill muted';
      } else if (bootState === 'unreadable') {
        bootPill.textContent = lang === 'zh' ? '状态不可读' : 'Unreadable';
        bootPill.className = 'pill err';
      } else if (bootState === 'pending') {
        bootPill.textContent = lang === 'zh' ? '启动中' : 'Starting';
        bootPill.className = 'pill warn';
      } else if (bootState === 'disabled') {
        bootPill.textContent = lang === 'zh' ? '未启用' : 'Disabled';
        bootPill.className = 'pill muted';
      } else if (bootState === 'mismatch') {
        bootPill.textContent = lang === 'zh' ? '与当前不同' : 'Differs';
        bootPill.className = 'pill warn';
      } else {
        bootPill.textContent = curText;
        bootPill.className = 'pill ok';
      }
    }

    document.querySelectorAll('#mc-algo-grid .mode-opt').forEach((btn) => {
      const a = btn.getAttribute('data-mc-algo');
      const sel = canSelect && a === mcSelectedAlgo;
      btn.classList.toggle('selected', sel);
      btn.setAttribute('aria-checked', sel ? 'true' : 'false');
      btn.disabled = !canSelect || !scriptActiveGlobal;
    });

    const unsupNote = document.getElementById('mc-unsupported-note');
    if (unsupNote) unsupNote.hidden = bootState !== 'unsupported';

    const stateNote = document.getElementById('mc-state-note');
    if (stateNote) {
      if (bootState === 'pending') {
        stateNote.textContent = lang === 'zh'
          ? '内核 memcomp 当前处于启动初始化阶段 (pending)，请稍后刷新查看实际启用算法，无需急于再次重启。'
          : 'Kernel memcomp is still initializing on this boot (pending). Refresh shortly to check the active algorithm before rebooting again.';
        stateNote.hidden = false;
      } else if (bootState === 'disabled') {
        stateNote.textContent = lang === 'zh'
          ? '当前内核 memcomp 未启用 (disabled)，若由显式启动参数或回退策略导致，保存下次启动配置并不保证重启后必然启用或生效。'
          : 'Kernel memcomp is currently disabled. If caused by explicit boot parameters or fallback, saving a next-boot choice does not guarantee activation after reboot.';
        stateNote.hidden = false;
      } else if (bootState === 'unreadable') {
        stateNote.textContent = lang === 'zh'
          ? 'boot_compressor 节点存在但当前不可读或返回异常值，无法确认当前已启用算法。'
          : 'The boot_compressor node exists but is unreadable or returned an unexpected value; active algorithm cannot be confirmed.';
        stateNote.hidden = false;
      } else {
        stateNote.hidden = true;
      }
    }

    const rebNote = document.getElementById('mc-reboot-note');
    if (rebNote) rebNote.hidden = bootState !== 'mismatch';

    const saveBtn = document.getElementById('btn-mc-algo-save');
    if (saveBtn) saveBtn.disabled = !canSelect || !scriptActiveGlobal;
  }

  async function loadOverview(opts = {}) {
    const full = !!opts.full;
    const force = !!opts.force;
    if (!force && !isPageVisible()) return;
    if (overviewInFlight) {
      if (full) overviewPendingFull = true;
      return;
    }
    overviewInFlight = true;
    try {
      const d = await ctlJson(full ? 'overview' : 'overview quick');
      if (!d.ok) return;
      const sampleTs = Number(d.sample_ts) || Math.floor(Date.now() / 1000);
      if (full || Number(d.detail_included) === 1) initialOverviewFullDone = true;
      document.getElementById('ov-kver').textContent = (d.kver || '--').replace(/-ab\d+-4k$/, '');
      document.getElementById('ov-uptime').textContent = fmtUptime(d.uptime_s || 0);
      const warning = document.getElementById('ko-warning');
      scriptActiveGlobal = !!d.script_active;
      const paused = d.ko_release_match === 0 || !d.script_active;
      const cvConflict = d.services.cvchg_conflict;
      const uvConflict = d.services.uvctl_conflict;
      const conflicts = [...new Set([cvConflict, uvConflict].filter(Boolean))].join(', ');
      warning.hidden = !paused && !conflicts;
      if (!d.script_active) {
        warning.textContent = lang === 'zh' ? '模块已暂停，仅支持 PJZ110 的 7.3 内核。' : 'Module paused. Requires PJZ110 and Linux 7.3.';
      } else if (paused) {
        warning.textContent = lang === 'zh'
          ? `脚本调优已生效。当前内核与 ${d.expected_release} 不匹配，依赖 .ko 的快充和解容控制已暂停。`
          : `Script tuning is active. Charging and unlock controls that require .ko drivers are paused until you boot ${d.expected_release}.`;
      } else if (conflicts) {
        warning.textContent = lang === 'zh'
          ? `检测到 ${conflicts}，对应服务已暂停。请停用冲突模块后重启。`
          : `Affected services paused. Disable ${conflicts} and reboot.`;
      }
      for (const id of ['btn-cv-save', 'btn-cv-reset', 'btn-cv-restart']) {
        document.getElementById(id).disabled = paused || !!cvConflict;
      }
      document.getElementById('btn-uv-save').disabled = paused || !!uvConflict;
      for (const id of ['btn-walt-apply', 'btn-tun-save', 'btn-tun-reset']) {
        const el = document.getElementById(id);
        if (el) el.disabled = !d.script_active;
      }
      document.getElementById('ov-kstatus').textContent = t(d.script_active ? 'running' : 'paused');
      document.getElementById('ov-disp').textContent = d.display_ok ? t('active') : t('inactive');
      const waltOvEl = document.getElementById('ov-walt');
      if (waltOvEl) waltOvEl.textContent = waltOverviewText(d.walt);
      const ptEl = document.getElementById('ov-ptshare');
      if (ptEl) {
        const pt = d.ptshare || {};
        if (!pt.ok) ptEl.textContent = t('inactive');
        else if (pt.auto) ptEl.textContent = `${t('active')} · ${pt.vmas || 0} VMA`;
        else ptEl.textContent = t('inactive');
      }
      const sleepOvEl = document.getElementById('ov-sleep');
      if (d.deep_sleep) {
        sleepLastTs = sampleTs;
        renderSleepState(d.deep_sleep, sleepLastTs);
        if (sleepOvEl) sleepOvEl.textContent = sleepOverviewText(d.deep_sleep, sleepLastTs);
      } else if (sleepOvEl && sleepLastData) {
        sleepOvEl.textContent = sleepOverviewText(sleepLastData, sleepLastTs);
      }

      const cvTxt = cvConflict ? 'cvchg ' + t('paused') : d.services.cvchg_running ? (lang === 'zh' ? '快充就绪' : 'Charge OK') : (lang === 'zh' ? '快充未启' : 'Charge Off');
      const uvTxt = uvConflict ? 'uvctl ' + t('paused') : lang === 'zh' ? (d.services.uvctl_ko ? '深度解容' : '解容就绪') : (d.services.uvctl_ko ? 'Unlock(Deep)' : 'Unlock OK');
      document.getElementById('ov-mods').textContent = paused ? t('paused') : `${cvTxt} · ${uvTxt}`;

      const ovMcState = resolveMcBootState(d.memcomp);
      document.getElementById('ov-mc-algo').textContent = d.memcomp.ok ? mcAlgoDisplay(d.memcomp.algo, d.memcomp.boot_compressor, ovMcState) : t('inactive');
      document.getElementById('ov-mc-orig').textContent = fmtBytes(d.memcomp.orig_bytes);
      document.getElementById('ov-mc-comp').textContent = fmtBytes(d.memcomp.comp_bytes);
      document.getElementById('ov-mc-ratio').textContent =
        d.memcomp.comp_bytes > 0 ? (d.memcomp.orig_bytes / d.memcomp.comp_bytes).toFixed(2) + '×' : '--';
      renderMemcompState(d.memcomp, false);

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
      document.getElementById('ov-btemp').textContent = fmtTempDeci(b.batt_temp_deci, -200, 1000);
      document.getElementById('ov-btb').textContent = fmtTempDeci(b.btb_temp_deci, -100, 1100);
      renderShellTempUI(b, sampleTs);

      document.getElementById('ov-soh-pill').textContent = b.soh > 0 ? `${lang === 'zh' ? '寿命 ' : 'SOH '}${b.soh}%` : '--';
      document.getElementById('ov-qmax').textContent = b.qmax > 0 ? `${b.qmax} mAh` : '--';
      document.getElementById('ov-fcc').textContent = b.fcc > 0 ? `${b.fcc} mAh` : '--';
      document.getElementById('ov-rm').textContent = b.rm > 0 ? `${b.rm} mAh` : '--';
      document.getElementById('ov-cc').textContent = lang === 'zh' ? `${b.cc} 次` : `${b.cc}`;
      document.getElementById('ov-rsoc').textContent = b.real_soc_str ? `${b.real_soc_str}%` : `${b.chip_soc}%`;
      document.getElementById('ov-hot').textContent = fmtTempDeci(b.hotspot_temp_deci, 10, 1250);
      document.getElementById('ov-btype').textContent = b.type || '--';
      document.getElementById('ov-manu').textContent = b.manu_date || '--';
      document.getElementById('ov-shutv').textContent = b.shutdown_mv > 0 ? `${b.shutdown_mv} mV` : '--';
    } catch (e) {
      toast(e.message);
    } finally {
      overviewInFlight = false;
      if (overviewPendingFull) {
        overviewPendingFull = false;
        loadOverview({ full: true, force: true });
      }
    }
  }

  const CV_UFCS_MAX = 13700;
  const CV_PPS_MAX = 6000;

  function normalizeCvCap(raw, max) {
    const n = Number(raw);
    if (!Number.isFinite(n) || n <= 0 || n >= max) return max;
    return Math.max(500, Math.round(n));
  }

  function updateWattHint(numId, rangeId, hintId, allowZeroStock, volts = 8.5, unlimitedMax = 0) {
    const numEl = document.getElementById(numId);
    const rangeEl = document.getElementById(rangeId);
    const hintEl = document.getElementById(hintId);
    if (!numEl || !hintEl) return;
    const ma = Number(numEl.value) || 0;
    if (rangeEl) rangeEl.value = Math.min(Number(rangeEl.max), Math.max(Number(rangeEl.min), ma));
    if (unlimitedMax > 0 && (ma <= 0 || ma >= unlimitedMax)) {
      const maxW = Math.round((unlimitedMax * volts) / 1000);
      hintEl.textContent = lang === 'zh' ? `${t('watt_unlimited')} ${maxW} W）` : `${t('watt_unlimited')}${maxW} W)`;
    } else if (allowZeroStock && ma <= 0) {
      hintEl.textContent = t('watt_stock');
    } else {
      const w = Math.round((ma * volts) / 1000);
      hintEl.textContent = `${t('watt_est')} ${w} W`;
    }
  }

  function bindCurrentSlider(numId, rangeId, hintId, allowZeroStock, volts = 8.5, unlimitedMax = 0) {
    const numEl = document.getElementById(numId);
    const rangeEl = document.getElementById(rangeId);
    if (!numEl || !rangeEl) return;
    rangeEl.addEventListener('input', () => {
      numEl.value = rangeEl.value;
      updateWattHint(numId, rangeId, hintId, allowZeroStock, volts, unlimitedMax);
    });
    numEl.addEventListener('input', () => {
      updateWattHint(numId, rangeId, hintId, allowZeroStock, volts, unlimitedMax);
    });
    updateWattHint(numId, rangeId, hintId, allowZeroStock, volts, unlimitedMax);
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

  bindCurrentSlider('cv-cap-max', 'cv-cap-max-range', 'cv-cap-max-watt', true, 11, CV_UFCS_MAX);
  bindCurrentSlider('cv-pps-max', 'cv-pps-max-range', 'cv-pps-max-watt', true, 11, CV_PPS_MAX);
  bindCurrentSlider('sv-max-ma', 'sv-max-ma-range', 'sv-max-ma-watt', true, 8.5, 0);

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
    if (chargeChartInFlight) return;
    chargeChartInFlight = true;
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
        defs.innerHTML = `<linearGradient id="bushiAreaGrad" x1="0" y1="0" x2="0" y2="1">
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
          area.setAttribute('fill', 'url(#bushiAreaGrad)');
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
            const btTxt = fmtTempDeci(bt, -200, 1000);
            document.getElementById('chart-tip-t').textContent = `${fmtHM(ts)} · ${soc}% · ${btTxt}`;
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
    } catch (_) {} finally {
      chargeChartInFlight = false;
    }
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
        if (cv.CFG_UFCS_CAP_MAX) {
          const cap = Number(cv.CFG_UFCS_CAP_MAX);
          document.getElementById('cv-cap-max').value = cap >= CV_UFCS_MAX ? 0 : cap;
          updateWattHint('cv-cap-max', 'cv-cap-max-range', 'cv-cap-max-watt', true, 11, CV_UFCS_MAX);
        }
        if (cv.CFG_PPS_CAP_MAX) {
          const cap = Number(cv.CFG_PPS_CAP_MAX);
          document.getElementById('cv-pps-max').value = cap >= CV_PPS_MAX ? 0 : cap;
          updateWattHint('cv-pps-max', 'cv-pps-max-range', 'cv-pps-max-watt', true, 11, CV_PPS_MAX);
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
      const batt = u.battery || {};
      const effMv = Number(batt.effective_shutdown_mv) > 0 ? batt.effective_shutdown_mv
        : Number(u.active_mv) > 0 ? u.active_mv
        : (cfg.enabled && Number(cfg.target_mv) > 0) ? cfg.target_mv : null;
      document.getElementById('uv-cur-mv').textContent = effMv ? `${effMv} mV` : '--';
      const modeMap = { shutdown_only: 'a1', ddrc_zero: 'a2', deep_calib: 'b', a1: 'a1', a2: 'a2', b: 'b' };
      setUvModeUI(modeMap[(cfg.mode || 'a1').toLowerCase()] || 'a1');
      if (cfg.target_mv) document.getElementById('uv-target-mv').value = cfg.target_mv;
      document.getElementById('uv-no-ps').checked = !!cfg.no_super_ps;
      document.getElementById('uv-real-soc').checked = !!cfg.real_soc;
    } catch (_) {}
  }

  let navDepth = 0;
  function pushNavState(tag) {
    try {
      history.pushState({ bushiNav: tag }, '');
      navDepth++;
    } catch (_) {}
  }

  const tunRecDefaults = { ks: 120, ds: 45, mp: 75 };

  function parseNumInput(id, fallback) {
    const raw = String(document.getElementById(id).value ?? '').trim();
    if (raw === '') return fallback;
    const n = Number(raw);
    return Number.isFinite(n) ? n : fallback;
  }

  async function loadTuning() {
    loadLogs();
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
      const d = await ctlJson('tuning_get');
      if (!d.ok) return;
      if (Number.isFinite(d.rec_ks)) tunRecDefaults.ks = d.rec_ks;
      if (Number.isFinite(d.rec_ds)) tunRecDefaults.ds = d.rec_ds;
      if (Number.isFinite(d.rec_mp)) tunRecDefaults.mp = d.rec_mp;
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
      if (d.walt) {
        renderWaltState(d.walt, true);
      } else {
        renderWaltState({
          configured: d.walt_mode || (Number(d.walt_opt) === 0 ? 'system' : 'balanced'),
          effective_state: Number(d.walt_opt) === 0 ? 'system' : 'unsupported',
          gov_p0: '', gov_p6: '', available: 0, matched: 0, live: {}
        }, true);
      }
      renderMemcompState({
        algo: d.mc_algo || 'none',
        boot_compressor: d.mc_boot_compressor || '',
        boot_compressor_supported: d.mc_boot_supported || 0,
        boot_state: d.mc_boot_state || '',
        next_compressor: d.mc_next_compressor || 'lz4',
        reboot_pending: d.mc_reboot_pending || 0
      }, true);
      document.getElementById('tun-sync').checked = d.deep_sleep_sync === 1;
      if (d.deep_sleep) {
        const ts = Number(d.sample_ts) || Math.floor(Date.now() / 1000);
        renderSleepState(d.deep_sleep, ts);
        const sleepOvEl = document.getElementById('ov-sleep');
        if (sleepOvEl) sleepOvEl.textContent = sleepOverviewText(d.deep_sleep, ts);
      }
      document.getElementById('tun-art').checked = d.art_isa_opt === 1;
      const tp = document.getElementById('tun-ptshare');
      if (tp) {
        tp.checked = d.ptshare_auto === undefined ? true : Number(d.ptshare_auto) === 1;
        tp.disabled = d.has_ptshare === 0;
      }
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
    if (tab === 'overview') loadOverview({ full: !initialOverviewFullDone });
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
    const sessSheet = document.getElementById('sess-sheet');
    if (sessSheet && sessSheet.classList.contains('open')) {
      closeSessSheet();
      return;
    }
    const uvSheet = document.getElementById('mode-sheet');
    if (uvSheet && uvSheet.classList.contains('open')) {
      closeModeSheet();
      return;
    }
    const curBtn = document.querySelector('.tab-btn.active');
    if (curBtn && curBtn.getAttribute('data-tab') !== 'overview') {
      switchTab('overview', false);
    }
  });

  document.getElementById('btn-theme').addEventListener('click', () => {
    theme = theme === 'auto' ? 'dark' : (theme === 'dark' ? 'light' : 'auto');
    localStorage.setItem('bushi_theme', theme);
    applyTheme();
    const names = lang === 'zh'
      ? { auto: '跟随系统深浅色', dark: '深色模式', light: '浅色模式' }
      : { auto: 'Follow System Theme', dark: 'Dark Mode', light: 'Light Mode' };
    toast(names[theme]);
  });

  document.getElementById('btn-lang').addEventListener('click', () => {
    lang = lang === 'zh' ? 'en' : 'zh';
    applyI18n();
    if (waltLastData) renderWaltState(waltLastData, false);
    if (mcLastData) renderMemcompState(mcLastData, false);
    if (sleepLastData) {
      renderSleepState(sleepLastData, sleepLastTs);
      const sleepOvEl = document.getElementById('ov-sleep');
      if (sleepOvEl) sleepOvEl.textContent = sleepOverviewText(sleepLastData, sleepLastTs);
    }
    if (cachedShellHal) {
      renderShellTempUI({ shell_temp_src: 'skipped_hal', shell_temp_deci: null }, cachedShellHal.ts);
    }
    loadOverview({ full: false, force: true });
  });

  document.getElementById('btn-refresh').addEventListener('click', () => {
    const btn = document.getElementById('btn-refresh');
    btn.classList.remove('spinning');
    void btn.offsetWidth;
    btn.classList.add('spinning');
    loadOverview({ full: true, force: true });
    const curBtn = document.querySelector('.tab-btn.active');
    const curTab = curBtn ? curBtn.getAttribute('data-tab') : 'overview';
    if (curTab === 'charging') loadCharging();
    if (curTab === 'uvctl') loadUvctl();
    if (curTab === 'tuning') loadTuning();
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
    } catch (err) { e.target.checked = !e.target.checked; toast(err.message); }
  });

  document.getElementById('uv-master').addEventListener('change', async (e) => {
    try {
      if (e.target.checked) {
        const mode = document.getElementById('uv-mode').value;
        const mv = mode === 'a2' ? '-' : Number(document.getElementById('uv-target-mv').value) || '-';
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
    } catch (err) { e.target.checked = !e.target.checked; toast(err.message); }
  });

  document.getElementById('btn-cv-save').addEventListener('click', async () => {
    try {
      const ladder = document.getElementById('cv-ladder-hook').checked ? 1 : 0;
      const thermal = Math.min(495, Math.max(300, Math.round(Number(document.getElementById('cv-thermal').value) || 450)));
      const ufcsCap = normalizeCvCap(document.getElementById('cv-cap-max').value, CV_UFCS_MAX);
      const ppsCap = normalizeCvCap(document.getElementById('cv-pps-max').value, CV_PPS_MAX);
      const setpoint = Math.min(4565, Math.max(4300, Math.round(Number(document.getElementById('cv-setpoint').value) || 4560)));
      const fvTarget = Math.max(4560, setpoint);
      const ppsSetpoint = ladder ? 4550 : 4475;
      const args = [
        `UFCS_ENABLE=${document.getElementById('cv-ufcs').checked ? 1 : 0}`,
        `PPS_ENABLE=${document.getElementById('cv-pps').checked ? 1 : 0}`,
        `SHELL_TEMP_INJECT=${document.getElementById('cv-shell-inj').checked ? 1 : 0}`,
        `BYPASS_FORCE_BUCK=${document.getElementById('cv-force-buck').checked ? 1 : 0}`,
        `FULL_HOOK_ENABLE=${document.getElementById('cv-full-hook').checked ? 1 : 0}`,
        `LADDER_HOOK_ENABLE=${ladder}`,
        `THERMAL_TARGET=${thermal}`,
        `UFCS_CAP_MAX=${ufcsCap}`,
        `PPS_CAP_MAX=${ppsCap}`,
        `SETPOINT=${setpoint}`,
        `FV_TARGET=${fvTarget}`,
        `PPS_SETPOINT=${ppsSetpoint}`
      ].join(' ');
      const res = await ctlKv(`cvchg set_conf ${args}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(kvError(res, 'Failed'));
      toast(t('saved'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-cv-reset').addEventListener('click', async () => {
    try {
      const defaults = `UFCS_ENABLE=1 PPS_ENABLE=1 SHELL_TEMP_INJECT=1 BYPASS_FORCE_BUCK=0 FULL_HOOK_ENABLE=1 LADDER_HOOK_ENABLE=1 THERMAL_TARGET=450 UFCS_CAP_MAX=${CV_UFCS_MAX} PPS_CAP_MAX=${CV_PPS_MAX} SETPOINT=4560 FV_TARGET=4560 PPS_SETPOINT=4550`;
      await ctlJson('cvchg_toggle 1');
      const res = await ctlKv(`cvchg set_conf ${defaults}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(kvError(res, 'Failed'));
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
      const mv = mode === 'a2' ? '-' : Number(document.getElementById('uv-target-mv').value) || '-';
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

  document.querySelectorAll('#walt-mode-grid .mode-opt').forEach((btn) => {
    btn.addEventListener('click', () => {
      const m = btn.getAttribute('data-walt-mode');
      if (!['system', 'powersave', 'balanced', 'performance'].includes(m)) return;
      waltSelectedMode = m;
      if (waltLastData) {
        renderWaltState(waltLastData, false);
      } else {
        document.querySelectorAll('#walt-mode-grid .mode-opt').forEach((b) => {
          const sel = b.getAttribute('data-walt-mode') === waltSelectedMode;
          b.classList.toggle('selected', sel);
          b.setAttribute('aria-checked', sel ? 'true' : 'false');
        });
      }
    });
  });

  document.getElementById('btn-walt-apply').addEventListener('click', async () => {
    try {
      const res = await ctlJson(`walt_set ${waltSelectedMode}`);
      if (res && res.walt) renderWaltState(res.walt, true);
      toast(waltSelectedMode === 'system' ? t('walt_sys_done') : t('walt_saved'));
      loadOverview();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-walt-refresh').addEventListener('click', async () => {
    try {
      const res = await ctlJson('walt_get');
      if (res && res.walt) renderWaltState(res.walt, true);
      toast(lang === 'zh' ? '调度状态已刷新' : 'Scheduler state refreshed');
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-sleep-refresh').addEventListener('click', async () => {
    if (sleepInFlight) return;
    sleepInFlight = true;
    try {
      const res = await ctlJson('sleep_get');
      if (res && res.deep_sleep) {
        const ts = Number(res.sample_ts) || Math.floor(Date.now() / 1000);
        renderSleepState(res.deep_sleep, ts);
        const sleepOvEl = document.getElementById('ov-sleep');
        if (sleepOvEl) sleepOvEl.textContent = sleepOverviewText(res.deep_sleep, ts);
      }
      toast(lang === 'zh' ? '休眠状态已刷新' : 'Sleep status refreshed');
    } catch (e) { toast(e.message); } finally {
      sleepInFlight = false;
    }
  });

  document.querySelectorAll('#mc-algo-grid .mode-opt').forEach((btn) => {
    btn.addEventListener('click', () => {
      if (!mcBootSupported) return;
      const a = btn.getAttribute('data-mc-algo');
      if (a !== 'lz4' && a !== 'zstd') return;
      mcSelectedAlgo = a;
      if (mcLastData) renderMemcompState(mcLastData, false);
    });
  });

  document.getElementById('btn-mc-algo-save').addEventListener('click', async () => {
    const curState = resolveMcBootState(mcLastData);
    if (!mcBootSupported || curState === 'unsupported' || curState === 'unreadable') {
      toast(curState === 'unreadable'
        ? (lang === 'zh' ? 'boot_compressor 节点不可读，无法保存' : 'boot_compressor is unreadable')
        : t('mc_unsupported_note'));
      return;
    }
    try {
      const res = await ctlJson(`memcomp_set ${mcSelectedAlgo}`);
      if (res && res.ok) {
        renderMemcompState(res, true);
        const st = resolveMcBootState(res);
        if (st === 'matched') toast(t('mc_algo_saved_same'));
        else if (st === 'mismatch') toast(t('mc_algo_saved_reboot'));
        else if (st === 'pending') toast(t('mc_algo_saved_pending'));
        else if (st === 'disabled') toast(t('mc_algo_saved_disabled'));
        else toast(t('mc_algo_saved_unreadable'));
        loadOverview();
      }
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-tun-save').addEventListener('click', async () => {
    try {
      const pairs = [
        `kswapd_swappiness=${parseNumInput('tun-ks', tunRecDefaults.ks)}`,
        `direct_swappiness=${parseNumInput('tun-ds', tunRecDefaults.ds)}`,
        `max_comp_pct=${parseNumInput('tun-mp', tunRecDefaults.mp)}`,
        `watermark_scale_factor=${parseNumInput('tun-wm', 50)}`,
        `vfs_cache_pressure=${parseNumInput('tun-vfs', 60)}`,
        `dirty_ratio=${parseNumInput('tun-dr', 20)}`,
        `dirty_background_ratio=${parseNumInput('tun-dbr', 5)}`,
        `compaction_proactiveness=${parseNumInput('tun-cp', 0)}`,
        `deep_sleep_sync=${document.getElementById('tun-sync').checked ? 1 : 0}`,
        `art_isa_opt=${document.getElementById('tun-art').checked ? 1 : 0}`,
        `ptshare_auto=${document.getElementById('tun-ptshare').checked ? 1 : 0}`
      ];
      // Only allow updating recomp/dedup when the kernel is actually running LZ4 direct mode.
      if (isActualMemcompLz4(mcActualAlgo, mcLastData && mcLastData.boot_compressor, resolveMcBootState(mcLastData))) {
        pairs.push(`recomp=${document.getElementById('tun-rc').checked ? 1 : 0}`);
        pairs.push(`dedup=${document.getElementById('tun-dd').checked ? 1 : 0}`);
      }
      await ctlJson(`tuning_set ${pairs.join(' ')}`);
      toast(t('saved'));
      loadTuning();
      loadOverview();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('btn-tun-reset').addEventListener('click', async () => {
    try {
      await ctlJson('tuning_reset');
      toast(t('restored'));
      loadTuning();
      loadOverview();
    } catch (e) { toast(e.message); }
  });

  applyTheme();
  applyI18n();
  if (isPageVisible()) {
    loadOverview({ full: true });
  }
  document.addEventListener('visibilitychange', () => {
    if (!isPageVisible()) return;
    if (document.getElementById('tab-overview').classList.contains('active')) {
      loadOverview({ full: !initialOverviewFullDone });
    } else if (document.getElementById('tab-charging').classList.contains('active') && currentSessId === 'live') {
      loadChargeChart('live');
    }
  });
  setInterval(() => {
    if (!isPageVisible()) return;
    if (document.getElementById('tab-overview').classList.contains('active')) {
      loadOverview({ full: !initialOverviewFullDone });
    } else if (document.getElementById('tab-charging').classList.contains('active') && currentSessId === 'live') {
      loadChargeChart('live');
    }
  }, 5000);
})();
