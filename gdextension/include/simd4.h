#ifndef SIMD4_H
#define SIMD4_H

// Four floats at a time: SSE2 on x86-64, NEON on arm64, plain arrays elsewhere.
#include <cmath>
#if defined(_M_X64) || defined(__SSE2__)
#include <emmintrin.h>
#define SIMD4_SSE
#elif defined(__aarch64__)
#include <arm_neon.h>
#define SIMD4_NEON
#endif

namespace engine_sim {

struct F4 {
#if defined(SIMD4_SSE)
    __m128 v;
    F4() {}
    F4(__m128 a) : v(a) {}
    F4(float a) : v(_mm_set1_ps(a)) {}
    static F4 load(const float *p) { return _mm_loadu_ps(p); }
    void store(float *p) const { _mm_storeu_ps(p, v); }
#elif defined(SIMD4_NEON)
    float32x4_t v;
    F4() {}
    F4(float32x4_t a) : v(a) {}
    F4(float a) : v(vdupq_n_f32(a)) {}
    static F4 load(const float *p) { return vld1q_f32(p); }
    void store(float *p) const { vst1q_f32(p, v); }
#else
    float v[4];
    F4() {}
    F4(float a) { for (float &x : v) x = a; }
    static F4 load(const float *p) { F4 o; for (int i = 0; i < 4; i++) o.v[i] = p[i]; return o; }
    void store(float *p) const { for (int i = 0; i < 4; i++) p[i] = v[i]; }
#endif
};

#if defined(SIMD4_SSE)
static inline F4 operator+(F4 a, F4 b) { return _mm_add_ps(a.v, b.v); }
static inline F4 operator-(F4 a, F4 b) { return _mm_sub_ps(a.v, b.v); }
static inline F4 operator*(F4 a, F4 b) { return _mm_mul_ps(a.v, b.v); }
static inline F4 operator/(F4 a, F4 b) { return _mm_div_ps(a.v, b.v); }
static inline F4 min4(F4 a, F4 b) { return _mm_min_ps(a.v, b.v); }
static inline F4 max4(F4 a, F4 b) { return _mm_max_ps(a.v, b.v); }
static inline F4 sqrt4(F4 a) { return _mm_sqrt_ps(a.v); }
static inline F4 abs4(F4 a) { return _mm_andnot_ps(_mm_set1_ps(-0.0f), a.v); }
// a > b ? x : y
static inline F4 pick(F4 a, F4 b, F4 x, F4 y) { __m128 m = _mm_cmpgt_ps(a.v, b.v); return _mm_or_ps(_mm_and_ps(m, x.v), _mm_andnot_ps(m, y.v)); }
#elif defined(SIMD4_NEON)
static inline F4 operator+(F4 a, F4 b) { return vaddq_f32(a.v, b.v); }
static inline F4 operator-(F4 a, F4 b) { return vsubq_f32(a.v, b.v); }
static inline F4 operator*(F4 a, F4 b) { return vmulq_f32(a.v, b.v); }
static inline F4 operator/(F4 a, F4 b) { return vdivq_f32(a.v, b.v); }
static inline F4 min4(F4 a, F4 b) { return vminq_f32(a.v, b.v); }
static inline F4 max4(F4 a, F4 b) { return vmaxq_f32(a.v, b.v); }
static inline F4 sqrt4(F4 a) { return vsqrtq_f32(a.v); }
static inline F4 abs4(F4 a) { return vabsq_f32(a.v); }
static inline F4 pick(F4 a, F4 b, F4 x, F4 y) { return vbslq_f32(vcgtq_f32(a.v, b.v), x.v, y.v); }
#else
#define SIMD4_OP(name, expr) static inline F4 name(F4 a, F4 b) { F4 o; for (int i = 0; i < 4; i++) o.v[i] = expr; return o; }
SIMD4_OP(operator+, a.v[i] + b.v[i])
SIMD4_OP(operator-, a.v[i] - b.v[i])
SIMD4_OP(operator*, a.v[i] * b.v[i])
SIMD4_OP(operator/, a.v[i] / b.v[i])
SIMD4_OP(min4, a.v[i] < b.v[i] ? a.v[i] : b.v[i])
SIMD4_OP(max4, a.v[i] > b.v[i] ? a.v[i] : b.v[i])
#undef SIMD4_OP
static inline F4 sqrt4(F4 a) { for (float &x : a.v) x = std::sqrt(x); return a; }
static inline F4 abs4(F4 a) { for (float &x : a.v) x = std::fabs(x); return a; }
static inline F4 pick(F4 a, F4 b, F4 x, F4 y) { for (int i = 0; i < 4; i++) x.v[i] = a.v[i] > b.v[i] ? x.v[i] : y.v[i]; return x; }
#endif

} // namespace engine_sim

#endif // SIMD4_H
