// Auto-battle: hero vs. waves of monsters, drawn over the chapter backdrop.
G.battle = (() => {
  const U = G.util, P = G.px, D = G.data, FX = G.fx, A = G.audio;
  const St = G.state;

  const B = {
    area: { x: 0, y: 16, w: 256, h: 146 },
    phase: "enter",
    phaseT: 0,
    wave: 0,
    waves: 3,
    hero: null,
    enemy: null,
    bgOff: 0,
    bgTarget: 0,
    banner: null,
    bossIntro: 0,
    flashT: 0,
    flashColor: "#fff",
    stageKey: -1,
    slashes: [],
    dust: 0,
    onReward: null,
  };

  const HERO_X = 64;
  const ENEMY_X = 184;

  function groundY() {
    const ch = St.chapterOf();
    const img = G.img[ch.bg];
    const sy = Math.max(0, img.height - B.area.h);
    return B.area.y + Math.round(img.height * ch.ground) - sy;
  }

  function heroMax() {
    return Math.round(St.heroStats().hp);
  }

  function startStage() {
    const S = St.S;
    const st = St.playStage();
    B.stageKey = st;
    B.wave = 0;
    B.boss = St.isBossStage(st);
    B.waves = B.boss ? 1 : D.WAVES;
    const hp = heroMax();
    B.hero = { x: HERO_X, hp, maxHp: hp, timer: 0.4, anim: -1, flash: 0, hurt: 0, chip: hp, dead: false, variant: 0 };
    B.slashes.length = 0;
    spawnEnemy();
    if (B.boss) {
      B.bossIntro = 2.0;
      A.play("roar");
      FX.shake(3, 0.8);
      B.flashT = 0.35;
      B.flashColor = "#ff3a2a";
    }
    S.best = Math.max(S.best, S.stage);
  }

  function spawnEnemy() {
    const st = St.playStage();
    const ch = St.chapterOf(st);
    let mob;
    if (B.boss) mob = ch.boss;
    else {
      const inCh = st % D.STAGES_PER_CHAPTER;
      // later stages of a chapter bring tougher monsters
      const maxIdx = Math.min(3, 1 + Math.floor(inCh / 3));
      mob = ch.mobs[U.randi(0, maxIdx)];
    }
    const s = D.enemyStats(st, mob, B.boss);
    B.enemy = {
      def: mob, x: ENEMY_X + 90, hp: s.hp, maxHp: s.hp, atk: s.atk, spd: s.spd, timer: s.spd * 0.8,
      anim: -1, flash: 0, knock: 0, chip: s.hp, dead: false, bob: Math.random() * 6,
    };
    B.phase = "enter";
    B.phaseT = 0;
    B.bgTarget = (B.bgTarget + 9) % 1000;
  }

  // ---------------------------------------------------------------- combat
  function heroAttack() {
    const st = St.heroStats();
    const e = B.enemy;
    let dmg = st.atk * U.rand(0.92, 1.08);
    const crit = Math.random() * 100 < st.crit;
    if (crit) dmg *= st.critdmg / 100;
    dmg = Math.max(1, Math.round(dmg));
    e.hp -= dmg;
    e.flash = 0.12;
    e.knock = crit ? 7 : 4;
    const img = G.img[e.def.id];
    const ex = e.x, ey = enemyTop(e) + img.height * 0.45;
    B.slashes.push({ x: ex - 4, y: ey, t: 0, crit });
    FX.float(ex + U.rand(-6, 6), ey - 10, U.fmt(dmg), crit ? "#ffd04a" : "#ffffff", { scale: crit ? 2 : 1, pop: crit, vy: crit ? -55 : -40 });
    FX.sparks(ex - 6, ey, crit ? 22 : 10, crit ? ["#fff6d3", "#ffd04a", "#ff9a3c"] : ["#fff6d3", "#c9d6de", "#ffd27a"]);
    if (G.hero.styleOf(St.S.equip) === "smash") {
      FX.shake(crit ? 3 : 1.6, 0.14);
      FX.burst(ex - 8, groundY() - 2, 8, ["#8a7a70", "#5a4c48", "#b0a090"], { min: 15, max: 50, g: 90 });
    }
    if (crit) {
      A.play("crit", { rate: U.rand(0.95, 1.05) });
      FX.shake(2.5, 0.18);
    } else A.play("hit", { rate: U.rand(0.9, 1.1) });
    if (st.lifesteal > 0) {
      const heal = Math.round(dmg * (st.lifesteal / 100));
      if (heal > 0) {
        B.hero.hp = Math.min(B.hero.maxHp, B.hero.hp + heal);
      }
    }
    if (e.hp <= 0) killEnemy();
  }

  function enemyAttack() {
    const st = St.heroStats();
    const h = B.hero;
    if (Math.random() * 100 < st.dodge) {
      FX.float(h.x + 4, groundY() - 70, "ESQUIVE", "#9fe0ff", { vy: -30 });
      A.play("whoosh", { vol: 0.6, rate: 1.4 });
      return;
    }
    const dmg = Math.max(1, Math.round(B.enemy.atk * U.rand(0.9, 1.1)));
    h.hp -= dmg;
    h.flash = 0.14;
    h.hurt = 0.25;
    FX.float(h.x + U.rand(-6, 6), groundY() - 62, "-" + U.fmt(dmg), "#ff5a4a", { vy: -35 });
    A.play("hit", { rate: U.rand(0.7, 0.8), vol: 0.8 });
    FX.shake(B.boss ? 3 : 1.5, 0.15);
    FX.burst(h.x + 4, groundY() - 35, 8, ["#ff5a4a", "#c02a2a", "#ffd0c0"], { min: 20, max: 70, g: 120 });
    if (h.hp <= 0) heroDie();
  }

  function killEnemy() {
    const e = B.enemy;
    const S = St.S;
    const st = St.playStage();
    e.dead = true;
    const img = G.img[e.def.id];
    const top = enemyTop(e);
    FX.dissolve(e.def.id, Math.round(e.x - img.width / 2), Math.round(top), false, St.chapterOf().tint);
    FX.burst(e.x, top + img.height / 2, 20, ["#fff6d3", "#ffd27a", St.chapterOf().tint], { min: 30, max: 110, g: 40, glow: 3 });
    A.play("death", { rate: B.boss ? 0.7 : U.rand(0.9, 1.15) });
    if (B.boss) FX.shake(5, 0.6);
    const gold = D.killGold(st, B.boss);
    const ham = B.boss ? 8 : 1;
    S.gold += gold;
    S.hammers += ham;
    FX.float(e.x, top - 4, "+" + U.fmt(gold), "#ffd04a", { vy: -25, life: 1.1 });
    const coins = B.boss ? 10 : 3;
    for (let i = 0; i < coins; i++) FX.fly("coin", e.x, top + 10, 14, 4, i * 0.05, i === 0 ? () => A.play("coin", { vol: 0.6 }) : null);
    for (let i = 0; i < Math.min(ham, 5); i++) FX.fly("hammer", e.x, top + 14, 74, 4, 0.1 + i * 0.06);
    B.phase = "kill";
    B.phaseT = 0;
  }

  function heroDie() {
    const S = St.S;
    B.hero.dead = true;
    B.hero.hp = 0;
    const f = G.hero.get(St.S.equip, "hurt", 0.3, 0);
    FX.dissolve(f.c, Math.round(B.hero.x - G.hero.AX), groundY() + 1 - G.hero.AY, false, "#ff5a4a");
    A.play("defeat");
    FX.shake(4, 0.5);
    B.banner = { text: "DÉFAITE", sub: "FORGE DE MEILLEURES ARMES !", color: "#ff5a4a", t: 0, life: 2.4 };
    B.phase = "defeat";
    B.phaseT = 0;
    S.farm = S.stage > 0;
  }

  function stageClear() {
    const S = St.S;
    A.play("victory", { vol: B.boss ? 1 : 0.7 });
    B.banner = B.boss
      ? { text: "BOSS VAINCU !", sub: St.chapterOf().name, color: "#ffd04a", t: 0, life: 2.4 }
      : { text: "ÉTAPE " + St.stageLabel() + " RÉUSSIE", color: "#ffe6a0", t: 0, life: 1.3, small: true };
    if (B.boss) {
      FX.burst(128, B.area.y + 60, 60, ["#ffd04a", "#fff6d3", "#ff9a3c"], { min: 40, max: 160, g: 80, glow: 3, lifeMax: 1.4 });
    }
    if (!S.farm) S.stage++;
    B.phase = "clear";
    B.phaseT = 0;
  }

  // Player pressed "DÉFIER": leave farm mode and retry the blocking stage now.
  function challenge() {
    St.S.farm = false;
    B.banner = null;
    startStage();
  }

  function update(dt) {
    const S = St.S;
    if (B.stageKey < 0) startStage();
    const h = B.hero, e = B.enemy;
    B.phaseT += dt;
    if (B.banner) {
      B.banner.t += dt;
      if (B.banner.t > B.banner.life) B.banner = null;
    }
    if (B.flashT > 0) B.flashT -= dt;
    if (B.bossIntro > 0) B.bossIntro -= dt;
    B.bgOff += (B.bgTarget - B.bgOff) * Math.min(1, dt * 1.6);

    // regen
    const st = St.heroStats();
    if (!h.dead && st.regen > 0) h.hp = Math.min(h.maxHp, h.hp + (st.regen / 100) * h.maxHp * dt);
    h.flash = Math.max(0, h.flash - dt);
    h.hurt = Math.max(0, h.hurt - dt);
    h.chip += (h.hp - h.chip) * Math.min(1, dt * 4);
    if (e) {
      e.flash = Math.max(0, e.flash - dt);
      e.knock *= Math.max(0, 1 - dt * 12);
      e.chip += (e.hp - e.chip) * Math.min(1, dt * 4);
    }
    for (let i = B.slashes.length - 1; i >= 0; i--) {
      B.slashes[i].t += dt;
      if (B.slashes[i].t > 0.16) B.slashes.splice(i, 1);
    }

    if (B.phase === "enter") {
      const k = U.easeOutCubic(Math.min(1, B.phaseT / (B.boss ? 1.2 : 0.7)));
      e.x = ENEMY_X + 90 * (1 - k);
      B.dust += dt;
      if (B.dust > 0.12) {
        B.dust = 0;
        FX.add({ x: h.x - 6 + U.rand(-2, 2), y: groundY() - 1, vx: U.rand(-20, -8), vy: U.rand(-8, -2), color: "#8a7a70", life: 0.4, drag: 2 });
      }
      if (k >= 1) {
        B.phase = "fight";
        B.phaseT = 0;
      }
    } else if (B.phase === "fight") {
      // hero
      h.timer -= dt;
      if (h.anim >= 0) {
        const before = h.anim;
        h.anim += dt;
        if (before < 0.14 && h.anim >= 0.14) {
          A.play("slash", { rate: U.rand(0.95, 1.1) });
          heroAttack();
        }
        if (h.anim > 0.3) h.anim = -1;
      } else if (h.timer <= 0 && !e.dead) {
        h.anim = 0;
        h.variant = (h.variant + 1) % 2;
        h.timer = Math.max(0.22, 1 / st.aspd);
      }
      // enemy
      if (!e.dead && B.phase === "fight") {
        e.timer -= dt;
        if (e.anim >= 0) {
          const before = e.anim;
          e.anim += dt;
          if (before < 0.16 && e.anim >= 0.16) enemyAttack();
          if (e.anim > 0.34) e.anim = -1;
        } else if (e.timer <= 0 && !h.dead) {
          e.anim = 0;
          e.timer = e.spd;
        }
      }
    } else if (B.phase === "kill") {
      if (h.anim >= 0) {
        h.anim += dt;
        if (h.anim > 0.3) h.anim = -1;
      }
      if (B.phaseT > 0.7) {
        B.wave++;
        if (B.wave >= B.waves) stageClear();
        else spawnEnemy();
      }
    } else if (B.phase === "clear") {
      if (B.phaseT > (B.boss ? 2.2 : 1.0)) startStage();
    } else if (B.phase === "defeat") {
      if (B.phaseT > 2.4) startStage();
    }
  }

  // ---------------------------------------------------------------- drawing
  function enemyTop(e) {
    const img = G.img[e.def.id];
    const fly = e.def.fly ? 10 + Math.sin(G.time * 2.2 + e.bob) * 3 : 0;
    return groundY() - img.height - fly + 2;
  }

  function drawSprite(ctx, name, x, y, flash, flashColor = "#fff") {
    const img = G.img[name];
    ctx.drawImage(img, Math.round(x), Math.round(y));
    if (flash > 0) {
      ctx.globalAlpha = Math.min(0.85, flash * 9);
      ctx.drawImage(FX.silhouette(name, flashColor), Math.round(x), Math.round(y));
      ctx.globalAlpha = 1;
    }
  }

  function shadow(ctx, x, y, w) {
    ctx.globalAlpha = 0.45;
    P.ellipse(ctx, x, y, Math.round(w / 2), 2, "#05030a");
    ctx.globalAlpha = 1;
  }

  function bar(ctx, x, y, w, h, frac, chip, col, colHi) {
    x = Math.round(x); y = Math.round(y);
    P.rect(ctx, x - 1, y - 1, w + 2, h + 2, "#07050a");
    P.rect(ctx, x, y, w, h, "#2a1f2e");
    const c = Math.round(w * U.clamp(chip, 0, 1));
    const f = Math.round(w * U.clamp(frac, 0, 1));
    if (c > f) P.rect(ctx, x + f, y, c - f, h, "#fff3c0");
    P.rect(ctx, x, y, f, h, col);
    P.rect(ctx, x, y, f, 1, colHi);
  }

  function drawSlash(ctx, s) {
    const k = s.t / 0.16;
    const r = s.crit ? 16 : 12;
    const col = s.crit ? "#ffd04a" : "#ffffff";
    const a0 = -2.2 + k * 1.2, a1 = a0 + 2.0;
    for (let a = a0; a < a1; a += 0.06) {
      const rr = r * (0.75 + 0.25 * Math.sin(((a - a0) / (a1 - a0)) * Math.PI));
      const x = s.x + Math.cos(a) * rr, y = s.y + Math.sin(a) * rr * 1.1;
      ctx.fillStyle = col;
      ctx.fillRect(Math.round(x), Math.round(y), 1, 1);
      ctx.fillStyle = s.crit ? "#ff9a3c" : "#9fd0ff";
      ctx.fillRect(Math.round(x - Math.cos(a)), Math.round(y - Math.sin(a)), 1, 1);
    }
    P.drawGlow(ctx, s.x, s.y, s.crit ? 14 : 9, s.crit ? "#ffb02e" : "#9fd0ff", 0.5 * (1 - k));
  }

  // Extends the backdrop's sky upwards on tall screens (dithered fade from its top rows).
  const skyCache = {};
  function skyExtension(bg, h) {
    const key = bg + h;
    if (skyCache[key]) return skyCache[key];
    const img = G.img[bg];
    const [c, x] = U.canvas(B.area.w, h);
    const [sc, sx] = U.canvas(img.width, 4);
    sx.drawImage(img, 0, 0, img.width, 4, 0, 0, img.width, 4);
    const d = sx.getImageData(0, 0, img.width, 4).data;
    // per-column colour from the top rows, smoothed horizontally
    const cols = [];
    for (let i = 0; i < img.width; i++) {
      let r = 0, g = 0, b = 0, n = 0;
      for (let k = -6; k <= 6; k++) {
        const ii = Math.min(img.width - 1, Math.max(0, i + k));
        for (let j = 0; j < 4; j++) {
          const o = (j * img.width + ii) * 4;
          r += d[o]; g += d[o + 1]; b += d[o + 2]; n++;
        }
      }
      cols.push([r / n, g / n, b / n]);
    }
    const off = Math.round((img.width - B.area.w) / 2);
    for (let j = 0; j < h; j++) {
      const t = 1 - j / h; // 1 at top
      for (let i = 0; i < B.area.w; i++) {
        const [r, g, b] = cols[Math.min(img.width - 1, i + off)];
        const th = G.px.BAYER[(j % 4) * 4 + (i % 4)];
        const k = Math.floor((t * 0.85) * 4 + th) / 4;
        const f = 1 - k * 0.8;
        x.fillStyle = `rgb(${Math.round(r * f)},${Math.round(g * f)},${Math.round(b * f)})`;
        x.fillRect(i, j, 1, 1);
      }
    }
    return (skyCache[key] = c);
  }

  // ---------------------------------------------------------------- animation helpers
  function heroAnim(h, running) {
    if (B.phase === "clear") return ["victory", (G.time / 1.2) % 1];
    if (h.anim >= 0) return ["attack", Math.min(0.999, h.anim / 0.3)];
    if (h.hurt > 0) return ["hurt", 1 - h.hurt / 0.25];
    if (running) return ["run", (G.time / 0.5) % 1];
    return ["idle", (G.time / 1.6) % 1];
  }

  const KIND = {
    m_slime: "blob", m_magma: "blob", m_mushroom: "hop", m_wolf: "quad", m_salamander: "quad",
    m_bat: "wing", m_imp: "wing", m_ghost: "float", b_lich: "float", b_treant: "tree",
    b_golemking: "heavy", m_golem: "heavy", b_dragon: "dragon",
  };
  // Squash/stretch, lean (row shear) and ripple parameters for a monster this frame.
  function monsterDeform(e) {
    const kind = KIND[e.def.id] || "biped";
    const t = Math.floor((G.time + e.bob) * 12) / 12; // stepped like hand-drawn frames
    const big = B.boss || kind === "heavy";
    const d = { sx: 1, sy: 1, shear: 0, wave: 0, ph: t * 5, dy: 0 };
    // idle life
    if (kind === "blob") { const b = Math.sin(t * 4.2); d.sx = 1 + 0.07 * b; d.sy = 1 - 0.07 * b; d.wave = 0.5; }
    else if (kind === "hop") { d.sy = 1 + 0.045 * Math.sin(t * 3.4); d.sx = 1 - 0.03 * Math.sin(t * 3.4); d.shear = Math.sin(t * 1.7) * 1.2; }
    else if (kind === "quad") { d.sy = 1 + 0.03 * Math.sin(t * 3.2); d.shear = Math.sin(t * 1.6) * 0.8; }
    else if (kind === "wing") { const f = Math.sin(t * 11); d.sy = 1 + 0.09 * f; d.sx = 1 - 0.06 * f; }
    else if (kind === "float") { d.wave = 1.2; d.ph = t * 3; d.shear = Math.sin(t * 1.4) * 1.5; d.sy = 1 + 0.03 * Math.sin(t * 2); }
    else if (kind === "tree") { d.wave = 1.3; d.ph = t * 2; d.sy = 1 + 0.02 * Math.sin(t * 1.8); d.shear = Math.sin(t * 0.9) * 1.5; }
    else if (kind === "dragon") { d.sy = 1 + 0.035 * Math.sin(t * 2.2); d.wave = 0.7; d.ph = t * 2.5; d.shear = Math.sin(t * 1.1) * 1.2; }
    else if (kind === "heavy") { d.sy = 1 + 0.025 * Math.sin(t * 2); d.sx = 1 - 0.015 * Math.sin(t * 2); d.shear = Math.sin(t * 1) * 1; }
    else { d.sy = 1 + 0.025 * Math.sin(t * 3); d.shear = Math.sin(t * 1.6) * 1.3; }
    // walking in
    if (B.phase === "enter" && e.x > ENEMY_X + 1) {
      const s = Math.abs(Math.sin(t * (big ? 6 : 10)));
      if (kind === "blob" || kind === "hop") { d.dy -= s * 7; d.sy *= 0.86 + s * 0.22; d.sx *= 1.1 - s * 0.16; }
      else if (kind !== "wing" && kind !== "float") { d.dy -= s * (big ? 1.5 : 2.5); d.shear -= 2.5; if (big) FX.shake(0.6, 0.05); }
      else d.shear -= 3;
    }
    // attack: anticipation -> lunge -> recover
    if (e.anim >= 0) {
      const k = e.anim, m = big ? 1.6 : 1;
      if (k < 0.1) { const w = U.easeOutCubic(k / 0.1); d.shear += 4 * w * m; d.sy *= 1 - 0.08 * w; d.sx *= 1 + 0.07 * w; if (big) d.sy *= 1 + 0.12 * w; }
      else if (k < 0.18) { const w = (k - 0.1) / 0.08; d.shear += (4 - 11 * w) * m; d.sx *= 1.07 + 0.08 * w; d.sy *= 0.94; }
      else { const w = 1 - U.easeOutCubic(Math.min(1, (k - 0.18) / 0.16)); d.shear += -7 * w * m; d.sx *= 1 + 0.15 * w; d.sy *= 1 - 0.06 * w; }
      if (kind === "blob" || kind === "hop") d.dy -= Math.sin(Math.PI * U.clamp((k - 0.04) / 0.18, 0, 1)) * 10;
      if (kind === "wing" || kind === "float") d.dy += Math.sin(Math.PI * U.clamp((k - 0.06) / 0.2, 0, 1)) * 7;
    }
    // hit recoil
    if (e.knock > 0.3) { d.shear += e.knock * 0.9; d.sy *= 1 - e.knock * 0.012; d.sx *= 1 + e.knock * 0.01; }
    // boss roar
    if (B.bossIntro > 0 && B.boss) { const w = Math.min(1, B.bossIntro); d.sy *= 1 + 0.07 * w * Math.abs(Math.sin(t * 9)); d.shear += (Math.floor(t * 12) % 2 ? 1 : -1) * w; }
    return d;
  }
  // Draw a sprite row by row so it can bend, squash and ripple (bottom-anchored).
  function drawDeformed(ctx, name, cx, bottom, d, flash) {
    const img = G.img[name];
    const w = img.width, h = img.height;
    const Wd = Math.max(1, Math.round(w * d.sx)), Hd = Math.max(1, Math.round(h * d.sy));
    const x0 = Math.round(cx - Wd / 2), top = Math.round(bottom - Hd + d.dy);
    const sil = flash > 0 ? FX.silhouette(name, "#fff") : null;
    for (let r = 0; r < Hd; r++) {
      const j = Math.min(h - 1, Math.floor(((r + 0.5) / Hd) * h));
      const f = 1 - r / Hd;
      const off = Math.round(d.shear * f + d.wave * Math.sin(d.ph + j * 0.32) * f);
      ctx.drawImage(img, 0, j, w, 1, x0 + off, top + r, Wd, 1);
    }
    if (sil) {
      ctx.globalAlpha = Math.min(0.85, flash * 9);
      for (let r = 0; r < Hd; r++) {
        const j = Math.min(h - 1, Math.floor(((r + 0.5) / Hd) * h));
        const f = 1 - r / Hd;
        const off = Math.round(d.shear * f + d.wave * Math.sin(d.ph + j * 0.32) * f);
        ctx.drawImage(sil, 0, j, w, 1, x0 + off, top + r, Wd, 1);
      }
      ctx.globalAlpha = 1;
    }
  }

  function draw(ctx) {
    const a = B.area;
    const ch = St.chapterOf();
    const img = G.img[ch.bg];
    const [sx, sy] = FX.shakeOffset();
    ctx.save();
    ctx.beginPath();
    ctx.rect(a.x, a.y, a.w, a.h);
    ctx.clip();
    ctx.translate(sx, sy);

    // backdrop (slow pan, bottom-aligned)
    const span = Math.max(0, img.width - a.w);
    const pan = span ? Math.round(span / 2 + Math.sin(B.bgOff * 0.35) * (span / 2)) : 0;
    const srcY = Math.max(0, img.height - a.h);
    const drawH = Math.min(a.h, img.height);
    ctx.drawImage(img, pan, srcY, a.w, drawH, a.x - 2, a.y + a.h - drawH, a.w + 4, drawH);
    if (drawH < a.h) ctx.drawImage(skyExtension(ch.bg, a.h - drawH), a.x, a.y);

    // ambient back layer + warm light behind fighters
    FX.ambient(ch.ambient, a, G.dt || 0.016);
    FX.drawParts(ctx, "back");
    const gy = groundY();
    P.drawGlow(ctx, 128, gy - 20, 60, ch.tint, 0.12);

    // enemy
    const e = B.enemy;
    if (e && !e.dead) {
      const ei = G.img[e.def.id];
      let ex = e.x + e.knock;
      if (e.anim >= 0) {
        const t = e.anim;
        ex += t < 0.1 ? t * 30 : t < 0.18 ? 3 - (t - 0.1) * 300 : -21 + (t - 0.18) * 130;
        ex = Math.min(ex, e.x + 3 + e.knock);
      }
      const d = monsterDeform(e);
      shadow(ctx, ex, gy + 1, ei.width * 0.6 * d.sx * (1 - Math.min(0.5, -d.dy / 30)));
      if (B.boss) P.drawGlow(ctx, ex, enemyTop(e) + ei.height / 2, 40, ch.tint, 0.18 + Math.sin(G.time * 3) * 0.05);
      drawDeformed(ctx, e.def.id, ex, enemyTop(e) + ei.height, d, e.flash);
      if (!B.boss) {
        const w = 30;
        bar(ctx, e.x - w / 2, enemyTop(e) - 6, w, 3, e.hp / e.maxHp, e.chip / e.maxHp, "#e8403f", "#ff8a7a");
      }
    }

    // hero
    const h = B.hero;
    if (h && !h.dead) {
      let hx = h.x;
      if (h.anim >= 0) {
        const t = h.anim;
        hx += t < 0.08 ? -t * 30 : t < 0.14 ? -2.4 + (t - 0.08) * 380 : Math.max(0, 20.4 - (t - 0.14) * 130);
      }
      const running = B.phase === "enter" && e && e.x > ENEMY_X + 2;
      const [an, u] = heroAnim(h, running);
      const HR = G.hero;
      const f = HR.get(St.S.equip, an, u, h.variant);
      const L = f.look;
      const dx = Math.round(hx - HR.AX), dy = gy + 1 - HR.AY;
      if (B.heroKey !== L.key) {
        if (B.heroKey) {
          FX.burst(hx, gy - 34, 26, ["#fff6d3", "#ffd04a", L.maxR >= 0 ? D.RARITIES[L.maxR].color : "#fff"], { min: 20, max: 80, g: -10, glow: 2, lifeMax: 0.9 });
          h.flash = Math.max(h.flash, 0.1);
          h.equipFlash = 0.1;
        }
        B.heroKey = L.key;
      }
      shadow(ctx, hx + 2, gy + 1, 30);
      if (L.maxR >= 4) P.drawGlow(ctx, hx, gy - 34, 30, D.RARITIES[L.maxR].color, 0.1 + Math.sin(G.time * 2.4) * 0.04);
      ctx.drawImage(f.c, dx, dy);
      const fl = Math.max(h.flash, 0);
      if (fl > 0) {
        ctx.globalAlpha = Math.min(h.equipFlash ? 0.85 : 0.55, fl * 6);
        ctx.drawImage(HR.silhouette(f.c, h.hurt > 0 && !h.equipFlash ? "#ff4a3a" : "#fff"), dx, dy);
        ctx.globalAlpha = 1;
      }
      if (h.equipFlash && fl <= 0) h.equipFlash = 0;
      // enchanted weapon / gem glows
      const w = L.weapon;
      if (w && (w.r >= 4 || w.t >= 6)) {
        const gc = w.t === 6 ? "#7fe8ff" : w.t === 7 ? "#ff7a2a" : D.RARITIES[w.r].color;
        P.drawGlow(ctx, dx + f.tip[0], dy + f.tip[1], 10 + (w.r >= 5 ? 4 : 0), gc, 0.28 + Math.sin(G.time * 6) * 0.08);
        if (Math.random() < G.dt * (w.r >= 5 ? 14 : 6)) {
          const k = Math.random();
          FX.add({ x: dx + f.hand[0] + (f.tip[0] - f.hand[0]) * (0.4 + k * 0.7), y: dy + f.hand[1] + (f.tip[1] - f.hand[1]) * (0.4 + k * 0.7),
            vx: U.rand(-6, 6), vy: U.rand(-24, -8), color: Math.random() < 0.5 ? gc : "#fff6d3", life: U.rand(0.3, 0.7), drag: 1.5, kind: "fade", layer: "front" });
        }
      }
      if (f.gem && L.amulet.r >= 3) P.drawGlow(ctx, dx + f.gem[0], dy + f.gem[1], 5, D.RARITIES[L.amulet.r].color, 0.35 + Math.sin(G.time * 4) * 0.1);
      if (L.maxR >= 5 && Math.random() < G.dt * 8) {
        FX.add({ x: hx + U.rand(-14, 14), y: gy - U.rand(0, 50), vx: 0, vy: U.rand(-20, -10), color: D.RARITIES[L.maxR].color, life: U.rand(0.5, 1), kind: "fade", glow: 3, layer: "front" });
      }
      bar(ctx, h.x - 16, gy - 78, 32, 3, h.hp / h.maxHp, h.chip / h.maxHp, "#6fd04f", "#b8f08a");
    }

    for (const s of B.slashes) drawSlash(ctx, s);
    FX.drawParts(ctx, "front");
    FX.drawTexts(ctx);

    // vignette
    P.dither(ctx, a.x, a.y, a.w, 3, "#05030a", 0.75);
    P.dither(ctx, a.x, a.y + 3, a.w, 3, "#05030a", 0.4);
    P.dither(ctx, a.x, a.y + a.h - 4, a.w, 4, "#05030a", 0.6);
    P.dither(ctx, a.x, a.y, 4, a.h, "#05030a", 0.5);
    P.dither(ctx, a.x + a.w - 4, a.y, 4, a.h, "#05030a", 0.5);

    if (B.flashT > 0) {
      ctx.globalAlpha = Math.min(0.5, B.flashT);
      P.rect(ctx, a.x, a.y, a.w, a.h, B.flashColor);
      ctx.globalAlpha = 1;
    }
    ctx.restore();

    drawHud(ctx, ch);
  }

  function drawHud(ctx, ch) {
    const a = B.area;
    const S = St.S;
    // stage plate
    const label = St.stageLabel();
    P.text(ctx, ch.name, a.x + 6, a.y + 5, "#e8d8c0", { outline: "#0b0810" });
    P.text(ctx, label, a.x + 6, a.y + 15, S.farm ? "#9aa3ad" : "#ffd04a", { outline: "#0b0810", scale: 1 });
    // wave pips
    let px = a.x + 8 + P.textWidth(label) + 4;
    for (let i = 0; i < B.waves; i++) {
      const done = i < B.wave || (i === B.wave && B.phase === "clear");
      const cur = i === B.wave && !done;
      P.rect(ctx, px - 1, a.y + 16, 6, 6, "#0b0810");
      P.rect(ctx, px, a.y + 17, 4, 4, done ? "#ffd04a" : cur ? "#e8d8c0" : "#3b2c45");
      px += 7;
    }
    if (B.boss) P.icon(ctx, "skullBoss", px + 1, a.y + 15);

    // boss bar
    const e = B.enemy;
    if (B.boss && e && !e.dead) {
      const w = 150, x = a.x + a.w - w - 6, y = a.y + 6;
      P.text(ctx, e.def.name, x + w, y, "#ff8a7a", { align: "right", outline: "#0b0810" });
      bar(ctx, x, y + 10, w, 5, e.hp / e.maxHp, e.chip / e.maxHp, "#e8403f", "#ff8a7a");
      P.text(ctx, U.fmt(Math.max(0, e.hp)), x + w / 2, y + 9, "#fff", { align: "center", outline: "#0b0810" });
    }

    // banner
    const bn = B.banner;
    if (bn) {
      const t = bn.t;
      const k = U.easeOutBack(Math.min(1, t / 0.3));
      const out = bn.t > bn.life - 0.3 ? (bn.life - bn.t) / 0.3 : 1;
      const cy = a.y + a.h / 2 - 12;
      const bw = Math.round(a.w * k);
      ctx.globalAlpha = 0.85 * out;
      P.rect(ctx, a.x + (a.w - bw) / 2, cy - 8, bw, bn.sub ? 34 : 24, "#0b0810");
      P.rect(ctx, a.x + (a.w - bw) / 2, cy - 8, bw, 1, bn.color);
      P.rect(ctx, a.x + (a.w - bw) / 2, cy + (bn.sub ? 25 : 15), bw, 1, bn.color);
      ctx.globalAlpha = out;
      if (k > 0.6) {
        P.text(ctx, bn.text, a.x + a.w / 2, cy - 2, bn.color, { align: "center", scale: bn.small ? 1 : 2, outline: "#0b0810" });
        if (bn.sub) P.text(ctx, bn.sub, a.x + a.w / 2, cy + 15, "#e8d8c0", { align: "center" });
      }
      ctx.globalAlpha = 1;
    }
    if (B.bossIntro > 0 && !bn) {
      const t = 2 - B.bossIntro;
      if (Math.floor(t * 6) % 2 === 0 || t > 0.8) {
        const cy = a.y + 40;
        P.text(ctx, "BOSS", a.x + a.w / 2, cy, "#ff4d3a", { align: "center", scale: 3, outline: "#0b0810" });
        P.text(ctx, B.enemy.def.name, a.x + a.w / 2, cy + 24, "#ffd0c0", { align: "center", outline: "#0b0810" });
      }
    }
  }

  return {
    B, update, draw, challenge, startStage,
    restart() { B.stageKey = -1; },
    refreshHero() {
      if (!B.hero || B.hero.dead) return;
      const m = heroMax();
      const ratio = B.hero.hp / B.hero.maxHp;
      B.hero.maxHp = m;
      B.hero.hp = Math.max(1, Math.round(m * ratio));
      B.hero.chip = B.hero.hp;
    },
  };
})();
