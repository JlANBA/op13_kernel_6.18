/* SPDX-License-Identifier: GPL-2.0-only
 * k618_wakeup: minimal freestanding ARM64 wakeup suppressor and
 * background timerslack coalescer (M15 shell daemon replacement).
 *
 * Build (ARM64 static):
 *   clang --target=aarch64-linux-gnu -fuse-ld=lld -nostdlib -static -Os \
 *     -ffreestanding -fno-builtin -fno-stack-protector -Wl,--gc-sections -Wl,-s \
 *     -o addon/k618_addon/bin/k618_wakeup tools/k618_wakeup.c
 *
 * Runtime paths default to the module under /data/adb/modules/k618_kernel_tuning
 * (or derived from argv[0] / K618_MODDIR). For qemu-aarch64 tests, K618_MODDIR
 * overrides the module directory and K618_SYSROOT prefixes every /sys, /dev,
 * /proc and /data system path (do not set it on a real device).
 */
typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long u64;
typedef long i64;
typedef long ssize_t;
typedef unsigned long size_t;

#define AT_FDCWD         (-100)
#define O_RDONLY         0
#define O_WRONLY         1
#define O_CREAT          0100
#define O_TRUNC          01000
#define O_APPEND         02000
#define O_NONBLOCK       04000
#define O_DIRECTORY      040000

#define SYS_ioctl        29
#define SYS_mkdirat      34
#define SYS_unlinkat     35
#define SYS_renameat     38
#define SYS_openat       56
#define SYS_close        57
#define SYS_getdents64   61
#define SYS_read         63
#define SYS_write        64
#define SYS_ppoll        73
#define SYS_signalfd4    74
#define SYS_newfstatat   79
#define SYS_exit_group   94
#define SYS_clock_gettime 113
#define SYS_rt_sigprocmask 135
#define SYS_kill         129
#define SYS_getpid       172

#define SIG_BLOCK        0
#define SIG_HUP          1
#define SIG_INT          2
#define SIG_TERM         15
#define SFD_NONBLOCK     04000
#define SFD_CLOEXEC      02000000
#define POLLIN           0x0001

#define CLOCK_REALTIME   0
#define CLOCK_MONOTONIC  1

#define EINTR            4
#define ENOENT           2
#define EAGAIN           11

#define SLACK_FG_NS      50000ULL
#define DEF_LPM_ENABLE   1
#define DEF_SLACK_ON_MS  25
#define DEF_SLACK_OFF_MS 100
#define DEF_BUSY_THRESH  135
#define MIN_SLACK_ON_MS  10
#define MAX_SLACK_ON_MS  100
#define MIN_SLACK_OFF_MS 25
#define MAX_SLACK_OFF_MS 500
#define MIN_BUSY_THRESH  50
#define MAX_BUSY_THRESH  400
#define MAX_CUSTOM_EXEMPT 256
#define MAX_CUSTOM_LEN    95
#define MAX_PIDS         2048
#define MAX_CPAUSE       3
#define TBL_BITS         15
#define TBL_CAP          (1U << TBL_BITS)
#define TBL_MASK         (TBL_CAP - 1)
#define PCACHE_BITS      13
#define PCACHE_CAP       (1U << PCACHE_BITS)
#define PCACHE_MASK      (PCACHE_CAP - 1)

struct timespec { long tv_sec; long tv_nsec; };
struct pollfd { int fd; short events; short revents; };
struct kstat {
	u64 st_dev;
	u64 st_ino;
	u32 st_mode;
	u32 st_nlink;
	u32 st_uid;
	u32 st_gid;
	u64 st_rdev;
	u64 __pad1;
	i64 st_size;
	int st_blksize;
	int __pad2;
	i64 st_blocks;
	i64 st_atime;
	u64 st_atime_nsec;
	i64 st_mtime;
	u64 st_mtime_nsec;
	i64 st_ctime;
	u64 st_ctime_nsec;
	u32 __unused4;
	u32 __unused5;
};
struct file_sig { int valid; i64 sec; u64 nsec; };

static inline long sc1(long n, long a0)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8) : "memory");
	return x0;
}

static inline long sc2(long n, long a0, long a1)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	register long x1 __asm__("x1") = a1;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1) : "memory");
	return x0;
}

static inline long sc3(long n, long a0, long a1, long a2)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	register long x1 __asm__("x1") = a1;
	register long x2 __asm__("x2") = a2;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
	return x0;
}

static inline long sc4(long n, long a0, long a1, long a2, long a3)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	register long x1 __asm__("x1") = a1;
	register long x2 __asm__("x2") = a2;
	register long x3 __asm__("x3") = a3;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3) : "memory");
	return x0;
}

static inline long sc5(long n, long a0, long a1, long a2, long a3, long a4)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	register long x1 __asm__("x1") = a1;
	register long x2 __asm__("x2") = a2;
	register long x3 __asm__("x3") = a3;
	register long x4 __asm__("x4") = a4;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4) : "memory");
	return x0;
}

static size_t k_strlen(const char *s)
{
	size_t n = 0;
	while (s[n]) n++;
	return n;
}

static void k_memset(void *p, u8 v, size_t n)
{
	u8 *d = (u8 *)p;
	for (size_t i = 0; i < n; i++) d[i] = v;
}

static void k_strlcpy(char *dst, const char *src, size_t cap)
{
	size_t i = 0;
	if (!cap) return;
	while (i + 1 < cap && src[i]) { dst[i] = src[i]; i++; }
	dst[i] = 0;
}

static int k_strcmp(const char *a, const char *b)
{
	while (*a && *a == *b) { a++; b++; }
	return (int)(u8)*a - (int)(u8)*b;
}

static int k_strncmp(const char *a, const char *b, size_t n)
{
	size_t i;
	for (i = 0; i < n; i++) {
		if (a[i] != b[i] || !a[i]) return (int)(u8)a[i] - (int)(u8)b[i];
	}
	return 0;
}

static int k_isdigit(char c) { return c >= '0' && c <= '9'; }
static char k_lower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c; }

struct Buf { char *p; size_t cap; size_t len; };

static void b_init(struct Buf *b, char *p, size_t cap)
{
	b->p = p; b->cap = cap; b->len = 0;
	if (cap) p[0] = 0;
}

static void b_putc(struct Buf *b, char c)
{
	if (b->len + 1 < b->cap) {
		b->p[b->len++] = c;
		b->p[b->len] = 0;
	}
}

static void b_puts(struct Buf *b, const char *s)
{
	while (*s) b_putc(b, *s++);
}

static void b_putu(struct Buf *b, u64 v)
{
	char tmp[24];
	int n = 0;
	if (!v) { b_putc(b, '0'); return; }
	while (v && n < (int)sizeof(tmp)) { tmp[n++] = (char)('0' + (v % 10)); v /= 10; }
	while (n > 0) b_putc(b, tmp[--n]);
}

static long g_sysroot_len;
static long g_moddir_len;
static long g_proc_len;
static char g_proc_root[520];

static void join_path(char *dst, size_t cap, const char *a, const char *b)
{
	struct Buf x;
	b_init(&x, dst, cap);
	b_puts(&x, a);
	if (b && *b) {
		if (*b != '/' && x.len && x.p[x.len - 1] != '/') b_putc(&x, '/');
		b_puts(&x, b);
	}
}

static void proc_path_pid(char *dst, size_t cap, u32 pid, const char *suffix)
{
	struct Buf x;
	b_init(&x, dst, cap);
	b_puts(&x, g_proc_root);
	b_putc(&x, '/');
	b_putu(&x, pid);
	if (suffix) b_puts(&x, suffix);
}

static void proc_path_tid(char *dst, size_t cap, u32 pid, u32 tid)
{
	struct Buf x;
	(void)pid;
	b_init(&x, dst, cap);
	b_puts(&x, g_proc_root);
	b_putc(&x, '/');
	b_putu(&x, tid);
	b_puts(&x, "/timerslack_ns");
}

static int read_file_n(const char *path, char *buf, size_t cap)
{
	long fd = sc4(SYS_openat, AT_FDCWD, (long)path, O_RDONLY, 0);
	if (fd < 0) return -1;
	size_t n = 0;
	while (n + 1 < cap) {
		long r = sc3(SYS_read, fd, (long)(buf + n), (long)(cap - 1 - n));
		if (r == -EINTR) continue;
		if (r <= 0) break;
		n += (size_t)r;
	}
	sc1(SYS_close, fd);
	buf[n] = 0;
	return (int)n;
}

static int write_all_fd(long fd, const char *buf, size_t len)
{
	size_t done = 0;
	while (done < len) {
		long w = sc3(SYS_write, fd, (long)(buf + done), (long)(len - done));
		if (w == -EINTR) continue;
		if (w <= 0) return -1;
		done += (size_t)w;
	}
	return 0;
}

