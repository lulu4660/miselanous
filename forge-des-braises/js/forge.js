// The forge: brick wall, living furnace fire, anvil, hammer strike and item reveal.
G.forge = (() => {
  const U = G.util, P = G.px, D = G.data, FX = G.fx, A = G.audio;
  const St = G.state;

  const F = {
    area: { x: 0, y: 306, w: 256, h: 120 },
    anim: -1, // strike timeline (seconds) or -1
    item: null,
    autoT: 0,
    wall: null,
    wallKey: "",
    pulse: 0,
  };

  // ---------------------------------------------------------- doom-style fire
  const FW = 84, FH = 120;
  const fire = new Uint8Array(FW * FH);
  const FIRE_PAL = ["#00000000", "#1f0707", "#2f0f07", "#470f07", "#571707", "#671f07", "#771f07", "#8f2707", "#9f2f07",
    "#af3f07", "#bf4707", "#c74707", "#df4f07", "#df5707", "#df5707", "#d75f07", "#d7670f", "#cf6f0f", "#cf770f",
    "#cf7f0f", "#cf8717", "#c78717", "#c78f17", "#c7971f", "#bf9f1f", "#bf9f1f", "#bfa727", "#bfa727", "#bfaf2f",
    "#b7af2f", "#b7b72f", "#b7b737", "#cfcf6f", "#dfdf9f", "#efefc7", "#ffffff"];
  const [fireCv, fireCtx] = U.canvas(FW, FH);
  const fireImg = fireCtx.createImageData(FW, FH);
  const palRGBA = FIRE_PAL.map((c) => {
    if (c.length === 9) return [0, 0, 0, 0];
    const [r, g, b] = U.hex(c);
    return [r, g, b, 255];
  });
  let fireAcc = 0;
  let fireBoost = 0;
  function stepFire() {
    const top = FIRE_PAL.length - 1;
    for (let x = 0; x < FW; x++) {
      // source row: hotter in the middle of the hearth
      const edge = Math.min(x, FW - 1 - x) / (FW / 2);
      const heat = Math.min(top, Math.round(top * Math.min(1, edge * 2.2 + 0.15)) - (Math.random() < 0.15 ? 6 : 0));
      fire[(FH - 1) * FW + x] = Math.max(0, heat + (fireBoost > 0 ? 3 : 0));
    }
    for (let y = 1; y < FH; y++)
      for (let x = 0; x < FW; x++) {
        const src = y * FW + x;
        const v = fire[src];
        if (v === 0) {
          fire[src - FW] = 0;
          continue;
        }
        const r = Math.floor(Math.random() * 3.2);
        const dst = src - FW - r + 1;
        const decay = Math.random() < 0.42 ? 1 : 0;
        fire[Math.max(0, Math.min(fire.length - 1, dst))] = Math.max(0, v - decay - (Math.random() < 0.06 ? 1 : 0));
      }
    const d = fireImg.data;
    for (let i = 0; i < fire.length; i++) {
      const c = palRGBA[Math.min(top, fire[i])];
      d[i * 4] = c[0];
      d[i * 4 + 1] = c[1];
      d[i * 4 + 2] = c[2];
      d[i * 4 + 3] = c[3];
    }
    fireCtx.putImageData(fireImg, 0, 0);
  }

  // ---------------------------------------------------------- brick wall
  function buildWall(w, h) {
    const [c, x] = U.canvas(w, h);
    P.rect(x, 0, 0, w, h, "#120c10");
    const bw = 16, bh = 7;
    for (let row = 0; row * bh < h; row++) {
      const off = row % 2 ? bw / 2 : 0;
      for (let col = -1; col * bw < w + bw; col++) {
        const bx = col * bw + off, by = row * bh;
        const v = Math.random();
        const base = v < 0.15 ? "#2a1c1e" : v < 0.6 ? "#33221f" : v < 0.9 ? "#3b2822" : "#46302a";
        P.rect(x, bx + 1, by + 1, bw - 1, bh - 1, base);
        P.rect(x, bx + 1, by + 1, bw - 1, 1, U.mix(base, "#8a5a40", 0.25));
        P.rect(x, bx + 1, by + bh - 1, bw - 1, 1, U.mix(base, "#000000", 0.35));
        if (Math.random() < 0.25) P.rect(x, bx + 3 + Math.floor(Math.random() * 9), by + 2 + Math.floor(Math.random() * 3), 2, 1, U.mix(base, "#000", 0.3));
      }
    }
    // soot gradient towards the top
    for (let y = 0; y < h; y++) {
      const k = 1 - y / h;
      P.dither(x, 0, y, w, 1, "#07050a", k * 0.75);
    }
    return c;
  }

  // ---------------------------------------------------------- hammer sprite
  let hammerCv = null;
  function buildHammer() {
    const rows = [
      "..KKKKKKKK..",
      ".KMMMMMMMmK.",
      "KyMMMMMMMMmK",
      "KMMMMMMMMMmK",
      ".KmmmmmmmmK.",
      "..KKKWWKKK..",
      ".....WW.....",
      ".....Ww.....",
      ".....Ww.....",
      ".....Ww.....",
      ".....Ww.....",
      ".....Ww.....",
      ".....ww.....",
      ".....KK.....",
    ];
    const pal = { K: "#0b0810", M: "#a8bcc8", m: "#56697a", y: "#eef6fa", W: "#a3784e", w: "#5a3d2b" };
    const [c, x] = U.canvas(rows[0].length, rows.length);
    rows.forEach((r, j) => [...r].forEach((ch, i) => ch !== "." && P.rect(x, i, j, 1, 1, pal[ch])));
    return c;
  }

  // Torches and weapon racks on the side walls.
  function drawWallDecor(ctx, a, archY, archH) {
    const space = archY + archH - a.y;
    const ty = Math.round(a.y + Math.max(18, space * 0.35));
    for (const tx of [26, a.w - 26]) {
      // bracket
      P.rect(ctx, tx - 3, ty + 6, 7, 3, "#0b0810");
      P.rect(ctx, tx - 2, ty + 7, 5, 1, "#5a5060");
      P.rect(ctx, tx - 1, ty + 1, 3, 12, "#0b0810");
      P.rect(ctx, tx, ty + 2, 1, 10, "#7d573a");
      // flame
      const fl = Math.sin(G.time * 17 + tx) * 0.5 + Math.random() * 0.5;
      P.drawGlow(ctx, tx, ty - 3, 40, "#ff7a2a", 0.26 + fl * 0.08);
      const fh = 9 + Math.round(fl * 3);
      for (let k = 0; k < fh; k++) {
        const w = Math.max(1, Math.round((fh - k) / 1.8));
        const col = k < 2 ? "#ffcf5a" : k < 4 ? "#ff9a2a" : "#e8501a";
        P.rect(ctx, tx - Math.floor(w / 2) + (k > 3 ? Math.round(Math.sin(G.time * 9 + k)) : 0), ty - k, w, 1, k === 0 ? "#fff0b0" : col);
      }
    }
    // weapon racks if the wall is tall enough
    if (space > 110) {
      const ry = ty + 30;
      [[8, ["i_weapon1", "i_weapon3"]], [a.w - 52, ["i_weapon2", "i_weapon5"]]].forEach(([rx, items]) => {
        P.rect(ctx, rx, ry, 44, 4, "#0b0810");
        P.rect(ctx, rx + 1, ry + 1, 42, 2, "#5a3d2b");
        P.rect(ctx, rx + 1, ry + 1, 42, 1, "#7d573a");
        items.forEach((n, i) => {
          const im = G.img[n];
          ctx.globalAlpha = 0.85;
          ctx.drawImage(im, rx + 4 + i * 20, ry - im.height + 6);
          ctx.globalAlpha = 1;
        });
        P.dither(ctx, rx, ry - 26, 44, 34, "#07050a", 0.25);
      });
    }
  }

  function layoutRects() {
    const a = F.area;
    const btnY = a.y + a.h - 34;
    return {
      anvil: { x: 128, y: btnY - 8 },
      level: { x: 4, y: btnY, w: 66, h: 30 },
      forge: { x: 74, y: btnY, w: 108, h: 30 },
      auto: { x: 186, y: btnY, w: 66, h: 30 },
    };
  }

  // ---------------------------------------------------------- actions
  function canForge() {
    return F.anim < 0 && !G.ui.modalOpen() && St.S.hammers >= 1;
  }
  function strike() {
    const S = St.S;
    if (F.anim >= 0 || G.ui.modalOpen()) return;
    if (S.hammers < 1) {
      A.play("nope");
      const r = layoutRects();
      FX.float(r.anvil.x, r.anvil.y - 70, "PLUS DE MARTEAUX", "#ff8a7a", { vy: -20, life: 1.2 });
      S.auto = false;
      return;
    }
    S.hammers -= 1;
    F.item = St.forgeItem();
    F.anim = 0;
    if (S.tutorial === 0) S.tutorial = 1;
  }

  function impact() {
    const r = layoutRects();
    const ax = r.anvil.x, ay = r.anvil.y - 44;
    A.play(Math.random() < 0.5 ? "anvil" : "anvil2", { rate: U.rand(0.96, 1.04), vol: St.S.auto ? 0.6 : 1 });
    FX.sparks(ax, ay, 30, ["#fff6d3", "#fde08b", "#f5b04a", "#e8853d"], "forge");
    FX.burst(ax, ay, 10, ["#ffd27a", "#ff9a3c"], { min: 10, max: 40, g: -30, glow: 3, lifeMax: 1.2, zone: "forge" });
    FX.shake(2, 0.15);
    fireBoost = 0.4;
    F.pulse = 1;
  }

  function reveal() {
    const S = St.S;
    const it = F.item;
    F.item = null;
    const cur = St.power(St.heroStats());
    const better = St.powerWith(it) > cur;
    if (S.auto && !better) {
      const g = D.sellGold(it);
      S.gold += g;
      const r = layoutRects();
      FX.float(r.anvil.x + U.rand(-20, 20), r.anvil.y - 60, "+" + U.fmt(g), "#ffd04a", { vy: -25, life: 0.8 });
      A.play("coin", { vol: 0.35, rate: 1.2 });
      if (it.rarity >= 4) G.ui.toast(`${D.RARITIES[it.rarity].name.toUpperCase()} VENDU`, D.RARITIES[it.rarity].color);
      return;
    }
    A.play("reveal" + Math.min(3, Math.max(0, it.rarity - 1)));
    if (it.rarity >= 4) setTimeout(() => A.play("achievement"), 250);
    G.ui.openItem(it);
  }

  function update(dt) {
    fireAcc += dt;
    while (fireAcc > 1 / 30) {
      fireAcc -= 1 / 30;
      stepFire();
    }
    fireBoost = Math.max(0, fireBoost - dt);
    F.pulse = Math.max(0, F.pulse - dt * 3);
    const auto = St.S.auto;
    const T = auto ? 0.6 : 1; // auto mode runs a quicker animation
    if (F.anim >= 0) {
      const before = F.anim;
      F.anim += dt / T;
      if (before < 0.16 && F.anim >= 0.16) impact();
      if (before < 0.42 && F.anim >= 0.42) {
        F.anim = -1;
        reveal();
      }
    } else if (auto && canForge()) {
      F.autoT += dt;
      if (F.autoT > 0.25) {
        F.autoT = 0;
        strike();
      }
    }
    // ambient embers from the hearth
    const r = layoutRects();
    if (Math.random() < dt * 10)
      FX.add({ x: r.anvil.x + U.rand(-36, 36), y: r.anvil.y - 40, vx: U.rand(-5, 5), vy: U.rand(-25, -10), color: U.pick(["#ffb347", "#ff7a2a", "#ffd27a"]),
        life: U.rand(1, 2.4), kind: "ember", glow: 2, sway: 1.5, zone: "forge", layer: "back" });
  }

  function draw(ctx) {
    const a = F.area;
    const S = St.S;
    const key = a.w + "x" + a.h;
    if (F.wallKey !== key) {
      F.wall = buildWall(a.w, a.h);
      F.wallKey = key;
    }
    if (!hammerCv) hammerCv = buildHammer();
    ctx.save();
    ctx.beginPath();
    ctx.rect(a.x, a.y, a.w, a.h);
    ctx.clip();
    ctx.drawImage(F.wall, a.x, a.y);

    const r = layoutRects();
    const ax = r.anvil.x, ay = r.anvil.y;
    // furnace arch behind the anvil
    const archW = FW + 8, archH = Math.round(U.clamp(a.h - 72, 24, 92));
    const archX = Math.round(ax - archW / 2), archY = Math.round(ay - 26 - archH);
    drawWallDecor(ctx, a, archY, archH);
    if (archH > 20) {
      const flick = 0.85 + Math.sin(G.time * 13) * 0.05 + Math.random() * 0.06 + fireBoost * 0.6;
      P.drawGlow(ctx, ax, archY + archH * 0.7, 70, "#ff6a1a", 0.32 * flick);
      // stone arch
      P.rect(ctx, archX - 4, archY + 6, archW + 8, archH - 2, "#0b0810");
      for (let i = -4; i < archW + 4; i++) {
        const t = (i + 4) / (archW + 8);
        const hcurve = Math.round(Math.sin(t * Math.PI) * 8);
        P.rect(ctx, archX + i, archY + 8 - hcurve, 1, hcurve + 1, "#0b0810");
      }
      P.rect(ctx, archX, archY + 8, archW, archH - 8, "#1a0806");
      ctx.drawImage(fireCv, 0, Math.max(0, FH - (archH - 6)), FW, Math.min(FH, archH - 6), archX + 4, archY + archH - Math.min(FH, archH - 6) - 2 + 2, FW, Math.min(FH, archH - 6));
      // arch stones
      for (let i = 0; i < 11; i++) {
        const t = i / 10;
        const ang = Math.PI - t * Math.PI;
        const sx = ax + Math.cos(ang) * (archW / 2 + 1);
        const sy = archY + 9 - Math.sin(ang) * 8;
        P.rect(ctx, sx - 4, sy - 3, 8, 6, "#0b0810");
        P.rect(ctx, sx - 3, sy - 2, 6, 4, i % 2 ? "#4a3a3a" : "#584545");
        P.rect(ctx, sx - 3, sy - 2, 6, 1, "#7a6260");
      }
      for (const side of [-1, 1]) {
        const px = side < 0 ? archX - 6 : archX + archW - 2;
        for (let y = archY + 12; y < archY + archH; y += 6) {
          P.rect(ctx, px, y, 8, 6, "#0b0810");
          P.rect(ctx, px + 1, y + 1, 6, 4, (y / 6) % 2 ? "#4a3a3a" : "#584545");
          P.rect(ctx, px + 1, y + 1, 6, 1, "#7a6260");
        }
      }
    }
    // floor
    P.rect(ctx, a.x, ay - 2, a.w, a.y + a.h - ay + 2, "#0f0a0d");
    P.rect(ctx, a.x, ay - 2, a.w, 1, "#2a1c1e");
    P.drawGlow(ctx, ax, ay - 10, 50, "#ff7a2a", 0.22 + F.pulse * 0.3);

    FX.drawParts(ctx, "back", "forge");

    // anvil (squash on impact)
    const an = G.img.anvil;
    const squash = F.anim >= 0.16 && F.anim < 0.24 ? 1 : 0;
    P.ellipse(ctx, ax, ay - 1, 30, 3, "rgba(5,3,10,0.55)");
    ctx.drawImage(an, Math.round(ax - an.width / 2), Math.round(ay - an.height + squash));
    if (F.pulse > 0) {
      ctx.globalAlpha = F.pulse * 0.7;
      ctx.drawImage(FX.silhouette("anvil", "#ffd27a"), Math.round(ax - an.width / 2), Math.round(ay - an.height + squash));
      ctx.globalAlpha = 1;
    }
    // hot ingot glow
    P.drawGlow(ctx, ax + 2, ay - an.height + 8, 16, "#ff9a2a", 0.35 + Math.sin(G.time * 4) * 0.08 + F.pulse * 0.4);

    // hammer swing
    if (F.anim >= 0 && F.anim < 0.3) {
      const t = F.anim;
      let ang;
      if (t < 0.1) ang = -1.9 + t * 4; // raise
      else if (t < 0.16) ang = -1.5 + ((t - 0.1) / 0.06) * 1.55; // strike
      else ang = 0.05 - (t - 0.16) * 2; // recoil
      const pivotX = ax + 26, pivotY = ay - an.height + 16;
      ctx.save();
      ctx.translate(pivotX, pivotY);
      ctx.rotate(ang - Math.PI / 2);
      ctx.drawImage(hammerCv, -6, -30);
      ctx.restore();
    }

    // rarity beam while the item emerges
    if (F.anim >= 0.16 && F.item) {
      const k = (F.anim - 0.16) / 0.26;
      const col = D.RARITIES[F.item.rarity].color;
      const bw = Math.round(4 + F.item.rarity * 2 + Math.sin(k * Math.PI) * 6);
      ctx.globalAlpha = Math.sin(k * Math.PI) * 0.8;
      P.rect(ctx, ax - bw / 2, a.y, bw, ay - an.height - a.y + 10, col);
      P.rect(ctx, ax - 1, a.y, 2, ay - an.height - a.y + 10, "#ffffff");
      ctx.globalAlpha = 1;
      P.drawGlow(ctx, ax, ay - an.height, 30, col, 0.6 * Math.sin(k * Math.PI));
    }

    FX.drawParts(ctx, "front", "forge");
    ctx.restore();

    drawButtons(ctx, r);
  }

  function drawButtons(ctx, r) {
    const S = St.S;
    const UI = G.ui;
    // forge level
    const cost = D.forgeCost(S.forgeLevel);
    const maxed = S.forgeLevel >= D.FORGE_MAX;
    UI.button("forgeLevel", r.level, "steel", () => UI.openForgeLevel(), (x, y, w, h) => {
      P.text(ctx, "FORGE", x + w / 2, y + 4, "#0f141a", { align: "center", shadow: "#c9d6de" });
      P.text(ctx, "NV." + S.forgeLevel, x + w / 2, y + 14, "#0f141a", { align: "center", shadow: "#c9d6de" });
      if (!maxed && S.gold >= cost) {
        const bob = Math.floor(G.time * 3) % 2;
        P.icon(ctx, "up", x + w - 10, y - 3 - bob);
      }
    });
    // big forge button
    const can = S.hammers >= 1;
    UI.button("forge", r.forge, can ? "fire" : "grey", () => strike(), (x, y, w, h) => {
      const tc = can ? "#2b0f05" : "#b8b0c0";
      const sh = can ? "#ffd27a" : "#2a252f";
      P.text(ctx, "FORGER", x + w / 2, y + 3, tc, { align: "center", scale: 2, shadow: sh });
      const label = "×" + U.fmt(S.hammers);
      const lw = P.textWidth(label) + 11;
      P.icon(ctx, "hammer", x + w / 2 - lw / 2, y + 17);
      P.text(ctx, label, x + w / 2 - lw / 2 + 11, y + 19, can ? "#2b0f05" : "#ff8a7a", { shadow: sh });
    }, { repeat: true });
    // auto toggle
    UI.button("auto", r.auto, S.auto ? "green" : "steel", () => {
      S.auto = !S.auto;
      A.play(S.auto ? "on" : "off");
    }, (x, y, w, h) => {
      const c = S.auto ? "#08200c" : "#0f141a";
      P.text(ctx, "AUTO", x + w / 2, y + 4, c, { align: "center", shadow: S.auto ? "#b8f08a" : "#c9d6de" });
      P.text(ctx, S.auto ? "ON" : "OFF", x + w / 2, y + 14, c, { align: "center", shadow: S.auto ? "#b8f08a" : "#c9d6de" });
      if (S.auto) {
        const k = Math.floor(G.time * 8) % 4;
        P.rect(ctx, x + 6 + k * 2, y + 22, 2, 1, "#08200c");
      }
    });
    // anvil itself is tappable
    UI.region("anvilTap", { x: r.anvil.x - 32, y: r.anvil.y - 56, w: 64, h: 56 }, () => strike(), { repeat: true });

    // tutorial pointer
    if (S.tutorial === 0 && !UI.modalOpen()) {
      const bob = Math.round(Math.sin(G.time * 6) * 2);
      const tx = r.forge.x + r.forge.w / 2, ty = r.anvil.y - G.img.anvil.height - 22 + bob;
      P.text(ctx, "TOUCHE POUR FORGER !", tx, ty, "#ffd04a", { align: "center", outline: "#0b0810" });
      P.text(ctx, "▼", tx, ty + 10, "#ffd04a", { align: "center", outline: "#0b0810" });
    }
  }

  return { F, update, draw, strike, layoutRects };
})();
