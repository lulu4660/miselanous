//! Port of ../hors-piste/src/noise.js: mulberry32 PRNG, seeded 2D simplex noise, fbm, helpers.
//! All math is f64 and the PRNG uses wrapping u32 ops, to match JS bit for bit.

/// JS `Math.hypot` as V8 implements it (max-scaling + Kahan summation). It can differ from libm's
/// `hypot` in the last bit, which is enough to flip f32 roundings of baked grids.
pub fn hypot(v: &[f64]) -> f64 {
    let max = v.iter().fold(0.0_f64, |m, x| m.max(x.abs()));
    if max == 0.0 {
        return 0.0;
    }
    let (mut sum, mut comp) = (0.0_f64, 0.0_f64);
    for x in v {
        let n = x.abs() / max;
        let summand = n * n - comp;
        let prelim = sum + summand;
        comp = (prelim - sum) - summand;
        sum = prelim;
    }
    sum.sqrt() * max
}

/// `Math.hypot(a, b)`.
pub fn hypot2(a: f64, b: f64) -> f64 {
    hypot(&[a, b])
}

/// Seeded PRNG returning floats in [0, 1) (JS `mulberry32`).
pub struct Mulberry32 {
    a: u32,
}

pub fn mulberry32(seed: u32) -> Mulberry32 {
    Mulberry32 { a: seed }
}

impl Mulberry32 {
    #[allow(clippy::should_implement_trait)]
    pub fn next(&mut self) -> f64 {
        self.a = self.a.wrapping_add(0x6d2b_79f5);
        let mut t = self.a;
        t = (t ^ (t >> 15)).wrapping_mul(t | 1);
        t ^= t.wrapping_add((t ^ (t >> 7)).wrapping_mul(t | 61));
        f64::from(t ^ (t >> 14)) / 4_294_967_296.0
    }
}

const GRAD: [[f64; 2]; 8] = [
    [1.0, 1.0], [-1.0, 1.0], [1.0, -1.0], [-1.0, -1.0],
    [1.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0],
];

/// Seeded 2D simplex noise, output in about [-1, 1].
pub struct Noise2D {
    perm: [u8; 512],
}

/// JS `createNoise2D(seed)`. `seed` is taken modulo 2^32 like `seed >>> 0`.
pub fn create_noise_2d(seed: u32) -> Noise2D {
    let mut rnd = mulberry32(seed);
    let mut p = [0u8; 256];
    for (i, v) in p.iter_mut().enumerate() {
        *v = i as u8;
    }
    for i in (1..256usize).rev() {
        let j = (rnd.next() * (i + 1) as f64).floor() as usize;
        p.swap(i, j);
    }
    let mut perm = [0u8; 512];
    for (i, v) in perm.iter_mut().enumerate() {
        *v = p[i & 255];
    }
    Noise2D { perm }
}

impl Noise2D {
    pub fn noise(&self, x: f64, y: f64) -> f64 {
        let f2 = 0.5 * (3.0_f64.sqrt() - 1.0);
        let g2 = (3.0 - 3.0_f64.sqrt()) / 6.0;
        let s = (x + y) * f2;
        let i = (x + s).floor();
        let j = (y + s).floor();
        let t = (i + j) * g2;
        let x0 = x - (i - t);
        let y0 = y - (j - t);
        let (i1, j1) = if x0 > y0 { (1usize, 0usize) } else { (0, 1) };
        let x1 = x0 - i1 as f64 + g2;
        let y1 = y0 - j1 as f64 + g2;
        let x2 = x0 - 1.0 + 2.0 * g2;
        let y2 = y0 - 1.0 + 2.0 * g2;
        // JS `i & 255` on a possibly negative double: two's complement, same as i64 here.
        let ii = (i as i64 & 255) as usize;
        let jj = (j as i64 & 255) as usize;
        let perm = &self.perm;
        let mut n = 0.0;
        let mut t0 = 0.5 - x0 * x0 - y0 * y0;
        if t0 > 0.0 {
            let g = GRAD[(perm[ii + perm[jj] as usize] & 7) as usize];
            t0 *= t0;
            n += t0 * t0 * (g[0] * x0 + g[1] * y0);
        }
        let mut t1 = 0.5 - x1 * x1 - y1 * y1;
        if t1 > 0.0 {
            let g = GRAD[(perm[ii + i1 + perm[jj + j1] as usize] & 7) as usize];
            t1 *= t1;
            n += t1 * t1 * (g[0] * x1 + g[1] * y1);
        }
        let mut t2 = 0.5 - x2 * x2 - y2 * y2;
        if t2 > 0.0 {
            let g = GRAD[(perm[ii + 1 + perm[jj + 1] as usize] & 7) as usize];
            t2 *= t2;
            n += t2 * t2 * (g[0] * x2 + g[1] * y2);
        }
        70.0 * n
    }
}

/// Fractal sum of `noise`, normalised to about [-1, 1].
pub fn fbm_with(noise: &Noise2D, x: f64, y: f64, octaves: u32, lac: f64, gain: f64) -> f64 {
    let (mut a, mut f, mut s, mut n) = (1.0, 1.0, 0.0, 0.0);
    for o in 0..octaves {
        let o = f64::from(o);
        s += a * noise.noise(x * f + o * 17.13, y * f - o * 9.71);
        n += a;
        a *= gain;
        f *= lac;
    }
    s / n
}

/// `fbm(noise, x, y, octaves)` with the JS defaults (lacunarity 2.03, gain 0.5).
pub fn fbm(noise: &Noise2D, x: f64, y: f64, octaves: u32) -> f64 {
    fbm_with(noise, x, y, octaves, 2.03, 0.5)
}

pub fn clamp(v: f64, a: f64, b: f64) -> f64 {
    if v < a { a } else if v > b { b } else { v }
}

pub fn lerp(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

pub fn smoothstep(a: f64, b: f64, x: f64) -> f64 {
    let t = clamp((x - a) / (b - a), 0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}