static int write_existing(const char *path, const char *data, size_t len)
{
	long fd = sc4(SYS_openat, AT_FDCWD, (long)path, O_WRONLY | O_TRUNC, 0);
	if (fd < 0) return -1;
	int rc = write_all_fd(fd, data, len);
	sc1(SYS_close, fd);
	return rc;
}

static int write_create(const char *path, const char *data, size_t len, int append)
{
	int flags = O_WRONLY | O_CREAT | O_TRUNC;
	if (append) flags = O_WRONLY | O_CREAT | O_APPEND;
	long fd = sc4(SYS_openat, AT_FDCWD, (long)path, flags, 0644);
	if (fd < 0) return -1;
	int rc = write_all_fd(fd, data, len);
	sc1(SYS_close, fd);
	return rc;
}

static int file_exists(const char *path)
{
	long fd = sc4(SYS_openat, AT_FDCWD, (long)path, O_RDONLY, 0);
	if (fd < 0) return 0;
	sc1(SYS_close, fd);
	return 1;
}

static int read_int_file(const char *path)
{
	char buf[64];
	int n = read_file_n(path, buf, sizeof(buf));
	if (n <= 0) return -1;
	int i = 0;
	while (i < n && (buf[i] == ' ' || buf[i] == '\t' || buf[i] == '\n' || buf[i] == '\r')) i++;
	if (i >= n || !k_isdigit(buf[i])) return -1;
	u64 v = 0;
	while (i < n && k_isdigit(buf[i])) { v = v * 10 + (u64)(buf[i] - '0'); i++; }
	return (int)v;
}

static void mkdir_if_needed(const char *path)
{
	sc3(SYS_mkdirat, AT_FDCWD, (long)path, 0755);
}

/* ---- runtime path state ---- */
static char g_moddir[512];
static char g_sysroot[512];
static char g_proc_stat_path[600];
static char g_lpm_path[600];
static char g_gpu_path[600];
static char g_scx_path[600];
static char g_backlight_dir[600];
static char g_cpu_online_path[600];
static char g_conf_path[2][600];
static char g_exempt_path[2][600];
static char g_pause_path[3][600];
static char g_status_path[600];
static char g_status_tmp_path[620];
static char g_pidfile_path[600];
static char g_log_path[600];
static char g_data_dir[600];
static char g_log_dir[600];
static char g_bg_path[4][600];
static char g_fg_path[5][600];

static char g_bl_path[640];
static int g_bl_path_set = 0;
static u32 g_self_pid = 0;
static int g_nproc = 1;
static int g_screen_on = 1;
static int g_transition_on = 0;
static int g_game = 0;
static u64 g_busy_x100 = 0;
static int g_gpu_busy = 0;
static int g_lpm_avail = 0;
static int g_lpm_state = -1;	/* -1 = unavailable/na */
static u64 g_cpu_prev_total = 0;
static u64 g_cpu_prev_idle = 0;
static u32 g_restored_pids = 0;
static u32 g_bg_procs = 0;
static u64 g_last_scan_ms = 0;
static char g_status_last[320];
static int g_enabled = 1;
static int g_lpm_enable = DEF_LPM_ENABLE;
static int g_slack_on_ms = DEF_SLACK_ON_MS;
static int g_slack_off_ms = DEF_SLACK_OFF_MS;
static int g_busy_thresh = DEF_BUSY_THRESH;
static u64 g_slack_on_ns = (u64)DEF_SLACK_ON_MS * 1000000ULL;
static u64 g_slack_off_ns = (u64)DEF_SLACK_OFF_MS * 1000000ULL;
static struct file_sig g_sig_conf[2];
static struct file_sig g_sig_exempt[2];
static char g_custom_exempt[MAX_CUSTOM_EXEMPT][MAX_CUSTOM_LEN + 1];
static int g_custom_exempt_n = 0;

static void make_sys(char *dst, size_t cap, const char *suffix)
{
	if (g_sysroot_len)
		join_path(dst, cap, g_sysroot, suffix);
	else
		k_strlcpy(dst, suffix, cap);
}

static void make_mod(char *dst, size_t cap, const char *suffix)
{
	join_path(dst, cap, g_moddir, suffix);
}

static const char *env_value(char **envp, const char *name, size_t nlen)
{
	if (!envp) return 0;
	for (int i = 0; envp[i]; i++) {
		if (k_strncmp(envp[i], name, nlen) == 0 && envp[i][nlen] == '=')
			return envp[i] + nlen + 1;
	}
	return 0;
}

static void derive_moddir(const char *argv0)
{
	const char *suf = "/bin/k618_wakeup";
	size_t alen = argv0 ? k_strlen(argv0) : 0;
	size_t slen = k_strlen(suf);
	if (alen > slen && k_strcmp(argv0 + alen - slen, suf) == 0) {
		size_t n = alen - slen;
		if (n >= sizeof(g_moddir)) n = sizeof(g_moddir) - 1;
		for (size_t i = 0; i < n; i++) g_moddir[i] = argv0[i];
		g_moddir[n] = 0;
		return;
	}
	k_strlcpy(g_moddir, "/data/adb/modules/k618_kernel_tuning", sizeof(g_moddir));
}

static void strip_trailing_slash(char *s)
{
	size_t n = k_strlen(s);
	while (n > 1 && s[n - 1] == '/') s[--n] = 0;
}

static void init_paths(const char *argv0, char **envp)
{
	const char *v;
	k_strlcpy(g_moddir, "", sizeof(g_moddir));
	v = env_value(envp, "K618_MODDIR", 11);
	if (!v || !*v) v = env_value(envp, "MODDIR", 6);
	if (v && *v) k_strlcpy(g_moddir, v, sizeof(g_moddir));
	else derive_moddir(argv0);
	strip_trailing_slash(g_moddir);
	g_moddir_len = (long)k_strlen(g_moddir);

	v = env_value(envp, "K618_SYSROOT", 12);
	if (!v || !*v) v = env_value(envp, "K618_TEST_ROOT", 14);
	if (v && *v && k_strcmp(v, "/") != 0) k_strlcpy(g_sysroot, v, sizeof(g_sysroot));
	else g_sysroot[0] = 0;
	strip_trailing_slash(g_sysroot);
	g_sysroot_len = (long)k_strlen(g_sysroot);

	make_sys(g_proc_root, sizeof(g_proc_root), "/proc");
	g_proc_len = (long)k_strlen(g_proc_root);
	make_sys(g_proc_stat_path, sizeof(g_proc_stat_path), "/proc/stat");
	make_sys(g_lpm_path, sizeof(g_lpm_path), "/sys/devices/system/cpu/qcom_lpm/parameters/prediction_disabled");
	make_sys(g_gpu_path, sizeof(g_gpu_path), "/sys/class/kgsl/kgsl-3d0/gpu_busy_percentage");
	make_sys(g_scx_path, sizeof(g_scx_path), "/proc/sys/hmbird_II/scx_enabled");
	make_sys(g_backlight_dir, sizeof(g_backlight_dir), "/sys/class/backlight");
	make_sys(g_cpu_online_path, sizeof(g_cpu_online_path), "/sys/devices/system/cpu/online");

	make_mod(g_conf_path[0], sizeof(g_conf_path[0]), "/data/k618_wakeup.conf");
	make_mod(g_conf_path[1], sizeof(g_conf_path[1]), "/k618_wakeup.conf");
	make_mod(g_exempt_path[0], sizeof(g_exempt_path[0]), "/data/k618_wakeup_exempt.list");
	make_mod(g_exempt_path[1], sizeof(g_exempt_path[1]), "/k618_wakeup_exempt.list");
	make_mod(g_pause_path[0], sizeof(g_pause_path[0]), "/.wakeup_paused");
	make_mod(g_pause_path[1], sizeof(g_pause_path[1]), "/.wakeup_pause");
	make_sys(g_pause_path[2], sizeof(g_pause_path[2]), "/data/adb/chaos/m15.pause");
	make_sys(g_status_path, sizeof(g_status_path), "/dev/.k618_wakeup.status");
	{
		struct Buf sb;
		b_init(&sb, g_status_tmp_path, sizeof(g_status_tmp_path));
		b_puts(&sb, g_status_path);
		b_puts(&sb, ".tmp");
	}
	make_mod(g_pidfile_path, sizeof(g_pidfile_path), "/.wakeup_daemon.pid");
	make_mod(g_data_dir, sizeof(g_data_dir), "/data");
	make_mod(g_log_dir, sizeof(g_log_dir), "/data/logs");
	make_mod(g_log_path, sizeof(g_log_path), "/data/logs/k618.log");

	make_sys(g_bg_path[0], sizeof(g_bg_path[0]), "/dev/cpuctl/background/cgroup.procs");
	make_sys(g_bg_path[1], sizeof(g_bg_path[1]), "/dev/cpuctl/l-background/cgroup.procs");
	make_sys(g_bg_path[2], sizeof(g_bg_path[2]), "/dev/cpuctl/restricted-background/cgroup.procs");
	make_sys(g_bg_path[3], sizeof(g_bg_path[3]), "/dev/cpuctl/log/cgroup.procs");
	make_sys(g_fg_path[0], sizeof(g_fg_path[0]), "/dev/cpuctl/top-app/cgroup.procs");
	make_sys(g_fg_path[1], sizeof(g_fg_path[1]), "/dev/cpuctl/foreground/cgroup.procs");
	make_sys(g_fg_path[2], sizeof(g_fg_path[2]), "/dev/cpuctl/display/cgroup.procs");
	make_sys(g_fg_path[3], sizeof(g_fg_path[3]), "/dev/cpuctl/touch/cgroup.procs");
	make_sys(g_fg_path[4], sizeof(g_fg_path[4]), "/dev/cpuctl/camera-daemon/cgroup.procs");
}

