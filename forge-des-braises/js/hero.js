// Modular pixel-art hero. A jointed puppet is rasterised in software at native
// resolution (signed-distance shapes, 4-tone shading, per-part outlines), dressed
// from the equipped items and animated with keyframed poses. Frames are cached
// per (equipment, animation, frame) so the per-frame cost is a single drawImage.
G.hero = (() => {
  const U = G.util, D = G.data;
  const FW = 132, FH = 120, AX = 58, AY = 112; // frame size, foot anchor (ground at AY)
  const K = 1.3; // design units -> pixels (the rig is authored small, rendered larger)
  const N = FW * FH;
  const frame = new Uint32Array(N);
  const part = new Uint32Array(N);
  const pout = new Uint32Array(N);
  const sid = new Int16Array(N).fill(-1);
  let x0 = FW, y0 = FH, x1 = -1, y1 = -1, sidBase = 0;

  // ------------------------------------------------------------------ colour
  const hexRgb = (h) => {
    const n = parseInt(h.slice(1), 16);
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
  };
  const pack = (c) => ((255 << 24) | (c[2] << 16) | (c[1] << 8) | c[0]) >>> 0;
  const mixc = (a, b, t) => [0, 1, 2].map((i) => Math.round(a[i] + (b[i] - a[i]) * t));
  const pal = (arr) => arr.map((h) => pack(hexRgb(h)));
  const INK = [16, 8, 18];
  // 5 tones: 0 outline, 1 shadow, 2 base, 3 light, 4 highlight
  function ramp(hex) {
    const c = hexRgb(hex);
    return [mixc(c, INK, 0.84), mixc(c, INK, 0.6), mixc(c, INK, 0.32), c, mixc(c, [255, 250, 235], 0.5)].map(pack);
  }
  const PAL = {
    skin: pal(["#3a1810", "#8e4a32", "#c47a56", "#e8a27a", "#f8caa2"]),
    hair: pal(["#140808", "#3a1a12", "#5e2c1a", "#874422", "#a86234"]),
    tunic: pal(["#170a0e", "#3c1a20", "#5e2a2e", "#82403a", "#a65e4c"]),
    pants: pal(["#0e0a12", "#231c2c", "#382c44", "#4e405c", "#6a5a78"]),
    strap: pal(["#140a06", "#3a2014", "#5a3420", "#7a4c2c", "#9a6840"]),
    leather: pal(["#1c0e08", "#4e2a18", "#7c4a28", "#a8703c", "#d4a060"]),
    iron: pal(["#0f1118", "#343a46", "#5a636f", "#8e98a6", "#d2dae4"]),
    gold: pal(["#241204", "#6e420e", "#b47616", "#e8ae34", "#ffe692"]),
    ember: pal(["#140606", "#3a100c", "#6a1e16", "#a83420", "#ff7a30"]),
    horn: pal(["#221a12", "#6a5a44", "#b0a07e", "#e0d4b0", "#fff8e0"]),
  };
  const MAT = ["leather", "iron", "gold", "ember"];
  const C = (h) => pack(hexRgb(h));
  const GLOW = C("#ffd25a"), GLOW2 = C("#ff8a2a"), EYE = C("#1a0e16"), WHITE = C("#fff6e0");
  const rarityRamp = D.RARITIES.map((r) => ramp(r.color));
  const capeRamp = D.RARITIES.map((r) => {
    const c = hexRgb(r.color);
    return [mixc(c, INK, 0.86), mixc(c, INK, 0.68), mixc(c, INK, 0.5), mixc(c, INK, 0.3), mixc(c, INK, 0.08)].map(pack);
  });

  // ------------------------------------------------------------------ raster
  function touch(x, y) {
    if (x < x0) x0 = x;
    if (x > x1) x1 = x;
    if (y < y0) y0 = y;
    if (y > y1) y1 = y;
  }
  const toPx = (p) => [AX + (p[0] - AX) * K, AY + (p[1] - AY) * K];
  function putPx(x, y, c, o) {
    x = Math.floor(x); y = Math.floor(y);
    if (x < 1 || y < 1 || x >= FW - 1 || y >= FH - 1) return;
    const i = y * FW + x;
    part[i] = c;
    pout[i] = o;
    touch(x, y);
  }
  function putInPx(x, y, c) {
    x = Math.floor(x); y = Math.floor(y);
    if (x < 1 || y < 1 || x >= FW - 1 || y >= FH - 1) return;
    const i = y * FW + x;
    if (part[i]) part[i] = c;
  }
  // design-space point
  const put = (x, y, c, o) => { const q = toPx([x, y]); putPx(q[0], q[1], c, o); };
  const putIn = (x, y, c) => { const q = toPx([x, y]); putInPx(q[0], q[1], c); };
  // design-space anchor + pixel offset (for tiny pixel clusters that must stay contiguous)
  const putR = (b, dx, dy, c, o) => { const q = toPx(b); putPx(q[0] + dx, q[1] + dy, c, o); };
  const putInR = (b, dx, dy, c) => { const q = toPx(b); putInPx(q[0] + dx, q[1] + dy, c); };
  function lineIn(a, b, c, step = 1) {
    a = toPx(a); b = toPx(b);
    const n = Math.max(1, Math.ceil(Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1]))));
    for (let k = 0; k <= n; k += step) putInPx(a[0] + ((b[0] - a[0]) * k) / n, a[1] + ((b[1] - a[1]) * k) / n, c);
  }

  const LX = -0.55, LY = -0.83; // towards the light (top-left)
  // shapes: [{f, p, dim, flat, edge}], first match wins (priority order)
  function fill(shapes, bb) {
    const p0 = toPx([bb[0], bb[1]]), p1 = toPx([bb[2], bb[3]]);
    const ax = Math.max(1, Math.floor(p0[0])), ay = Math.max(1, Math.floor(p0[1]));
    const bx = Math.min(FW - 2, Math.ceil(p1[0])), by = Math.min(FH - 2, Math.ceil(p1[1]));
    const base = sidBase;
    sidBase += shapes.length;
    let edges = false;
    for (let y = ay; y <= by; y++)
      for (let x = ax; x <= bx; x++) {
        const px = AX + (x + 0.5 - AX) / K, py = AY + (y + 0.5 - AY) / K;
        let s = null, si = -1, d = 0;
        for (let k = 0; k < shapes.length; k++) {
          const dd = shapes[k].f(px, py);
          if (dd <= 0) { s = shapes[k]; si = k; d = dd; break; }
        }
        if (!s) continue;
        let k;
        if (s.flat !== undefined) k = s.flat;
        else {
          const e = 0.6 / K;
          let nx = s.f(px + e, py) - s.f(px - e, py), ny = s.f(px, py + e) - s.f(px, py - e);
          const nl = Math.hypot(nx, ny) || 1;
          nx /= nl; ny /= nl;
          const depth = -d * K, l = nx * LX + ny * LY;
          k = 2;
          if (l > 0.3 && depth < (s.lw || 2.3)) k = 3;
          if (l > 0.74 && depth < 1.15) k = 4;
          if (l < -0.3 && depth < (s.sw || 2.4)) k = 1;
        }
        if (s.dim) k = Math.max(1, k - s.dim);
        putPx(x, y, s.p[k], s.p[0]);
        sid[y * FW + x] = base + si;
        if (s.edge) edges = true;
      }
    if (!edges) return;
    for (let y = ay; y <= by; y++)
      for (let x = ax; x <= bx; x++) {
        const i = y * FW + x, s = sid[i] - base;
        if (s < 0 || s >= shapes.length || !shapes[s].edge) continue;
        const sh = shapes[s];
        for (const j of [i - 1, i + 1, i - FW, i + FW]) {
          const o = sid[j] - base;
          if (o >= 0 && o < shapes.length && o !== s && o > s) {
            part[i] = sh.p[sh.edgeTone === undefined ? 0 : sh.edgeTone];
            break;
          }
        }
      }
  }
  // composite the part onto the frame with a 1px outline (each pixel's own dark tone)
  function commit() {
    if (x1 < 0) return;
    const ax = x0 - 1, ay = y0 - 1, bx = x1 + 1, by = y1 + 1;
    for (let y = ay; y <= by; y++)
      for (let x = ax; x <= bx; x++) {
        const i = y * FW + x;
        if (part[i]) frame[i] = part[i];
        else {
          const o = pout[i - 1] || pout[i + 1] || pout[i - FW] || pout[i + FW];
          if (o) frame[i] = o;
        }
      }
    for (let y = ay; y <= by; y++)
      for (let x = ax; x <= bx; x++) {
        const i = y * FW + x;
        part[i] = 0; pout[i] = 0; sid[i] = -1;
      }
    x0 = FW; y0 = FH; x1 = -1; y1 = -1; sidBase = 0;
  }

  // ------------------------------------------------------------------ geometry
  const R = Math.PI / 180;
  // angle convention: 0 = down, 90 = forward (+x), 180 = up, -90 = back
  const dir = (a) => [Math.sin(a * R), Math.cos(a * R)];
  const add = (p, a, l) => { const d = dir(a); return [p[0] + d[0] * l, p[1] + d[1] * l]; };
  const off = (p, dx, dy) => [p[0] + dx, p[1] + dy];
  const lerp2 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  function cap(a, b, ra, rb = ra) {
    const bax = b[0] - a[0], bay = b[1] - a[1], L2 = bax * bax + bay * bay || 1e-6;
    return (x, y) => {
      const pax = x - a[0], pay = y - a[1];
      let t = (pax * bax + pay * bay) / L2;
      t = t < 0 ? 0 : t > 1 ? 1 : t;
      return Math.hypot(pax - bax * t, pay - bay * t) - (ra + (rb - ra) * t);
    };
  }
  const circ = (c, r) => (x, y) => Math.hypot(x - c[0], y - c[1]) - r;
  const ell = (c, rx, ry) => (x, y) => {
    const dx = (x - c[0]) / rx, dy = (y - c[1]) / ry;
    return (Math.hypot(dx, dy) - 1) * Math.min(rx, ry);
  };
  const uni = (...fs) => (x, y) => { let m = 1e9; for (const f of fs) m = Math.min(m, f(x, y)); return m; };
  const inter = (...fs) => (x, y) => { let m = -1e9; for (const f of fs) m = Math.max(m, f(x, y)); return m; };
  const sub = (f, g) => (x, y) => Math.max(f(x, y), -g(x, y));
  const below = (yy) => (x, y) => yy - y; // inside where y > yy
  const above = (yy) => (x, y) => y - yy; // inside where y < yy
  const leftOf = (xx) => (x, y) => x - xx; // inside where x < xx
  // local frame: u along "right", v along "up" (angle a)
  function frameOf(o, a) {
    const up = dir(a), rt = [-up[1], up[0]];
    return (u, v) => [o[0] + rt[0] * u + up[0] * v, o[1] + rt[1] * u + up[1] * v];
  }
  // oriented rounded trapezoid: origin o, axis angle a, length h, half widths w0 -> w1, rounding r
  function trap(o, a, h, w0, w1, r, cu = 0) {
    const up = dir(a), rt = [-up[1], up[0]];
    return (x, y) => {
      const dx = x - o[0], dy = y - o[1];
      const v = dx * up[0] + dy * up[1], u = dx * rt[0] + dy * rt[1] - cu;
      const t = v / h < 0 ? 0 : v / h > 1 ? 1 : v / h;
      const hw = w0 + (w1 - w0) * t;
      const qx = Math.abs(u) - (hw - r), qy = Math.abs(v - h / 2) - (h / 2 - r);
      return Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - r;
    };
  }
  function bbOf(pts, pad) {
    let a = 1e9, b = 1e9, c = -1e9, d = -1e9;
    for (const p of pts) {
      a = Math.min(a, p[0]); b = Math.min(b, p[1]); c = Math.max(c, p[0]); d = Math.max(d, p[1]);
    }
    return [a - pad, b - pad, c + pad, d + pad];
  }

  // ------------------------------------------------------------------ weapons
  function scale2x(src, w, h) {
    const out = new Uint32Array(w * h * 4), W = w * 2;
    const at = (x, y) => src[Math.min(h - 1, Math.max(0, y)) * w + Math.min(w - 1, Math.max(0, x))];
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        const P = at(x, y), A = at(x, y - 1), B = at(x + 1, y), Cc = at(x - 1, y), Dd = at(x, y + 1);
        let e0 = P, e1 = P, e2 = P, e3 = P;
        if (Cc === A && Cc !== Dd && A !== B) e0 = A;
        if (A === B && A !== Cc && B !== Dd) e1 = B;
        if (Dd === Cc && Dd !== B && Cc !== A) e2 = Cc;
        if (B === Dd && B !== A && Dd !== Cc) e3 = Dd;
        out[2 * y * W + 2 * x] = e0;
        out[2 * y * W + 2 * x + 1] = e1;
        out[(2 * y + 1) * W + 2 * x] = e2;
        out[(2 * y + 1) * W + 2 * x + 1] = e3;
      }
    return [out, w * 2, h * 2];
  }
  const wcache = {};
  function weaponData(idx) {
    if (wcache[idx]) return wcache[idx];
    const img = G.img["i_weapon" + idx];
    const w = img.width, h = img.height;
    const [, x] = U.canvas(w, h);
    x.drawImage(img, 0, 0);
    const d = new Uint32Array(x.getImageData(0, 0, w, h).data.buffer.slice(0));
    let hb = null, tp = null, hv = 1e9, tv = -1e9;
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++) {
        const k = j * w + i;
        if (d[k] >>> 24 < 128) { d[k] = 0; continue; }
        d[k] = (d[k] | 0xff000000) >>> 0;
        const v = i - j;
        if (v < hv) { hv = v; hb = [i + 0.5, j + 0.5]; }
        if (v > tv) { tv = v; tp = [i + 0.5, j + 0.5]; }
      }
    let src = d, sw = w, sh = h;
    for (let k = 0; k < 2; k++) [src, sw, sh] = scale2x(src, sw, sh);
    const len = Math.hypot(tp[0] - hb[0], tp[1] - hb[1]);
    const grip = lerp2(hb, tp, 0.16);
    const ang = Math.atan2(tp[0] - hb[0], tp[1] - hb[1]) / R;
    return (wcache[idx] = { px: src, w: sw, h: sh, grip, len, ang, hb });
  }
  const WSCALE = 1.08;
  function drawWeapon(g, a, wd) {
    g = toPx(g);
    const rot = (a - wd.ang) * R, cs = Math.cos(rot), sn = Math.sin(rot);
    const reach = wd.len * WSCALE + 4;
    for (let y = Math.floor(g[1] - reach); y <= g[1] + reach; y++)
      for (let x = Math.floor(g[0] - reach); x <= g[0] + reach; x++) {
        const dx = (x + 0.5 - g[0]) / WSCALE, dy = (y + 0.5 - g[1]) / WSCALE;
        const sx = dx * cs - dy * sn + wd.grip[0], sy = dy * cs + dx * sn + wd.grip[1];
        const ix = Math.floor(sx * 4), iy = Math.floor(sy * 4);
        if (ix < 0 || iy < 0 || ix >= wd.w || iy >= wd.h) continue;
        const c = wd.px[iy * wd.w + ix];
        if (c) putPx(x, y, c, 0);
      }
    commit();
  }
  const SMEAR = ["#f6dcb4", "#e6edf4", "#e6edf4", "#e6edf4", "#ffe692", "#ffe692", "#aef4ff", "#ffb060"].map(C);
  const SMEAR_HI = ["#fff6e6", "#ffffff", "#ffffff", "#ffffff", "#fffbe0", "#fffbe0", "#f0ffff", "#fff0c0"].map(C);
  function drawSmear(g, a0, a1, len, idx) {
    g = toPx(g);
    const lo = Math.min(a0, a1), hi = Math.max(a0, a1);
    if (hi - lo < 22) return;
    const col = SMEAR[idx], colHi = SMEAR_HI[idx];
    const R0 = len + 1.5;
    for (let y = Math.floor(g[1] - R0); y <= g[1] + R0; y++)
      for (let x = Math.floor(g[0] - R0); x <= g[0] + R0; x++) {
        if (x < 1 || y < 1 || x >= FW - 1 || y >= FH - 1) continue;
        const dx = x + 0.5 - g[0], dy = y + 0.5 - g[1];
        const r = Math.hypot(dx, dy);
        if (r > R0) continue;
        let a = Math.atan2(dx, dy) / R;
        while (a < lo) a += 360;
        if (a > hi) continue;
        const f = (a - a0) / (a1 - a0); // 0 trailing -> 1 leading
        if (f < 0.1) continue;
        const rin = len * (0.97 - 0.42 * f * f);
        if (r < rin) continue;
        if (f < 0.45 && (x + y) % 2) continue;
        frame[y * FW + x] = r > R0 - 2.2 || f > 0.8 ? colHi : col;
      }
  }

  // ------------------------------------------------------------------ rig
  const LEN = { th: 10, sn: 10, ua: 8, fa: 7 };
  const GROUND = AY - 2.5;
  function ik(hip, ank) {
    const L = LEN.th;
    let vx = ank[0] - hip[0], vy = ank[1] - hip[1];
    let d = Math.hypot(vx, vy);
    const maxD = L * 2 - 0.05;
    if (d > maxD) {
      ank = [hip[0] + (vx / d) * maxD, hip[1] + (vy / d) * maxD];
      vx = ank[0] - hip[0]; vy = ank[1] - hip[1]; d = maxD;
    }
    const mid = [(hip[0] + ank[0]) / 2, (hip[1] + ank[1]) / 2];
    const h = Math.sqrt(Math.max(0, L * L - (d / 2) * (d / 2)));
    let px = -vy / d, py = vx / d;
    if (px < 0) { px = -px; py = -py; }
    return [[mid[0] + px * h, mid[1] + py * h], ank];
  }
  function rig(p) {
    const hip = [AX + p.x, GROUND - p.hh];
    const up = 180 - p.lean;
    const T = frameOf(hip, up);
    const r = { p, hip, up, T };
    r.fHip = T(1.5, 0.5);
    r.bHip = T(-1.5, 1);
    [r.fKnee, r.fAnk] = ik(r.fHip, [AX + p.x * 0.6 + p.fx, GROUND - p.fy]);
    [r.bKnee, r.bAnk] = ik(r.bHip, [AX + p.x * 0.6 + p.bx, GROUND - p.by]);
    r.neck = T(0.8, 16.5);
    r.head = add(r.neck, 180 - p.lean * 0.5 + p.head, 6.2);
    r.head[0] += 1;
    r.fSh = T(0.5, 13);
    r.bSh = T(-2.5, 13.5);
    r.fEl = add(r.fSh, p.fsh, LEN.ua);
    r.fWr = add(r.fEl, p.fel, LEN.fa);
    r.fHand = add(r.fWr, p.fel, 1.4);
    r.bEl = add(r.bSh, p.bsh, LEN.ua);
    r.bWr = add(r.bEl, p.bel, LEN.fa);
    r.bHand = add(r.bWr, p.bel, 1.4);
    return r;
  }

  // ------------------------------------------------------------------ dressing
  const mat = (it) => (it ? PAL[MAT[Math.min(3, it.t)]] : null);

  function poly(pts) {
    return (x, y) => {
      let d = 1e9, inside = false;
      for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
        const [ax, ay] = pts[j], [bx, by] = pts[i];
        const ex = bx - ax, ey = by - ay, wx = x - ax, wy = y - ay;
        const t = Math.max(0, Math.min(1, (wx * ex + wy * ey) / (ex * ex + ey * ey || 1e-6)));
        d = Math.min(d, Math.hypot(wx - ex * t, wy - ey * t));
        if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
      }
      return inside ? -d : d;
    };
  }
  function drawCape(r, L) {
    if (L.cape < 0) return;
    const p = r.p, cp = capeRamp[L.cape];
    // centre line hanging from the shoulders, swaying with the wind
    const c = [r.T(-3.6, 14.6)];
    let a = -14 - p.cape * 42;
    for (let i = 1; i <= 6; i++) {
      a -= 1.5 + p.cape * 5 - Math.sin(p.cph + i * 0.95) * (2 + p.cape * 5);
      c.push(add(c[i - 1], a, 3.7));
    }
    const left = [], right = [];
    for (let i = 0; i < c.length; i++) {
      const prev = c[Math.max(0, i - 1)], next = c[Math.min(c.length - 1, i + 1)];
      let nx = -(next[1] - prev[1]), ny = next[0] - prev[0];
      const nl = Math.hypot(nx, ny) || 1;
      nx /= nl; ny /= nl;
      const w = 1.8 + i * 0.78 + Math.sin(p.cph * 2 + i) * 0.25 * p.cape;
      left.push([c[i][0] + nx * w, c[i][1] + ny * w]);
      right.push([c[i][0] - nx * w, c[i][1] - ny * w]);
    }
    // tattered hem: a notch between the two bottom corners
    const lb = left[left.length - 1], rb = right[right.length - 1], cb = c[c.length - 1];
    const notch = lerp2(cb, c[c.length - 2], 0.35);
    const shape = left.concat([lerp2(lb, cb, 0.5), notch, lerp2(rb, cb, 0.5)], right.reverse());
    fill([{ f: poly(shape), p: cp, lw: 1.4, sw: 1.4 }], bbOf(shape, 2));
    // folds
    lineIn(lerp2(c[1], left[1], 0.2), lerp2(cb, lb, 0.45), cp[1]);
    lineIn(lerp2(c[2], right[right.length - 3], 0.3), lerp2(cb, rb, 0.55), cp[1]);
    lineIn(lerp2(c[2], left[2], 0.6), lerp2(cb, lb, 0.85), cp[3]);
    commit();
  }

  function armShapes(sh, el, wr, hand, L, dim, front) {
    const ar = L.armor, gl = L.gloves;
    const am = ar && ar.t >= 1 ? mat(ar) : PAL.tunic;
    const gm = gl ? mat(gl) : null;
    const big = gl && gl.t >= 1;
    const s = [];
    if (ar) {
      const pr = ar.t >= 1 ? 4.2 : 3.2;
      const pm = mat(ar);
      s.push({ f: ell(off(sh, front ? 0.3 : -0.3, -0.3), pr, pr - 0.6), p: pm, dim, edge: true });
      if (ar.t === 3) s.push({ f: cap(off(sh, -1, -3), off(sh, -3, -7), 1.4, 0.3), p: pm, dim });
      if (ar.t === 2) s.push({ f: ell(off(sh, 0.6, 2.2), pr - 0.6, 2.2), p: pm, dim, edge: true });
    }
    s.push({ f: circ(hand, big ? 2.7 : 2.3), p: gm || PAL.skin, dim, edge: true });
    if (gm) {
      s.push({ f: cap(lerp2(el, wr, 0.62), wr, big ? 2.7 : 2.4, big ? 3.0 : 2.5), p: gm, dim, edge: true, edgeTone: 1 });
      s.push({ f: cap(el, wr, 2.2, 2.1), p: gl.t >= 1 ? gm : PAL.tunic, dim });
    } else s.push({ f: cap(el, wr, 2.1, 1.9), p: PAL.skin, dim });
    s.push({ f: cap(sh, el, 2.6, 2.3), p: am, dim });
    return s;
  }

  function drawArm(r, L, front) {
    const sh = front ? r.fSh : r.bSh, el = front ? r.fEl : r.bEl, wr = front ? r.fWr : r.bWr, hand = front ? r.fHand : r.bHand;
    const shapes = armShapes(sh, el, wr, hand, L, front ? 0 : 1, front);
    fill(shapes, bbOf([sh, el, wr, hand], 6));
    // knuckle / ring details
    if (front && L.ring) {
      const rc = rarityRamp[L.ring.r];
      putR(hand, 0, -2, rc[3], rc[0]);
      putR(hand, 1, -2, rc[2], rc[0]);
      putInR(hand, 0, -3, rc[4]);
    }
    if (L.gloves && L.gloves.t === 3) { putInR(hand, 1, 0, front ? GLOW2 : PAL.ember[3]); putInR(hand, 1, 1, front ? GLOW : PAL.ember[4]); }
    if (L.gloves && L.gloves.t === 2) putInR(hand, 1, -1, PAL.gold[4]);
    commit();
  }

  function drawLeg(r, L, front) {
    const hip = front ? r.fHip : r.bHip, knee = front ? r.fKnee : r.bKnee, ank = front ? r.fAnk : r.bAnk;
    const dim = front ? 0 : 1;
    const bo = L.boots, bm = bo ? mat(bo) : null;
    const grounded = ank[1] > GROUND - 1.5;
    const sa = Math.atan2(ank[0] - knee[0], ank[1] - knee[1]) / R;
    const fa = grounded ? 90 : U.clamp(sa + 90, 50, 130);
    const heel = add(off(ank, 0, 0.7), fa, -1.4), toe = add(off(ank, 0, 0.9), fa, bo ? 4.6 : 4.0);
    const s = [];
    if (bo) {
      const top = lerp2(ank, knee, bo.t === 0 ? 0.62 : 0.7);
      if (bo.t >= 1) s.push({ f: circ(knee, 2.7), p: bm, dim, edge: true });
      if (bo.t === 0) s.push({ f: cap(top, lerp2(top, ank, 0.25), 3.0), p: bm, dim, flat: 3, edge: true });
      s.push({ f: cap(heel, toe, 2.3, 2.0), p: bm, dim, edge: true, edgeTone: 1 });
      s.push({ f: cap(top, ank, 2.8, 2.5), p: bm, dim });
    } else {
      s.push({ f: cap(heel, toe, 2.0, 1.8), p: PAL.strap, dim, edge: true });
    }
    s.push({ f: cap(knee, ank, 2.5, 2.1), p: PAL.pants, dim });
    s.push({ f: cap(hip, knee, 3.1, 2.6), p: PAL.pants, dim });
    fill(s, bbOf([hip, knee, ank, toe, heel], 5));
    if (bo && bo.t === 2) {
      // little gilded wing on the ankle
      const w = off(ank, -2.5, -3);
      const hc = PAL.horn;
      const WING = [[0, 0, 4], [-1, -1, 3], [-2, -1, 3], [-1, 0, 3], [-3, -2, 2], [-2, 0, 2], [-3, -1, 2], [-4, -2, 2], [-4, -3, 3], [-1, 1, 2]];
      for (const [dx, dy, k] of WING) putR(w, dx, dy, hc[k], hc[0]);
    }
    if (bo && bo.t === 3) {
      putInR(toe, 1, 0, front ? GLOW : PAL.ember[4]);
      putInR(toe, 0, 0, GLOW2);
      putInR(toe, 1, -1, GLOW2);
    }
    commit();
  }

  function drawTorso(r, L) {
    const T = r.T, ar = L.armor;
    const bodyP = ar ? mat(ar) : PAL.tunic;
    const skirtP = ar && ar.t >= 1 ? mat(ar) : PAL.tunic;
    const s = [];
    const bl = L.belt;
    // belt
    s.push({ f: cap(T(-5.3, 1.6), T(5.6, 1.9), bl ? 1.7 : 1.1), p: bl ? (bl.t === 3 ? PAL.ember : PAL.strap) : PAL.strap, edge: true, edgeTone: 1 });
    if (ar && ar.t >= 1) s.push({ f: cap(T(-2.5, 15.2), T(2.8, 15.6), 2.4), p: bodyP, edge: true });
    s.push({ f: uni(trap(r.hip, r.up, 15.5, 5.0, 6.6, 2.6, 0.2), ell(T(2.2, 10.5), 4.8, 4.4)), p: bodyP, edge: true });
    s.push({ f: cap(T(0.4, 14), r.neck, 2.1), p: PAL.skin });
    s.push({ f: trap(T(0, 2), r.up + 180, 7.5, 5.6, 7.2, 1.4), p: skirtP, edge: true });
    fill(s, bbOf([T(-9, -9), T(9, -9), T(-9, 19), T(9, 19)], 2));
    // surface details
    const t = ar ? ar.t : -1;
    if (t < 0) {
      lineIn(T(1.2, 14.5), T(2.6, 12), PAL.skin[2]);
      lineIn(T(1.4, 13.8), T(2.4, 11.6), PAL.tunic[1]);
      lineIn(T(-4, -4.5), T(5, -4.5), PAL.tunic[1], 2);
    } else if (t === 0) {
      for (let v = 5; v <= 12; v += 2) { putIn(...T(2.8, v), PAL.leather[4]); putIn(...T(3.8, v + 1), PAL.leather[4]); }
      lineIn(T(1.6, 4), T(1.6, 13), PAL.leather[1]);
    } else if (t === 1) {
      lineIn(T(-5, 5.5), T(6.5, 5.5), PAL.iron[1]);
      lineIn(T(-5, 9), T(7, 9), PAL.iron[1]);
      lineIn(T(-5, 6.5), T(6.5, 6.5), PAL.iron[3], 2);
      putIn(...T(4.5, 12), PAL.iron[4]);
      putIn(...T(-3, 12), PAL.iron[4]);
      lineIn(T(0, -1), T(0, -5), PAL.iron[1]);
    } else if (t === 2) {
      lineIn(T(3.2, 3), T(3.6, 13.5), PAL.gold[4]);
      lineIn(T(2.2, 3), T(2.6, 13.5), PAL.gold[1]);
      lineIn(T(-5, 6), T(7, 6), PAL.gold[1]);
      const gc = rarityRamp[ar.r];
      const g0 = T(3.6, 9.2); putInR(g0, 0, 0, gc[3]); putInR(g0, 1, 0, gc[2]); putInR(g0, 0, 1, gc[2]); putInR(g0, 1, 1, gc[1]); putInR(g0, 0, -1, gc[1]); putInR(g0, 0, 0, gc[4]);
      lineIn(T(0, -1), T(0, -5), PAL.gold[1]);
    } else {
      const cr = [T(0.5, 2.5), T(2.5, 5.5), T(1.5, 8.5), T(4, 11.5), T(5.5, 13)];
      for (let i = 0; i < cr.length - 1; i++) lineIn(cr[i], cr[i + 1], i % 2 ? GLOW2 : GLOW);
      lineIn(T(-4, 7), T(-1.5, 9.5), GLOW2);
      lineIn(T(0, -1), T(0, -5), PAL.ember[0]);
    }
    if (bl) {
      const bm = mat(bl);
      const b = T(3.8, 1.8);
      for (let j = -1; j <= 1; j++) for (let i = 0; i <= 2; i++) putInR(b, i, j, i === 1 && j === 0 ? bm[1] : j < 0 ? bm[4] : bm[3]);
      if (bl.t === 3) putInR(b, 1, 0, GLOW);
      if (bl.t <= 1) {
        // pouch on the hip
        const pc = T(-4.5, -0.5);
        for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) putInR(pc, i - 2, j, j === 0 ? PAL.leather[3] : i === 0 || j === 3 ? PAL.leather[1] : PAL.leather[2]);
      }
    }
    commit();
    if (L.amulet) {
      const ac = rarityRamp[L.amulet.r];
      const gem = T(3.8, 10.4);
      const ch = PAL.gold;
      const n0 = T(-0.5, 15.5), n1 = T(3.5, 15.2);
      for (let k = 0; k <= 4; k++) {
        put(...lerp2(n0, gem, k / 4), k % 2 ? ch[3] : ch[2], 0);
        put(...lerp2(n1, gem, k / 4), k % 2 ? ch[2] : ch[3], 0);
      }
      const GEM = [[0, -1, 3], [-1, 0, 3], [0, 0, 4], [1, 0, 2], [0, 1, 2], [-1, 1, 2], [1, 1, 1], [0, 2, 1]];
      for (const [dx, dy, k] of GEM) putR(gem, dx, dy, ac[k], ac[0]);
      commit();
    }
  }

  function drawHead(r, L) {
    const H = r.head;
    const he = L.helm;
    const full = he && he.t >= 1;
    fill([
      { f: uni(ell(H, 5.4, 5.8), cap(off(H, 1, 2.4), off(H, 3.4, 3.4), 2.4)), p: PAL.skin },
    ], bbOf([H], 9));
    if (!full) {
      const e = off(H, 2.4, -0.6);
      putInR(e, 0, 0, EYE); putInR(e, 0, 1, EYE); putInR(e, 1, 0, WHITE); putInR(e, 1, 1, EYE);
      putInR(e, -1, -2, PAL.hair[1]); putInR(e, 0, -2, PAL.hair[1]); putInR(e, 1, -2, PAL.hair[2]); putInR(e, 2, -2, PAL.hair[2]);
      putInR(e, 3, 2, PAL.skin[3]); putInR(e, 4, 2, PAL.skin[2]);
      putInR(e, 2, 5, PAL.skin[1]); putInR(e, 3, 5, PAL.skin[1]);
      const ear = off(H, -1.2, 0.6);
      putInR(ear, 0, 0, PAL.skin[1]); putInR(ear, 0, 1, PAL.skin[1]); putInR(ear, 1, 1, PAL.skin[1]); putInR(ear, 1, 0, PAL.skin[3]);
    }
    commit();
    const s = [];
    if (!he) {
      s.push({ f: cap(off(H, 1, -6), off(H, 5.2, -3), 1.6, 1.0), p: PAL.hair });
      s.push({ f: inter(circ(off(H, -0.8, -2.2), 6.3), uni(above(H[1] - 2), leftOf(H[0] - 1.2))), p: PAL.hair });
      s.push({ f: cap(off(H, -4.5, -1), off(H, -5.5, 3.5), 2.0, 1.4), p: PAL.hair });
      fill(s, bbOf([H], 10));
      commit();
      return;
    }
    const m = mat(he), t = he.t;
    if (t === 0) {
      s.push({ f: cap(off(H, -6.2, -1.6), off(H, 5.6, -2.4), 1.3), p: m, flat: 3, edge: true });
      s.push({ f: cap(off(H, -4.6, -1), off(H, -4.2, 3.8), 1.9, 1.6), p: m, edge: true });
      s.push({ f: inter(circ(off(H, -0.4, -1.2), 6.6), above(H[1] - 1.6)), p: m });
      fill(s, bbOf([H], 10));
      for (let x = -3; x <= 3; x += 2) putIn(H[0] + x, H[1] - 6.5, m[1]);
    } else {
      const shell = uni(ell(off(H, 0, -0.6), 6.5, 6.9), cap(off(H, 1, 2.4), off(H, 3.8, 3.8), 3.0));
      if (t === 2) {
        s.push({ f: uni(cap(off(H, -3, -5), off(H, -7.5, -10), 1.9, 1.1), cap(off(H, -7.5, -10), off(H, -5.5, -14.5), 1.1, 0.4)), p: PAL.horn, dim: 1 });
        s.push({ f: uni(cap(off(H, 1.5, -5.5), off(H, 4.5, -11), 1.9, 1.1), cap(off(H, 4.5, -11), off(H, 2.5, -15), 1.1, 0.4)), p: PAL.horn });
      }
      if (t === 3) {
        s.push({ f: cap(off(H, -4.2, -5.2), off(H, -6.5, -11.5), 1.6, 0.3), p: m });
        s.push({ f: cap(off(H, -0.6, -6.2), off(H, -0.9, -13.5), 1.7, 0.3), p: m });
        s.push({ f: cap(off(H, 3.2, -5.4), off(H, 5.3, -11), 1.5, 0.3), p: m });
      }
      if (he.r >= 3 && t === 1) {
        const pc = capeRamp[he.r];
        const pl = [off(H, 0, -6.5), off(H, -4, -9), off(H, -8.5, -8.5), off(H, -11, -5)];
        s.push({ f: uni(cap(pl[0], pl[1], 1.6, 2.0), cap(pl[1], pl[2], 2.0, 1.6), cap(pl[2], pl[3], 1.6, 0.6)), p: pc });
      }
      s.push({ f: shell, p: m });
      fill(s, bbOf([H], 16));
      // visor and decoration
      const vy = H[1] - 0.5;
      const vis = he.r >= 5 ? rarityRamp[he.r][3] : t === 3 ? GLOW : m[0];
      lineIn([H[0] + 0.5, vy], [H[0] + 7, vy], vis);
      if (t !== 1) lineIn([H[0] + 3.5, vy], [H[0] + 3.5, vy + 3.5], vis);
      else {
        const bh = off(H, 3, 2.5);
        putInR(bh, 0, 0, m[0]); putInR(bh, 2, 0, m[0]); putInR(bh, 4, 0, m[0]); putInR(bh, 1, 2, m[0]); putInR(bh, 3, 2, m[0]);
        lineIn([H[0] - 0.5, H[1] - 7], [H[0] - 0.5, H[1] + 3], m[3], 2);
      }
      if (t === 3 && he.r < 5) lineIn([H[0] + 1.5, vy], [H[0] + 6.5, vy], GLOW2, 2);
      lineIn([H[0] - 6, H[1] + 2], [H[0] + 2, H[1] + 2.6], m[1]);
      if (t === 2) {
        const gc = rarityRamp[he.r];
        const g1 = off(H, 3, -4.2);
        putInR(g1, 0, 0, gc[4]); putInR(g1, 1, 0, gc[3]); putInR(g1, 0, 1, gc[2]); putInR(g1, 1, 1, gc[1]);
      }
    }
    commit();
  }

  // ------------------------------------------------------------------ poses
  const STYLE = ["slash", "smash", "smash", "thrust", "slash", "smash", "slash", "slash"];
  const BASE = { x: 0, hh: 17.2, lean: 6, head: 0, fsh: 25, fel: 105, bsh: -8, bel: 45, fx: 6, fy: 0, bx: -6, by: 0, wpn: 140, cape: 0, cph: 0, wb: 0, streak: 0 };
  function guard(style) {
    if (style === "thrust") return Object.assign({}, BASE, { fsh: 30, fel: 95, wpn: 100, bsh: 20, bel: 85 });
    if (style === "smash") return Object.assign({}, BASE, { fsh: 20, fel: 100, wpn: 150 });
    return BASE;
  }
  const ease = {
    io: (t) => (t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t)),
    i: (t) => t * t * t,
    o: (t) => 1 - (1 - t) * (1 - t),
  };
  function keyed(u, ks, g) {
    let i = 0;
    while (i < ks.length - 2 && u > ks[i + 1][0]) i++;
    const [ua, pa0, ea] = ks[i], [ub, pb0, eb] = ks[i + 1];
    const pa = Object.assign({}, g, pa0), pb = Object.assign({}, g, pb0);
    const t = ease[eb || "io"](U.clamp((u - ua) / (ub - ua || 1), 0, 1));
    const o = {};
    for (const k in pa) o[k] = pa[k] + (pb[k] - pa[k]) * t;
    return o;
  }
  const ATK = {
    slash: [
      [[0, {}], [0.28, { lean: -5, head: 4, fsh: 155, fel: 205, wpn: 222, bsh: -35, bel: 15, fx: 5, bx: -8, hh: 17.6 }, "o"],
        [0.5, { lean: 22, head: -4, fsh: 62, fel: 66, wpn: 70, bsh: -55, bel: -15, fx: 12, bx: -9, hh: 15.4, x: 2 }, "i"],
        [0.64, { lean: 24, head: -4, fsh: 40, fel: 38, wpn: 38, bsh: -55, bel: -15, fx: 12, bx: -9, hh: 15.2, x: 2 }, "o"], [1, {}]],
      [[0, {}], [0.28, { lean: 16, head: -6, fsh: -20, fel: 25, wpn: -25, bsh: 30, bel: 80, fx: 10, bx: -8, hh: 15.4 }, "o"],
        [0.5, { lean: -4, head: 8, fsh: 150, fel: 168, wpn: 190, bsh: -25, bel: 25, fx: 8, bx: -7, hh: 17.8 }, "i"],
        [0.64, { lean: -6, head: 8, fsh: 162, fel: 188, wpn: 215, bsh: -25, bel: 25, fx: 8, bx: -7, hh: 17.8 }, "o"], [1, {}]],
    ],
    smash: [
      [[0, {}], [0.32, { lean: -10, head: 6, fsh: 172, fel: 205, wpn: 238, bsh: 165, bel: 200, fx: 5, bx: -7, hh: 18, wb: 1 }, "o"],
        [0.48, { lean: 28, head: -6, fsh: 85, fel: 85, wpn: 92, bsh: 80, bel: 90, fx: 12, bx: -9, hh: 14.4, x: 3, wb: 0 }, "i"],
        [0.62, { lean: 30, head: -6, fsh: 62, fel: 55, wpn: 62, bsh: 62, bel: 60, fx: 12, bx: -9, hh: 14, x: 3 }, "o"], [1, {}]],
    ],
    thrust: [
      [[0, {}], [0.28, { x: -3, lean: -4, fsh: -35, fel: 75, wpn: 95, bsh: -10, bel: 80, fx: 5, bx: -8 }, "o"],
        [0.47, { x: 5, lean: 18, fsh: 78, fel: 90, wpn: 93, bsh: -40, bel: -10, fx: 13, bx: -9, hh: 15.4, streak: 1 }, "i"],
        [0.64, { x: 5, lean: 18, fsh: 74, fel: 90, wpn: 93, bsh: -40, bel: -10, fx: 13, bx: -9, hh: 15.4 }, "o"], [1, {}]],
    ],
  };
  const HURT = [[0, {}], [0.22, { lean: -14, head: 8, x: -2, fsh: 5, fel: 60, wpn: 115, bsh: -40, bel: -20, hh: 16.2, fx: 4, bx: -8 }, "o"], [1, {}]];

  function pose(anim, u, style, variant) {
    const g = guard(style);
    if (anim === "idle") {
      const s = Math.sin(u * Math.PI * 2);
      return Object.assign({}, g, {
        hh: g.hh - 0.55 - 0.55 * s, lean: g.lean + s * 0.8, fel: g.fel + s * 3, wpn: g.wpn + s * 3, fsh: g.fsh - s * 2,
        bel: g.bel + s * 4, cph: u * Math.PI * 2, cape: 0.05,
      });
    }
    if (anim === "run") {
      const ph = u * Math.PI * 2;
      const c = Math.cos(ph);
      return Object.assign({}, g, {
        fx: 3 - 9 * c, fy: Math.max(0, Math.sin(ph)) * 5, bx: 3 + 9 * c, by: Math.max(0, -Math.sin(ph)) * 5,
        hh: 16.8 + 0.8 * Math.cos(ph * 2), lean: 15, head: -3,
        fsh: 30 + 22 * c, fel: 105 + 22 * c, wpn: 120 + 18 * c,
        bsh: 0 - 32 * c, bel: 70 - 32 * c, cape: 1, cph: ph,
      });
    }
    if (anim === "victory") {
      const s = Math.sin(u * Math.PI * 2);
      return Object.assign({}, g, { fsh: 162, fel: 172 + s * 2, wpn: 182 + s * 3, bsh: 25, bel: 110, lean: -3, head: 7, hh: 17.6 + s * 0.4, cph: u * Math.PI * 2, cape: 0.3 });
    }
    if (anim === "hurt") return keyed(u, HURT, g);
    const list = ATK[style];
    return keyed(u, list[variant % list.length], g);
  }

  // ------------------------------------------------------------------ frames
  const SLOTS = ["weapon", "helm", "armor", "gloves", "boots", "belt", "amulet", "ring"];
  function lookOf(equip) {
    const o = {};
    let maxR = -1;
    for (const id of SLOTS) {
      const it = equip[id];
      o[id] = it ? { t: it.icon, r: it.rarity } : null;
      if (it) maxR = Math.max(maxR, it.rarity);
    }
    o.maxR = maxR;
    o.cape = maxR >= 2 ? maxR : -1;
    o.key = SLOTS.map((id) => (o[id] ? o[id].t + "." + o[id].r : "-")).join(",");
    return o;
  }

  function render(p, L, smear) {
    frame.fill(0);
    const r = rig(p);
    const widx = L.weapon ? L.weapon.t : 0;
    const wd = weaponData(widx);
    drawCape(r, L);
    drawArm(r, L, false);
    drawLeg(r, L, false);
    const weapon = () => {
      if (smear) drawSmear(r.fHand, smear[0], smear[1], wd.len * WSCALE * 0.95, widx);
      drawWeapon(r.fHand, p.wpn, wd);
      if (p.streak > 0.5) {
        const tip = add(toPx(r.fHand), p.wpn, wd.len * WSCALE * 0.8);
        for (const [dy, l] of [[-3, 14], [0, 20], [3, 12]])
          for (let k = 0; k < l; k += 1) {
            const x = Math.floor(tip[0] - 8 - k), y = Math.floor(tip[1] + dy);
            if (x > 0 && y > 0 && y < FH && (k + dy) % 5 !== 0) frame[y * FW + x] = k < 4 ? SMEAR_HI[widx] : SMEAR[widx];
          }
      }
    };
    if (p.wb > 0.5) weapon();
    drawLeg(r, L, true);
    drawTorso(r, L);
    drawHead(r, L);
    if (p.wb <= 0.5) weapon();
    drawArm(r, L, true);
    const [c, x] = U.canvas(FW, FH);
    x.putImageData(new ImageData(new Uint8ClampedArray(frame.buffer.slice(0)), FW, FH), 0, 0);
    return {
      c,
      tip: add(toPx(r.fHand), p.wpn, wd.len * WSCALE * 0.75),
      hand: toPx(r.fHand),
      head: toPx(r.head),
      gem: L.amulet ? toPx(r.T(3.8, 10.4)) : null,
    };
  }

  const cache = new Map();
  let cacheKey = "";
  const STEPS = { idle: 8, run: 8, victory: 8, hurt: 6, attack: 18 };
  // anim: idle | run | victory | hurt | attack ; u in [0,1)
  function get(equip, anim, u, variant = 0) {
    const L = lookOf(equip);
    if (L.key !== cacheKey) {
      cache.clear();
      cacheKey = L.key;
    }
    const style = STYLE[L.weapon ? L.weapon.t : 0];
    const n = STEPS[anim];
    const q = Math.min(n - 1, Math.floor(U.clamp(u, 0, 0.9999) * n));
    const key = anim + q + "." + (anim === "attack" ? variant % ATK[style].length : 0);
    let f = cache.get(key);
    if (!f) {
      const uq = (q + 0.5) / n;
      const pa = anim === "attack" ? "attack" : anim;
      const p = pose(pa, uq, style, variant);
      let smear = null;
      if (anim === "attack" && style !== "thrust") {
        const prev = pose(pa, Math.max(0, uq - 1.6 / n), style, variant);
        if (Math.abs(p.wpn - prev.wpn) > 22) smear = [prev.wpn, p.wpn];
      }
      f = render(p, L, smear);
      f.style = style;
      cache.set(key, f);
    }
    f.look = L;
    return f;
  }
  const silCache = new WeakMap();
  function silhouette(c, color) {
    let m = silCache.get(c);
    if (!m) silCache.set(c, (m = {}));
    if (m[color]) return m[color];
    const [s, x] = U.canvas(c.width, c.height);
    x.drawImage(c, 0, 0);
    x.globalCompositeOperation = "source-in";
    x.fillStyle = color;
    x.fillRect(0, 0, c.width, c.height);
    return (m[color] = s);
  }
  const styleOf = (equip) => STYLE[equip.weapon ? equip.weapon.icon : 0];

  return { FW, FH, AX, AY, get, silhouette, styleOf, lookOf, pose, render };
})();
