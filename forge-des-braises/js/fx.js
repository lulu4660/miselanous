// Particles, floating numbers, screen shake and sprite helpers.
G.fx = (() => {
  const U = G.util, P = G.px;
  const parts = [];
  const texts = [];
  const flyers = [];
  let shakeT = 0, shakeA = 0;
  const MAX = 1600;

  // ---------------------------------------------------------- sprite helpers
  const silCache = {};
  // Solid-colour silhouette of a sprite (hit flash, outlines).
  function silhouette(name, color = "#fff") {
    const key = name + color;
    if (silCache[key]) return silCache[key];
    const img = G.img[name];
    const [c, x] = U.canvas(img.width, img.height);
    x.drawImage(img, 0, 0);
    x.globalCompositeOperation = "source-in";
    x.fillStyle = color;
    x.fillRect(0, 0, c.width, c.height);
    return (silCache[key] = c);
  }
  const pixCache = {};
  function pixels(name) {
    const isName = typeof name === "string";
    if (isName && pixCache[name]) return pixCache[name];
    const img = isName ? G.img[name] : name;
    const [c, x] = U.canvas(img.width, img.height);
    x.drawImage(img, 0, 0);
    const d = x.getImageData(0, 0, c.width, c.height).data;
    const out = [];
    for (let j = 0; j < c.height; j++)
      for (let i = 0; i < c.width; i++) {
        const o = (j * c.width + i) * 4;
        if (d[o + 3] > 100) out.push([i, j, `rgb(${d[o]},${d[o + 1]},${d[o + 2]})`]);
      }
    const res = { w: c.width, h: c.height, px: out };
    if (isName) pixCache[name] = res;
    return res;
  }

  // ---------------------------------------------------------- particles
  function add(p) {
    if (parts.length >= MAX) parts.shift();
    p.t = 0;
    p.life = p.life || 1;
    p.g = p.g ?? 0;
    p.drag = p.drag ?? 0;
    p.size = p.size || 1;
    p.zone = p.zone || "battle";
    parts.push(p);
    return p;
  }
  // Generic burst. colors: array of hex; glow: light radius
  function burst(x, y, n, colors, o = {}) {
    for (let i = 0; i < n; i++) {
      const a = o.angle !== undefined ? o.angle + U.rand(-o.spread, o.spread) : U.rand(Math.PI * 2);
      const sp = U.rand(o.min ?? 20, o.max ?? 80);
      add({
        x, y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, color: U.pick(colors),
        life: U.rand(o.lifeMin ?? 0.3, o.lifeMax ?? 0.8), g: o.g ?? 60, drag: o.drag ?? 1.5,
        size: o.size ?? 1, glow: o.glow, kind: o.kind || "dot", layer: o.layer || "front", zone: o.zone,
      });
    }
  }
  function sparks(x, y, n = 18, colors = ["#fff6d3", "#fde08b", "#f5b04a", "#e8853d"], zone) {
    burst(x, y, n, colors, { min: 40, max: 150, g: 220, drag: 1.2, lifeMin: 0.25, lifeMax: 0.7, kind: "spark", glow: 4, zone });
  }
  // Break a sprite into its pixels that fly apart.
  function dissolve(name, x, y, flip = false, tint) {
    const data = pixels(name);
    const step = data.px.length > 1400 ? 3 : data.px.length > 500 ? 2 : 1;
    for (let k = 0; k < data.px.length; k += step) {
      const [i, j, col] = data.px[k];
      const px = x + (flip ? data.w - 1 - i : i);
      const py = y + j;
      const dx = px - (x + data.w / 2), dy = py - (y + data.h * 0.7);
      const d = Math.hypot(dx, dy) + 1;
      add({
        x: px, y: py, vx: (dx / d) * U.rand(10, 60) + U.rand(-10, 10), vy: (dy / d) * U.rand(10, 50) - U.rand(10, 50),
        color: Math.random() < 0.25 ? tint || "#fff6d3" : col, life: U.rand(0.5, 1.3), g: -20, drag: 2.2,
        size: step, kind: "fade",
      });
    }
  }

  // Ambient particle layer for each chapter.
  function ambient(kind, area, dt) {
    const { x, y, w, h } = area;
    const r = Math.random;
    if (kind === "embers" && r() < dt * 14) {
      add({ x: x + r() * w, y: y + h, vx: U.rand(-6, 6), vy: U.rand(-25, -10), color: U.pick(["#ffb347", "#ff7a2a", "#ffd27a"]),
        life: U.rand(2, 5), g: -2, drag: 0.1, kind: "ember", glow: 3, sway: U.rand(0.5, 2), layer: U.pick(["back", "front"]) });
    }
    if (kind === "crystals" && r() < dt * 10) {
      add({ x: x + r() * w, y: y + r() * h * 0.8, vx: U.rand(-3, 3), vy: U.rand(-4, 2), color: U.pick(["#9fe0ff", "#4aa3ff", "#e8f8ff"]),
        life: U.rand(1.5, 3), kind: "twinkle", glow: 4, layer: "back" });
    }
    if (kind === "wisps" && r() < dt * 3) {
      add({ x: x + r() * w, y: y + h * U.rand(0.3, 0.9), vx: U.rand(-5, 5), vy: U.rand(-6, -1), color: U.pick(["#5ff0d0", "#a0ffe8"]),
        life: U.rand(3, 6), kind: "ember", glow: 6, sway: U.rand(1, 3), layer: U.pick(["back", "front"]) });
    }
    if (kind === "cinders") {
      if (r() < dt * 12)
        add({ x: x + r() * w, y: y - 2, vx: U.rand(-8, 2), vy: U.rand(8, 22), color: U.pick(["#5a5060", "#7a7080", "#3a3040"]),
          life: U.rand(3, 6), kind: "ash", sway: U.rand(0.5, 2), layer: "front" });
      if (r() < dt * 8)
        add({ x: x + r() * w, y: y + h, vx: U.rand(-6, 6), vy: U.rand(-35, -15), color: U.pick(["#ff6a2a", "#ffb347"]),
          life: U.rand(1.5, 3), g: -4, kind: "ember", glow: 3, sway: 1, layer: "back" });
    }
  }

  function update(dt) {
    for (let i = parts.length - 1; i >= 0; i--) {
      const p = parts[i];
      p.t += dt;
      if (p.t >= p.life) {
        parts.splice(i, 1);
        continue;
      }
      p.vy += p.g * dt;
      const k = Math.max(0, 1 - p.drag * dt);
      p.vx *= k;
      p.vy *= k;
      p.x += p.vx * dt + (p.sway ? Math.sin(p.t * 3 + p.sway * 7) * p.sway * dt * 6 : 0);
      p.y += p.vy * dt;
    }
    for (let i = texts.length - 1; i >= 0; i--) {
      const t = texts[i];
      t.t += dt;
      if (t.t >= t.life) texts.splice(i, 1);
      else {
        t.y += t.vy * dt;
        t.vy *= Math.max(0, 1 - 3 * dt);
      }
    }
    for (let i = flyers.length - 1; i >= 0; i--) {
      const f = flyers[i];
      f.t += dt;
      if (f.t >= f.dur) {
        flyers.splice(i, 1);
        if (f.done) f.done();
      }
    }
    if (shakeT > 0) shakeT -= dt;
  }

  function drawParts(ctx, layer, zone = "battle") {
    for (const p of parts) {
      if ((p.layer || "front") !== layer || p.zone !== zone) continue;
      const a = 1 - p.t / p.life;
      const x = Math.round(p.x), y = Math.round(p.y);
      if (p.glow) P.drawGlow(ctx, x, y, p.glow, p.color, a * 0.5);
      if (p.kind === "spark") {
        ctx.fillStyle = p.color;
        const len = Math.min(4, Math.hypot(p.vx, p.vy) / 30);
        const nx = p.vx / (Math.hypot(p.vx, p.vy) || 1), ny = p.vy / (Math.hypot(p.vx, p.vy) || 1);
        for (let k = 0; k <= len; k++) ctx.fillRect(Math.round(p.x - nx * k), Math.round(p.y - ny * k), 1, 1);
      } else if (p.kind === "twinkle") {
        const s = Math.sin((p.t / p.life) * Math.PI);
        ctx.globalAlpha = s;
        ctx.fillStyle = p.color;
        ctx.fillRect(x, y, 1, 1);
        if (s > 0.6) {
          ctx.fillRect(x - 1, y, 3, 1);
          ctx.fillRect(x, y - 1, 1, 3);
        }
        ctx.globalAlpha = 1;
      } else {
        ctx.globalAlpha = p.kind === "fade" || p.kind === "ember" || p.kind === "ash" ? Math.min(1, a * 1.6) : 1;
        if (p.kind === "ember" && Math.random() < 0.08) ctx.globalAlpha *= 0.4;
        ctx.fillStyle = p.color;
        ctx.fillRect(x, y, p.size, p.size);
        ctx.globalAlpha = 1;
      }
    }
  }

  // ---------------------------------------------------------- floating text
  function float(x, y, text, color, o = {}) {
    texts.push({ x, y, text, color, scale: o.scale || 1, vy: o.vy ?? -40, t: 0, life: o.life || 0.9, pop: o.pop });
  }
  function drawTexts(ctx) {
    for (const t of texts) {
      const a = t.t / t.life;
      let scale = t.scale;
      if (t.pop && t.t < 0.12) scale = t.scale + 1;
      if (a > 0.75 && Math.floor(t.t * 30) % 2) continue; // blink out
      P.text(ctx, t.text, t.x, t.y, t.color, { align: "center", scale, outline: "#0b0810" });
    }
  }

  // ---------------------------------------------------------- flyers (coins to HUD)
  function fly(icon, x0, y0, x1, y1, delay = 0, done) {
    flyers.push({ icon, x0, y0, x1, y1, t: -delay, dur: 0.6 + delay, done, cx: U.rand(-30, 30), cy: U.rand(-40, -10) });
  }
  function drawFlyers(ctx) {
    for (const f of flyers) {
      if (f.t < 0) continue;
      const k = U.easeInQuad(Math.min(1, f.t / (f.dur - (f.dur - 0.6))));
      const t = Math.min(1, f.t / 0.6);
      const e = U.easeInQuad(t);
      const x = U.lerp(f.x0, f.x1, e) + Math.sin(t * Math.PI) * f.cx;
      const y = U.lerp(f.y0, f.y1, e) + Math.sin(t * Math.PI) * f.cy;
      P.drawGlow(ctx, x + 3, y + 3, 5, "#ffb02e", 0.4 * (1 - k * 0.3));
      P.icon(ctx, f.icon, x, y);
    }
  }

  // ---------------------------------------------------------- shake
  function shake(a, t = 0.25) {
    if (a >= shakeA * (shakeT > 0 ? 1 : 0)) {
      shakeA = a;
      shakeT = t;
    }
  }
  function shakeOffset() {
    if (shakeT <= 0) return [0, 0];
    const a = shakeA * Math.min(1, shakeT / 0.2);
    return [Math.round(U.rand(-a, a)), Math.round(U.rand(-a, a))];
  }

  return { silhouette, pixels, add, burst, sparks, dissolve, ambient, update, drawParts, float, drawTexts, fly, drawFlyers, shake, shakeOffset, parts };
})();