/* ---- time/log helpers ---- */
static u64 now_ms(void)
{
	struct timespec ts;
	if (sc2(SYS_clock_gettime, CLOCK_MONOTONIC, (long)&ts) < 0)
		return 0;
	return (u64)ts.tv_sec * 1000ULL + (u64)(ts.tv_nsec / 1000000L);
}

static void fmt_utc(char *out, size_t cap)
{
	struct timespec ts;
	long sec = 0;
	if (sc2(SYS_clock_gettime, CLOCK_REALTIME, (long)&ts) == 0) sec = ts.tv_sec;
	long days = sec / 86400;
	long rem = sec % 86400;
	if (rem < 0) { rem += 86400; days--; }
	long z = days + 719468;
	long era = (z >= 0 ? z : z - 146096) / 146097;
	unsigned long doe = (unsigned long)(z - era * 146097);
	unsigned long yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
	unsigned long doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
	unsigned long mp = (5 * doy + 2) / 153;
	unsigned long d = doy - (153 * mp + 2) / 5 + 1;
	unsigned long m = mp + (mp < 10 ? 3 : (unsigned long)-9);
	long hh = rem / 3600;
	long mm = (rem % 3600) / 60;
	long ss = rem % 60;
	struct Buf b;
	b_init(&b, out, cap);
	if (m < 10) b_putc(&b, '0');
	b_putu(&b, m); b_putc(&b, '-');
	if (d < 10) b_putc(&b, '0');
	b_putu(&b, d); b_putc(&b, ' ');
	if (hh < 10) b_putc(&b, '0');
	b_putu(&b, (u64)hh); b_putc(&b, ':');
	if (mm < 10) b_putc(&b, '0');
	b_putu(&b, (u64)mm); b_putc(&b, ':');
	if (ss < 10) b_putc(&b, '0');
	b_putu(&b, (u64)ss);
}

static void log_line(const char *msg)
{
	char ts[32];
	char line[512];
	fmt_utc(ts, sizeof(ts));
	struct Buf b;
	b_init(&b, line, sizeof(line));
	b_puts(&b, "["); b_puts(&b, ts); b_puts(&b, "] ");
	b_puts(&b, msg);
	b_putc(&b, '\n');
	mkdir_if_needed(g_data_dir);
	mkdir_if_needed(g_log_dir);
	write_create(g_log_path, b.p, b.len, 1);
}

static void log_event(int reason)
{
	struct Buf b;
	char line[512];
	b_init(&b, line, sizeof(line));
	if (reason == 2) {
		b_puts(&b, "wakeup paused: restored prediction_disabled=0 and timerslack=50000");
	} else if (reason == 3) {
		b_puts(&b, "wakeup daemon stopped (pid=");
		b_putu(&b, g_self_pid);
		b_puts(&b, "): disabled by config; restored prediction_disabled=0 and timerslack=50000");
	} else {
		b_puts(&b, "wakeup daemon stopped (pid=");
		b_putu(&b, g_self_pid);
		b_puts(&b, "): restored prediction_disabled=0 and timerslack=50000");
	}
	log_line(b.p);
}

/* ---- signals: signalfd + ppoll (no handlers / no restorer) ---- */
static long g_sfd = -1;
static volatile int g_stop = 0;

static int setup_signals(void)
{
	unsigned long mask = (1UL << (SIG_HUP - 1)) | (1UL << (SIG_INT - 1)) | (1UL << (SIG_TERM - 1));
	long r = sc4(SYS_rt_sigprocmask, SIG_BLOCK, (long)&mask, 0, 8);
	if (r < 0) return -1;
	long fd = sc4(SYS_signalfd4, -1, (long)&mask, 8, SFD_NONBLOCK | SFD_CLOEXEC);
	if (fd < 0) return -1;
	g_sfd = fd;
	return 0;
}

static int wait_ms_or_signal(int ms)
{
	struct timespec ts;
	struct pollfd p;
	ts.tv_sec = ms / 1000;
	ts.tv_nsec = (long)(ms % 1000) * 1000000L;
	p.fd = (int)g_sfd;
	p.events = POLLIN;
	p.revents = 0;
	long r = sc5(SYS_ppoll, (long)&p, 1, (long)&ts, 0, 8);
	if (r > 0) {
		u8 sb[128];
		for (;;) {
			long n = sc3(SYS_read, g_sfd, (long)sb, sizeof(sb));
			if (n == 128) {
				u32 signo = (u32)sb[0] | ((u32)sb[1] << 8) | ((u32)sb[2] << 16) | ((u32)sb[3] << 24);
				if (signo == SIG_HUP || signo == SIG_INT || signo == SIG_TERM) g_stop = 1;
			} else {
				break;
			}
		}
		return 1;
	}
	if (r == -EINTR) return 0;
	return 0;
}

static int read_screen_on(void);

/* Zero-overhead screen-off wait: ppoll on signalfd + read-only /dev/input/event*
 * (NO EVIOCGRAB) so power-button / tap-to-wake / FOD immediately wakes us (<25ms)
 * to restore qcom_lpm prediction_disabled=0 before Lockscreen Island renders. */
static int wait_screen_off_or_signal(int ms)
{
	struct pollfd pfds[18];
	int nfd = 0;
	pfds[nfd].fd = (int)g_sfd;
	pfds[nfd].events = POLLIN;
	pfds[nfd].revents = 0;
	nfd++;

	for (int i = 0; i < 16 && nfd < 17; i++) {
		char path[32];
		char *p = path;
		const char *pre = "/dev/input/event";
		while (*pre) *p++ = *pre++;
		if (i >= 10) *p++ = (char)('0' + (i / 10));
		*p++ = (char)('0' + (i % 10));
		*p = 0;
		long fd = sc4(SYS_openat, AT_FDCWD, (long)path, O_RDONLY | O_NONBLOCK, 0);
		if (fd < 0) continue;
		pfds[nfd].fd = (int)fd;
		pfds[nfd].events = POLLIN;
		pfds[nfd].revents = 0;
		nfd++;
	}

	struct timespec ts;
	ts.tv_sec = ms / 1000;
	ts.tv_nsec = (long)(ms % 1000) * 1000000L;
	long r = sc5(SYS_ppoll, (long)pfds, nfd, (long)&ts, 0, 8);
	int sig_hit = 0;
	int input_hit = 0;
	if (r > 0) {
		if (pfds[0].revents & POLLIN) {
			u8 sb[128];
			for (;;) {
				long n = sc3(SYS_read, g_sfd, (long)sb, sizeof(sb));
				if (n == 128) {
					u32 signo = (u32)sb[0] | ((u32)sb[1] << 8) | ((u32)sb[2] << 16) | ((u32)sb[3] << 24);
					if (signo == SIG_HUP || signo == SIG_INT || signo == SIG_TERM) g_stop = 1;
				} else {
					break;
				}
			}
			sig_hit = 1;
		}
		u8 drain[256];
		for (int i = 1; i < nfd; i++) {
			if (pfds[i].revents & POLLIN) {
				input_hit = 1;
				while (sc3(SYS_read, pfds[i].fd, (long)drain, sizeof(drain)) > 0) {}
			}
		}
	}
	for (int i = 1; i < nfd; i++) sc1(SYS_close, pfds[i].fd);

	if (input_hit && !g_stop) {
		/* Backlight may rise 30-250ms after power key / double-tap; poll briefly */
		for (int k = 0; k < 16 && !g_stop; k++) {
			if (read_screen_on()) break;
			if (wait_ms_or_signal(25) && g_stop) return 1;
		}
	}
	return sig_hit;
}

/* ---- config / custom whitelist / hot reload ---- */
static int parse_int_val(const char *buf, int s, int e, int *out)
{
	while (s < e && (buf[s] == ' ' || buf[s] == '\t')) s++;
	if (s >= e || !k_isdigit(buf[s])) return 0;
	u64 v = 0;
	while (s < e && k_isdigit(buf[s])) {
		v = v * 10 + (u64)(buf[s] - '0');
		if (v > 1000000ULL) v = 1000000ULL;
		s++;
	}
	*out = (int)v;
	return 1;
}

static int clamp_int(int v, int lo, int hi)
{
	if (v < lo) return lo;
	if (v > hi) return hi;
	return v;
}

