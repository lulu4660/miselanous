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

#[allow(clippy::excessive_precision, clippy::approx_constant)] // fdlibm literals, kept bit-exact
mod fdlibm {
    // ---- JS `Math.sin` / `Math.cos` (V8 uses fdlibm) ----
    // libm's sin/cos can differ from fdlibm in the last bit. The road resampling in world.rs amplifies
    // 1e-13 differences in the loop control points to metres, so the loop's cos/sin are ported
    // exactly. Valid for |x| < ~1e5 (medium-range reduction, which is all the generator needs).

    const PIO2_1: f64 = 1.570_796_326_734_125_6;
    const PIO2_1T: f64 = 6.077_100_506_506_192e-11;
    const PIO2_2: f64 = 6.077_100_506_303_966e-11;
    const PIO2_2T: f64 = 2.022_266_248_795_950_6e-21;
    const PIO2_3: f64 = 2.022_266_248_711_166_5e-21;
    const PIO2_3T: f64 = 8.478_427_660_368_899_6e-32;
    const INVPIO2: f64 = 6.366_197_723_675_814e-1;

    fn high_word(x: f64) -> u32 {
        (x.to_bits() >> 32) as u32
    }

    fn k_sin(x: f64, y: f64, iy: bool) -> f64 {
        const S1: f64 = -1.666_666_666_666_663_2e-1;
        const S2: f64 = 8.333_333_333_322_49e-3;
        const S3: f64 = -1.984_126_982_985_795e-4;
        const S4: f64 = 2.755_731_370_707_007e-6;
        const S5: f64 = -2.505_076_025_340_686_3e-8;
        const S6: f64 = 1.589_690_995_211_55e-10;
        if (high_word(x) & 0x7fff_ffff) < 0x3e40_0000 && x as i32 == 0 {
            return x;
        }
        let z = x * x;
        let v = z * x;
        let r = S2 + z * (S3 + z * (S4 + z * (S5 + z * S6)));
        if !iy {
            x + v * (S1 + z * r)
        } else {
            x - ((z * (0.5 * y - v * r) - y) - v * S1)
        }
    }

    fn k_cos(x: f64, y: f64) -> f64 {
        const C1: f64 = 4.166_666_666_666_66e-2;
        const C2: f64 = -1.388_888_888_887_411e-3;
        const C3: f64 = 2.480_158_728_947_673e-5;
        const C4: f64 = -2.755_731_435_139_066_3e-7;
        const C5: f64 = 2.087_572_321_298_175e-9;
        const C6: f64 = -1.135_964_755_778_819_5e-11;
        let ix = high_word(x) & 0x7fff_ffff;
        if ix < 0x3e40_0000 && x as i32 == 0 {
            return 1.0;
        }
        let z = x * x;
        let r = z * (C1 + z * (C2 + z * (C3 + z * (C4 + z * (C5 + z * C6)))));
        if ix < 0x3FD3_3333 {
            1.0 - (0.5 * z - (z * r - x * y))
        } else {
            let qx = if ix > 0x3fe9_0000 { 0.28125 } else { f64::from_bits(u64::from(ix - 0x0020_0000) << 32) };
            let hz = 0.5 * z - qx;
            let a = 1.0 - qx;
            a - (hz - (z * r - x * y))
        }
    }

    /// fdlibm `__ieee754_rem_pio2` for 3pi/4 < |x| < 2^19 pi/2 and the smaller cases: (n, y0, y1).
    fn rem_pio2(x: f64) -> (i32, f64, f64) {
        let hx = high_word(x);
        let ix = hx & 0x7fff_ffff;
        let neg = hx & 0x8000_0000 != 0;
        if ix < 0x4002_d97c {
            // |x| < 3pi/4: one step
            let (z, n) = if neg { (x + PIO2_1, -1) } else { (x - PIO2_1, 1) };
            if ix != 0x3ff9_21fb {
                let y0 = z - PIO2_1T;
                return (n, y0, (z - y0) - PIO2_1T);
            }
            let z = if neg { z + PIO2_2 } else { z - PIO2_2 };
            let y0 = z - PIO2_2T;
            return (n, y0, (z - y0) - PIO2_2T);
        }
        assert!(ix <= 0x4139_21fb, "rem_pio2: |x| too large for the medium-range port");
        let t = x.abs();
        let n = (t * INVPIO2 + 0.5) as i32;
        let fnn = f64::from(n);
        let mut r = t - fnn * PIO2_1;
        let mut w = fnn * PIO2_1T;
        let mut y0 = r - w;
        let j = (ix >> 20) as i32;
        let mut i = j - ((high_word(y0) >> 20) & 0x7ff) as i32;
        if i > 16 {
            let t = r;
            w = fnn * PIO2_2;
            r = t - w;
            w = fnn * PIO2_2T - ((t - r) - w);
            y0 = r - w;
            i = j - ((high_word(y0) >> 20) & 0x7ff) as i32;
            if i > 49 {
                let t = r;
                w = fnn * PIO2_3;
                r = t - w;
                w = fnn * PIO2_3T - ((t - r) - w);
                y0 = r - w;
            }
        }
        let y1 = (r - y0) - w;
        if neg { (-n, -y0, -y1) } else { (n, y0, y1) }
    }

    /// `Math.cos` as V8 computes it.
    pub fn js_cos(x: f64) -> f64 {
        let ix = high_word(x) & 0x7fff_ffff;
        if ix <= 0x3fe9_21fb {
            return k_cos(x, 0.0);
        }
        let (n, y0, y1) = rem_pio2(x);
        match n & 3 {
            0 => k_cos(y0, y1),
            1 => -k_sin(y0, y1, true),
            2 => -k_cos(y0, y1),
            _ => k_sin(y0, y1, true),
        }
    }

    /// `Math.sin` as V8 computes it.
    pub fn js_sin(x: f64) -> f64 {
        let ix = high_word(x) & 0x7fff_ffff;
        if ix <= 0x3fe9_21fb {
            return k_sin(x, 0.0, false);
        }
        let (n, y0, y1) = rem_pio2(x);
        match n & 3 {
            0 => k_sin(y0, y1, true),
            1 => k_cos(y0, y1),
            2 => -k_sin(y0, y1, true),
            _ => -k_cos(y0, y1),
        }
    }

}
pub use fdlibm::{js_cos, js_sin};
