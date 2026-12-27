/* SPDX-License-Identifier: GPL-2.0-only
 * ak3_avb_footer: Freestanding static ARM64 tool to preserve stock boot AVB2
 * properties (os_version, security_patch, fingerprint) across AnyKernel3 repacks.
 *
 * Build (ARM64 static):
 *   clang --target=aarch64-linux-gnu -fuse-ld=lld -nostdlib -static -Os \
 *     -ffreestanding -fno-builtin -fno-stack-protector -Wl,--gc-sections -Wl,-s \
 *     -o tools/ak3_avb_footer tools/ak3_avb_footer.c
 *
 * Usage:
 *   ak3_avb_footer extract <boot_block_or_img> <props_file>
 *   ak3_avb_footer apply   <boot_block_or_img> <new_boot_img> <props_file>
 */
typedef unsigned char u8;
typedef unsigned int u32;
typedef unsigned long u64;
typedef long i64;
typedef unsigned long size_t;
typedef long ssize_t;

#define AT_FDCWD        (-100)
#define O_RDONLY        0
#define O_WRONLY        1
#define O_RDWR          2
#define O_CREAT         0100
#define O_TRUNC         01000
#define SEEK_END        2
#define BLKGETSIZE64    0x80081272UL

#define SYS_ioctl       29
#define SYS_openat      56
#define SYS_close       57
#define SYS_lseek       62
#define SYS_read        63
#define SYS_write       64
#define SYS_pread64     67
#define SYS_pwrite64    68
#define SYS_fsync       82
#define SYS_exit_group  94

static inline long sys1(long n, long a0)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8) : "memory");
	return x0;
}

static inline long sys3(long n, long a0, long a1, long a2)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	register long x1 __asm__("x1") = a1;
	register long x2 __asm__("x2") = a2;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
	return x0;
}

static inline long sys4(long n, long a0, long a1, long a2, long a3)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a0;
	register long x1 __asm__("x1") = a1;
	register long x2 __asm__("x2") = a2;
	register long x3 __asm__("x3") = a3;
	__asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3) : "memory");
	return x0;
}

static size_t s_len(const char *s)
{
	size_t n = 0;
	while (s[n]) n++;
	return n;
}

static int s_cmp(const char *a, const char *b)
{
	while (*a && *a == *b) { a++; b++; }
	return (int)(u8)*a - (int)(u8)*b;
}

static int s_ncmp(const char *a, const char *b, size_t n)
{
	for (size_t i = 0; i < n; i++) {
		if (a[i] != b[i] || !a[i])
			return (int)(u8)a[i] - (int)(u8)b[i];
	}
	return 0;
}

static int m_cmp(const void *a, const void *b, size_t n)
{
	const u8 *p = (const u8 *)a, *q = (const u8 *)b;
	for (size_t i = 0; i < n; i++) {
		if (p[i] != q[i]) return (int)p[i] - (int)q[i];
	}
	return 0;
}

static void m_cpy(void *dst, const void *src, size_t n)
{
	u8 *d = (u8 *)dst;
	const u8 *s = (const u8 *)src;
	for (size_t i = 0; i < n; i++) d[i] = s[i];
}

static void m_set(void *dst, u8 v, size_t n)
{
	u8 *d = (u8 *)dst;
	for (size_t i = 0; i < n; i++) d[i] = v;
}

static u32 rd32be(const u8 *p)
{
	return ((u32)p[0] << 24) | ((u32)p[1] << 16) | ((u32)p[2] << 8) | (u32)p[3];
}

static u32 rd32le(const u8 *p)
{
	return (u32)p[0] | ((u32)p[1] << 8) | ((u32)p[2] << 16) | ((u32)p[3] << 24);
}

static u64 rd64be(const u8 *p)
{
	return ((u64)rd32be(p) << 32) | (u64)rd32be(p + 4);
}

static void wr32be(u8 *p, u32 v)
{
	p[0] = (u8)(v >> 24); p[1] = (u8)(v >> 16);
	p[2] = (u8)(v >> 8);  p[3] = (u8)v;
}

static void wr64be(u8 *p, u64 v)
{
	wr32be(p, (u32)(v >> 32));
	wr32be(p + 4, (u32)v);
}