static void parse_conf_file_full(const char *path)
{
	char buf[2048];
	int n = read_file_n(path, buf, sizeof(buf));
	if (n <= 0) return;
	int i = 0;
	while (i < n) {
		int ls = i;
		while (i < n && buf[i] != '\n' && buf[i] != '\r') i++;
		int le = i;
		while (i < n && (buf[i] == '\n' || buf[i] == '\r')) i++;
		while (ls < le && (buf[ls] == ' ' || buf[ls] == '\t')) ls++;
		if (ls < le && buf[ls] == '#') continue;
		int eq = -1;
		for (int p = ls; p < le; p++) {
			if (buf[p] == '=') { eq = p; break; }
		}
		if (eq <= ls) continue;
		int ks = ls, ke = eq, vs = eq + 1, ve = le;
		while (ke > ks && (buf[ke - 1] == ' ' || buf[ke - 1] == '\t')) ke--;
		int klen = ke - ks;
		int v;
		if (klen == 13 && k_strncmp(buf + ks, "WAKEUP_ENABLE", 13) == 0) {
			if (parse_int_val(buf, vs, ve, &v)) g_enabled = clamp_int(v, 0, 1);
		} else if (klen == 17 && k_strncmp(buf + ks, "WAKEUP_LPM_ENABLE", 17) == 0) {
			if (parse_int_val(buf, vs, ve, &v)) g_lpm_enable = clamp_int(v, 0, 1);
		} else if (klen == 18 && k_strncmp(buf + ks, "WAKEUP_SLACK_ON_MS", 18) == 0) {
			if (parse_int_val(buf, vs, ve, &v)) g_slack_on_ms = clamp_int(v, MIN_SLACK_ON_MS, MAX_SLACK_ON_MS);
		} else if (klen == 19 && k_strncmp(buf + ks, "WAKEUP_SLACK_OFF_MS", 19) == 0) {
			if (parse_int_val(buf, vs, ve, &v)) g_slack_off_ms = clamp_int(v, MIN_SLACK_OFF_MS, MAX_SLACK_OFF_MS);
		} else if (klen == 18 && k_strncmp(buf + ks, "WAKEUP_BUSY_THRESH", 18) == 0) {
			if (parse_int_val(buf, vs, ve, &v)) g_busy_thresh = clamp_int(v, MIN_BUSY_THRESH, MAX_BUSY_THRESH);
		}
	}
}

static void load_wakeup_config(void)
{
	g_enabled = 1;
	g_lpm_enable = DEF_LPM_ENABLE;
	g_slack_on_ms = DEF_SLACK_ON_MS;
	g_slack_off_ms = DEF_SLACK_OFF_MS;
	g_busy_thresh = DEF_BUSY_THRESH;
	parse_conf_file_full(g_conf_path[1]);
	parse_conf_file_full(g_conf_path[0]);
	g_slack_on_ns = (u64)g_slack_on_ms * 1000000ULL;
	g_slack_off_ns = (u64)g_slack_off_ms * 1000000ULL;
}

static void load_custom_exempt(void)
{
	g_custom_exempt_n = 0;
	for (int fi = 0; fi < 2; fi++) {
		char buf[16384];
		int n = read_file_n(g_exempt_path[fi], buf, sizeof(buf));
		if (n <= 0) continue;
		int i = 0;
		while (i < n && g_custom_exempt_n < MAX_CUSTOM_EXEMPT) {
			int ls = i;
			while (i < n && buf[i] != '\n' && buf[i] != '\r') i++;
			int le = i;
			while (i < n && (buf[i] == '\n' || buf[i] == '\r')) i++;
			while (ls < le && (buf[ls] == ' ' || buf[ls] == '\t')) ls++;
			while (le > ls && (buf[le - 1] == ' ' || buf[le - 1] == '\t')) le--;
			if (ls >= le || buf[ls] == '#') continue;
			int len = le - ls;
			if (len > MAX_CUSTOM_LEN) len = MAX_CUSTOM_LEN;
			char tmp[MAX_CUSTOM_LEN + 1];
			for (int j = 0; j < len; j++) tmp[j] = k_lower(buf[ls + j]);
			tmp[len] = 0;
			int dup = 0;
			for (int j = 0; j < g_custom_exempt_n; j++) {
				if (k_strcmp(g_custom_exempt[j], tmp) == 0) { dup = 1; break; }
			}
			if (!dup) {
				k_strlcpy(g_custom_exempt[g_custom_exempt_n], tmp, sizeof(g_custom_exempt[0]));
				g_custom_exempt_n++;
			}
		}
	}
}

static void stat_sig(const char *path, struct file_sig *out)
{
	struct kstat st;
	k_memset(&st, 0, sizeof(st));
	long r = sc4(SYS_newfstatat, AT_FDCWD, (long)path, (long)&st, 0);
	if (r == 0) {
		out->valid = 1;
		out->sec = st.st_mtime;
		out->nsec = st.st_mtime_nsec;
	} else {
		out->valid = 0;
		out->sec = 0;
		out->nsec = 0;
	}
}

static int sig_equal(const struct file_sig *a, const struct file_sig *b)
{
	return a->valid == b->valid && (!a->valid || (a->sec == b->sec && a->nsec == b->nsec));
}

static void snapshot_reload_sigs(void)
{
	for (int i = 0; i < 2; i++) {
		stat_sig(g_conf_path[i], &g_sig_conf[i]);
		stat_sig(g_exempt_path[i], &g_sig_exempt[i]);
	}
}

static int reload_sigs_changed(void)
{
	struct file_sig c0, c1, e0, e1;
	stat_sig(g_conf_path[0], &c0);
	stat_sig(g_conf_path[1], &c1);
	stat_sig(g_exempt_path[0], &e0);
	stat_sig(g_exempt_path[1], &e1);
	int changed = !sig_equal(&c0, &g_sig_conf[0]) || !sig_equal(&c1, &g_sig_conf[1]) ||
		      !sig_equal(&e0, &g_sig_exempt[0]) || !sig_equal(&e1, &g_sig_exempt[1]);
	if (changed) {
		g_sig_conf[0] = c0; g_sig_conf[1] = c1;
		g_sig_exempt[0] = e0; g_sig_exempt[1] = e1;
	}
	return changed;
}

static int wakeup_paused(void)
{
	for (int i = 0; i < MAX_CPAUSE; i++) {
		if (file_exists(g_pause_path[i])) return 1;
	}
	return 0;
}

static int lpm_read_init(void)
{
	int v = read_int_file(g_lpm_path);
	if (v == 0 || v == 1) { g_lpm_avail = 1; g_lpm_state = v; }
	else { g_lpm_avail = 0; g_lpm_state = -1; }
	return g_lpm_state;
}

static int lpm_set(int val)
{
	const char *s = val ? "1\n" : "0\n";
	if (write_existing(g_lpm_path, s, 2) == 0) {
		g_lpm_avail = 1;
		g_lpm_state = val;
		return 0;
	}
	return -1;
}

static u32 read_decimal_file_u32(const char *path)
{
	char buf[64];
	int n = read_file_n(path, buf, sizeof(buf));
	if (n <= 0) return 0;
	u32 v = 0;
	for (int i = 0; i < n; i++) {
		if (!k_isdigit(buf[i])) break;
		v = v * 10 + (u32)(buf[i] - '0');
	}
	return v;
}

static void write_pidfile(void)
{
	char buf[32];
	struct Buf b;
	b_init(&b, buf, sizeof(buf));
	b_putu(&b, g_self_pid);
	b_putc(&b, '\n');
	write_create(g_pidfile_path, b.p, b.len, 0);
}

static void remove_own_pidfile(void)
{
	u32 p = read_decimal_file_u32(g_pidfile_path);
	if (p == g_self_pid && p > 1)
		sc3(SYS_unlinkat, AT_FDCWD, (long)g_pidfile_path, 0);
}

static void write_status_ex(int m15, int paused, int target_ms, int bg_procs,
			    int coalesced, int force)
{
	char line[320];
	struct Buf b;
	int lpm = (g_lpm_state == 0 || g_lpm_state == 1) ? g_lpm_state : -1;
	b_init(&b, line, sizeof(line));
	b_puts(&b, "m15="); b_putu(&b, (u64)m15);
	b_puts(&b, " paused="); b_putu(&b, (u64)paused);
	b_puts(&b, " lpm_pred_dis=");
	if (lpm < 0) b_puts(&b, "na"); else b_putu(&b, (u64)lpm);
	b_puts(&b, " screen_on="); b_putu(&b, (u64)(g_screen_on ? 1 : 0));
	b_puts(&b, " game="); b_putu(&b, (u64)(g_game ? 1 : 0));
	b_puts(&b, " busy_x100="); b_putu(&b, g_busy_x100);
	b_puts(&b, " bg_procs="); b_putu(&b, (u64)bg_procs);
	b_puts(&b, " target_slack_ms="); b_putu(&b, (u64)target_ms);
	b_puts(&b, " coalesced_tids="); b_putu(&b, (u64)coalesced);
	b_puts(&b, " restored_pids="); b_putu(&b, (u64)g_restored_pids);
	b_putc(&b, '\n');
	if (!force && k_strcmp(line, g_status_last) == 0) return;
	if (write_create(g_status_tmp_path, b.p, b.len, 0) == 0) {
		sc4(SYS_renameat, AT_FDCWD, (long)g_status_tmp_path, AT_FDCWD, (long)g_status_path);
	}
	k_strlcpy(g_status_last, line, sizeof(g_status_last));
}

