(() => {
  const CTL = '/data/adb/modules/k618_kernel_tuning/bin/k618_ctl.sh';

  // Keep system status bar visible with transparent edge-to-edge insets (matches KernelSU / NoMount WebUI)
  try {
    if (window.ksu && typeof window.ksu.enableInsets === 'function') {
      window.ksu.enableInsets(true);
    }
  } catch (_) {}
  function detectNavigatorLang() {
    const list = (Array.isArray(navigator.languages) && navigator.languages.length)
      ? navigator.languages
      : [navigator.language || ''];
    for (const item of list) {
      if (typeof item === 'string' && item) {
        return item.toLowerCase().startsWith('zh') ? 'zh' : 'en';
      }
    }
    return 'en';
  }
  const storedLang = localStorage.getItem('k618_lang');
  let langManual = storedLang === 'zh' || storedLang === 'en';
  let lang = langManual ? storedLang : detectNavigatorLang();
  let localeSynced = false;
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
    meta.content = isDark ? '#000000' : '#f4f5f7';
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
      app_title: '6.18/7.3 内核控制台',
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
      m_b_d: '按需加载 6.18/7.3 解容驱动进行深度解锁，恢复原厂时自动卸载还原。',
      memcomp_card: 'memcomp 状态',
      memcomp_desc: '把后台不常用的内存实时压缩存放，减少杀后台并省电。',
      mc_orig: '压缩前',
      mc_comp: '压缩后',
      mc_ratio: '压缩比',
      sys_status: '内核运行状态',
      kernel_ver: '内核版本',
      uptime: '开机时长',
      hmbird: '风驰调度',
      chg_mods: '快充与解容组件',
      credits: '鸣谢：palazik · walunt236 · UserCrazyLove · firelzrd · nakixii · aapplle',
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
      cv_pps_55w: '免刷 DTBO 解锁 55W PPS',
      cv_pps_55w_d: '运行期解锁 55W PPS 档位（保留过流保护，3A 线自动守 33W；需加载内核模块）。',
      cv_hs_proto: '握手协议',
      cv_hs_adapter: '适配器',
      cv_hs_power: '协商功率',
      cv_hs_cable: '线材 / 档位',
      cv_night_title: '夜间定时控温',
      cv_night_enable: '启用夜间定时控温',
      cv_night_enable_d: '夜间自动切换到夜间目标温度，其他安全保护不变（支持跨零点，起止时间不能相同）。',
      cv_night_start: '夜间开始时间',
      cv_night_start_d: '本地时间，24 小时制（如 23:00）。',
      cv_night_end: '夜间结束时间',
      cv_night_end_d: '本地时间，24 小时制（如 07:00，须不同于开始时间）。',
      cv_night_target: '夜间控温目标 (0.1°C)',
      cv_night_target_d: '夜间充电时维持的温度目标（如 380 = 38.0°C，范围 300~495）。',
      cv_night_state_on: '夜间生效中',
      cv_night_state_day: '已启用 · 日间',
      cv_night_state_off: '已关闭',
      cv_pps55w_unsupported: '当前机型不支持 55W PPS 解锁',
      cv_pps55w_no_hook: '内核模块未加载，暂不可用',
      cv_pps55w_canary: '保护触发，已回退 33W',
      cv_pps55w_incompat: '内核暂不兼容',
      cv_pps55w_active: '已生效 {a}',
      cv_pps55w_ht: '高温已还原',
      cv_pps55w_waiting: '等待 PPS 触发',
      cv_pps55w_ready: '已开启待命',
      cv_pps55w_off: '未启用',
      cv_hs_match: '原厂匹配',
      cv_hs_third: '非匹配/三方',
      cv_err_night_time: '夜间时间格式无效（需为 00:00–23:59）',
      cv_err_night_same: '夜间温控开始与结束时间不能相同',
      cv_err_night_target: '夜间目标温度需在 30.0 – 49.5°C 范围内',
      cv_err_invalid_value: '参数超出安全校验范围，请检查输入',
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
      sec_hb: '风驰调度（8E 专属）',
      hb_title: '游戏调度策略',
      hb_sub: '日常默认走系统 WALT 省电调度，进游戏自动启用风驰调度；也可在应用分档中为任意其他应用手动开启风驰。',
      hb_mode_lbl: '全局默认策略',
      hb_auto_t: '自动（推荐）',
      hb_auto_d: '日常 WALT 省电顺滑，进游戏自动启用风驰 II（不限频、不绑核）。',
      hb_eco_t: '限频省电（甜点频段）',
      hb_eco_d: 'CPU 2.76/3.07 GHz + GPU 900 MHz 控温省电，不绑核（非默认，按需开启）。',
      hb_daily_t: '日常流畅（省电 120Hz）',
      hb_heavy_t: '自动（推荐）',
      hb_bal_t: '自动（推荐）',
      hb_ext_t: '极致性能（4.32 GHz）',
      hb_ext_d: '解锁 4.32 GHz 满血加速（boost=1）与激进拉频，适合散热背夹场景。',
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
      tun_mc_sub: '按内存规格自动分档（12GB→85% · 16GB→75% · 24GB→60%），可按需手动微调。',
      t_ks: '后台内存压缩积极度 (0~200)',
      t_ks_d: '数值越高，系统越积极把不常用的后台内存压小腾出空间（自动推荐：12G→140 / 16G→120 / 24G→90）。',
      t_ds: '前台吃紧时压缩倾向 (0~200)',
      t_ds_d: '数值越低，前台打开大应用时越少等待压缩、跟手度更好（自动推荐：12G→50 / 16G→45 / 24G→35）。',
      t_mp: '允许压缩内存最大占比 (%)',
      t_mp_d: '限制逻辑压缩池占总内存的比例（自动推荐：12G→85% / 16G→75% / 24G→60%）。',
      sec_vm: '流畅度与读写缓冲',
      tun_vm: '系统内存与磁盘缓冲',
      t_wm: '预留空闲内存水位 (10~500)',
      t_wm_d: '数值越大越早提前腾出空闲内存，减少瞬时卡顿（自动推荐：12G→80 / 16G→100 / 24G→80）。',
      t_vfs: '文件缓存回收倾向 (10~200)',
      t_vfs_d: '数值越低越偏向保留常用文件目录缓存，应用二次冷启更快（默认 60）。',
      t_dr: '写入缓冲上限 (%)',
      t_dr_d: '允许暂存在内存中待写入存储的数据最大比例（默认 20）。',
      t_dbr: '后台开始落盘阈值 (%)',
      t_dbr_d: '待写入数据达到该比例时开始在后台平滑写入存储，减少集中卡顿（默认 5）。',
      t_cp: '后台主动内存整理强度 (0~100)',
      t_cp_d: '设为 0 可关闭后台频繁整理碎片，降低日常待机耗电与掉帧（默认 0）。',
      t_walt: '日常 WALT 调速优化',
      t_walt_d: '开启预测负载与毫秒级降频阻尼，提升日常滑动顺滑度并抑制锯齿变频耗电（默认开启）。',
      sec_wakeup: '唤醒抑制与后台聚合',
      wakeup_title: '后台唤醒抑制',
      wakeup_sub: '熄屏时抑制 qcom_lpm 自唤醒（亮屏全程保持原厂 0 保障 120Hz 丝滑），并按设定间隔聚合非关键后台进程唤醒（严格豁免前台、QQ/微信/IM、VPN、音频、蓝牙与闹钟）。',
      wakeup_pill_running: '运行中',
      wakeup_pill_paused: '已暂停',
      wakeup_pill_off: '已关闭',
      wakeup_lpm: 'LPM 预测抑制',
      wakeup_lpm_suppressed: '已抑制',
      wakeup_lpm_stock: '原厂',
      wakeup_na: '不可用',
      wakeup_agg: '已聚合线程 / 后台进程',
      wakeup_load: '当前负载与状态',
      wakeup_cores: '核',
      wakeup_screen_on: '亮屏',
      wakeup_screen_off: '熄屏',
      wakeup_game_on: '游戏',
      wakeup_game_off: '非游戏',
      wakeup_target: '目标',
      wakeup_enable: '启用唤醒抑制',
      wakeup_enable_d: '关闭后立即停止守护进程，并把 timerslack 与 qcom_lpm 预测恢复原厂。',
      wakeup_refresh: '刷新状态',
      wakeup_reset: '恢复默认',
      wakeup_enabled_toast: '已启用唤醒抑制',
      wakeup_disabled_toast: '已关闭唤醒抑制',
      wakeup_reset_toast: '已恢复唤醒抑制默认设置',
      wakeup_refreshed: '唤醒状态已刷新',
      wakeup_failed: '唤醒抑制操作失败',
      wk_lpm_enable: '熄屏启用 LPM 预测抑制',
      wk_lpm_enable_d: '仅熄屏深睡时置 1 抑制自唤醒，亮屏自动保持原厂 0；关闭后熄屏也不再写入。',
      wk_onms_lbl: '亮屏聚合间隔',
      wk_offms_lbl: '熄屏聚合间隔',
      wk_onms_sheet_title: '选择亮屏聚合间隔',
      wk_offms_sheet_title: '选择熄屏聚合间隔',
      wk_onms_10: '10ms',
      wk_onms_25: '25ms 推荐',
      wk_onms_50: '50ms',
      wk_onms_10_d: '更积极聚合唤醒，进一步省电（最小间隔）。',
      wk_onms_25_d: '默认平衡值，推荐日常使用。',
      wk_onms_50_d: '后台响应更顺滑，略微增加唤醒次数。',
      wk_offms_50: '50ms',
      wk_offms_100: '100ms 推荐',
      wk_offms_200: '200ms',
      wk_offms_50_d: '熄屏后更积极聚合，省电优先。',
      wk_offms_100_d: '默认值，兼顾熄屏省电与响应。',
      wk_offms_200_d: '深度熄屏聚合，进一步降低待机唤醒。',
      wk_apps_btn: '豁免白名单',
      wk_apps_title: '豁免应用白名单',
      wk_apps_search_ph: '搜索应用名或包名…',
      wk_apps_builtin_hdr: '系统内置豁免（受保护）',
      wk_apps_other_hdr: '其他应用（可自定义豁免）',
      wk_apps_builtin_sub: '系统内置豁免 · 已保护（不可取消）',
      wk_apps_custom_on: '自定义豁免 · 已启用',
      wk_apps_custom_off: '默认不豁免（按后台聚合）',
      wk_apps_empty: '未找到匹配的应用',
      wk_apps_loading: '加载中…',
      wk_apps_saved: '豁免白名单已更新',
      wk_apps_failed: '豁免白名单操作失败',
      sec_gpu_uv: 'GPU 实时安全降压',
      gpu_uv_title: 'GPU 实时安全降压',
      gpu_uv_sub: '基于 Adreno 830 cmd-db 合法 ARC 档位零重启热重载降压，发生异常自动 100% 回滚原厂电压（若已用 SunTuner 降过 GPU 电压请保持 0 档）。',
      gpu_uv_pill_stock: '原厂电压',
      gpu_uv_pill_reduced: '已降压 -{n} 档',
      gpu_uv_pill_rollback: '已触发回滚',
      gpu_uv_rollback_banner: '⚠️ 检测到 GPU 降压超出芯片体质（本次开机已触发 {n} 次异常自动回滚，当前已退回原厂电压）！继续使用该档位会导致偶发卡顿或花屏，请下调档位（推荐 -2 或 -3 档）并重新应用。',
      gpu_uv_rollback_toast: '⚠️ GPU 降压超出体质已自动回滚（{n} 次），请下调降压档位',
      gpu_uv_pill_unsupported: '不支持',
      gpu_uv_step: '降压档位',
      gpu_uv_step_sheet_title: '选择 GPU 降压档位',
      gpu_step_0: '0（原厂默认）',
      gpu_step_1: '-1 档',
      gpu_step_2: '-2 档',
      gpu_step_3: '-3 档',
      gpu_step_4: '-4 档',
      gpu_step_5: '-5 档',
      gpu_step_6: '-6 档',
      gpu_step_0_d: '保持原厂电压曲线，零风险。',
      gpu_step_1_d: '轻度降压，风险最低。',
      gpu_step_2_d: '平衡降压，兼顾日常省电与稳定。',
      gpu_step_3_d: '推荐降压档位，进一步降低 GPU 功耗。',
      gpu_step_4_d: '深度降压，需设备体质支持。',
      gpu_step_5_d: '高阶降压，请谨慎使用并观察稳定性。',
      gpu_step_6_d: '最大降压档位，可能触发自动回滚。',
      gpu_uv_boot: '开机自动应用',
      gpu_uv_boot_d: '仅当开启并选择 1~6 档时，开机 6.18/7.3 分支自动热重载；默认关闭。',
      gpu_uv_apply: '立即应用',
      gpu_uv_reset: '恢复原厂',
      gpu_uv_table_title: '当前 14 档 GPU 频点与 ARC 电压表',
      gpu_uv_table_unavailable: '未检测到 chaos_gpu_uv 节点',
      gpu_uv_apply_toast: '已应用 GPU 降压 -{n} 档',
      t_recomp: '后台二次重压缩 (LZ4HC)',
      t_recomp_d: '定期对冷压缩页做高压缩率重压（仅 7.3 支持）；16GB/24GB 收益极小且会增加后台耗电与动画掉帧，建议保持关闭。',
      t_dedup: '压缩页内容去重',
      t_dedup_d: '对重复压缩页做哈希合并（仅 7.3 支持）；额外消耗 CPU 与功耗，建议保持关闭。',
      gpu_uv_stock_toast: '已保持原厂 GPU 电压',
      gpu_uv_reset_toast: '已恢复原厂 GPU 电压',
      gpu_uv_failed: 'GPU 降压操作失败',
      confirm_title: '确认恢复默认？',
      confirm_ok: '确认恢复',
      confirm_cancel: '取消',
      confirm_cv_desc: '将恒压快充与温控参数恢复为默认值，已保存的配置会立即重置。',
      confirm_sv_desc: '将旁路供电、停充上限与 SVOOC 控制恢复为默认值。',
      confirm_uv_desc: '将关机电压与解容模式恢复为原厂默认，并停止深度解容驱动。',
      confirm_hb_desc: '将游戏调度策略恢复为自动分档。',
      confirm_hb_apps_desc: '清空所有应用的自定义分档规则。',
      confirm_th_desc: '将温控放宽参数恢复为默认值并撤回放宽。',
      confirm_tun_desc: '将内存与 VM 调优参数恢复为默认值。',
      confirm_wk_desc: '将唤醒抑制参数恢复为推荐默认值，并清空自定义豁免白名单。',
      confirm_wk_apps_desc: '清空自定义豁免应用白名单，保留系统内置豁免。',
      confirm_gpu_uv_desc: '恢复原厂 GPU 电压，并关闭开机自动降压。',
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
      app_title: '6.18/7.3 Kernel Console',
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
      m_b_d: 'Loads 6.18/7.3 driver on demand for deep unlock; auto-restores on stock reset.',
      memcomp_card: 'memcomp Status',
      memcomp_desc: 'Compresses idle background apps in RAM to keep more apps alive and save power.',
      mc_orig: 'Before',
      mc_comp: 'After',
      mc_ratio: 'Ratio',
      sys_status: 'Kernel Status',
      kernel_ver: 'Kernel Version',
      uptime: 'Uptime',
      hmbird: 'Game Scheduler (HMBird)',
      chg_mods: 'Charging & Battery Add-ons',
      credits: 'Credits: palazik · walunt236 · UserCrazyLove · firelzrd · nakixii · aapplle',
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
      cv_pps_55w: 'Unlock 55W PPS Without Flashing DTBO',
      cv_pps_55w_d: 'Unlocks the 55W PPS level at runtime (keeps OCP and 33W limit on 3A cables; requires kernel module).',
      cv_hs_proto: 'Handshake Protocol',
      cv_hs_adapter: 'Adapter',
      cv_hs_power: 'Negotiated Power',
      cv_hs_cable: 'Cable / PDO',
      cv_night_title: 'Scheduled Night Thermal',
      cv_night_enable: 'Enable Night Thermal Window',
      cv_night_enable_d: 'Automatically uses the night target temperature during the window while keeping all safety guards (cross-midnight supported; start and end must differ).',
      cv_night_start: 'Night Start Time',
      cv_night_start_d: 'Local time, 24-hour format (e.g. 23:00).',
      cv_night_end: 'Night End Time',
      cv_night_end_d: 'Local time, 24-hour format (e.g. 07:00; must differ from start).',
      cv_night_target: 'Night Target Temp (0.1°C)',
      cv_night_target_d: 'Target temperature during night charging (e.g. 380 = 38.0°C, range 300–495).',
      cv_night_state_on: 'Night window active',
      cv_night_state_day: 'Enabled · daytime',
      cv_night_state_off: 'Off',
      cv_pps55w_unsupported: 'Not supported on this device',
      cv_pps55w_no_hook: 'Kernel module not loaded',
      cv_pps55w_canary: 'Protection tripped, reverted to 33W',
      cv_pps55w_incompat: 'Kernel temporarily incompatible',
      cv_pps55w_active: 'Active {a}',
      cv_pps55w_ht: 'Reverted (high temp)',
      cv_pps55w_waiting: 'Waiting for PPS trigger',
      cv_pps55w_ready: 'Enabled and standing by',
      cv_pps55w_off: 'Disabled',
      cv_hs_match: 'Original matched',
      cv_hs_third: 'Non-matched / 3rd-party',
      cv_err_night_time: 'Invalid night time (use 00:00–23:59)',
      cv_err_night_same: 'Night start and end time cannot be the same',
      cv_err_night_target: 'Night target temp must be 30.0–49.5°C',
      cv_err_invalid_value: 'Value out of safety range; please check input',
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
      hb_sub: 'Daily apps use stock WALT for best battery; games auto-enable HMBird. You can also manually enable HMBird for any other app.',
      hb_mode_lbl: 'Global Default Policy',
      hb_auto_t: 'Auto (Recommended)',
      hb_auto_d: 'WALT for daily smoothness; native HMBird II in games (uncapped, no pinning).',
      hb_eco_t: 'Power-Save Cap (Sweet Spot)',
      hb_eco_d: 'Caps CPU 2.76/3.07 GHz + GPU 900 MHz for lower heat, no pinning (optional).',
      hb_daily_t: 'Daily Smooth (120Hz Saver)',
      hb_heavy_t: 'Auto (Recommended)',
      hb_bal_t: 'Auto (Recommended)',
      hb_ext_t: 'Extreme (4.32 GHz)',
      hb_ext_d: 'Unlocks 4.32 GHz turbo (boost=1) and aggressive ramp for cooler-clip workloads.',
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
      sec_vm: 'Smoothness & Storage Buffer',
      tun_vm: 'Memory & Writeback Tuning',
      t_wm: 'Free Memory Reserve Level',
      t_wm_d: 'Higher values reclaim memory earlier to reduce stutter (auto: 12G→80 / 16G→100 / 24G→80).',
      t_vfs: 'File Cache Reclaim Tendency',
      t_vfs_d: 'Lower values keep more file index cache for faster app launches (default 60).',
      t_dr: 'Write Buffer Limit (%)',
      t_dr_d: 'Max RAM allowed for pending disk writes (default 20).',
      t_dbr: 'Background Flush Threshold (%)',
      t_dbr_d: 'Start smooth background flushing at this ratio (default 5).',
      t_cp: 'Background Defrag Intensity',
      t_cp_d: '0 disables proactive background compaction to save power (default 0).',
      t_walt: 'Daily WALT Governor Tuning',
      t_walt_d: 'Enables predictive load & rate-limit damping for smoother scrolling and less DVFS sawtooth drain (default on).',
      sec_wakeup: 'Wakeup Suppression & Aggregation',
      wakeup_title: 'Wakeup Coalescer',
      wakeup_sub: 'Suppresses qcom_lpm self-wakeups during screen-off deep sleep (keeps stock 0 while screen-on for 120Hz smoothness) and coalesces non-critical background wakeups (strictly exempts foreground, IM, VPN, audio, BT and alarms).',
      wakeup_pill_running: 'Running',
      wakeup_pill_paused: 'Paused',
      wakeup_pill_off: 'Off',
      wakeup_lpm: 'LPM Prediction Suppression',
      wakeup_lpm_suppressed: 'Suppressed',
      wakeup_lpm_stock: 'Stock',
      wakeup_na: 'N/A',
      wakeup_agg: 'Coalesced Threads / BG Procs',
      wakeup_load: 'Current Load & State',
      wakeup_cores: 'cores',
      wakeup_screen_on: 'Screen On',
      wakeup_screen_off: 'Screen Off',
      wakeup_game_on: 'Game',
      wakeup_game_off: 'Non-game',
      wakeup_target: 'Target',
      wakeup_enable: 'Enable Wakeup Suppression',
      wakeup_enable_d: 'Turning off stops the daemon immediately and restores stock timerslack and qcom_lpm prediction.',
      wakeup_refresh: 'Refresh Status',
      wakeup_reset: 'Reset Defaults',
      wakeup_enabled_toast: 'Wakeup Suppression enabled',
      wakeup_disabled_toast: 'Wakeup Suppression disabled',
      wakeup_reset_toast: 'Wakeup default settings restored',
      wakeup_refreshed: 'Wakeup status refreshed',
      wakeup_failed: 'Wakeup operation failed',
      wk_lpm_enable: 'Screen-Off LPM Suppression',
      wk_lpm_enable_d: 'Only writes 1 during screen-off deep sleep; keeps stock 0 while screen-on. Turn off to never modify prediction_disabled.',
      wk_onms_lbl: 'Screen-On Aggregation Interval',
      wk_offms_lbl: 'Screen-Off Aggregation Interval',
      wk_onms_sheet_title: 'Select Screen-On Aggregation Interval',
      wk_offms_sheet_title: 'Select Screen-Off Aggregation Interval',
      wk_onms_10: '10ms',
      wk_onms_25: '25ms (Recommended)',
      wk_onms_50: '50ms',
      wk_onms_10_d: 'Aggressive coalescing for deeper power savings (minimum interval).',
      wk_onms_25_d: 'Balanced default, recommended for daily use.',
      wk_onms_50_d: 'Smoother background response with slightly more wakeups.',
      wk_offms_50: '50ms',
      wk_offms_100: '100ms (Recommended)',
      wk_offms_200: '200ms',
      wk_offms_50_d: 'More aggressive coalescing while the screen is off.',
      wk_offms_100_d: 'Default value balancing standby savings and response.',
      wk_offms_200_d: 'Deep screen-off coalescing for lower idle wakeups.',
      wk_apps_btn: 'Exempt List',
      wk_apps_title: 'Exemption Whitelist',
      wk_apps_search_ph: 'Search app name or package…',
      wk_apps_builtin_hdr: 'Built-in Exemptions (Protected)',
      wk_apps_other_hdr: 'Other Apps (Custom Exemption)',
      wk_apps_builtin_sub: 'Built-in exemption · Protected (cannot be disabled)',
      wk_apps_custom_on: 'Custom exemption · Enabled',
      wk_apps_custom_off: 'Not exempt (coalesced as background)',
      wk_apps_empty: 'No matching apps found',
      wk_apps_loading: 'Loading...',
      wk_apps_saved: 'Exemption whitelist updated',
      wk_apps_failed: 'Whitelist operation failed',
      sec_gpu_uv: 'GPU Real-Time Safe UV',
      gpu_uv_title: 'GPU Live Undervolt',
      gpu_uv_sub: 'Zero-reboot hot-reload undervolting based on Adreno 830 cmd-db legal ARC steps; automatically rolls back 100% to stock voltage on any fault (keep step 0 if SunTuner already undervolted the GPU).',
      gpu_uv_pill_stock: 'Stock Voltage',
      gpu_uv_pill_reduced: 'UV Active -{n} Step',
      gpu_uv_pill_rollback: 'Rolled Back',
      gpu_uv_rollback_banner: '⚠️ GPU undervolt exceeded chip stability ({n} auto-rollback(s) this boot; reverted to stock voltage). Lower the step (e.g. -2 or -3) and re-apply.',
      gpu_uv_rollback_toast: '⚠️ GPU UV auto-rolled back ({n}x); please lower the step',
      gpu_uv_pill_unsupported: 'Unsupported',
      gpu_uv_step: 'Undervolt Step',
      gpu_uv_step_sheet_title: 'Select GPU Undervolt Step',
      gpu_step_0: '0 (Stock Default)',
      gpu_step_1: '-1 Step',
      gpu_step_2: '-2 Step',
      gpu_step_3: '-3 Step',
      gpu_step_4: '-4 Step',
      gpu_step_5: '-5 Step',
      gpu_step_6: '-6 Step',
      gpu_step_0_d: 'Keep the stock voltage curve, zero risk.',
      gpu_step_1_d: 'Light undervolt with the lowest risk.',
      gpu_step_2_d: 'Balanced undervolt for daily savings and stability.',
      gpu_step_3_d: 'Recommended undervolt for lower GPU power.',
      gpu_step_4_d: 'Deeper undervolt; depends on silicon quality.',
      gpu_step_5_d: 'High undervolt; use with care and watch stability.',
      gpu_step_6_d: 'Maximum undervolt; may trigger automatic rollback.',
      gpu_uv_boot: 'Apply on Boot',
      gpu_uv_boot_d: 'Only when enabled with step 1-6, the 6.18/7.3 boot path re-applies it; off by default.',
      gpu_uv_apply: 'Apply Now',
      gpu_uv_reset: 'Restore Stock',
      gpu_uv_table_title: 'Current 14-Step GPU Frequency & ARC Voltage Table',
      gpu_uv_table_unavailable: 'chaos_gpu_uv node unavailable',
      gpu_uv_apply_toast: 'Applied GPU UV -{n} step',
      gpu_uv_stock_toast: 'GPU voltage kept at stock',
      gpu_uv_reset_toast: 'GPU voltage restored to stock',
      t_recomp: 'Background Recompression (LZ4HC)',
      t_recomp_d: 'Periodically recompresses cold pages with LZ4HC (7.3 only); minimal RAM gain on 16GB/24GB with extra power/jank cost. Keep off.',
      t_dedup: 'Compressed Page Deduplication',
      t_dedup_d: 'Deduplicates identical compressed pages via hashing (7.3 only); adds CPU/power overhead. Keep off.',
      gpu_uv_failed: 'GPU UV operation failed',
      confirm_title: 'Confirm Reset?',
      confirm_ok: 'Confirm Reset',
      confirm_cancel: 'Cancel',
      confirm_cv_desc: 'Restore constant-voltage charging and thermal parameters to defaults; saved config is reset immediately.',
      confirm_sv_desc: 'Restore bypass charging, stop limit and SVOOC controls to defaults.',
      confirm_uv_desc: 'Restore shutdown voltage and unlock mode to stock defaults, and stop the deep unlock driver.',
      confirm_hb_desc: 'Restore game scheduling profile to Auto.',
      confirm_hb_apps_desc: 'Clear all per-app custom scheduling rules.',
      confirm_th_desc: 'Restore thermal relaxation parameters to defaults and withdraw the relaxation.',
      confirm_tun_desc: 'Restore memory and VM tuning parameters to defaults.',
      confirm_wk_desc: 'Restore wakeup suppression parameters to recommended defaults and clear the custom exemption whitelist.',
      confirm_wk_apps_desc: 'Clear the custom exemption app whitelist while keeping built-in exemptions.',
      confirm_gpu_uv_desc: 'Restore stock GPU voltage and disable applying undervolt on boot.',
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
    document.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
      const key = el.getAttribute('data-i18n-placeholder');
      if (I18N[lang][key]) el.setAttribute('placeholder', I18N[lang][key]);
    });
  }

  function toast(msg) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(el._t);
    el._t = setTimeout(() => el.classList.remove('show'), 2200);
  }

  let confirmAction = null;
  let confirmDescKey = 'confirm_title';

  function openConfirm(descKey, handler) {
    confirmAction = handler;
    confirmDescKey = descKey;
    document.getElementById('confirm-desc').textContent = t(descKey);
    document.getElementById('confirm-scrim').classList.add('open');
    document.getElementById('confirm-sheet').classList.add('open');
  }

  function closeConfirm() {
    document.getElementById('confirm-scrim').classList.remove('open');
    document.getElementById('confirm-sheet').classList.remove('open');
    confirmAction = null;
  }

  function bindResetConfirm(btnId, descKey, handler) {
    const el = document.getElementById(btnId);
    if (!el) return;
    el.addEventListener('click', () => openConfirm(descKey, handler));
  }

  document.getElementById('confirm-scrim').addEventListener('click', closeConfirm);
  document.getElementById('btn-confirm-cancel').addEventListener('click', closeConfirm);
  document.getElementById('btn-confirm-ok').addEventListener('click', async () => {
    const fn = confirmAction;
    closeConfirm();
    if (fn) {
      try { await fn(); } catch (_) {}
    }
  });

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

  function cvProtoName(p) {
    const n = Number(p) || 0;
    if (lang === 'zh') {
      const map = { 0: '未接入', 1: 'USB SDP', 2: 'USB CDP', 4: 'DCP 5V', 6: 'PD (不接管)', 8: 'PPS', 13: 'VOOC', 14: 'SVOOC', 15: 'UFCS' };
      return map[n] || (n ? `协议 #${n}` : '--');
    }
    const map = { 0: 'Unplugged', 1: 'USB SDP', 2: 'USB CDP', 4: 'DCP 5V', 6: 'PD (passthrough)', 8: 'PPS', 13: 'VOOC', 14: 'SVOOC', 15: 'UFCS' };
    return map[n] || (n ? `Proto #${n}` : '--');
  }

  function fmtMwW(mw) {
    const n = Number(mw) || 0;
    if (n <= 0) return '--';
    const w = n / 1000;
    return `${Number.isInteger(w) ? w.toFixed(0) : w.toFixed(1)} W`;
  }

  function fmtAdvAdapterLabel(raw) {
    const s = String(raw || '').trim();
    if (!s) return '--';
    const low = s.toLowerCase();
    const map = { pps: 'PPS', pd: 'PD', svooc: 'SVOOC', vooc: 'VOOC', ufcs: 'UFCS', qc: 'QC', sdp: 'SDP', cdp: 'CDP', dcp: 'DCP' };
    if (map[low]) return map[low];
    const idx = low.indexOf('_');
    if (idx > 0) {
      const head = low.slice(0, idx);
      const tail = s.slice(idx + 1);
      if (map[head] && tail) return `${map[head]} (${tail})`;
    }
    return s.toUpperCase();
  }

  function cvFmtHhmm(v, fallback = '23:00') {
    const n = Number(v);
    if (!Number.isFinite(n) || n < 0 || n > 2359) return fallback;
    const h = Math.floor(n / 100);
    const m = n % 100;
    if (h > 23 || m > 59) return fallback;
    return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
  }

  function cvParseHhmm(el) {
    if (!el) return null;
    const m = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(String(el.value || '').trim());
    if (!m) return null;
    return Number(m[1]) * 100 + Number(m[2]);
  }

  function cvSetConfError(res) {
    const code = (res && (res.CODE || res.ERR)) || '';
    const detail = (res && res.DETAIL) || '';
    if (code === 'all_protocols_disabled' || (code === 'invalid_value' && (detail === 'UFCS_ENABLE' || detail === 'PPS_ENABLE'))) {
      return lang === 'zh' ? '至少保留一种快充协议，不能同时关闭 UFCS / VOOC / PPS' : 'Keep at least one fast-charge protocol enabled (UFCS / VOOC / PPS)';
    }
    if (code === 'invalid_value' && detail === 'NIGHT_THERMAL_TARGET') return t('cv_err_night_target');
    if (code === 'invalid_value' && detail === 'NIGHT_THERMAL_WINDOW') return t('cv_err_night_same');
    if (code === 'invalid_value' && (detail === 'NIGHT_THERMAL_START' || detail === 'NIGHT_THERMAL_END')) return t('cv_err_night_time');
    if (code === 'invalid_value') return t('cv_err_invalid_value') + (detail ? ` (${detail})` : '');
    return (res && (res.MSG || res.ERROR || res.ERR)) || code || t('cv_err_invalid_value');
  }

  function renderCvDynamicStates(cv, adv) {
    if (!cv) return;
    const nightEl = document.getElementById('cv-night-state');
    if (nightEl) {
      if (cv.NIGHT_ACTIVE === '1') {
        const eff = Number(cv.EFF_THERMAL_TARGET) > 0 ? ` · ${(Number(cv.EFF_THERMAL_TARGET) / 10).toFixed(1)}°C` : '';
        nightEl.textContent = t('cv_night_state_on') + eff;
      } else if (cv.CFG_NIGHT_THERMAL_ENABLE === '1') {
        nightEl.textContent = t('cv_night_state_day');
      } else {
        nightEl.textContent = t('cv_night_state_off');
      }
    }

    const ppsEl = document.getElementById('cv-pps-55w-state');
    const ppsInput = document.getElementById('cv-pps-55w');
    const ppsRow = ppsInput ? ppsInput.closest('.item-row') : null;
    if (ppsRow) {
      ppsRow.style.display = cv.POLICY_PPS_55W_UNLOCKABLE === '0' ? 'none' : '';
    }
    if (ppsEl) {
      const cfgOn = Number(cv.CFG_PPS_55W_UNLOCK) === 1;
      const unlockable = cv.POLICY_PPS_55W_UNLOCKABLE;
      const stat = String(cv.PPS_UNLOCK_STAT || '').trim().split(/\s+/).filter(Boolean);
      let txt;
      if (unlockable === '0') {
        txt = t('cv_pps55w_unsupported');
      } else if (unlockable === '1' && cv.HOOK_LOADED === '0') {
        txt = t('cv_pps55w_no_hook');
      } else if (stat.length >= 8) {
        const scanOk = stat[0] === '1';
        const active = stat[2] === '1';
        const curMa = Number(stat[4]) || 0;
        const canary = stat[6] === '1';
        const ht = cv.CTL_PHASE === 'high_temp' || cv.HT_HOLD === '1';
        if (canary) txt = t('cv_pps55w_canary');
        else if (!scanOk) txt = t('cv_pps55w_incompat');
        else if (active) txt = t('cv_pps55w_active').replace('{a}', `${(curMa / 1000).toFixed(1)}A`);
        else if (cfgOn && ht) txt = t('cv_pps55w_ht');
        else if (cfgOn) txt = cv.PPS_UNLOCK_55W === '1' ? t('cv_pps55w_waiting') : t('cv_pps55w_ready');
        else txt = t('cv_pps55w_off');
      } else {
        txt = cfgOn ? t('cv_pps55w_ready') : t('cv_pps55w_off');
      }
      ppsEl.textContent = txt;
    }

    const hs = document.getElementById('cv-handshake');
    if (!hs) return;
    const online = String(cv.WIRED_ONLINE) === '1' || String((adv && adv.ONLINE) || '0') === '1';
    if (!online) {
      hs.style.display = 'none';
      return;
    }
    hs.style.display = '';
    const ct = Number((adv && adv.CHARGE_TYPE) || cv.CHARGE_TYPE || 0);
    let protoTxt = cvProtoName(ct);
    if (adv && adv.USB_REAL_TYPE) protoTxt += ` · ${adv.USB_REAL_TYPE}`;
    const protoEl = document.getElementById('cv-hs-proto');
    if (protoEl) protoEl.textContent = protoTxt || '--';

    const adpType = adv && adv.ADAPTER_T ? fmtAdvAdapterLabel(adv.ADAPTER_T) : '';
    const adpId = (adv && (adv.ADAPTER_ID || adv.CUR_SID)) || '';
    const adpParts = [];
    if (adpType) adpParts.push(adpType);
    if (adpId) adpParts.push(adpId);
    const adpEl = document.getElementById('cv-hs-adapter');
    if (adpEl) adpEl.textContent = adpParts.length ? adpParts.join(' · ') : '--';

    let pwMw = 0;
    if (adv && adv.ONLINE === '1' && Number(adv.LIVE_ADAPTER_POWER_MW) > 0) pwMw = Number(adv.LIVE_ADAPTER_POWER_MW);
    else if (adv && Number(adv.ADAPTER_POWER_MW) > 0) pwMw = Number(adv.ADAPTER_POWER_MW);
    else if (Number(cv.ADAPTER_POWER) > 0) pwMw = Number(cv.ADAPTER_POWER);
    const pwParts = [];
    if (pwMw > 0) pwParts.push(fmtMwW(pwMw));
    if (adv && adv.MATCH_POWER === '1') pwParts.push(t('cv_hs_match'));
    else if (adv && adv.MATCH_POWER === '0') pwParts.push(t('cv_hs_third'));
    const pwEl = document.getElementById('cv-hs-power');
    if (pwEl) pwEl.textContent = pwParts.length ? pwParts.join(' · ') : '--';

    const cableParts = [];
    if (adv && adv.EMARK_CABLE_TYPE) cableParts.push(`EMark ${adv.EMARK_CABLE_TYPE}`);
    const countList = (v) => String(v || '').trim().split('|').filter((x) => x.trim()).length;
    if (adv) {
      const pdoCount = Math.max(countList(adv.UFCS_PDOS), countList(adv.PPS_PDOS), countList(adv.PD_SOURCE_CAPS));
      if (pdoCount > 0) cableParts.push(`PDO ×${pdoCount}`);
      if (adv.PPS_PDO_ACTIVE) cableParts.push(`PPS ${adv.PPS_PDO_ACTIVE}`);
    }
    const cableEl = document.getElementById('cv-hs-cable');
    if (cableEl) cableEl.textContent = cableParts.length ? cableParts.join(' · ') : '--';
  }

  async function loadOverview() {
    try {
      const d = await ctlJson('overview');
      if (!d.ok) return;
      if (!langManual && !localeSynced && typeof d.locale === 'string' && d.locale) {
        localeSynced = true;
        const sysLang = d.locale.toLowerCase().startsWith('zh') ? 'zh' : 'en';
        if (sysLang !== lang) {
          lang = sysLang;
          applyI18n();
        }
      }
      document.getElementById('ov-kver').textContent = (d.kver || '--').replace(/-ab\d+-4k$/, '');
      document.getElementById('ov-uptime').textContent = fmtUptime(d.uptime_s || 0);
      document.getElementById('ov-kstatus').textContent = t('running');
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
      pEl.style.color = '';
      pEl.classList.remove('val-alert', 'val-good');
      if (b.ibat_ma < 0) {
        pEl.textContent = `+${pVal} W`;
        pEl.classList.add('val-good');
      } else if (b.ibat_ma > 0) {
        pEl.textContent = `-${pVal} W`;
        pEl.classList.add('val-alert');
      } else {
        pEl.textContent = '0.00 W';
      }
      document.getElementById('ov-ibat').textContent = `${b.ibat_ma} mA`;
      document.getElementById('ov-vcells').textContent = `${b.vbat1_mv}/${b.vbat2_mv}`;
      document.getElementById('ov-vdiff').textContent = `${b.vdiff_mv} mV`;
      document.getElementById('ov-vbus').textContent = `${b.vbus_mv} mV`;
      const bTempEl = document.getElementById('ov-btemp');
      bTempEl.textContent = `${(b.batt_temp_deci / 10).toFixed(1)}°C`;
      bTempEl.classList.toggle('val-alert', b.batt_temp_deci >= 420);
      const btbEl = document.getElementById('ov-btb');
      btbEl.textContent = b.btb_temp_deci > 0 ? `${(b.btb_temp_deci / 10).toFixed(1)}°C` : '--';
      btbEl.classList.toggle('val-alert', b.btb_temp_deci >= 450);
      const sTempEl = document.getElementById('ov-stemp');
      sTempEl.textContent = (b.shell_temp_deci > 0 && b.shell_temp_deci < 1000) ? `${(b.shell_temp_deci / 10).toFixed(1)}°C` : '--';
      sTempEl.classList.toggle('val-alert', b.shell_temp_deci >= 420 && b.shell_temp_deci < 1000);

      document.getElementById('ov-soh-pill').textContent = b.soh > 0 ? `${lang === 'zh' ? '寿命 ' : 'SOH '}${b.soh}%` : '--';
      document.getElementById('ov-qmax').textContent = b.qmax > 0 ? `${b.qmax} mAh` : '--';
      document.getElementById('ov-fcc').textContent = b.fcc > 0 ? `${b.fcc} mAh` : '--';
      document.getElementById('ov-rm').textContent = b.rm > 0 ? `${b.rm} mAh` : '--';
      document.getElementById('ov-cc').textContent = lang === 'zh' ? `${b.cc} 次` : `${b.cc}`;
      document.getElementById('ov-rsoc').textContent = b.real_soc_str ? `${b.real_soc_str}%` : `${b.chip_soc}%`;
      const hotEl = document.getElementById('ov-hot');
      hotEl.textContent = b.hotspot_temp_deci > 0 ? `${(b.hotspot_temp_deci / 10).toFixed(1)}°C` : '--';
      hotEl.classList.toggle('val-alert', b.hotspot_temp_deci >= 480);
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
  let lastCvStatus = null;
  let lastCvAdvInfo = null;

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
        document.getElementById('cv-pps-55w').checked = Number(cv.CFG_PPS_55W_UNLOCK) === 1;
        document.getElementById('cv-shell-inj').checked = Number(cv.CFG_SHELL_TEMP_INJECT) === 1;
        document.getElementById('cv-force-buck').checked = Number(cv.CFG_BYPASS_FORCE_BUCK) === 1;
        document.getElementById('cv-full-hook').checked = Number(cv.CFG_FULL_HOOK_ENABLE) === 1;
        document.getElementById('cv-ladder-hook').checked = Number(cv.CFG_LADDER_HOOK_ENABLE) === 1;
        if (cv.CFG_THERMAL_TARGET) document.getElementById('cv-thermal').value = cv.CFG_THERMAL_TARGET;
        const ufcsCap = cv.CFG_UFCS_CAP_MAX || cv.CFG_CAP_MAX;
        if (ufcsCap) {
          document.getElementById('cv-cap-max').value = ufcsCap;
          updateWattHint('cv-cap-max', 'cv-cap-max-range', 'cv-cap-max-watt', false);
        }
        if (cv.CFG_PPS_CAP_MAX) {
          document.getElementById('cv-pps-max').value = cv.CFG_PPS_CAP_MAX;
          updateWattHint('cv-pps-max', 'cv-pps-max-range', 'cv-pps-max-watt', false);
        }
        if (cv.CFG_SETPOINT) document.getElementById('cv-setpoint').value = cv.CFG_SETPOINT;
        document.getElementById('cv-night-enable').checked = Number(cv.CFG_NIGHT_THERMAL_ENABLE) === 1;
        document.getElementById('cv-night-start').value = cvFmtHhmm(cv.CFG_NIGHT_THERMAL_START, '23:00');
        document.getElementById('cv-night-end').value = cvFmtHhmm(cv.CFG_NIGHT_THERMAL_END, '07:00');
        if (cv.CFG_NIGHT_THERMAL_TARGET) document.getElementById('cv-night-target').value = cv.CFG_NIGHT_THERMAL_TARGET;
        lastCvStatus = cv;
        let adv = {};
        if (String(cv.WIRED_ONLINE) === '1') {
          try {
            const advRes = await ctlKv('cvchg adv_info');
            if (advRes && advRes.RESULT === 'ok') adv = advRes;
          } catch (_) {}
        }
        lastCvAdvInfo = adv;
        renderCvDynamicStates(cv, adv);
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
    const legacy = { daily: 'auto', light: 'auto', heavy: 'balanced' };
    const norm = legacy[val] || val;
    const v = ['auto', 'eco', 'balanced', 'extreme'].includes(norm) ? norm : 'auto';
    document.getElementById('hb-mode').value = v;
    const keyMap = { auto: 'hb_auto_t', eco: 'hb_eco_t', balanced: 'hb_bal_t', extreme: 'hb_ext_t' };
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
  let ignorePopCount = 0;

  function closePopover(fromPop) {
    const pop = document.getElementById('coui-popover');
    const wasOpen = pop.classList.contains('open');
    document.getElementById('pop-scrim').classList.remove('open');
    pop.classList.remove('open');
    if (wasOpen && !fromPop && navDepth > 0 && history.state && history.state.k618Nav === 'pop') {
      navDepth--;
      ignorePopCount++;
      setTimeout(() => { try { history.back(); } catch (_) {} }, 180);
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
        { val: 'eco', label: t('hb_eco_t') },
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

  bindResetConfirm('btn-hb-reset', 'confirm_hb_desc', async () => {
    try {
      await ctlJson('hmbird_set auto');
      toast(t('restored'));
      loadTuning();
    } catch (e) { toast(e.message); }
  });

  let hbAppsCache = [];
  let hbAppsTab = 'enabled'; // 'enabled' | 'daily'
  function tierLabel(code) {
    const zh = { auto: '自动风驰', eco: '限频省电', daily: '风驰', light: '自动风驰', balanced: '自动风驰', heavy: '自动风驰', extreme: '极致 4.32G', off: '走 WALT' };
    const en = { auto: 'Auto HMBird', eco: 'Power Cap', daily: 'HMBird', light: 'Auto HMBird', balanced: 'Auto HMBird', heavy: 'Auto HMBird', extreme: 'Extreme 4.32G', off: 'WALT' };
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
              { val: 'auto', label: lang === 'zh' ? '默认（自动风驰）' : 'Default (Auto HMBird)' },
              { val: 'eco', label: lang === 'zh' ? '限频省电（甜点频段）' : 'Power-Save Cap (Sweet Spot)' },
              { val: 'extreme', label: lang === 'zh' ? '极致性能（4.32 GHz）' : 'Extreme (4.32 GHz)' },
              { val: 'off', label: lang === 'zh' ? '关闭（走 WALT）' : 'Off (WALT)' }
            ]
          : [
              { val: 'auto', label: lang === 'zh' ? '关闭（默认 WALT）' : 'Off (Default WALT)' },
              { val: 'daily', label: lang === 'zh' ? '开启风驰' : 'Enable HMBird' },
              { val: 'extreme', label: lang === 'zh' ? '极致性能（4.32 GHz）' : 'Extreme (4.32 GHz)' }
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
      ignorePopCount++;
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
  bindResetConfirm('btn-hb-apps-reset', 'confirm_hb_apps_desc', async () => {
    try {
      await ctlJson('hmbird_apps_reset');
      hbAppsCache.forEach((a) => { a.tier = 'auto'; });
      renderHbApps(document.getElementById('hb-apps-search').value);
      toast(t('restored'));
    } catch (e) { toast(e.message); }
  });

  let wkAppsCache = [];
  function renderWkApps(filter = '') {
    const list = document.getElementById('wk-apps-list');
    const q = (filter || '').trim().toLowerCase();
    list.innerHTML = '';
    const items = wkAppsCache
      .filter((a) => !q || (a.label || a.pkg).toLowerCase().includes(q) || a.pkg.toLowerCase().includes(q))
      .sort((a, b) => {
        const ba = Number(a.builtin) === 1 ? 1 : 0;
        const bb = Number(b.builtin) === 1 ? 1 : 0;
        if (ba !== bb) return bb - ba;
        const ca = Number(a.custom) === 1 ? 1 : 0;
        const cb = Number(b.custom) === 1 ? 1 : 0;
        if (ca !== cb) return cb - ca;
        return (a.label || a.pkg).localeCompare(b.label || b.pkg, 'zh');
      });
    if (!items.length) {
      list.innerHTML = `<div class="bar-empty" style="padding:32px 0;">${t('wk_apps_empty')}</div>`;
      return;
    }
    let hdrBuiltin = false;
    let hdrOther = false;
    items.forEach((item) => {
      const isBuiltin = Number(item.builtin) === 1;
      const isCustom = Number(item.custom) === 1;
      if (isBuiltin && !hdrBuiltin) {
        const hdr = document.createElement('div');
        hdr.className = 'section-label';
        hdr.textContent = t('wk_apps_builtin_hdr');
        list.appendChild(hdr);
        hdrBuiltin = true;
      } else if (!isBuiltin && !hdrOther) {
        const hdr = document.createElement('div');
        hdr.className = 'section-label';
        hdr.textContent = t('wk_apps_other_hdr');
        list.appendChild(hdr);
        hdrOther = true;
      }
      const row = document.createElement('div');
      row.className = 'app-row';
      const iconWrap = document.createElement('div');
      iconWrap.className = 'app-icon-wrap';
      const img = document.createElement('img');
      img.loading = 'lazy';
      img.src = `ksu://icon/${item.pkg}`;
      img.onerror = () => { iconWrap.textContent = (item.label || '?').slice(0, 1).toUpperCase(); };
      iconWrap.appendChild(img);
      const meta = document.createElement('div');
      meta.className = 'app-meta';
      const nameEl = document.createElement('div');
      nameEl.className = 'app-name';
      nameEl.textContent = item.label || item.pkg;
      const subEl = document.createElement('div');
      subEl.className = 'app-sub';
      subEl.textContent = isBuiltin ? t('wk_apps_builtin_sub') : (isCustom ? t('wk_apps_custom_on') : t('wk_apps_custom_off'));
      meta.appendChild(nameEl);
      meta.appendChild(subEl);
      const toggle = document.createElement('input');
      toggle.type = 'checkbox';
      toggle.className = 'toggle';
      toggle.checked = isBuiltin || isCustom;
      toggle.disabled = isBuiltin;
      if (!isBuiltin) {
        toggle.addEventListener('change', async () => {
          const want = toggle.checked ? 1 : 0;
          toggle.disabled = true;
          try {
            const d = await ctlJson(`wakeup_apps_set ${item.pkg} ${want}`);
            if (!d || !d.ok) throw new Error('failed');
            item.custom = want;
            item.exempt = (Number(item.builtin) === 1 || want) ? 1 : 0;
            renderWkApps(document.getElementById('wk-apps-search').value);
            loadWakeup();
            toast(t('wk_apps_saved'));
          } catch (_) {
            toggle.checked = !toggle.checked;
            toggle.disabled = false;
            toast(t('wk_apps_failed'));
          }
        });
      }
      row.appendChild(iconWrap);
      row.appendChild(meta);
      row.appendChild(toggle);
      list.appendChild(row);
    });
  }

  function closeWkAppsPage(fromPop) {
    closePopover();
    const el = document.getElementById('subpage-wk-apps');
    if (!el.classList.contains('open')) return;
    el.classList.remove('open');
    if (!fromPop && navDepth > 0 && history.state && history.state.k618Nav === 'wk-apps') {
      navDepth--;
      ignorePopCount++;
      history.back();
    }
  }

  document.getElementById('btn-wk-apps').addEventListener('click', async () => {
    document.getElementById('wk-apps-search').value = '';
    const el = document.getElementById('subpage-wk-apps');
    if (!el.classList.contains('open')) {
      el.classList.add('open');
      pushNavState('wk-apps');
    }
    if (wkAppsCache.length) {
      renderWkApps('');
    } else {
      document.getElementById('wk-apps-list').innerHTML = `<div class="bar-empty" style="padding:32px 0;">${t('wk_apps_loading')}</div>`;
    }
    try {
      const d = await ctlJson('wakeup_apps_get');
      wkAppsCache = (d && d.apps) || [];
      resolveAppLabels(wkAppsCache);
      renderWkApps(document.getElementById('wk-apps-search').value);
    } catch (e) { toast(t('wk_apps_failed')); }
  });
  document.getElementById('wk-apps-search').addEventListener('input', (e) => renderWkApps(e.target.value));
  document.getElementById('btn-wk-apps-back').addEventListener('click', () => closeWkAppsPage(false));
  bindResetConfirm('btn-wk-apps-reset', 'confirm_wk_apps_desc', async () => {
    try {
      const d = await ctlJson('wakeup_apps_reset');
      if (!d || !d.ok) throw new Error('failed');
      wkAppsCache.forEach((a) => { a.custom = 0; a.exempt = Number(a.builtin) === 1 ? 1 : 0; });
      renderWkApps(document.getElementById('wk-apps-search').value);
      loadWakeup();
      toast(t('restored'));
    } catch (_) { toast(t('wk_apps_failed')); }
  });

  let lastWakeupData = null;
  let lastGpuUvData = null;

  const WK_OPT = {
    onms: {
      field: 'slack_on_ms', input: 'wk-onms', label: 'wk-onms-label', title: 'wk_onms_sheet_title',
      vals: ['10', '25', '50'],
      tkeys: ['wk_onms_10', 'wk_onms_25', 'wk_onms_50'],
      dkeys: ['wk_onms_10_d', 'wk_onms_25_d', 'wk_onms_50_d']
    },
    offms: {
      field: 'slack_off_ms', input: 'wk-offms', label: 'wk-offms-label', title: 'wk_offms_sheet_title',
      vals: ['50', '100', '200'],
      tkeys: ['wk_offms_50', 'wk_offms_100', 'wk_offms_200'],
      dkeys: ['wk_offms_50_d', 'wk_offms_100_d', 'wk_offms_200_d']
    }
  };
  let wkOptKind = null;

  function wkOptLabel(kind, val) {
    const spec = WK_OPT[kind];
    if (!spec) return String(val);
    const idx = spec.vals.indexOf(String(val));
    if (idx >= 0) return t(spec.tkeys[idx]);
    return `${Number(val) || 0}ms`;
  }

  function setWakeupOptUI(kind, val) {
    const spec = WK_OPT[kind];
    if (!spec) return;
    const input = document.getElementById(spec.input);
    if (input) input.value = String(val);
    const label = document.getElementById(spec.label);
    if (label) label.textContent = wkOptLabel(kind, val);
    document.querySelectorAll('#wk-opt-list .sheet-opt').forEach((opt) => {
      if (wkOptKind === kind) opt.classList.toggle('selected', opt.getAttribute('data-val') === String(val));
    });
  }

  function closeWkOptSheet() {
    document.getElementById('wk-opt-scrim').classList.remove('open');
    document.getElementById('wk-opt-sheet').classList.remove('open');
  }

  function openWkOptSheet(kind) {
    const spec = WK_OPT[kind];
    if (!spec) return;
    wkOptKind = kind;
    document.getElementById('wk-opt-title').textContent = t(spec.title);
    const list = document.getElementById('wk-opt-list');
    list.innerHTML = '';
    const cur = document.getElementById(spec.input).value;
    spec.vals.forEach((v, i) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'sheet-opt' + (v === cur ? ' selected' : '');
      btn.setAttribute('data-val', v);
      const wrap = document.createElement('div');
      const tEl = document.createElement('div');
      tEl.className = 'sheet-opt-t';
      tEl.textContent = t(spec.tkeys[i]);
      const dEl = document.createElement('div');
      dEl.className = 'sheet-opt-d';
      dEl.textContent = t(spec.dkeys[i]);
      wrap.appendChild(tEl);
      wrap.appendChild(dEl);
      const check = document.createElement('span');
      check.className = 'sheet-check';
      btn.appendChild(wrap);
      btn.appendChild(check);
      btn.addEventListener('click', async () => {
        closeWkOptSheet();
        try {
          const d = await ctlJson(`wakeup_set ${spec.field}=${v}`);
          if (!d || !d.ok) throw new Error('failed');
          applyWakeupUI(d);
          toast(t('saved'));
        } catch (_) {
          toast(t('wakeup_failed'));
        }
      });
      list.appendChild(btn);
    });
    document.getElementById('wk-opt-scrim').classList.add('open');
    document.getElementById('wk-opt-sheet').classList.add('open');
  }

  document.getElementById('wk-onms-trigger').addEventListener('click', () => openWkOptSheet('onms'));
  document.getElementById('wk-offms-trigger').addEventListener('click', () => openWkOptSheet('offms'));
  document.getElementById('wk-opt-scrim').addEventListener('click', closeWkOptSheet);

  function applyWakeupUI(d) {
    if (!d || !d.ok) return;
    lastWakeupData = d;
    const enabled = Number(d.enabled) === 1;
    const running = Number(d.running) === 1;
    const paused = Number(d.paused) === 1;
    const toggle = document.getElementById('wk-enable');
    if (toggle) toggle.checked = enabled;
    const lpmToggle = document.getElementById('wk-lpm-enable');
    if (lpmToggle) lpmToggle.checked = Number(d.lpm_enable) !== 0;
    const pill = document.getElementById('wk-pill');
    if (pill) {
      let key = 'wakeup_pill_off';
      let cls = 'pill muted';
      if (enabled && running && !paused) {
        key = 'wakeup_pill_running';
        cls = 'pill ok';
      } else if (enabled && (paused || !running)) {
        key = 'wakeup_pill_paused';
        cls = 'pill warn';
      }
      pill.className = cls;
      pill.textContent = t(key);
    }
    const lpmEl = document.getElementById('wk-lpm');
    if (lpmEl) {
      const lpm = String(d.lpm_pred_disabled);
      if (lpm === '1') lpmEl.textContent = t('wakeup_lpm_suppressed');
      else if (lpm === '0') lpmEl.textContent = t('wakeup_lpm_stock');
      else lpmEl.textContent = t('wakeup_na');
    }
    const aggEl = document.getElementById('wk-agg');
    if (aggEl) aggEl.textContent = `${Number(d.coalesced_tids) || 0} / ${Number(d.bg_procs) || 0}`;
    const loadEl = document.getElementById('wk-load');
    if (loadEl) {
      const busy = ((Number(d.busy_x100) || 0) / 100).toFixed(2);
      const parts = [
        Number(d.screen_on) === 1 ? t('wakeup_screen_on') : t('wakeup_screen_off'),
        Number(d.game) === 1 ? t('wakeup_game_on') : t('wakeup_game_off')
      ];
      if (Number(d.target_slack_ms) > 0) parts.push(`${t('wakeup_target')} ${Number(d.target_slack_ms)}ms`);
      loadEl.textContent = `${busy} ${t('wakeup_cores')} · ${parts.join(' · ')}`;
    }
    setWakeupOptUI('onms', Number(d.slack_on_ms) || 25);
    setWakeupOptUI('offms', Number(d.slack_off_ms) || 100);
    if (wkOptKind && document.getElementById('wk-opt-sheet').classList.contains('open')) {
      openWkOptSheet(wkOptKind);
    }
  }

  async function loadWakeup(showToast = false) {
    try {
      const d = await ctlJson('wakeup_get');
      if (d && d.ok) applyWakeupUI(d);
      if (showToast) toast(t('wakeup_refreshed'));
    } catch (_) {
      const pill = document.getElementById('wk-pill');
      if (pill) { pill.className = 'pill muted'; pill.textContent = t('wakeup_na'); }
      if (showToast) toast(t('wakeup_failed'));
    }
  }

  function setGpuUvStepUI(val) {
    const v = String(Math.max(0, Math.min(6, Number(val) || 0)));
    const input = document.getElementById('gpu-uv-step');
    if (input) input.value = v;
    const label = document.getElementById('gpu-uv-step-label');
    if (label) label.textContent = t('gpu_step_' + v);
    document.querySelectorAll('#gpu-uv-sheet .sheet-opt').forEach((opt) => {
      opt.classList.toggle('selected', opt.getAttribute('data-val') === v);
    });
  }

  function closeGpuUvSheet() {
    document.getElementById('gpu-uv-scrim').classList.remove('open');
    document.getElementById('gpu-uv-sheet').classList.remove('open');
  }

  document.getElementById('gpu-uv-step-trigger').addEventListener('click', () => {
    setGpuUvStepUI(document.getElementById('gpu-uv-step').value);
    document.getElementById('gpu-uv-scrim').classList.add('open');
    document.getElementById('gpu-uv-sheet').classList.add('open');
  });
  document.getElementById('gpu-uv-scrim').addEventListener('click', closeGpuUvSheet);
  document.querySelectorAll('#gpu-uv-sheet .sheet-opt').forEach((opt) => {
    opt.addEventListener('click', () => {
      setGpuUvStepUI(opt.getAttribute('data-val'));
      closeGpuUvSheet();
    });
  });

  function applyGpuUvUI(d) {
    if (!d || !d.ok) return;
    lastGpuUvData = d;
    const avail = Number(d.avail) === 1;
    const active = Number(d.active) === 1;
    const step = Math.max(0, Math.min(6, Number(d.step) || 0));
    const rollbacks = Number(d.rollbacks) || 0;
    const pill = document.getElementById('gpu-uv-pill');
    const card = document.getElementById('gpu-uv-card');
    const banner = document.getElementById('gpu-uv-rollback-banner');
    if (pill) {
      let txt = t('gpu_uv_pill_stock');
      let cls = 'pill';
      if (!avail) {
        txt = t('gpu_uv_pill_unsupported');
        cls = 'pill muted';
      } else if (active && step > 0) {
        txt = t('gpu_uv_pill_reduced').replace('{n}', String(step));
        cls = 'pill ok';
      } else if (!active && rollbacks > 0) {
        txt = t('gpu_uv_pill_rollback') + ` (${rollbacks})`;
        cls = 'pill danger';
      }
      pill.className = cls;
      pill.textContent = txt;
    }
    if (banner) {
      if (avail && !active && rollbacks > 0) {
        banner.textContent = t('gpu_uv_rollback_banner').replace('{n}', String(rollbacks));
        banner.style.display = 'block';
        if (card) card.style.border = '1.5px solid rgba(239,68,68,0.55)';
        if (!window._gpuUvRollbackNotified) {
          window._gpuUvRollbackNotified = true;
          toast(t('gpu_uv_rollback_toast').replace('{n}', String(rollbacks)));
        }
      } else {
        banner.style.display = 'none';
        if (card) card.style.border = '';
      }
    }
    setGpuUvStepUI(step);
    const boot = document.getElementById('gpu-uv-boot');
    if (boot) boot.checked = Number(d.boot_apply) === 1;
    const pre = document.getElementById('gpu-uv-table');
    if (pre) {
      const table = (typeof d.table_text === 'string') ? d.table_text.trim() : '';
      pre.textContent = (avail && table) ? table : t('gpu_uv_table_unavailable');
    }
  }

  async function loadGpuUv() {
    try {
      const d = await ctlJson('gpu_uv_get');
      if (d && d.ok) applyGpuUvUI(d);
    } catch (_) {
      const pill = document.getElementById('gpu-uv-pill');
      if (pill) { pill.className = 'pill muted'; pill.textContent = t('gpu_uv_pill_unsupported'); }
      setGpuUvStepUI(0);
      const boot = document.getElementById('gpu-uv-boot');
      if (boot) boot.checked = false;
      const pre = document.getElementById('gpu-uv-table');
      if (pre) pre.textContent = t('gpu_uv_table_unavailable');
    }
  }

  async function loadTuning() {
    loadLogs();
    loadWakeup();
    loadGpuUv();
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
      const trc = document.getElementById('tun-recomp');
      if (trc) trc.checked = Number(d.recomp) === 1;
      const tdd = document.getElementById('tun-dedup');
      if (tdd) tdd.checked = Number(d.dedup) === 1;
      document.getElementById('tun-wm').value = d.watermark_scale_factor;
      document.getElementById('tun-vfs').value = d.vfs_cache_pressure;
      document.getElementById('tun-dr').value = d.dirty_ratio;
      document.getElementById('tun-dbr').value = d.dirty_background_ratio;
      document.getElementById('tun-cp').value = d.compaction_proactiveness;
      const tw = document.getElementById('tun-walt');
      if (tw) tw.checked = d.walt_opt === undefined ? true : Number(d.walt_opt) === 1;
    } catch (_) {}
  }

  const tabLoadTs = { overview: 0, charging: 0, uvctl: 0, tuning: 0 };
  let suppressDockClick = false;

  function switchTab(tab, pushHistory = true) {
    const prevBtn = document.querySelector('.tab-btn.active');
    const prevTab = prevBtn ? prevBtn.getAttribute('data-tab') : 'overview';
    if (prevTab === tab) return;
    document.querySelectorAll('.tab-btn').forEach((b) => b.classList.toggle('active', b.getAttribute('data-tab') === tab));
    document.querySelectorAll('.tab-panel').forEach((p) => p.classList.toggle('active', p.id === 'tab-' + tab));
    if (typeof syncDockLens === 'function') syncDockLens(tab, true);
    const now = Date.now();
    if (now - (tabLoadTs[tab] || 0) > 3000) {
      tabLoadTs[tab] = now;
      // Defer shell/DOM refresh so tab switch + liquid glass slide stays 120fps
      requestAnimationFrame(() => setTimeout(() => {
        if (tab === 'overview') loadOverview();
        if (tab === 'charging') { lockAllSliders(); loadCharging(); }
        if (tab === 'uvctl') loadUvctl();
        if (tab === 'tuning') loadTuning();
      }, 90));
    }
  }

  document.querySelectorAll('.tab-btn').forEach((btn) => {
    btn.addEventListener('click', (e) => {
      if (suppressDockClick) { e.preventDefault(); e.stopPropagation(); return; }
      switchTab(btn.getAttribute('data-tab'), true);
    });
  });

  window.addEventListener('popstate', () => {
    if (ignorePopCount > 0) {
      ignorePopCount--;
      return;
    }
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
    const modeSheet = document.getElementById('mode-sheet');
    if (modeSheet && modeSheet.classList.contains('open')) {
      document.getElementById('mode-scrim').classList.remove('open');
      modeSheet.classList.remove('open');
      return;
    }
    if (document.getElementById('confirm-sheet').classList.contains('open')) {
      closeConfirm();
      return;
    }
    if (document.getElementById('wk-opt-sheet').classList.contains('open')) {
      closeWkOptSheet();
      return;
    }
    if (document.getElementById('gpu-uv-sheet').classList.contains('open')) {
      closeGpuUvSheet();
      return;
    }
    // 2. Close per-app subpage back to Tuning tab
    if (document.getElementById('subpage-hb-apps').classList.contains('open')) {
      closeHbAppsPage(true);
      return;
    }
    if (document.getElementById('subpage-wk-apps').classList.contains('open')) {
      closeWkAppsPage(true);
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
    langManual = true;
    localStorage.setItem('k618_lang', lang);
    applyI18n();
    if (lastCvStatus) renderCvDynamicStates(lastCvStatus, lastCvAdvInfo || {});
    if (lastWakeupData) applyWakeupUI(lastWakeupData);
    if (lastGpuUvData) applyGpuUvUI(lastGpuUvData);
    if (document.getElementById('confirm-sheet').classList.contains('open')) {
      document.getElementById('confirm-desc').textContent = t(confirmDescKey);
    }
    if (document.getElementById('subpage-hb-apps').classList.contains('open') && hbAppsCache.length) {
      renderHbApps(document.getElementById('hb-apps-search').value);
    }
    if (document.getElementById('subpage-wk-apps').classList.contains('open') && wkAppsCache.length) {
      renderWkApps(document.getElementById('wk-apps-search').value);
    }
    loadOverview();
    if (document.getElementById('tab-tuning').classList.contains('active')) loadTuning();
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

  bindResetConfirm('btn-sv-reset', 'confirm_sv_desc', async () => {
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
      const nightStart = cvParseHhmm(document.getElementById('cv-night-start'));
      const nightEnd = cvParseHhmm(document.getElementById('cv-night-end'));
      const nightEnable = document.getElementById('cv-night-enable').checked ? 1 : 0;
      const nightTarget = Number(document.getElementById('cv-night-target').value);
      if (nightStart === null || nightEnd === null) { toast(t('cv_err_night_time')); return; }
      if (nightStart === nightEnd) { toast(t('cv_err_night_same')); return; }
      if (!Number.isInteger(nightTarget) || nightTarget < 300 || nightTarget > 495) {
        toast(t('cv_err_night_target'));
        return;
      }
      const capMax = Number(document.getElementById('cv-cap-max').value) || 9100;
      const args = [
        `UFCS_ENABLE=${document.getElementById('cv-ufcs').checked ? 1 : 0}`,
        `PPS_ENABLE=${document.getElementById('cv-pps').checked ? 1 : 0}`,
        `PPS_55W_UNLOCK=${document.getElementById('cv-pps-55w').checked ? 1 : 0}`,
        `SHELL_TEMP_INJECT=${document.getElementById('cv-shell-inj').checked ? 1 : 0}`,
        `BYPASS_FORCE_BUCK=${document.getElementById('cv-force-buck').checked ? 1 : 0}`,
        `FULL_HOOK_ENABLE=${document.getElementById('cv-full-hook').checked ? 1 : 0}`,
        `LADDER_HOOK_ENABLE=${document.getElementById('cv-ladder-hook').checked ? 1 : 0}`,
        `THERMAL_TARGET=${Number(document.getElementById('cv-thermal').value) || 450}`,
        `NIGHT_THERMAL_ENABLE=${nightEnable}`,
        `NIGHT_THERMAL_START=${nightStart}`,
        `NIGHT_THERMAL_END=${nightEnd}`,
        `NIGHT_THERMAL_TARGET=${nightTarget}`,
        `CAP_MAX=${capMax}`,
        `UFCS_CAP_MAX=${capMax}`,
        `PPS_CAP_MAX=${Number(document.getElementById('cv-pps-max').value) || 5000}`,
        `SETPOINT=${Number(document.getElementById('cv-setpoint').value) || 4560}`
      ].join(' ');
      const res = await ctlKv(`cvchg set_conf ${args}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(cvSetConfError(res));
      toast(t('saved'));
      loadCharging();
    } catch (e) { toast(e.message); }
  });

  bindResetConfirm('btn-cv-reset', 'confirm_cv_desc', async () => {
    try {
      const defaults = 'UFCS_ENABLE=1 PPS_ENABLE=1 PPS_55W_UNLOCK=0 SHELL_TEMP_INJECT=1 BYPASS_FORCE_BUCK=1 FULL_HOOK_ENABLE=1 LADDER_HOOK_ENABLE=1 THERMAL_TARGET=450 NIGHT_THERMAL_ENABLE=0 NIGHT_THERMAL_START=2300 NIGHT_THERMAL_END=700 NIGHT_THERMAL_TARGET=380 CAP_MAX=9100 UFCS_CAP_MAX=9100 PPS_CAP_MAX=5000 SETPOINT=4560';
      await ctlJson('cvchg_toggle 1');
      const res = await ctlKv(`cvchg set_conf ${defaults}`);
      if (res.RESULT && res.RESULT !== 'ok') throw new Error(cvSetConfError(res));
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

  bindResetConfirm('btn-uv-restore', 'confirm_uv_desc', async () => {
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

  bindResetConfirm('btn-th-reset', 'confirm_th_desc', async () => {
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
        `recomp=${document.getElementById('tun-recomp')?.checked ? 1 : 0}`,
        `dedup=${document.getElementById('tun-dedup')?.checked ? 1 : 0}`,
        `watermark_scale_factor=${Number(document.getElementById('tun-wm').value) || 50}`,
        `vfs_cache_pressure=${Number(document.getElementById('tun-vfs').value) || 60}`,
        `dirty_ratio=${Number(document.getElementById('tun-dr').value) || 20}`,
        `dirty_background_ratio=${Number(document.getElementById('tun-dbr').value) || 5}`,
        `compaction_proactiveness=${Number(document.getElementById('tun-cp').value) || 0}`,
        `walt_opt=${document.getElementById('tun-walt')?.checked ? 1 : 0}`
      ].join(' ');
      await ctlJson(`tuning_set ${args}`);
      toast(t('saved'));
      loadOverview();
    } catch (e) { toast(e.message); }
  });

  bindResetConfirm('btn-tun-reset', 'confirm_tun_desc', async () => {
    try {
      await ctlJson('tuning_reset');
      toast(t('restored'));
      loadTuning();
    } catch (e) { toast(e.message); }
  });

  document.getElementById('wk-enable').addEventListener('change', async (e) => {
    const el = e.target;
    const want = el.checked ? 1 : 0;
    el.disabled = true;
    try {
      const d = await ctlJson(`wakeup_set enabled=${want}`);
      if (!d || !d.ok) throw new Error('failed');
      applyWakeupUI(d);
      toast(want ? t('wakeup_enabled_toast') : t('wakeup_disabled_toast'));
    } catch (_) {
      el.checked = !el.checked;
      toast(t('wakeup_failed'));
    } finally {
      el.disabled = false;
    }
  });

  document.getElementById('wk-lpm-enable').addEventListener('change', async (e) => {
    const el = e.target;
    const want = el.checked ? 1 : 0;
    el.disabled = true;
    try {
      const d = await ctlJson(`wakeup_set lpm_enable=${want}`);
      if (!d || !d.ok) throw new Error('failed');
      applyWakeupUI(d);
      toast(t('saved'));
    } catch (_) {
      el.checked = !el.checked;
      toast(t('wakeup_failed'));
    } finally {
      el.disabled = false;
    }
  });

  document.getElementById('btn-wk-refresh').addEventListener('click', () => loadWakeup(true));

  bindResetConfirm('btn-wk-reset', 'confirm_wk_desc', async () => {
    try {
      const d = await ctlJson('wakeup_reset');
      if (!d || !d.ok) throw new Error('failed');
      applyWakeupUI(d);
      if (wkAppsCache.length) {
        wkAppsCache.forEach((a) => { a.custom = 0; a.exempt = Number(a.builtin) === 1 ? 1 : 0; });
        renderWkApps(document.getElementById('wk-apps-search').value);
      }
      toast(t('wakeup_reset_toast'));
    } catch (_) { toast(t('wakeup_failed')); }
  });

  document.getElementById('btn-gpu-uv-apply').addEventListener('click', async () => {
    const step = Number(document.getElementById('gpu-uv-step').value);
    const boot = document.getElementById('gpu-uv-boot').checked ? 1 : 0;
    try {
      const d = await ctlJson(`gpu_uv_set step=${step} boot=${boot}`);
      if (!d || !d.ok) throw new Error('failed');
      applyGpuUvUI(d);
      if (step > 0) toast(t('gpu_uv_apply_toast').replace('{n}', String(step)));
      else toast(t('gpu_uv_stock_toast'));
    } catch (_) { toast(t('gpu_uv_failed')); }
  });

  bindResetConfirm('btn-gpu-uv-reset', 'confirm_gpu_uv_desc', async () => {
    try {
      const d = await ctlJson('gpu_uv_reset');
      if (!d || !d.ok) throw new Error('failed');
      applyGpuUvUI(d);
      toast(t('gpu_uv_reset_toast'));
    } catch (_) { toast(t('gpu_uv_failed')); }
  });

  // ---- Lightweight GPU-Composited Elastic Drag & Dock Lens (Zero rAF Jank) ----
  function rubberBand(delta, limit) {
    if (!delta) return 0;
    const sign = delta < 0 ? -1 : 1;
    const abs = Math.abs(delta);
    return sign * limit * (1 - Math.exp(-abs / (limit * 2.2)));
  }

  // LuckyTool-inspired Liquid Droplet Drag-Rebound on buttons (velocity squash/stretch + damped spring)
  const DRAG_SEL = '.btn, .icon-btn, .coui-select-btn, .tier-btn, .subpage-back, .sheet-opt, .confirm-pill, .slider-lock-btn';
  let dragEl = null, dragPid = -1, dragX0 = 0, dragY0 = 0, dragMoved = false;

  document.addEventListener('pointerdown', (e) => {
    const el = e.target && e.target.closest ? e.target.closest(DRAG_SEL) : null;
    if (!el || el.disabled) return;
    dragEl = el; dragPid = e.pointerId;
    dragX0 = e.clientX; dragY0 = e.clientY; dragMoved = false;
  }, { passive: true });

  document.addEventListener('pointermove', (e) => {
    if (!dragEl || e.pointerId !== dragPid) return;
    const rawX = e.clientX - dragX0, rawY = e.clientY - dragY0;
    if (!dragMoved && (Math.abs(rawX) > 4 || Math.abs(rawY) > 4)) {
      dragMoved = true;
      dragEl.style.transition = 'none';
      if (dragEl.classList.contains('icon-btn')) {
        try { dragEl.setPointerCapture(dragPid); } catch (_) {}
      }
    }
    if (!dragMoved) return;
    const isIcon = dragEl.classList.contains('icon-btn');
    const limX = isIcon ? 32 : 22, limY = isIcon ? 26 : 15;
    const dx = rubberBand(rawX, limX);
    const dy = rubberBand(rawY, limY);
    // Liquid jelly squash & stretch along drag axis (LuckyTool-style)
    const pullX = Math.abs(dx) / limX;
    const pullY = Math.abs(dy) / limY;
    const sx = 1.04 + pullX * 0.12 - pullY * 0.06;
    const sy = 1.04 + pullY * 0.12 - pullX * 0.06;
    dragEl.style.transform = `translate3d(${dx.toFixed(1)}px,${dy.toFixed(1)}px,0) scale(${sx.toFixed(3)},${sy.toFixed(3)})`;
  }, { passive: true });

  function endBtnDrag(e) {
    if (!dragEl || (e && e.pointerId !== dragPid)) return;
    const el = dragEl;
    if (dragMoved && el.classList.contains('icon-btn')) {
      try { el.releasePointerCapture(dragPid); } catch (_) {}
    }
    dragEl = null; dragPid = -1;
    if (dragMoved) {
      el.style.transition = 'transform 0.50s cubic-bezier(0.22, 1.52, 0.36, 1)';
      el.style.transform = '';
      setTimeout(() => { if (el) el.style.transition = ''; }, 520);
    }
  }
  document.addEventListener('pointerup', endBtnDrag, { passive: true });
  document.addEventListener('pointercancel', endBtnDrag, { passive: true });

  // LuckyTool-inspired Liquid Glass Dock (Zero-Flash, Zero-Backdrop-Realloc, 120fps GPU)
  let syncDockLens = () => {};
  (() => {
    const dock = document.getElementById('coui-tabbar');
    const lens = document.getElementById('tabbar-lens');
    if (!dock || !lens) return;
    const tabs = Array.from(dock.querySelectorAll('.tab-btn'));
    const tabNames = tabs.map((b) => b.getAttribute('data-tab'));

    function slotWidth() {
      return Math.max(1, (dock.clientWidth - 12) / tabs.length);
    }

    function setHoverIdx(idx) {
      tabs.forEach((b, i) => b.classList.toggle('lens-hover', i === idx));
    }

    function setLensPos(x, sx, sy) {
      lens.style.transform = `translate3d(${x.toFixed(1)}px,0,0) scale(${sx.toFixed(3)},${sy.toFixed(3)})`;
    }

    syncDockLens = (tabName, animate = true) => {
      const idx = Math.max(0, tabNames.indexOf(tabName));
      const targetX = idx * slotWidth();
      if (!animate) lens.classList.add('dragging');
      lens.classList.add('visible');
      lens.classList.remove('pressed');
      setHoverIdx(-1);
      setLensPos(targetX, 1, 1);
      if (!animate) requestAnimationFrame(() => lens.classList.remove('dragging'));
    };

    let dragging = false, moved = false, pid = -1, startX = 0, lastX = 0, lastT = 0, vel = 0;

    dock.addEventListener('pointerdown', (e) => {
      pid = e.pointerId; dragging = true; moved = false;
      startX = lastX = e.clientX; lastT = performance.now(); vel = 0;
      lens.classList.add('visible', 'pressed');
      // Keep lens at current active tab on down (no premature jump/flash on tap!)
      const curBtn = dock.querySelector('.tab-btn.active');
      const curIdx = Math.max(0, tabNames.indexOf(curBtn ? curBtn.getAttribute('data-tab') : 'overview'));
      setLensPos(curIdx * slotWidth(), 1.08, 1.05);
    });

    dock.addEventListener('pointermove', (e) => {
      if (!dragging || e.pointerId !== pid) return;
      const now = performance.now();
      const dt = Math.max(4, now - lastT);
      const dx = e.clientX - lastX;
      lastX = e.clientX; lastT = now;

      if (!moved && Math.abs(e.clientX - startX) > 6) {
        moved = true;
        lens.classList.add('dragging');
        try { dock.setPointerCapture(pid); } catch (_) {}
      }
      if (!moved) return;

      const rect = dock.getBoundingClientRect();
      const sw = slotWidth();
      const maxX = (tabs.length - 1) * sw;
      const rawX = e.clientX - rect.left - 6 - sw / 2;
      const clampedX = rawX < 0 ? rubberBand(rawX, 10) : (rawX > maxX ? maxX + rubberBand(rawX - maxX, 10) : rawX);
      const hoverIdx = Math.max(0, Math.min(tabs.length - 1, Math.round(clampedX / sw)));
      setHoverIdx(hoverIdx);

      // Velocity-driven liquid squash & stretch (only on lens, never mutating blurred dock)
      const instV = (dx / sw) / (dt / 1000);
      vel = vel * 0.55 + instV * 0.45;
      const vNorm = Math.min(1, Math.abs(vel) / 10);
      const sx = 1.12 + vNorm * 0.14;
      const sy = 1.06 - vNorm * 0.08;

      setLensPos(clampedX, sx, sy);
    });

    function endDockDrag(e) {
      if (!dragging || e.pointerId !== pid) return;
      dragging = false;
      try { dock.releasePointerCapture(pid); } catch (_) {}
      pid = -1;
      lens.classList.remove('dragging', 'pressed');
      setHoverIdx(-1);
      const rect = dock.getBoundingClientRect();
      const sw = slotWidth();
      const idx = Math.max(0, Math.min(tabs.length - 1, Math.floor((e.clientX - rect.left - 6) / sw)));
      const targetTab = tabNames[idx];
      // Handle both tap and drag in one place (zero double-firing / zero bounce-back flash!)
      suppressDockClick = true;
      setTimeout(() => { suppressDockClick = false; }, 160);
      const curBtn = dock.querySelector('.tab-btn.active');
      if (curBtn && curBtn.getAttribute('data-tab') !== targetTab) {
        switchTab(targetTab, true);
      } else {
        syncDockLens(targetTab, true);
      }
    }

    dock.addEventListener('pointerup', endDockDrag);
    dock.addEventListener('pointercancel', endDockDrag);
    window.addEventListener('resize', () => {
      const cur = dock.querySelector('.tab-btn.active');
      if (cur) syncDockLens(cur.getAttribute('data-tab'), false);
    });
    requestAnimationFrame(() => syncDockLens('overview', false));
  })();

  // ---- System Monet Dynamic Color (NoMount-style Android overlay lookup) ----
  function parseOverlayHex(str) {
    const m = String(str || '').match(/#(?:[0-9a-fA-F]{2})?([0-9a-fA-F]{6})\b/);
    return m ? ('#' + m[1].toLowerCase()) : null;
  }

  function contrastFg(hex) {
    const n = parseInt(hex.slice(1), 16);
    const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    return lum > 0.58 ? '#141416' : '#ffffff';
  }

  function applyMonetColors(pair) {
    if (!pair || !pair.light || !pair.dark) return;
    const root = document.documentElement.style;
    root.setProperty('--coui-monet-light', pair.light);
    root.setProperty('--coui-monet-fg-light', contrastFg(pair.light));
    root.setProperty('--coui-monet-dark', pair.dark);
    root.setProperty('--coui-monet-fg-dark', contrastFg(pair.dark));
  }

  try {
    const cached = JSON.parse(localStorage.getItem('k618_monet') || 'null');
    if (cached && cached.light && cached.dark) applyMonetColors(cached);
  } catch (_) {}

  async function syncSystemMonet() {
    try {
      const res = await execCmd(
        'cmd overlay lookup android android:color/system_accent1_600 2>/dev/null; echo "|"; cmd overlay lookup android android:color/system_accent1_200 2>/dev/null'
      );
      if (!res || !res.stdout) return;
      const parts = res.stdout.split('|');
      const light = parseOverlayHex(parts[0]);
      const dark = parseOverlayHex(parts[1]);
      if (light && dark) {
        const pair = { light, dark };
        applyMonetColors(pair);
        localStorage.setItem('k618_monet', JSON.stringify(pair));
      }
    } catch (_) {}
  }

  applyTheme();
  applyI18n();
  syncSystemMonet();
  tabLoadTs.overview = Date.now();
  loadOverview();
  setInterval(() => {
    if (document.getElementById('tab-overview').classList.contains('active')) {
      loadOverview();
    } else if (document.getElementById('tab-charging').classList.contains('active') && currentSessId === 'live') {
      loadChargeChart('live');
    }
  }, 5000);
})();