/* SHA-256 (FIPS 180-4) */
struct sha256_ctx {
	u32 h[8];
	u64 bits;
	u8 buf[64];
	size_t len;
};

static const u32 K256[64] = {
	0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
	0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
	0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
	0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
	0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
	0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
	0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
	0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};

static inline u32 rotr32(u32 x, unsigned n) { return (x >> n) | (x << (32 - n)); }

static void sha256_init(struct sha256_ctx *c)
{
	c->h[0]=0x6a09e667; c->h[1]=0xbb67ae85; c->h[2]=0x3c6ef372; c->h[3]=0xa54ff53a;
	c->h[4]=0x510e527f; c->h[5]=0x9b05688c; c->h[6]=0x1f83d9ab; c->h[7]=0x5be0cd19;
	c->bits = 0; c->len = 0;
}

static void sha256_block(struct sha256_ctx *c, const u8 b[64])
{
	u32 w[64], a, b0, c0, d, e, f, g, h;
	for (int i = 0; i < 16; i++) w[i] = rd32be(b + i * 4);
	for (int i = 16; i < 64; i++) {
		u32 s0 = rotr32(w[i-15], 7) ^ rotr32(w[i-15], 18) ^ (w[i-15] >> 3);
		u32 s1 = rotr32(w[i-2], 17) ^ rotr32(w[i-2], 19) ^ (w[i-2] >> 10);
		w[i] = w[i-16] + s0 + w[i-7] + s1;
	}
	a=c->h[0]; b0=c->h[1]; c0=c->h[2]; d=c->h[3];
	e=c->h[4]; f=c->h[5]; g=c->h[6]; h=c->h[7];
	for (int i = 0; i < 64; i++) {
		u32 S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
		u32 ch = (e & f) ^ ((~e) & g);
		u32 t1 = h + S1 + ch + K256[i] + w[i];
		u32 S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
		u32 maj = (a & b0) ^ (a & c0) ^ (b0 & c0);
		u32 t2 = S0 + maj;
		h = g; g = f; f = e; e = d + t1;
		d = c0; c0 = b0; b0 = a; a = t1 + t2;
	}
	c->h[0]+=a; c->h[1]+=b0; c->h[2]+=c0; c->h[3]+=d;
	c->h[4]+=e; c->h[5]+=f;  c->h[6]+=g;  c->h[7]+=h;
}

static void sha256_update(struct sha256_ctx *c, const void *data, size_t n)
{
	const u8 *p = (const u8 *)data;
	c->bits += (u64)n * 8;
	while (n > 0) {
		size_t take = 64 - c->len;
		if (take > n) take = n;
		m_cpy(c->buf + c->len, p, take);
		c->len += take; p += take; n -= take;
		if (c->len == 64) { sha256_block(c, c->buf); c->len = 0; }
	}
}

static void sha256_final(struct sha256_ctx *c, u8 out[32])
{
	u64 bits = c->bits;
	u8 pad = 0x80;
	u8 zero[64];
	m_set(zero, 0, sizeof(zero));
	sha256_update(c, &pad, 1);
	if (c->len > 56) sha256_update(c, zero, 64 - c->len);
	if (c->len < 56) sha256_update(c, zero, 56 - c->len);
	u8 lenb[8];
	wr64be(lenb, bits);
	sha256_update(c, lenb, 8);
	for (int i = 0; i < 8; i++) wr32be(out + i * 4, c->h[i]);
}

static i64 get_size(long fd)
{
	u64 sz = 0;
	if (sys3(SYS_ioctl, fd, (long)BLKGETSIZE64, (long)&sz) == 0 && sz > 0)
		return (i64)sz;
	return sys3(SYS_lseek, fd, 0, SEEK_END);
}

static int pread_all(long fd, void *buf, size_t n, u64 off)
{
	u8 *p = (u8 *)buf;
	while (n > 0) {
		ssize_t r = sys4(SYS_pread64, fd, (long)p, (long)n, (long)off);
		if (r <= 0) return -1;
		p += r; off += (u64)r; n -= (size_t)r;
	}
	return 0;
}

static int pwrite_all(long fd, const void *buf, size_t n, u64 off)
{
	const u8 *p = (const u8 *)buf;
	while (n > 0) {
		ssize_t w = sys4(SYS_pwrite64, fd, (long)p, (long)n, (long)off);
		if (w <= 0) return -1;
		p += w; off += (u64)w; n -= (size_t)w;
	}
	return 0;
}