static void write_status_now(int force, int bg_procs, int coalesced)
{
	int target = g_screen_on ? g_slack_on_ms : g_slack_off_ms;
	write_status_ex(1, 0, target, bg_procs, coalesced, force);
}

/* ---- PID whitelist cache (35+ shell list exemption substrings) ---- */
struct pc_ent { u32 pid; u8 valid; u8 exempt; };
static struct pc_ent g_pcache[PCACHE_CAP];

static const char *const g_exempt_substrings[] = {
	"system_server", "surfaceflinger", "audioserver", "cameraserver",
	"media", "audio", "bluetooth", "nfc", "telecom", "phone",
	"clock", "alarm", "timer", "nekohasekai", "sing-box", "clash",
	"v2ray", "mihomo", "wireguard", "tencent.mm", "tencent.mobile",
	"mobileqq", "wechat", "telegram", "whatsapp", "discord", "slack",
	"chaos", "cache_ext", "io_prefetch", "adbd", "logd", "k618",
	"cvchg", "uvctl", "hmbird", "cgr_npu",
	"hostapd", "dnsmasq", "tethering", "networkstack", "netd", "wpa_supplicant",
	"heytap.mcs", "ims", "gnss", "biometrics", "fingerprint", "inputmethod",
	"composer", "carlink", "oplus.cosa", "amap", "baidumap",
	"oplus.screenshot", "android.systemui", "android.launcher",
	"oplus.exsystemservice", "oplus.gesture",
	"oplus.notificationmanager", "oplus.pantanal", "coloros.sceneservice",
	"oplus.aod", "oplus.screenrecorder", "oplus.securitykeyboard",
	"oplus.melody", "oplus.games", "heytap.speechassist", "oplus.sos"
};

static struct pc_ent *pc_find(u32 pid, int create)
{
	u32 h = (pid * 2654435761u) & PCACHE_MASK;
	for (u32 i = 0; i < PCACHE_CAP; i++) {
		u32 idx = (h + i) & PCACHE_MASK;
		struct pc_ent *e = &g_pcache[idx];
		if (!e->valid) {
			if (!create) return 0;
			e->valid = 1; e->pid = pid; e->exempt = 0;
			return e;
		}
		if (e->pid == pid) return e;
	}
	return 0;
}

static int contains_ci_lower(const char *hay, const char *needle)
{
	size_t nlen = k_strlen(needle);
	if (!nlen) return 1;
	for (size_t i = 0; hay[i]; i++) {
		size_t j = 0;
		while (j < nlen && hay[i + j] && hay[i + j] == needle[j]) j++;
		if (j == nlen) return 1;
	}
	return 0;
}

static int pid_is_exempt(u32 pid)
{
	struct pc_ent *e = pc_find(pid, 0);
	if (e) return e->exempt ? 1 : 0;
	char path[600];
	char comm[256];
	char cmd[3584];
	char combined[4096];
	int cn = 0;
	proc_path_pid(path, sizeof(path), pid, "/comm");
	int rn = read_file_n(path, comm, sizeof(comm));
	if (rn > 0) {
		while (rn > 0 && (comm[rn - 1] == '\n' || comm[rn - 1] == '\r')) rn--;
		comm[rn] = 0;
	} else {
		comm[0] = 0; rn = 0;
	}
	proc_path_pid(path, sizeof(path), pid, "/cmdline");
	int mn = read_file_n(path, cmd, sizeof(cmd));
	if (mn < 0) mn = 0;
	struct Buf b;
	b_init(&b, combined, sizeof(combined));
	for (int i = 0; i < rn; i++) b_putc(&b, k_lower(comm[i]));
	if (rn > 0) b_putc(&b, ' ');
	for (int i = 0; i < mn; i++) {
		char c = cmd[i];
		b_putc(&b, c ? k_lower(c) : ' ');
	}
	cn = (int)b.len;
	if (cn <= 1) {
		e = pc_find(pid, 1);
		if (e) { e->exempt = 1; }
		return 1;
	}
	int exempt = 0;
	for (size_t i = 0; i < sizeof(g_exempt_substrings) / sizeof(g_exempt_substrings[0]); i++) {
		if (contains_ci_lower(combined, g_exempt_substrings[i])) { exempt = 1; break; }
	}
	if (!exempt) {
		for (int i = 0; i < g_custom_exempt_n; i++) {
			if (contains_ci_lower(combined, g_custom_exempt[i])) { exempt = 1; break; }
		}
	}
	e = pc_find(pid, 1);
	if (e) e->exempt = (u8)exempt;
	return exempt;
}

/* ---- managed threads: open-addressing hash tables (double buffered) ---- */
struct t_ent { u32 tid; u32 pid; u64 applied; };
static struct t_ent g_tbl_a[TBL_CAP];
static struct t_ent g_tbl_b[TBL_CAP];
static struct t_ent *g_tbl_cur = g_tbl_a;
static struct t_ent *g_tbl_nxt = g_tbl_b;
static u32 g_cur_count = 0;

static inline u32 hash_tid(u32 tid) { return (tid * 2654435761u) & TBL_MASK; }

static struct t_ent *tbl_find(struct t_ent *tab, u32 tid)
{
	u32 h = hash_tid(tid);
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &tab[(h + i) & TBL_MASK];
		if (!e->tid) return 0;
		if (e->tid == tid) return e;
	}
	return 0;
}

static int tbl_insert(struct t_ent *tab, u32 tid, u32 pid, u64 applied)
{
	u32 h = hash_tid(tid);
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &tab[(h + i) & TBL_MASK];
		if (!e->tid) {
			e->tid = tid; e->pid = pid; e->applied = applied;
			return 1;
		}
		if (e->tid == tid) {
			e->pid = pid; e->applied = applied;
			return 0;
		}
	}
	return 0;
}

static int write_timerslack(u32 pid, u32 tid, u64 ns)
{
	char path[640];
	char buf[32];
	struct Buf b;
	proc_path_tid(path, sizeof(path), pid, tid);
	b_init(&b, buf, sizeof(buf));
	b_putu(&b, ns);
	b_putc(&b, '\n');
	return write_existing(path, b.p, b.len);
}

static int restore_pid_threads(u32 pid)
{
	int restored = 0;
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &g_tbl_cur[i];
		if (!e->tid || e->pid != pid) continue;
		if (write_timerslack(pid, e->tid, SLACK_FG_NS) == 0) {
			e->applied = SLACK_FG_NS;
			restored++;
		}
	}
	return restored;
}

static void restore_all_managed(void)
{
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &g_tbl_cur[i];
		if (!e->tid) continue;
		(void)write_timerslack(e->pid, e->tid, SLACK_FG_NS);
		e->applied = SLACK_FG_NS;
	}
}

static u32 count_unique_table_pids(struct t_ent *tab)
{
	u32 pids[512];
	int n = 0;
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &tab[i];
		if (!e->tid) continue;
		int seen = 0;
		for (int j = 0; j < n; j++) {
			if (pids[j] == e->pid) { seen = 1; break; }
		}
		if (!seen && n < 512) pids[n++] = e->pid;
	}
	return (u32)n;
}

static void purge_exempt_managed(void)
{
	k_memset(g_tbl_nxt, 0, sizeof(g_tbl_a));
	u32 nxt_count = 0;
	u32 restored[512];
	int restored_n = 0;
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &g_tbl_cur[i];
		if (!e->tid) continue;
		if (pid_is_exempt(e->pid)) {
			(void)write_timerslack(e->pid, e->tid, SLACK_FG_NS);
			int seen = 0;
			for (int j = 0; j < restored_n; j++) {
				if (restored[j] == e->pid) { seen = 1; break; }
			}
			if (!seen && restored_n < 512) restored[restored_n++] = e->pid;
			continue;
		}
		if (tbl_insert(g_tbl_nxt, e->tid, e->pid, e->applied)) nxt_count++;
	}
	struct t_ent *tmp = g_tbl_cur;
	g_tbl_cur = g_tbl_nxt;
	g_tbl_nxt = tmp;
	g_cur_count = nxt_count;
	g_bg_procs = count_unique_table_pids(g_tbl_cur);
	g_restored_pids += (u32)restored_n;
}

static void retarget_managed(u64 target)
{
	for (u32 i = 0; i < TBL_CAP; i++) {
		struct t_ent *e = &g_tbl_cur[i];
		if (!e->tid || e->applied == target) continue;
		if (write_timerslack(e->pid, e->tid, target) == 0)
			e->applied = target;
	}
}

