// Pixel-art drawing toolkit: bitmap font, tiny icons, dithered glows, panels, buttons.
G.px = (() => {
  const { canvas, hex } = G.util;

  // ------------------------------------------------------------------ FONT
  // 5x7 uppercase pixel font. Accents are drawn in two rows above the cap line.
  const GL = {
    A: [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    B: ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    C: [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    D: ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    E: ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    F: ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    G: [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
    H: ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    I: ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
    J: ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
    K: ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    L: ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    M: ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    N: ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
    O: [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    P: ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    Q: [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    R: ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    S: [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    T: ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    U: ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    V: ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
    W: ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
    X: ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    Y: ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    Z: ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    0: [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    1: [".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###"],
    2: [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    3: ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    4: ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    5: ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    6: [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
    7: ["#####", "....#", "...#.", "..#..", "..#..", "..#..", "..#.."],
    8: [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    9: [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
    ".": [".", ".", ".", ".", ".", ".", "#"],
    ",": ["..", "..", "..", "..", "..", ".#", "#."],
    ":": [".", ".", "#", ".", ".", "#", "."],
    "!": ["#", "#", "#", "#", "#", ".", "#"],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    "-": ["...", "...", "...", "###", "...", "...", "..."],
    "%": ["##...", "##..#", "...#.", "..#..", ".#...", "#..##", "...##"],
    "/": ["....#", "...#.", "...#.", "..#..", ".#...", ".#...", "#...."],
    "(": [".#", "#.", "#.", "#.", "#.", "#.", ".#"],
    ")": ["#.", ".#", ".#", ".#", ".#", ".#", "#."],
    "'": ["#", "#", ".", ".", ".", ".", "."],
    "×": [".....", ".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
    ">": ["#....", ".#...", "..#..", "...#.", "..#..", ".#...", "#...."],
    "<": ["....#", "...#.", "..#..", ".#...", "..#..", "...#.", "....#"],
    "=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
    "▲": [".....", "..#..", ".###.", "#####", ".....", ".....", "....."],
    "▼": [".....", ".....", "#####", ".###.", "..#..", ".....", "....."],
    "▶": ["#....", "##...", "###..", "####.", "###..", "##...", "#...."],
    "·": [".", ".", ".", "#", ".", ".", "."],
    " ": ["...", "...", "...", "...", "...", "...", "..."],
  };
  const ACC = {
    É: ["E", "acute"], È: ["E", "grave"], Ê: ["E", "circ"], Ë: ["E", "diaer"],
    À: ["A", "grave"], Â: ["A", "circ"], Î: ["I", "circ"], Ï: ["I", "diaer"],
    Ô: ["O", "circ"], Û: ["U", "circ"], Ù: ["U", "grave"], Ç: ["C", "cedil"],
  };
  const ACC_ROWS = {
    acute: [[3, -2], [2, -1]], grave: [[1, -2], [2, -1]], circ: [[2, -2], [1, -1], [3, -1]],
    diaer: [[1, -1], [3, -1]], cedil: [[2, 7], [1, 8]],
  };
  const LINE = 11; // line height (2 accent rows + 7 caps + 2 gap)
  const TOP = 2; // offset of caps inside a line

  // Build a white glyph atlas once; tinted copies are cached per colour.
  const glyphs = {};
  const chars = Object.keys(GL).concat(Object.keys(ACC));
  let ax = 0;
  for (const ch of chars) {
    const base = ACC[ch] ? GL[ACC[ch][0]] : GL[ch];
    glyphs[ch] = { x: ax, w: base[0].length };
    ax += base[0].length + 1;
  }
  const [atlas, actx] = canvas(ax, LINE);
  actx.fillStyle = "#fff";
  for (const ch of chars) {
    const g = glyphs[ch];
    const base = ACC[ch] ? GL[ACC[ch][0]] : GL[ch];
    base.forEach((row, y) => {
      for (let x = 0; x < row.length; x++) if (row[x] === "#") actx.fillRect(g.x + x, TOP + y, 1, 1);
    });
    if (ACC[ch]) {
      const w = g.w;
      for (const [dx, dy] of ACC_ROWS[ACC[ch][1]]) {
        const x = w === 3 ? Math.min(2, Math.max(0, dx - 1)) : dx;
        actx.fillRect(g.x + x, TOP + dy, 1, 1);
      }
    }
  }
  const tinted = new Map();
  function tint(color) {
    let c = tinted.get(color);
    if (!c) {
      const [cv, cx] = canvas(atlas.width, atlas.height);
      cx.drawImage(atlas, 0, 0);
      cx.globalCompositeOperation = "source-in";
      cx.fillStyle = color;
      cx.fillRect(0, 0, cv.width, cv.height);
      tinted.set(color, (c = cv));
    }
    return c;
  }

  function norm(s) {
    return String(s).toUpperCase().replace(/Œ/g, "OE").replace(/Æ/g, "AE");
  }
  function textWidth(s, scale = 1) {
    s = norm(s);
    let w = 0;
    for (const ch of s) w += ((glyphs[ch] || glyphs["?"]).w + 1);
    return Math.max(0, w - 1) * scale;
  }

  // opts: align ('left'|'center'|'right'), scale, shadow (colour or false), outline (colour)
  function text(ctx, s, x, y, color = "#fff", opts = {}) {
    s = norm(s);
    const scale = opts.scale || 1;
    const w = textWidth(s, scale);
    let px = Math.round(opts.align === "center" ? x - w / 2 : opts.align === "right" ? x - w : x);
    const py = Math.round(y) - TOP * scale;
    const layers = [];
    if (opts.outline) {
      for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1], [1, 1], [-1, 1], [1, -1], [-1, -1]])
        layers.push([opts.outline, dx, dy]);
    } else if (opts.shadow !== false) layers.push([opts.shadow || "#0b0810", 0, 1]);
    layers.push([color, 0, 0]);
    for (const [col, dx, dy] of layers) {
      const src = tint(col);
      let cx = px;
      for (const ch of s) {
        const g = glyphs[ch] || glyphs["?"];
        ctx.drawImage(src, g.x, 0, g.w, LINE, cx + dx * scale, py + dy * scale, g.w * scale, LINE * scale);
        cx += (g.w + 1) * scale;
      }
    }
    return w;
  }

  // Word-wrap helper returning lines.
  function wrap(s, maxW, scale = 1) {
    const words = norm(s).split(" ");
    const lines = [];
    let cur = "";
    for (const w of words) {
      const t = cur ? cur + " " + w : w;
      if (textWidth(t, scale) > maxW && cur) {
        lines.push(cur);
        cur = w;
      } else cur = t;
    }
    if (cur) lines.push(cur);
    return lines;
  }

  // ------------------------------------------------------------------ ICONS
  // Tiny 7x7-ish icons. Letters map to palette; every icon gets an automatic dark outline.
  const PAL = {
    Y: "#f7c844", y: "#fff0a0", D: "#c27c1a", M: "#b9cfd8", m: "#5f7a8c", W: "#a3784e", w: "#5a3d2b",
    R: "#e8403f", r: "#ff9a8a", d: "#8a1c2b", B: "#5ab0f0", b: "#2b5fb0", G: "#7ed957", g: "#2f8a3c",
    P: "#c07af0", p: "#6b2fa0", O: "#ff9a3c", o: "#c0501a", T: "#5ff0d0", K: "#2a2030", S: "#e8e2d0",
  };
  const ICONS = {
    coin: [".DDDD.", "DyYYYD", "DyYDYD", "DYYDYD", "DYYYYD", ".DDDD."],
    hammer: ["MMMMMm", "MyMMMm", "mmmmmm", "..Ww..", "..Ww..", "..Ww..", "..ww.."],
    sword: ["......M", ".....MM", "....MM.", "o..MM..", ".oMM...", ".Ww....", "W.o...."],
    heart: [".RR.RR.", "RrRRRRR", "RRRRRRR", ".RRRRR.", "..RRR..", "...R..."],
    bolt: ["...YY", "..YY.", ".YYYY", "..YY.", ".YY..", "YY..."],
    crit: ["...O...", "..OyO..", "OOOYOOO", ".OOYOO.", "..OOO..", ".OO.OO.", "O.....O"],
    skull: [".SSSSS.", "SSSSSSS", "SKSSSKS", "SKSSSKS", "SSSKSSS", ".SSSSS.", ".S.S.S."],
    drop: ["..R..", ".RR..", ".RrR.", "RrRRR", "RRRRR", "RRRRd", ".RRd."],
    regen: ["..G..", "..G..", "GGGGG", "..G..", "..G.."],
    dodge: ["....BB", "...BBb", "..BBb.", ".BBb..", "BBb...", "b....."],
    power: ["..O..", ".OYO.", "OYyYO", ".OYO.", "..O.."],
    gear: [".M.M.", "MMMMM", "MM.MM", "MMMMM", ".M.M."],
    up: ["..G..", ".GGG.", "GGGGG", "..G..", "..G.."],
    lock: [".MMM.", "M...M", "YYYYY", "YYDYY", "YYYYY"],
    skullBoss: [".RRRRR.", "RRRRRRR", "RKRRRKR", "RKRRRKR", "RRRKRRR", ".RRRRR.", ".R.R.R."],
    music: ["..MMM", "..M.M", "..M.M", "MMM.M", "MMMMM", "MM..."],
    sound: ["..M..", ".MM.M", "MMM..", "MMM.M", ".MM..", "..M.M"],
    auto: [".YYY.", "Y...Y", "Y.Y.Y", "Y...Y", ".YYY."],
  };
  const iconCache = {};
  function buildIcon(name) {
    const rows = ICONS[name];
    const h = rows.length, w = rows[0].length;
    const [c, x] = canvas(w + 2, h + 2);
    // outline pass
    x.fillStyle = "#0b0810";
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++)
        if (rows[j][i] !== ".")
          for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) x.fillRect(i + 1 + dx, j + 1 + dy, 1, 1);
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++) {
        const k = rows[j][i];
        if (k !== ".") {
          x.fillStyle = PAL[k] || "#fff";
          x.fillRect(i + 1, j + 1, 1, 1);
        }
      }
    return c;
  }
  function icon(ctx, name, x, y, scale = 1) {
    const c = iconCache[name] || (iconCache[name] = buildIcon(name));
    ctx.drawImage(c, Math.round(x), Math.round(y), c.width * scale, c.height * scale);
    return c.width * scale;
  }
  function iconSize(name) {
    const c = iconCache[name] || (iconCache[name] = buildIcon(name));
    return [c.width, c.height];
  }

  // ------------------------------------------------------------------ GLOWS
  const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
  const glowCache = {};
  // Dithered radial light, drawn with "lighter" compositing for pixel-art lighting.
  function glow(r, color, strength = 1, steps = 5) {
    const key = r + color + strength + steps;
    if (glowCache[key]) return glowCache[key];
    const d = r * 2;
    const [c, x] = canvas(d, d);
    const img = x.createImageData(d, d);
    const [cr, cg, cb] = hex(color);
    for (let j = 0; j < d; j++)
      for (let i = 0; i < d; i++) {
        const dist = Math.hypot(i + 0.5 - r, j + 0.5 - r) / r;
        if (dist >= 1) continue;
        let v = Math.pow(1 - dist, 1.6) * strength;
        const th = BAYER[(j % 4) * 4 + (i % 4)];
        v = Math.floor(v * steps + th) / steps; // ordered dither into bands
        if (v <= 0) continue;
        const o = (j * d + i) * 4;
        img.data[o] = cr;
        img.data[o + 1] = cg;
        img.data[o + 2] = cb;
        img.data[o + 3] = Math.min(255, v * 255);
      }
    x.putImageData(img, 0, 0);
    return (glowCache[key] = c);
  }
  function drawGlow(ctx, x, y, r, color, alpha = 1, strength = 1) {
    const g = glow(r, color, strength);
    const prev = ctx.globalCompositeOperation;
    ctx.globalCompositeOperation = "lighter";
    ctx.globalAlpha = alpha;
    ctx.drawImage(g, Math.round(x - r), Math.round(y - r));
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = prev;
  }

  // Dithered rectangle fill (checker density 0..1) for shadows / dimming.
  const ditherCache = {};
  function ditherPattern(ctx, color, density) {
    const key = color + density;
    const cache = ctx.__dither || (ctx.__dither = {});
    if (!cache[key]) {
      const [c, x] = canvas(4, 4);
      x.fillStyle = color;
      for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) if (BAYER[j * 4 + i] < density) x.fillRect(i, j, 1, 1);
      cache[key] = ctx.createPattern(c, "repeat");
    }
    return cache[key];
  }
  function dither(ctx, x, y, w, h, color, density) {
    density = Math.round(density * 16) / 16;
    if (density <= 0) return;
    ctx.fillStyle = ditherPattern(ctx, color, density);
    ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  }

  // ------------------------------------------------------------------ SHAPES
  function rect(ctx, x, y, w, h, c) {
    ctx.fillStyle = c;
    ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  }
  function ellipse(ctx, cx, cy, rx, ry, c) {
    ctx.fillStyle = c;
    for (let j = -ry; j <= ry; j++) {
      const w = Math.round(rx * Math.sqrt(1 - (j * j) / (ry * ry + 0.0001)));
      ctx.fillRect(Math.round(cx - w), Math.round(cy + j), w * 2, 1);
    }
  }
  function circleOutline(ctx, cx, cy, r, c) {
    ctx.fillStyle = c;
    const n = Math.max(12, Math.floor(r * 6));
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2;
      ctx.fillRect(Math.round(cx + Math.cos(a) * r), Math.round(cy + Math.sin(a) * r), 1, 1);
    }
  }

  // Bevelled panel. Styles tuned to the ember/iron palette.
  const STYLES = {
    stone: { fill: "#1c1522", hi: "#3b2c45", lo: "#100c15", edge: "#07050a", rivet: "#b8642f" },
    dark: { fill: "#140f19", hi: "#2a2030", lo: "#0a070d", edge: "#050307", rivet: null },
    iron: { fill: "#2a3340", hi: "#5a6b7c", lo: "#161b22", edge: "#07080b", rivet: "#9fb6c2" },
    parch: { fill: "#2a1f1a", hi: "#5a4232", lo: "#160f0c", edge: "#07050a", rivet: "#e0a050" },
  };
  function panel(ctx, x, y, w, h, style = "stone", accent) {
    const s = STYLES[style] || STYLES.stone;
    x = Math.round(x); y = Math.round(y); w = Math.round(w); h = Math.round(h);
    rect(ctx, x + 1, y, w - 2, h, s.edge);
    rect(ctx, x, y + 1, w, h - 2, s.edge);
    rect(ctx, x + 1, y + 1, w - 2, h - 2, s.fill);
    rect(ctx, x + 2, y + 1, w - 4, 1, s.hi);
    rect(ctx, x + 1, y + 2, 1, h - 4, s.hi);
    rect(ctx, x + 2, y + h - 2, w - 4, 1, s.lo);
    rect(ctx, x + w - 2, y + 2, 1, h - 4, s.lo);
    if (accent) {
      rect(ctx, x + 3, y + 2, w - 6, 1, accent);
    }
    if (s.rivet && w > 20 && h > 14) {
      for (const [rx, ry] of [[x + 3, y + 3], [x + w - 5, y + 3], [x + 3, y + h - 5], [x + w - 5, y + h - 5]]) {
        rect(ctx, rx, ry, 2, 2, s.rivet);
        rect(ctx, rx, ry, 1, 1, "#ffd9a0");
      }
    }
  }

  const BTN = {
    fire: ["#ffd27a", "#f59a2e", "#d6601c", "#8f2f10", "#2a0d05", "#2b1206"],
    steel: ["#c9d6de", "#8aa0b0", "#5d7385", "#33414e", "#0b0e12", "#0f141a"],
    green: ["#b8f08a", "#6cc94a", "#3c9134", "#1f5426", "#06120a", "#0a1a0d"],
    red: ["#ff9a8a", "#e8503f", "#a82a2a", "#5c1418", "#120405", "#1a0607"],
    purple: ["#e0b0ff", "#a05ae0", "#6b2fa0", "#3a1660", "#0d0517", "#12061f"],
    grey: ["#7a7480", "#57515e", "#423c48", "#2a252f", "#0b090d", "#16131a"],
  };
  // Chunky pixel button. Returns nothing; pressed shifts the face down 1px.
  function button(ctx, x, y, w, h, style = "fire", pressed = false) {
    const c = BTN[style] || BTN.fire;
    x = Math.round(x); y = Math.round(y);
    const off = pressed ? 1 : 0;
    // drop/base
    rect(ctx, x + 1, y + 2, w - 2, h - 1, c[4]);
    rect(ctx, x, y + 3, w, h - 3, c[4]);
    // face
    const fy = y + off;
    const fh = h - 2;
    rect(ctx, x + 1, fy, w - 2, fh, c[4]);
    rect(ctx, x, fy + 1, w, fh - 2, c[4]);
    rect(ctx, x + 1, fy + 1, w - 2, fh - 2, c[2]);
    rect(ctx, x + 1, fy + 1, w - 2, Math.floor((fh - 2) / 2), c[1]);
    rect(ctx, x + 2, fy + 1, w - 4, 1, c[0]);
    rect(ctx, x + 1, fy + fh - 2, w - 2, 1, c[3]);
    if (!pressed) rect(ctx, x + 1, fy + fh - 1, w - 2, 2, c[3]);
  }
  const btnTextColor = { fire: "#2b0f05", steel: "#0f141a", green: "#08200c", red: "#fff1e8", purple: "#fff1ff", grey: "#b8b0c0" };

  return {
    text, textWidth, wrap, LINE, icon, iconSize, glow, drawGlow, dither, rect, ellipse, circleOutline,
    panel, button, btnTextColor, BAYER,
  };
})();