/* Android boot image v3/v4: magiskboot repacks pad the file to the partition
 * size (96MB), so the real signed payload ends before EOF. Return 1 and the
 * aligned payload size (page header + kernel + ramdisk + optional v4
 * signature), or 0 to keep the file size for other formats/invalid headers. */
static int boot_payload_size(long fd, i64 file_sz, i64 *out)
{
	u8 hdr[4096];
	u64 total, limit;
	u64 parts[3];
	u32 ver, ssz = 0;
	int n;

	if (file_sz < (i64)sizeof(hdr))
		return 0;
	if (pread_all(fd, hdr, sizeof(hdr), 0) < 0)
		return 0;
	if (m_cmp(hdr, "ANDROID!", 8) != 0)
		return 0;

	ver = rd32le(hdr + 40);
	if (ver != 3 && ver != 4)
		return 0;

	parts[0] = rd32le(hdr + 8);	/* kernel_size */
	parts[1] = rd32le(hdr + 12);	/* ramdisk_size */
	if (ver == 4) {
		ssz = rd32le(hdr + 1580);	/* signature_size */
		parts[2] = ssz;
		n = 3;
	} else {
		n = 2;
	}

	limit = (u64)file_sz;
	total = 4096;
	for (int i = 0; i < n; i++) {
		u64 aligned;
		if (parts[i] > ~(u64)0 - 4095)
			return 0;
		aligned = (parts[i] + 4095) & ~(u64)4095;
		if (aligned > limit || total > limit - aligned)
			return 0;
		total += aligned;
	}
	if (total > limit || total > (u64)0x7fffffffffffffffULL)
		return 0;
	*out = (i64)total;
	return 1;
}

static u8 g_vb[65536];
static u8 g_io[65536];
static u8 g_descs[4096];
static char g_pbuf[4096];