static int check_hot_reload(void)
{
	if (!reload_sigs_changed()) return 0;
	load_wakeup_config();
	load_custom_exempt();
	k_memset(g_pcache, 0, sizeof(g_pcache));
	purge_exempt_managed();
	if (!g_lpm_enable) (void)lpm_set(0);
	return 1;
}

/* ---- cgroup PID lists ---- */
static char g_read_buf[131072];
static u32 g_fg_cur[MAX_PIDS];
static int g_fg_cur_n = 0;

static int pid_in_list(u32 pid, const u32 *list, int n)
{
	for (int i = 0; i < n; i++) if (list[i] == pid) return 1;
	return 0;
}

static void add_pid_unique(u32 *list, int *n, int max, u32 pid)
{
	if (pid <= 1) return;
	if (pid_in_list(pid, list, *n)) return;
	if (*n < max) list[(*n)++] = pid;
}

static int read_pids_from_file(const char *path, u32 *list, int *n, int max)
{
	int len = read_file_n(path, g_read_buf, sizeof(g_read_buf));
	if (len <= 0) return -1;
	int i = 0;
	while (i < len) {
		while (i < len && (g_read_buf[i] == ' ' || g_read_buf[i] == '\t' || g_read_buf[i] == '\n' || g_read_buf[i] == '\r')) i++;
		if (i >= len) break;
		if (!k_isdigit(g_read_buf[i])) {
			while (i < len && g_read_buf[i] != '\n') i++;
			continue;
		}
		u32 v = 0;
		while (i < len && k_isdigit(g_read_buf[i])) {
			v = v * 10 + (u32)(g_read_buf[i] - '0');
			if (v > 4194304U) v = 4194304U;
			i++;
		}
		add_pid_unique(list, n, max, v);
		while (i < len && g_read_buf[i] != '\n') i++;
	}
	return 0;
}

static int read_fg_list(u32 *list, int max)
{
	int n = 0;
	for (int i = 0; i < 5; i++)
		(void)read_pids_from_file(g_fg_path[i], list, &n, max);
	return n;
}

static void copy_pids(u32 *dst, int *dstn, const u32 *src, int srcn)
{
	*dstn = srcn;
	for (int i = 0; i < srcn; i++) dst[i] = src[i];
}

static void refresh_foreground(int allow_restore)
{
	u32 newlist[MAX_PIDS];
	int n = read_fg_list(newlist, MAX_PIDS);
	if (allow_restore) {
		for (int i = 0; i < n; i++) {
			u32 pid = newlist[i];
			if (!pid_in_list(pid, g_fg_cur, g_fg_cur_n)) {
				if (restore_pid_threads(pid) > 0)
					g_restored_pids++;
			}
		}
	}
	copy_pids(g_fg_cur, &g_fg_cur_n, newlist, n);
}

/* ---- backlight / CPU / GPU / game / LPM ---- */
static int find_brightness_path(void)
{
	char dir[600];
	k_strlcpy(dir, g_backlight_dir, sizeof(dir));
	long fd = sc4(SYS_openat, AT_FDCWD, (long)dir, O_RDONLY | O_DIRECTORY, 0);
	if (fd < 0) return -1;
	static u8 dbuf[4096];
	int found = -1;
	for (;;) {
		long n = sc3(SYS_getdents64, fd, (long)dbuf, sizeof(dbuf));
		if (n <= 0) break;
		long pos = 0;
		while (pos + 19 <= n) {
			u16 reclen = (u16)dbuf[pos + 16] | ((u16)dbuf[pos + 17] << 8);
			if (reclen < 19 || pos + reclen > n) break;
			const char *name = (const char *)(dbuf + pos + 19);
			pos += reclen;
			if (!name[0] || k_strcmp(name, ".") == 0 || k_strcmp(name, "..") == 0) continue;
			if (name[0] == '.') continue;
			char cand[640];
			struct Buf b;
			b_init(&b, cand, sizeof(cand));
			b_puts(&b, dir); b_putc(&b, '/'); b_puts(&b, name); b_puts(&b, "/brightness");
			long bfd = sc4(SYS_openat, AT_FDCWD, (long)cand, O_RDONLY, 0);
			if (bfd >= 0) {
				sc1(SYS_close, bfd);
				k_strlcpy(g_bl_path, cand, sizeof(g_bl_path));
				g_bl_path_set = 1;
				found = 0;
				break;
			}
		}
		if (found == 0) break;
	}
	sc1(SYS_close, fd);
	return found;
}

static int read_screen_on(void)
{
	if (g_bl_path_set && g_bl_path[0]) {
		int v = read_int_file(g_bl_path);
		if (v >= 0) return v > 0 ? 1 : 0;
		g_bl_path_set = 0;
		g_bl_path[0] = 0;
	}
	if (find_brightness_path() == 0) {
		int v = read_int_file(g_bl_path);
		if (v >= 0) return v > 0 ? 1 : 0;
	}
	return 1;
}

static int count_cpu_list(const char *s)
{
	int count = 0;
	while (*s) {
		while (*s == ' ' || *s == '\t' || *s == ',' || *s == '\n' || *s == '\r') s++;
		if (!k_isdigit(*s)) break;
		u32 a = 0;
		while (k_isdigit(*s)) { a = a * 10 + (u32)(*s - '0'); s++; }
		if (*s == '-') {
			s++;
			if (!k_isdigit(*s)) break;
			u32 b = 0;
			while (k_isdigit(*s)) { b = b * 10 + (u32)(*s - '0'); s++; }
			if (b >= a && b - a < 512) count += (int)(b - a + 1);
		} else {
			count++;
		}
		while (*s && *s != ',') s++;
	}
	return count;
}

static int count_cpus(void)
{
	char buf[512];
	int n = read_file_n(g_cpu_online_path, buf, sizeof(buf));
	if (n > 0) {
		int c = count_cpu_list(buf);
		if (c > 0) return c;
	}
	/* fallback: count cpuN entries in the cpu sysfs directory */
	char dir[600];
	make_sys(dir, sizeof(dir), "/sys/devices/system/cpu");
	long fd = sc4(SYS_openat, AT_FDCWD, (long)dir, O_RDONLY | O_DIRECTORY, 0);
	if (fd >= 0) {
		static u8 dbuf[4096];
		int c = 0;
		for (;;) {
			long r = sc3(SYS_getdents64, fd, (long)dbuf, sizeof(dbuf));
			if (r <= 0) break;
			long pos = 0;
			while (pos + 19 <= r) {
				u16 reclen = (u16)dbuf[pos + 16] | ((u16)dbuf[pos + 17] << 8);
				if (reclen < 19 || pos + reclen > r) break;
				const char *name = (const char *)(dbuf + pos + 19);
				pos += reclen;
				if (k_strncmp(name, "cpu", 3) == 0 && k_isdigit(name[3])) c++;
			}
		}
		sc1(SYS_close, fd);
		if (c > 0) return c;
	}
	return 1;
}

static void sample_cpu(void)
{
	char buf[1024];
	int n = read_file_n(g_proc_stat_path, buf, sizeof(buf));
	if (n < 4 || buf[0] != 'c' || buf[1] != 'p' || buf[2] != 'u') {
		g_busy_x100 = 0;
		return;
	}
	const char *p = buf + 3;
	u64 total = 0, idle = 0;
	int idx = 0;
	while (*p && *p != '\n') {
		while (*p == ' ' || *p == '\t') p++;
		if (!k_isdigit(*p)) break;
		u64 v = 0;
		while (k_isdigit(*p)) { v = v * 10 + (u64)(*p - '0'); p++; }
		total += v;
		if (idx == 3 || idx == 4) idle += v;
		idx++;
		while (*p && *p != ' ' && *p != '\t' && *p != '\n') p++;
	}
	if (idx < 5) { g_busy_x100 = 0; return; }
	if (g_cpu_prev_total > 0 && total > g_cpu_prev_total) {
		u64 dt = total - g_cpu_prev_total;
		u64 di = idle >= g_cpu_prev_idle ? idle - g_cpu_prev_idle : 0;
		if (di > dt) di = dt;
		u64 busy = (dt - di) * (u64)g_nproc * 100ULL / dt;
		g_busy_x100 = busy;
	} else {
		g_busy_x100 = 0;
	}
	g_cpu_prev_total = total;
	g_cpu_prev_idle = idle;
}

static void sample_gpu(void)
{
	char buf[64];
	int n = read_file_n(g_gpu_path, buf, sizeof(buf));
	if (n <= 0) { g_gpu_busy = 0; return; }
	int i = 0;
	while (i < n && (buf[i] == ' ' || buf[i] == '\t' || buf[i] == '\n')) i++;
	int v = 0;
	while (i < n && k_isdigit(buf[i])) { v = v * 10 + (buf[i] - '0'); i++; }
	g_gpu_busy = v;
}

