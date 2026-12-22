// Soft summer clouds for the whole sky, worked out once by marching rays through a cloud field.
//   gcc -O3 -march=native -ffast-math -fopenmp tools/sky.c -lm -o /tmp/sky && /tmp/sky 1536 tools/raw/sky.rgb
// The picture is the sky seen from below: the middle is straight up, the edge of the circle is the horizon.
// r = how much cloud, g = how brightly lit it is, b = roofs and palms along the horizon, only used in reflections.
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
static inline unsigned h3(int x, int y, int z) { unsigned h = x * 374761393u + y * 668265263u + z * 2147483647u; h = (h ^ (h >> 13)) * 1274126177u; return h ^ (h >> 16); }
static inline float r3(int x, int y, int z) { return (h3(x, y, z) & 0xffffff) / 16777216.f; }
static inline float fade(float t) { return t * t * t * (t * (t * 6 - 15) + 10); }
static float vnoise(float x, float y, float z) {
	int i = floorf(x), j = floorf(y), k = floorf(z); float u = fade(x - i), v = fade(y - j), w = fade(z - k), s = 0;
	for (int a = 0; a < 2; a++) for (int b = 0; b < 2; b++) for (int c = 0; c < 2; c++) s += r3(i + a, j + b, k + c) * (a ? u : 1 - u) * (b ? v : 1 - v) * (c ? w : 1 - w);
	return s;
}
static float worley(float x, float y, float z) {   // 1 in the middle of a puff, 0 between them
	int i = floorf(x), j = floorf(y), k = floorf(z); float m = 9;
	for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) for (int c = -1; c < 2; c++) {
		unsigned h = h3(i + a, j + b, k + c); float dx = i + a + (h & 1023) / 1024.f - x, dy = j + b + ((h >> 10) & 1023) / 1024.f - y, dz = k + c + ((h >> 20) & 1023) / 1024.f - z, d = dx * dx + dy * dy + dz * dz; if (d < m) m = d; }
	return 1 - fminf(1, sqrtf(m));
}
static inline float ss(float a, float b, float x) { float t = fminf(1, fmaxf(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
#define LO .85f
#define HI 3.3f
static float dens(float x, float y, float z) {   // kilometres
	float h = (y - LO) / (HI - LO); if (h < 0 || h > 1) return 0;
	float c = .62f * vnoise(x * .21f + 7, 3.1f, z * .21f + 2) + .38f * vnoise(x * .52f, 9.7f, z * .52f + 5); float top = .22f + 1.25f * ss(.50f, .78f, c);   // big clouds grow taller
	float q = 1 - h / top; if (q <= 0) return 0; float cover = ss(.50f, .80f, c) * ss(0, .07f, h) * sqrtf(q); if (cover < .02f) return 0;
	float n = .52f * worley(x * .55f + 9, y * .72f, z * .55f) + .48f * worley(x * 1.25f, y * 1.40f, z * 1.25f);   // round puffs, no wisps
	return fmaxf(0, n - (.86f - .50f * cover)) * 26.f;
}
int main(int ac, char **av) {
	int N = atoi(av[1]); unsigned char *o = calloc(N * N, 3); const float sx = .4209f, sy = .7817f, sz = .4610f, R = 6371;
	#pragma omp parallel for schedule(dynamic, 4)
	for (int py = 0; py < N; py++) for (int px = 0; px < N; px++) {
		float u = ((px + .5f) / N * 2 - 1) / .98f, v = ((py + .5f) / N * 2 - 1) / .98f, r2 = u * u + v * v; if (r2 > 1.0f) r2 = 1.0f, u /= sqrtf(u * u + v * v), v /= sqrtf(u * u + v * v);
		float dy = (1 - r2) / (1 + r2), dx = 2 * u / (1 + r2), dz = 2 * v / (1 + r2); if (dy < .004f) dy = .004f;
		float b = R * dy, t0 = -b + sqrtf(b * b + 2 * R * LO + LO * LO), t1 = -b + sqrtf(b * b + 2 * R * HI + HI * HI); if (t1 > t0 + 24) t1 = t0 + 24;
		int n = 44 + (int)(30 * (1 - dy)); float st = (t1 - t0) / n, T = 1, L = 0, W = 0, dist = 0, jit = r3(px, py, 77);
		for (int i = 0; i < n && T > .015f; i++) {
			float t = t0 + (i + jit) * st, x = dx * t, z = dz * t, y = dy * t + (x * x + z * z) / (2 * R), d = dens(x + 31, y, z + 12); if (d <= 0) continue;
			float s = 0; for (int k = 1; k <= 6; k++) { float q = .055f * k * k * .55f + .03f; s += dens(x + 31 + sx * q, y + sy * q, z + 12 + sz * q) * .075f * k; }
			float h = (y - LO) / (HI - LO), sun = .60f * expf(-s * .55f) + .40f * expf(-s * .12f), lit = .20f + .42f * h + .52f * sun, a = 1 - expf(-d * st * 5.2f); L += T * a * lit; W += T * a; dist += T * a * t; T *= 1 - a;
		}
		float cov = 1 - T, br = W > 1e-4f ? L / W : 1; if (W > 1e-4f) cov *= expf(-fmaxf(0, dist / W - 6) / 34.f);
		// a little high, thin cloud
		float tc = 9.f / fmaxf(dy, .05f), cx = dx * tc, cz = dz * tc, w = 0, am = .5f, fr = .11f; for (int k = 0; k < 5; k++) { w += am * vnoise(cx * fr * 1.0f + 40 + k * 9, k * 3.3f, cz * fr * 3.4f + cx * fr * .8f); am *= .52f; fr *= 2.1f; }
		float ci = ss(.60f, .80f, w) * .10f * ss(.03f, .30f, dy); br = (br * cov + .95f * ci * (1 - cov)) / fmaxf(1e-4f, cov + ci * (1 - cov)); cov = cov + ci * (1 - cov);
		// what stands around you, for windows and wet things to reflect
		float az = atan2f(dz, dx) * 57.2958f + 180, el = asinf(dy) * 57.2958f, top = 0; for (int k = 0; k < 3; k++) { float wd = 7.f + 5.f * k; int c = floorf(az / wd + k * .37f); float hh = (3 + 17 * powf(r3(c, k, 5), 2.2f)) * (k ? .7f : 1); if (hh > top) top = hh; }
		float sk = 1 - ss(top - 1.2f, top + 1.2f, el);
		unsigned char *q = o + (py * N + px) * 3; q[0] = 255 * fminf(1, cov) + .5f; q[1] = 255 * fminf(1, fmaxf(0, br)) + .5f; q[2] = 255 * sk + .5f;
	}
	FILE *f = fopen(av[2], "wb"); fwrite(o, 3, N * N, f); fclose(f); return 0;
}