static int cmd_extract(const char *img_path, const char *props_path)
{
	long fd = sys4(SYS_openat, AT_FDCWD, (long)img_path, O_RDONLY, 0);
	if (fd < 0) return 1;
	i64 part_sz = get_size(fd);
	if (part_sz < 4096) { sys1(SYS_close, fd); return 1; }

	u8 footer[64];
	if (pread_all(fd, footer, 64, (u64)(part_sz - 64)) < 0) { sys1(SYS_close, fd); return 1; }
	if (m_cmp(footer, "AVBf", 4) != 0) { sys1(SYS_close, fd); return 2; }

	u64 vb_off = rd64be(footer + 20);
	u64 vb_sz  = rd64be(footer + 28);
	if (vb_sz < 256 || vb_sz > sizeof(g_vb) || vb_off + vb_sz > (u64)part_sz) {
		sys1(SYS_close, fd); return 3;
	}
	if (pread_all(fd, g_vb, (size_t)vb_sz, vb_off) < 0) { sys1(SYS_close, fd); return 4; }
	sys1(SYS_close, fd);

	if (m_cmp(g_vb, "AVB0", 4) != 0) return 5;
	u64 auth_sz  = rd64be(g_vb + 12);
	u64 aux_sz   = rd64be(g_vb + 20);
	u64 desc_off = rd64be(g_vb + 96);
	u64 desc_sz  = rd64be(g_vb + 104);
	u64 aux_base = 256 + auth_sz;
	if (aux_base + aux_sz > vb_sz || desc_off + desc_sz > aux_sz) return 6;

	size_t out_len = 0;
	const u8 *p = g_vb + aux_base + desc_off;
	const u8 *end = p + desc_sz;
	int found = 0;
	while (p + 16 <= end) {
		u64 tag = rd64be(p);
		u64 nbytes = rd64be(p + 8);
		if (p + 16 + nbytes > end) break;
		if (tag == 0 && nbytes >= 16) {
			u64 klen = rd64be(p + 16);
			u64 vlen = rd64be(p + 24);
			if (16 + klen + 1 + vlen + 1 <= nbytes) {
				const char *k = (const char *)(p + 32);
				const char *v = (const char *)(p + 32 + klen + 1);
				if (s_cmp(k, "com.android.build.boot.os_version") == 0 ||
				    s_cmp(k, "com.android.build.boot.security_patch") == 0 ||
				    s_cmp(k, "com.android.build.boot.fingerprint") == 0) {
					if (out_len + klen + 1 + vlen + 1 < sizeof(g_pbuf)) {
						m_cpy(g_pbuf + out_len, k, (size_t)klen); out_len += (size_t)klen;
						g_pbuf[out_len++] = '=';
						m_cpy(g_pbuf + out_len, v, (size_t)vlen); out_len += (size_t)vlen;
						g_pbuf[out_len++] = '\n';
						found++;
					}
				}
			}
		}
		p += 16 + nbytes;
	}
	if (!found) return 7;
	long ofd = sys4(SYS_openat, AT_FDCWD, (long)props_path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
	if (ofd < 0) return 8;
	(void)sys3(SYS_write, ofd, (long)g_pbuf, (long)out_len);
	sys1(SYS_close, ofd);
	return 0;
}

static size_t append_prop_desc(u8 *dst, const char *k, const char *v)
{
	size_t kl = s_len(k), vl = s_len(v);
	size_t body = 16 + kl + 1 + vl + 1;
	size_t nbytes = (body + 7) & ~(size_t)7;
	m_set(dst, 0, 16 + nbytes);
	wr64be(dst + 0, 0);
	wr64be(dst + 8, nbytes);
	wr64be(dst + 16, kl);
	wr64be(dst + 24, vl);
	m_cpy(dst + 32, k, kl);
	m_cpy(dst + 32 + kl + 1, v, vl);
	return 16 + nbytes;
}

static void copy_str_cap(char *dst, size_t cap, const char *src, size_t n)
{
	if (n >= cap) n = cap - 1;
	m_cpy(dst, src, n);
	dst[n] = '\0';
}

static int cmd_apply(const char *block_path, const char *new_img_path, const char *props_path)
{
	char osv[64];  copy_str_cap(osv, sizeof(osv), "15", 2);
	char spl[64];  copy_str_cap(spl, sizeof(spl), "2026-12-01", 10);
	char fp[256];  copy_str_cap(fp, sizeof(fp), "qti/sun/sun:15/AP3A.240617.008/1796703194534:user/release-keys", 62);

	long pfd = sys4(SYS_openat, AT_FDCWD, (long)props_path, O_RDONLY, 0);
	if (pfd >= 0) {
		ssize_t rn = sys3(SYS_read, pfd, (long)g_pbuf, (long)(sizeof(g_pbuf) - 1));
		sys1(SYS_close, pfd);
		if (rn > 0) {
			g_pbuf[rn] = '\0';
			const char *line = g_pbuf;
			while (*line) {
				const char *nl = line;
				while (*nl && *nl != '\n' && *nl != '\r') nl++;
				size_t ll = (size_t)(nl - line);
				if (ll > 34 && s_ncmp(line, "com.android.build.boot.os_version=", 34) == 0)
					copy_str_cap(osv, sizeof(osv), line + 34, ll - 34);
				else if (ll > 38 && s_ncmp(line, "com.android.build.boot.security_patch=", 38) == 0)
					copy_str_cap(spl, sizeof(spl), line + 38, ll - 38);
				else if (ll > 35 && s_ncmp(line, "com.android.build.boot.fingerprint=", 35) == 0)
					copy_str_cap(fp, sizeof(fp), line + 35, ll - 35);
				line = nl;
				while (*line == '\n' || *line == '\r') line++;
			}
		}
	}

	long ifd = sys4(SYS_openat, AT_FDCWD, (long)new_img_path, O_RDONLY, 0);
	if (ifd < 0) return 1;
	i64 orig_sz = get_size(ifd);
	if (orig_sz <= 0) { sys1(SYS_close, ifd); return 2; }
	i64 payload_sz = 0;
	if (boot_payload_size(ifd, orig_sz, &payload_sz))
		orig_sz = payload_sz;

	static const u8 salt[16] = {
		0x91,0x5f,0xc6,0x89,0xd9,0x1c,0x5d,0x33,0x35,0x3c,0xf7,0xb8,0x94,0xad,0x1a,0xe8
	};
	struct sha256_ctx sc;
	sha256_init(&sc);
	sha256_update(&sc, salt, sizeof(salt));
	i64 rem = orig_sz;
	u64 off = 0;
	while (rem > 0) {
		size_t chunk = rem > (i64)sizeof(g_io) ? sizeof(g_io) : (size_t)rem;
		if (pread_all(ifd, g_io, chunk, off) < 0) { sys1(SYS_close, ifd); return 3; }
		sha256_update(&sc, g_io, chunk);
		rem -= (i64)chunk; off += (u64)chunk;
	}
	sys1(SYS_close, ifd);
	u8 digest[32];
	sha256_final(&sc, digest);

	size_t dlen = 0;
	u32 plen = 4, slen = sizeof(salt), dgst_len = 32;
	size_t hnbytes = (116 + plen + slen + dgst_len + 7) & ~(size_t)7;
	m_set(g_descs, 0, 16 + hnbytes);
	wr64be(g_descs + 0, 2);
	wr64be(g_descs + 8, hnbytes);
	wr64be(g_descs + 16, (u64)orig_sz);
	m_cpy(g_descs + 24, "sha256", 6);
	wr32be(g_descs + 56, plen);
	wr32be(g_descs + 60, slen);
	wr32be(g_descs + 64, dgst_len);
	wr32be(g_descs + 68, 0);
	m_cpy(g_descs + 132, "boot", plen);
	m_cpy(g_descs + 132 + plen, salt, slen);
	m_cpy(g_descs + 132 + plen + slen, digest, dgst_len);
	dlen += 16 + hnbytes;

	dlen += append_prop_desc(g_descs + dlen, "com.android.build.boot.os_version", osv);
	dlen += append_prop_desc(g_descs + dlen, "com.android.build.boot.fingerprint", fp);
	dlen += append_prop_desc(g_descs + dlen, "com.android.build.boot.security_patch", spl);

	size_t aux_sz = (dlen + 63) & ~(size_t)63;
	size_t vb_sz = 256 + aux_sz;
	m_set(g_vb, 0, vb_sz);
	m_cpy(g_vb + 0, "AVB0", 4);
	wr32be(g_vb + 4, 1);
	wr32be(g_vb + 8, 0);
	wr64be(g_vb + 12, 0);
	wr64be(g_vb + 20, aux_sz);
	wr32be(g_vb + 28, 0);
	wr64be(g_vb + 96, 0);
	wr64be(g_vb + 104, dlen);
	m_cpy(g_vb + 128, "avbtool 1.3.0", 13);
	m_cpy(g_vb + 256, g_descs, dlen);

	long bfd = sys4(SYS_openat, AT_FDCWD, (long)block_path, O_RDWR, 0);
	if (bfd < 0) return 5;
	i64 part_sz = get_size(bfd);
	u64 vb_off = ((u64)orig_sz + 4095) & ~(u64)4095;
	if (part_sz < 0 || vb_off + vb_sz + 64 > (u64)part_sz) {
		sys1(SYS_close, bfd); return 6;
	}

	u8 footer[64];
	m_set(footer, 0, sizeof(footer));
	m_cpy(footer + 0, "AVBf", 4);
	wr32be(footer + 4, 1);
	wr32be(footer + 8, 0);
	wr64be(footer + 12, (u64)orig_sz);
	wr64be(footer + 20, vb_off);
	wr64be(footer + 28, vb_sz);

	if (pwrite_all(bfd, g_vb, vb_sz, vb_off) < 0 ||
	    pwrite_all(bfd, footer, 64, (u64)(part_sz - 64)) < 0) {
		sys1(SYS_close, bfd); return 7;
	}
	sys1(SYS_fsync, bfd);
	sys1(SYS_close, bfd);
	return 0;
}

__attribute__((used)) void c_main(long *sp)
{
	int argc = (int)sp[0];
	char **argv = (char **)(sp + 1);
	int rc = 2;
	if (argc == 4 && s_cmp(argv[1], "extract") == 0)
		rc = cmd_extract(argv[2], argv[3]);
	else if (argc == 5 && s_cmp(argv[1], "apply") == 0)
		rc = cmd_apply(argv[2], argv[3], argv[4]);
	sys1(SYS_exit_group, rc);
}

__attribute__((naked)) void _start(void)
{
	__asm__ volatile(
		"mov x0, sp\n"
		"bl c_main\n"
	);
}