static void sample_game(void)
{
	char buf[32];
	int n = read_file_n(g_scx_path, buf, sizeof(buf));
	if (n <= 0) { g_game = 0; return; }
	g_game = (buf[0] == '1') ? 1 : 0;
}

/* ---- scan background threads, update target slack incrementally ---- */
static void scan_managed(u64 target)
{
	k_memset(g_tbl_nxt, 0, sizeof(g_tbl_a));
	u32 nxt_count = 0;
	int bg_count = 0;
	u32 pids[MAX_PIDS];
	int npids = 0;
	for (int i = 0; i < 4; i++)
		(void)read_pids_from_file(g_bg_path[i], pids, &npids, MAX_PIDS);
	for (int i = 0; i < npids; i++) {
		u32 pid = pids[i];
		if (pid <= 1 || pid == g_self_pid) continue;
		if (pid_in_list(pid, g_fg_cur, g_fg_cur_n)) continue;
		if (pid_is_exempt(pid)) continue;
		char taskdir[600];
		proc_path_pid(taskdir, sizeof(taskdir), pid, "/task");
		long fd = sc4(SYS_openat, AT_FDCWD, (long)taskdir, O_RDONLY | O_DIRECTORY, 0);
		if (fd < 0) continue;
		int pid_managed = 0;
		static u8 dbuf[8192];
		for (;;) {
			long n = sc3(SYS_getdents64, fd, (long)dbuf, sizeof(dbuf));
			if (n <= 0) break;
			long pos = 0;
			while (pos + 19 <= n) {
				u16 reclen = (u16)dbuf[pos + 16] | ((u16)dbuf[pos + 17] << 8);
				if (reclen < 19 || pos + reclen > n) break;
				const char *name = (const char *)(dbuf + pos + 19);
				pos += reclen;
				if (!name[0] || !k_isdigit(name[0])) continue;
				u32 tid = 0;
				int ok = 1;
				for (int j = 0; name[j]; j++) {
					if (!k_isdigit(name[j])) { ok = 0; break; }
					tid = tid * 10 + (u32)(name[j] - '0');
					if (tid > 4194304U) { ok = 0; break; }
				}
				if (!ok || tid <= 1) continue;
				struct t_ent *old = tbl_find(g_tbl_cur, tid);
				int need_write = 1;
				if (old && old->pid == pid && old->applied == target) need_write = 0;
				if (need_write) {
					if (write_timerslack(pid, tid, target) < 0) continue;
				}
				if (tbl_insert(g_tbl_nxt, tid, pid, target)) nxt_count++;
				else {
					/* duplicate key inserted: still counts as managed */
				}
				pid_managed = 1;
			}
		}
		sc1(SYS_close, fd);
		if (pid_managed) bg_count++;
	}
	g_cur_count = nxt_count;
	g_bg_procs = (u32)bg_count;
	struct t_ent *tmp = g_tbl_cur;
	g_tbl_cur = g_tbl_nxt;
	g_tbl_nxt = tmp;
}

/* ---- cleanup ---- */
static int g_cleaned = 0;

static void cleanup_and_exit(int reason)
{
	if (g_cleaned) sc1(SYS_exit_group, 0);
	g_cleaned = 1;
	(void)lpm_set(0);
	restore_all_managed();
	write_status_ex(0, 1, 0, 0, 0, 1);
	remove_own_pidfile();
	log_event(reason);
	sc1(SYS_exit_group, 0);
}

/* ---- WALT + uclamp screen-on/standby guard (prevents ColorOS perfhal overwrite) ---- */
static void write_if_diff(const char *path, const char *want)
{
	char cur[64];
	int n = read_file_n(path, cur, sizeof(cur));
	size_t wlen = 0;
	while (want[wlen]) wlen++;
	if (n > 0) {
		while (n > 0 && (cur[n - 1] == '\n' || cur[n - 1] == '\r' || cur[n - 1] == ' ' || cur[n - 1] == '\t'))
			n--;
		if ((size_t)n == wlen) {
			size_t i = 0;
			while (i < wlen && cur[i] == want[i]) i++;
			if (i == wlen) return;
		}
	}
	long fd = sc4(SYS_openat, AT_FDCWD, (long)path, O_WRONLY, 0);
	if (fd < 0) return;
	(void)sc3(SYS_write, fd, (long)want, (long)wlen);
	sc1(SYS_close, fd);
}

static int walt_opt_enabled(void)
{
	char buf[512];
	int n = read_file_n("/data/adb/modules/k618_kernel_tuning/k618_tuning.conf", buf, sizeof(buf));
	if (n <= 0) return 1;
	for (int i = 0; i + 10 <= n; i++) {
		if ((i == 0 || buf[i - 1] == '\n') &&
		    buf[i] == 'W' && buf[i + 1] == 'A' && buf[i + 2] == 'L' && buf[i + 3] == 'T' &&
		    buf[i + 4] == '_' && buf[i + 5] == 'O' && buf[i + 6] == 'P' && buf[i + 7] == 'T' &&
		    buf[i + 8] == '=' && buf[i + 9] == '0')
			return 0;
	}
	return 1;
}

static void guard_walt_uclamp(int screen_on)
{
	if (!walt_opt_enabled()) return;
	/* Always guard background/system-background uclamp caps so ColorOS cannot reset them to max */
	write_if_diff("/dev/cpuctl/background/cpu.uclamp.max", "35.00");
	write_if_diff("/dev/cpuctl/system-background/cpu.uclamp.max", "45.00");
	if (!screen_on || g_game) return;

	char gov[24];
	int n = read_file_n("/sys/devices/system/cpu/cpufreq/policy0/scaling_governor", gov, sizeof(gov));
	if (n < 4 || gov[0] != 'w' || gov[1] != 'a' || gov[2] != 'l' || gov[3] != 't')
		return;

	write_if_diff("/sys/devices/system/cpu/cpufreq/policy0/walt/hispeed_load", "80");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy0/walt/hispeed_freq", "1555200");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy0/walt/pl", "1");
	write_if_diff("/proc/sys/walt/sched_conservative_pl", "0");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy0/walt/up_rate_limit_us", "0");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy0/walt/down_rate_limit_us", "3000");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq", "1363200");

	write_if_diff("/sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_load", "85");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_freq", "2246400");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy6/walt/pl", "0");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy6/walt/up_rate_limit_us", "0");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy6/walt/down_rate_limit_us", "1500");
	write_if_diff("/sys/devices/system/cpu/cpufreq/policy6/walt/rtg_boost_freq", "1401600");

	write_if_diff("/proc/sys/walt/sched_upmigrate", "88");
	write_if_diff("/proc/sys/walt/sched_downmigrate", "78");
	write_if_diff("/proc/sys/walt/sched_upmigrate", "88");
	write_if_diff("/proc/sys/walt/input_boost/input_boost_ms", "80");
	write_if_diff("/proc/sys/walt/input_boost/input_boost_freq", "1363200 1363200 0 0 0 0 0 0");

	write_if_diff("/dev/cpuctl/top-app/cpu.uclamp.min", "0.00");
	write_if_diff("/dev/cpuctl/top-app/cpu.uclamp.latency_sensitive", "1");
}

/* ---- daemon main ---- */
static int existing_daemon_alive(void)
{
	u32 p = read_decimal_file_u32(g_pidfile_path);
	if (p > 1 && p != (u32)g_self_pid) {
		long r = sc2(SYS_kill, (long)p, 0);
		if (r == 0 || r == -1) return 1;
	}
	return 0;
}

static void wakeup_main(void)
{
	if (setup_signals() < 0) {
		/* last-resort: continue without signalfd; still avoid forks */
	}
	load_wakeup_config();
	load_custom_exempt();
	snapshot_reload_sigs();
	if (!g_enabled) cleanup_and_exit(3);
	if (wakeup_paused()) cleanup_and_exit(2);
	if (existing_daemon_alive()) sc1(SYS_exit_group, 0);
	mkdir_if_needed(g_data_dir);
	mkdir_if_needed(g_log_dir);
	write_pidfile();
	{
		char msg[160];
		struct Buf b;
		b_init(&b, msg, sizeof(msg));
		b_puts(&b, "wakeup daemon started (pid=");
		b_putu(&b, g_self_pid);
		b_puts(&b, ")");
		log_line(b.p);
	}

	g_nproc = count_cpus();
	lpm_read_init();
	g_screen_on = read_screen_on();
	refresh_foreground(0);
	g_last_scan_ms = now_ms();

	if (g_screen_on) {
		scan_managed(g_slack_on_ns);
		sample_game();
		sample_cpu();
		sample_gpu();
		/* Keep qcom_lpm shallow-idle prediction active on bright screen to avoid 120Hz frame wakeup jank;
		 * only suppress LPM prediction during screen-off deep standby. */
		(void)lpm_set(0);
		guard_walt_uclamp(1);
		g_last_scan_ms = now_ms();
		write_status_now(1, (int)g_bg_procs, (int)g_cur_count);
	} else {
		g_transition_on = 0;
		(void)lpm_set(g_lpm_enable ? 1 : 0);
		guard_walt_uclamp(0);
		refresh_foreground(1);
		scan_managed(g_slack_off_ns);
		g_last_scan_ms = now_ms();
		write_status_now(1, (int)g_bg_procs, (int)g_cur_count);
	}

	for (;;) {
		if (g_stop) cleanup_and_exit(1);
		int reloaded = check_hot_reload();
		if (!g_enabled) cleanup_and_exit(3);
		if (wakeup_paused()) cleanup_and_exit(2);

		if (!g_screen_on) {
			if (wait_screen_off_or_signal(10000) && g_stop) cleanup_and_exit(1);
			if (g_stop) cleanup_and_exit(1);
			if (read_screen_on()) {
				(void)lpm_set(0);
				g_screen_on = 1;
				g_transition_on = 1;
				continue;
			}
			int reloaded_off = check_hot_reload();
			if (!g_enabled) cleanup_and_exit(3);
			if (wakeup_paused()) cleanup_and_exit(2);
			if (reloaded_off) {
				retarget_managed(g_slack_off_ns);
				(void)lpm_set(g_lpm_enable ? 1 : 0);
			}
			continue;
		}

		if (!read_screen_on()) {
			g_screen_on = 0;
			g_game = 0;
			g_busy_x100 = 0;
			g_gpu_busy = 0;
			g_cpu_prev_total = 0;
			g_cpu_prev_idle = 0;
			(void)lpm_set(g_lpm_enable ? 1 : 0);
			guard_walt_uclamp(0);
			refresh_foreground(1);
			scan_managed(g_slack_off_ns);
			g_last_scan_ms = now_ms();
			write_status_now(1, (int)g_bg_procs, (int)g_cur_count);
			continue;
		}

		int transition = g_transition_on;
		g_transition_on = 0;
		sample_game();
		sample_cpu();
		sample_gpu();

		if (transition) {
			(void)lpm_set(0);
			guard_walt_uclamp(1);
			refresh_foreground(1);
			scan_managed(g_slack_on_ns);
			g_last_scan_ms = now_ms();
			write_status_now(1, (int)g_bg_procs, (int)g_cur_count);
		} else {
			if (g_lpm_state != 0) (void)lpm_set(0);
			refresh_foreground(1);
			int scan_due = reloaded ? 1 : 0;
			u64 now = now_ms();
			if (now - g_last_scan_ms >= 15000ULL) scan_due = 1;
			if (scan_due) {
				guard_walt_uclamp(1);
				scan_managed(g_slack_on_ns);
				g_last_scan_ms = now;
			}
			write_status_now(scan_due, (int)g_bg_procs, (int)g_cur_count);
		}

		if (wait_ms_or_signal(2000) && g_stop) cleanup_and_exit(1);
	}
}

struct input_event {
	i64 tv_sec;
	i64 tv_usec;
	u16 type;
	u16 code;
	int value;
};

#define EV_KEY           1
#define KEY_VOLUMEDOWN   114
#define KEY_VOLUMEUP     115
#define EVIOCGBIT_KEY    0x80604521UL
#define EVIOCGRAB        0x40044590UL

static void vol_choose_main(int def_val, int timeout_sec)
{
	struct pollfd pfds[32];
	int nfd = 0;
	int res = def_val ? 1 : 0;

	if (timeout_sec < 1) timeout_sec = 1;
	if (timeout_sec > 60) timeout_sec = 60;

	for (int i = 0; i < 32 && nfd < 32; i++) {
		char path[40];
		char *p = path;
		const char *pre = "/dev/input/event";
		while (*pre) *p++ = *pre++;
		if (i >= 10) *p++ = (char)('0' + (i / 10));
		*p++ = (char)('0' + (i % 10));
		*p = 0;
		long fd = sc4(SYS_openat, AT_FDCWD, (long)path, O_RDONLY | O_NONBLOCK, 0);
		if (fd < 0) continue;
		u8 keybits[96];
		for (int k = 0; k < 96; k++) keybits[k] = 0;
		long r = sc3(SYS_ioctl, fd, (long)EVIOCGBIT_KEY, (long)keybits);
		if (r >= 0 && ((keybits[KEY_VOLUMEUP / 8] & (1u << (KEY_VOLUMEUP & 7))) ||
			       (keybits[KEY_VOLUMEDOWN / 8] & (1u << (KEY_VOLUMEDOWN & 7))))) {
			(void)sc3(SYS_ioctl, fd, (long)EVIOCGRAB, 1);
			pfds[nfd].fd = (int)fd;
			pfds[nfd].events = POLLIN;
			pfds[nfd].revents = 0;
			nfd++;
		} else {
			sc1(SYS_close, fd);
		}
	}

	if (nfd > 0) {
		u64 deadline = now_ms() + (u64)timeout_sec * 1000ULL;
		int picked = 0;
		u16 picked_code = 0;
		while (!picked) {
			u64 cur = now_ms();
			if (cur >= deadline) break;
			u64 rem = deadline - cur;
			struct timespec ts;
			ts.tv_sec = (long)(rem / 1000ULL);
			ts.tv_nsec = (long)((rem % 1000ULL) * 1000000ULL);
			long pr = sc5(SYS_ppoll, (long)pfds, nfd, (long)&ts, 0, 0);
			if (pr <= 0) {
				if (pr == -EINTR) continue;
				break;
			}
			for (int i = 0; i < nfd && !picked; i++) {
				if (!(pfds[i].revents & POLLIN)) continue;
				struct input_event ev;
				while (sc3(SYS_read, pfds[i].fd, (long)&ev, sizeof(ev)) == (long)sizeof(ev)) {
					if (ev.type == EV_KEY && ev.value == 1) {
						if (ev.code == KEY_VOLUMEUP) {
							res = 1; picked = 1; picked_code = KEY_VOLUMEUP; break;
						} else if (ev.code == KEY_VOLUMEDOWN) {
							res = 0; picked = 1; picked_code = KEY_VOLUMEDOWN; break;
						}
					}
				}
			}
		}
		if (picked) {
			/* Hold EVIOCGRAB briefly until key UP (max 250ms) so Android never sees the release either */
			u64 rel_end = now_ms() + 250ULL;
			int released = 0;
			while (!released) {
				u64 cur = now_ms();
				if (cur >= rel_end) break;
				u64 rem = rel_end - cur;
				struct timespec ts;
				ts.tv_sec = 0;
				ts.tv_nsec = (long)(rem * 1000000ULL);
				long pr = sc5(SYS_ppoll, (long)pfds, nfd, (long)&ts, 0, 0);
				if (pr <= 0) break;
				for (int i = 0; i < nfd; i++) {
					if (!(pfds[i].revents & POLLIN)) continue;
					struct input_event ev;
					while (sc3(SYS_read, pfds[i].fd, (long)&ev, sizeof(ev)) == (long)sizeof(ev)) {
						if (ev.type == EV_KEY && ev.code == picked_code && ev.value == 0)
							released = 1;
					}
				}
			}
		}
		for (int i = 0; i < nfd; i++) {
			(void)sc3(SYS_ioctl, pfds[i].fd, (long)EVIOCGRAB, 0);
			sc1(SYS_close, pfds[i].fd);
		}
	}

	char out[2];
	out[0] = res ? '1' : '0';
	out[1] = '\n';
	(void)sc3(SYS_write, 1, (long)out, 2);
}

__attribute__((used)) void c_main(long *sp)
{
	int argc = (int)sp[0];
	char **argv = (char **)(sp + 1);
	char **envp = argv + argc + 1;
	char *argv0 = (argc > 0 && argv[0]) ? argv[0] : "k618_wakeup";
	if (argc >= 2 && argv[1] && argv[1][0] == '-' && argv[1][1] == '-' &&
	    argv[1][2] == 'v' && argv[1][3] == 'o' && argv[1][4] == 'l' &&
	    argv[1][5] == '-' && argv[1][6] == 'c' && argv[1][7] == 'h' &&
	    argv[1][8] == 'o' && argv[1][9] == 'o' && argv[1][10] == 's' &&
	    argv[1][11] == 'e' && argv[1][12] == 0) {
		int def_val = (argc >= 3 && argv[2] && argv[2][0] == '1') ? 1 : 0;
		int tsec = 8;
		if (argc >= 4 && argv[3] && argv[3][0] >= '0' && argv[3][0] <= '9') {
			int v = 0;
			const char *q = argv[3];
			while (*q >= '0' && *q <= '9') { v = v * 10 + (*q - '0'); q++; }
			if (v > 0) tsec = v;
		}
		vol_choose_main(def_val, tsec);
		sc1(SYS_exit_group, 0);
	}
	init_paths(argv0, envp);
	g_self_pid = (u32)sc1(SYS_getpid, 0);
	wakeup_main();
	sc1(SYS_exit_group, 0);
}

__attribute__((naked)) void _start(void)
{
	__asm__ volatile(
		"mov x0, sp\n"
		"bl c_main\n"
	);
}
