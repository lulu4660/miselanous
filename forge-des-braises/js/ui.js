// Immediate-mode UI: hit regions, top bar, equipment/stats panel, modals.
G.ui = (() => {
  const U = G.util, P = G.px, D = G.data, FX = G.fx, A = G.audio;
  const St = G.state;

  let regions = [];
  let pressed = null;
  let pressedAt = 0;
  let modal = null;
  let toastMsg = null;
  const EQ = { x: 0, y: 162, w: 256, h: 144 };

  // ---------------------------------------------------------- regions & input
  function region(id, r, onClick, opts = {}) {
    regions.push({ id, x: r.x, y: r.y, w: r.w, h: r.h, onClick, opts });
  }
  function hit(x, y) {
    for (let i = regions.length - 1; i >= 0; i--) {
      const r = regions[i];
      if (x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h) return r;
    }
    return null;
  }
  function down(x, y) {
    const r = hit(x, y);
    pressed = r ? r.id : null;
    pressedAt = G.time;
  }
  function up(x, y) {
    const r = hit(x, y);
    const was = pressed;
    pressed = null;
    if (r && r.id === was && r.onClick) {
      if (!r.opts.silent) A.play("click");
      r.onClick();
    }
  }
  // Holding the forge button keeps forging.
  function hold() {
    if (!pressed) return;
    const r = regions.find((q) => q.id === pressed);
    if (r && r.opts.repeat && G.time - pressedAt > 0.45) {
      pressedAt = G.time - 0.2;
      r.onClick();
    }
  }
  function isPressed(id) {
    return pressed === id;
  }

  function button(id, r, style, onClick, content, opts) {
    const p = isPressed(id);
    P.button(G.ctx, r.x, r.y, r.w, r.h, style, p);
    if (content) content(r.x, r.y + (p ? 1 : 0), r.w, r.h);
    region(id, r, onClick, opts);
  }
  function textButton(id, r, style, label, onClick, opts = {}) {
    button(id, r, style, onClick, (x, y, w, h) => {
      const tc = P.btnTextColor[style];
      const sh = style === "red" || style === "purple" || style === "grey" ? "#0b0810" : P.btnTextColor[style] === "#2b0f05" ? "#ffd27a" : "#e8f0f4";
      if (opts.icon) {
        const tw = P.textWidth(label) + 11;
        P.icon(G.ctx, opts.icon, x + w / 2 - tw / 2, y + h / 2 - 6);
        P.text(G.ctx, label, x + w / 2 - tw / 2 + 11, y + h / 2 - 5, tc, { shadow: sh });
      } else P.text(G.ctx, label, x + w / 2, y + h / 2 - 5, tc, { align: "center", shadow: sh });
    }, opts);
  }

  // ---------------------------------------------------------- top bar
  let shownGold = 0, shownHam = 0;
  function drawTopBar(ctx) {
    const S = St.S;
    P.rect(ctx, 0, 0, G.W, 16, "#0b0810");
    P.rect(ctx, 0, 15, G.W, 1, "#3b2c45");
    shownGold += (S.gold - shownGold) * Math.min(1, G.dt * 8);
    if (Math.abs(S.gold - shownGold) < 1) shownGold = S.gold;
    shownHam = S.hammers;
    P.icon(ctx, "coin", 4, 3);
    P.text(ctx, U.fmt(shownGold), 14, 5, "#ffd04a");
    P.icon(ctx, "hammer", 66, 3);
    P.text(ctx, U.fmt(shownHam), 77, 5, "#e8d8c0");
    const pw = St.power(St.heroStats());
    const label = U.fmt(pw);
    P.icon(ctx, "power", 196 - P.textWidth(label) - 8, 4);
    P.text(ctx, label, 196, 5, "#ffb02e", { align: "right" });
    button("settings", { x: 238, y: 1, w: 16, h: 14 }, "steel", () => open("settings"), (x, y) => P.icon(ctx, "gear", x + 4, y + 3));
  }

  // ---------------------------------------------------------- equipment panel
  const LEFT = ["weapon", "helm", "armor", "gloves"];
  const RIGHT = ["boots", "belt", "amulet", "ring"];
  function slotRect(id) {
    let i = LEFT.indexOf(id);
    const right = i < 0;
    if (right) i = RIGHT.indexOf(id);
    return { x: right ? EQ.x + EQ.w - 36 : EQ.x + 6, y: EQ.y + 6 + i * 34, w: 30, h: 30 };
  }
  const SLOT_EMPTY = { weapon: "i_weapon0", helm: "i_helm0", armor: "i_armor0", gloves: "i_gloves0", boots: "i_boots0", belt: "i_belt0", amulet: "i_amulet0", ring: "i_ring0" };

  function drawSlotFrame(ctx, x, y, w, h, it, glowT = 0) {
    const rar = it ? D.RARITIES[it.rarity] : null;
    P.rect(ctx, x, y, w, h, "#07050a");
    P.rect(ctx, x + 1, y + 1, w - 2, h - 2, rar ? rar.color : "#2a2030");
    P.rect(ctx, x + 2, y + 2, w - 4, h - 4, rar ? U.mix(rar.dark, "#0b0810", 0.35) : "#140f19");
    P.rect(ctx, x + 2, y + 2, w - 4, Math.floor((h - 4) / 2), rar ? U.mix(rar.dark, "#0b0810", 0.1) : "#18121e");
    P.rect(ctx, x + 2, y + 2, w - 4, 1, rar ? U.mix(rar.color, "#ffffff", 0.3) : "#2a2030");
    if (it && it.rarity >= 3) P.drawGlow(ctx, x + w / 2, y + h / 2, w / 2 + 2, rar.color, 0.15 + 0.08 * Math.sin(G.time * 3 + glowT));
  }
  function drawItemIcon(ctx, it, cx, cy, scale = 1) {
    const img = G.img[St.itemSprite(it)];
    ctx.drawImage(img, Math.round(cx - (img.width * scale) / 2), Math.round(cy - (img.height * scale) / 2), img.width * scale, img.height * scale);
  }

  function drawEquip(ctx) {
    const S = St.S;
    P.panel(ctx, EQ.x, EQ.y, EQ.w, EQ.h, "stone");
    for (const id of LEFT.concat(RIGHT)) {
      const r = slotRect(id);
      const it = S.equip[id];
      const p = isPressed("slot_" + id) ? 1 : 0;
      drawSlotFrame(ctx, r.x, r.y + p, r.w, r.h, it, r.y);
      if (it) {
        drawItemIcon(ctx, it, r.x + r.w / 2, r.y + r.h / 2 + p);
        P.text(ctx, String(it.level), r.x + r.w - 2, r.y + r.h - 8 + p, "#fff", { align: "right", outline: "#0b0810" });
      } else {
        ctx.globalAlpha = 0.35;
        const sil = FX.silhouette(SLOT_EMPTY[id], "#4a3a55");
        ctx.drawImage(sil, Math.round(r.x + r.w / 2 - sil.width / 2), Math.round(r.y + r.h / 2 - sil.height / 2 + p));
        ctx.globalAlpha = 1;
      }
      region("slot_" + id, r, () => open("slot", { slot: id }));
    }

    // centre: power + stats
    const cx = EQ.x + EQ.w / 2;
    const st = St.heroStats();
    const pw = St.power(st);
    P.text(ctx, "PUISSANCE", cx, EQ.y + 7, "#b8a090", { align: "center" });
    const pl = U.fmt(pw);
    const plw = P.textWidth(pl, 2) + 12;
    P.drawGlow(ctx, cx, EQ.y + 24, 26, "#ff8a2a", 0.12);
    P.icon(ctx, "power", cx - plw / 2, EQ.y + 19);
    P.text(ctx, pl, cx - plw / 2 + 12, EQ.y + 17, "#ffb02e", { scale: 2, outline: "#0b0810" });

    const lines = [
      ["sword", "ATQ", U.fmt(st.atk)],
      ["heart", "PV", U.fmt(st.hp)],
      ["bolt", "VIT.", st.aspd.toFixed(2) + "/S"],
      ["crit", "CRIT", st.crit.toFixed(1) + "%"],
      ["skull", "CRIT+", Math.round(st.critdmg) + "%"],
      ["drop", "VOL", st.lifesteal.toFixed(1) + "%"],
      ["regen", "RÉGÉN.", st.regen.toFixed(1) + "%"],
      ["dodge", "ESQ.", st.dodge.toFixed(1) + "%"],
    ];
    const colW = 82, x0 = cx - colW, y0 = EQ.y + 38;
    lines.forEach(([ic, lab, val], i) => {
      const col = i % 2, row = Math.floor(i / 2);
      const x = x0 + col * colW + 2, y = y0 + row * 13;
      P.rect(ctx, x - 1, y - 2, colW - 3, 12, row % 2 ? "#18121e" : "#1f1726");
      const [iw, ih] = P.iconSize(ic);
      P.icon(ctx, ic, x + 1 + Math.floor((9 - iw) / 2), y - 1 + Math.floor((10 - ih) / 2));
      P.text(ctx, lab, x + 11, y + 1, "#9a8aa0");
      P.text(ctx, val, x + colW - 6, y + 1, "#f0e6d8", { align: "right" });
    });
    // training button
    const tr = { x: cx - 50, y: EQ.y + EQ.h - 30, w: 100, h: 22 };
    const cheapest = Math.min(D.trainCost(S.train.atk), D.trainCost(S.train.hp));
    textButton("train", tr, "purple", "ENTRAÎNER", () => open("train"), { icon: "up" });
    if (S.gold >= cheapest && S.forgeLevel >= 3) {
      const bob = Math.floor(G.time * 3) % 2;
      P.rect(ctx, tr.x + tr.w - 5, tr.y - 2 - bob, 5, 5, "#0b0810");
      P.rect(ctx, tr.x + tr.w - 4, tr.y - 1 - bob, 3, 3, "#ffd04a");
    }
  }

  // ---------------------------------------------------------- item card
  function statLine(ctx, x, y, icon, text, color) {
    const [iw, ih] = P.iconSize(icon);
    P.icon(ctx, icon, x + Math.floor((9 - iw) / 2), y - 1 + Math.floor((10 - ih) / 2));
    P.text(ctx, text, x + 12, y + 1, color);
  }
  function mainIcon(it) {
    return St.slotById(it.slot).main === "atk" ? "sword" : "heart";
  }
  function mainLabel(it) {
    return St.slotById(it.slot).main === "atk" ? "ATQ" : "PV";
  }
  function subText(s) {
    const d = D.SUBS[s.k];
    return `+${s.v}${d.unit} ${d.name}`;
  }

  function cardHeight(it, w) {
    return 16 + 56 + P.wrap(St.itemName(it), w - 8).length * 10 + 13 + 12 + it.subs.length * 12;
  }

  // Draws an item card; returns its height.
  function itemCard(ctx, it, x, y, w, compare) {
    const rar = D.RARITIES[it.rarity];
    let cy = y;
    // rarity header
    P.rect(ctx, x, cy, w, 13, rar.dark);
    P.rect(ctx, x, cy, w, 1, rar.color);
    P.text(ctx, rar.name, x + w / 2, cy + 3, rar.color, { align: "center", outline: "#0b0810" });
    cy += 16;
    // icon with rays
    const icx = x + w / 2, icy = cy + 26;
    if (it.rarity >= 2) {
      // rotating sunburst behind the icon
      const n = 8 + it.rarity * 2;
      ctx.fillStyle = rar.color;
      for (let k = 0; k < n; k++) {
        const a = (k / n) * Math.PI * 2 + G.time * 0.5;
        for (let rr = 24; rr < 44 + it.rarity * 2; rr++) {
          ctx.globalAlpha = (0.55 - (rr - 24) / 60) * (0.6 + it.rarity * 0.08);
          if (ctx.globalAlpha <= 0) break;
          for (const da of [-0.035, 0, 0.035]) ctx.fillRect(Math.round(icx + Math.cos(a + da) * rr), Math.round(icy + Math.sin(a + da) * rr), 1, 1);
        }
      }
      ctx.globalAlpha = 1;
      P.drawGlow(ctx, icx, icy, 34, rar.color, 0.4);
    }
    drawSlotFrame(ctx, icx - 26, icy - 26, 52, 52, it);
    drawItemIcon(ctx, it, icx, icy, 1.5);
    if (it.rarity === 6) {
      // divine shimmer sweep
      const sweep = ((G.time * 40) % 90) - 30;
      ctx.globalAlpha = 0.5;
      for (let k = 0; k < 52; k++) P.rect(ctx, icx - 26 + Math.round(sweep) + k * 0 + Math.round(k * 0.3), icy - 26 + k, 2, 1, "#ffffff");
      ctx.globalAlpha = 1;
    }
    cy += 56;
    // name
    for (const line of P.wrap(St.itemName(it), w - 8)) {
      P.text(ctx, line, x + w / 2, cy, rar.color, { align: "center", outline: "#0b0810" });
      cy += 10;
    }
    P.text(ctx, `NIVEAU ${it.level} · ${St.slotById(it.slot).name}`, x + w / 2, cy, "#9a8aa0", { align: "center" });
    cy += 13;
    // main stat (+ comparison)
    const mx = x + 10;
    statLine(ctx, mx, cy, mainIcon(it), `+${U.fmt(it.main)} ${mainLabel(it)}`, "#f0e6d8");
    if (compare) {
      const diff = it.main - compare.main;
      if (diff !== 0) {
        const up = diff > 0;
        P.text(ctx, (up ? "▲ " : "▼ ") + U.fmt(Math.abs(diff)), x + w - 8, cy + 1, up ? "#7ee05a" : "#ff6a5a", { align: "right" });
      }
    }
    cy += 12;
    for (const s of it.subs) {
      statLine(ctx, mx, cy, D.SUBS[s.k].icon, subText(s), "#c9b8ff");
      cy += 12;
    }
    return cy - y;
  }

  // ---------------------------------------------------------- modals
  function open(type, data = {}) {
    modal = { type, data, t: 0, closing: -1 };
    A.play("open");
    A.duck(0.5);
  }
  function close() {
    if (!modal || modal.closing >= 0) return;
    modal.closing = 0;
    A.play("close");
    A.duck(1);
  }
  function modalOpen() {
    return !!modal;
  }
  function openItem(it) {
    open("item", { item: it });
    if (St.S.tutorial === 1) St.S.tutorial = 2;
  }
  function openForgeLevel() {
    open("forge");
  }

  function equip(it) {
    const S = St.S;
    const old = S.equip[it.slot];
    if (old) {
      const g = D.sellGold(old);
      S.gold += g;
      FX.float(128, G.H / 2 + 60, "ANCIEN OBJET VENDU +" + U.fmt(g), "#ffd04a", { vy: -20, life: 1.4 });
    }
    S.equip[it.slot] = it;
    A.play("equip");
    const r = slotRect(it.slot);
    FX.burst(r.x + 15, r.y + 15, 24, [D.RARITIES[it.rarity].color, "#ffffff"], { min: 20, max: 70, g: 0, glow: 3, zone: "ui", lifeMax: 0.6 });
    G.battle.refreshHero();
    St.save();
  }
  function sell(it) {
    const g = D.sellGold(it);
    St.S.gold += g;
    A.play("coin");
    FX.float(128, G.H / 2, "+" + U.fmt(g) + " OR", "#ffd04a", { vy: -25, life: 1 });
  }

  function modalFrame(ctx, w, h) {
    const k = modal.closing >= 0 ? 1 - modal.closing / 0.15 : U.easeOutBack(Math.min(1, modal.t / 0.22));
    const x = Math.round((G.W - w) / 2);
    const y = Math.round((G.H - h) / 2 + (1 - k) * 30);
    return { x, y, w, h, k };
  }

  function drawModal(ctx) {
    if (!modal) return;
    modal.t += G.dt;
    if (modal.closing >= 0) {
      modal.closing += G.dt;
      if (modal.closing > 0.15) {
        const m = modal;
        modal = null;
        if (m.after) m.after();
        return;
      }
    }
    const dim = modal.closing >= 0 ? 1 - modal.closing / 0.15 : Math.min(1, modal.t / 0.15);
    ctx.fillStyle = `rgba(5,3,10,${0.74 * dim})`;
    ctx.fillRect(0, 0, G.W, G.H);
    // blocker
    const dismissable = modal.type !== "item" && modal.type !== "offline";
    region("modalBlock", { x: 0, y: 0, w: G.W, h: G.H }, dismissable ? close : null, { silent: true });
    ctx.globalAlpha = Math.max(0, Math.min(1, dim * 1.2));
    const fn = MODALS[modal.type];
    if (fn) fn(ctx, modal.data);
    ctx.globalAlpha = 1;
  }

  function title(ctx, f, text, color = "#ffd04a") {
    P.text(ctx, text, f.x + f.w / 2, f.y + 7, color, { align: "center", outline: "#0b0810" });
    P.rect(ctx, f.x + 10, f.y + 18, f.w - 20, 1, "#3b2c45");
  }

  const MODALS = {
    item(ctx, d) {
      const it = d.item;
      const S = St.S;
      const cur = S.equip[it.slot];
      const f = modalFrame(ctx, 220, 24 + cardHeight(it, 200) + 2 + (cur ? 34 : 0) + 14 + 38);
      region("modalPanel", f, null, { silent: true });
      P.panel(ctx, f.x, f.y, f.w, f.h, "stone", D.RARITIES[it.rarity].color);
      title(ctx, f, "NOUVEL OBJET FORGÉ !");
      let y = f.y + 24;
      y += itemCard(ctx, it, f.x + 10, y, f.w - 20, cur) + 2;
      if (cur) {
        P.rect(ctx, f.x + 10, y, f.w - 20, 30, "#140f19");
        P.text(ctx, "ÉQUIPÉ", f.x + 14, y + 3, "#9a8aa0");
        drawSlotFrame(ctx, f.x + 14, y + 11, 18, 18, cur);
        const img = G.img[St.itemSprite(cur)];
        ctx.drawImage(img, f.x + 14 + 9 - img.width / 4, y + 11 + 9 - img.height / 4, img.width / 2, img.height / 2);
        P.text(ctx, `NV.${cur.level}  +${U.fmt(cur.main)} ${mainLabel(cur)}`, f.x + 36, y + 13, "#d0c0b0");
        P.text(ctx, cur.subs.length ? cur.subs.map((s) => D.SUBS[s.k].short).join(" ") : D.RARITIES[cur.rarity].name, f.x + 36, y + 22, "#8a7a90");
        y += 34;
      }
      // power delta
      const p0 = St.power(St.heroStats());
      const p1 = St.powerWith(it);
      const dp = p1 - p0;
      const col = dp > 0 ? "#7ee05a" : dp < 0 ? "#ff6a5a" : "#d0c0b0";
      P.icon(ctx, "power", f.x + 12, y);
      P.text(ctx, "PUISSANCE", f.x + 24, y + 2, "#b8a090");
      P.text(ctx, (dp >= 0 ? "▲ +" : "▼ -") + U.fmt(Math.abs(dp)), f.x + f.w - 12, y + 2, col, { align: "right" });
      y += 14;
      const bw = (f.w - 30) / 2;
      const g = D.sellGold(it);
      textButton("sell", { x: f.x + 10, y: f.y + f.h - 32, w: bw, h: 24 }, "red", "VENDRE +" + U.fmt(g), () => {
        sell(it);
        close();
      }, { silent: true });
      textButton("equip", { x: f.x + 20 + bw, y: f.y + f.h - 32, w: bw, h: 24 }, dp >= 0 ? "green" : "steel", "ÉQUIPER", () => {
        equip(it);
        close();
      }, { silent: true });
    },

    slot(ctx, d) {
      const S = St.S;
      const it = S.equip[d.slot];
      const name = St.slotById(d.slot).name;
      if (!it) {
        const f = modalFrame(ctx, 190, 84);
        region("modalPanel", f, null, { silent: true });
        P.panel(ctx, f.x, f.y, f.w, f.h, "stone");
        title(ctx, f, name.toUpperCase());
        const lines = P.wrap("EMPLACEMENT VIDE. FORGE POUR TROUVER UN OBJET !", f.w - 20);
        lines.forEach((l, i) => P.text(ctx, l, f.x + f.w / 2, f.y + 28 + i * 10, "#c0b0a0", { align: "center" }));
        textButton("ok", { x: f.x + f.w / 2 - 40, y: f.y + f.h - 28, w: 80, h: 22 }, "steel", "FERMER", close, { silent: true });
        return;
      }
      const f = modalFrame(ctx, 210, 24 + cardHeight(it, 190) + 34);
      region("modalPanel", f, null, { silent: true });
      P.panel(ctx, f.x, f.y, f.w, f.h, "stone", D.RARITIES[it.rarity].color);
      title(ctx, f, name.toUpperCase() + " ÉQUIPÉ");
      itemCard(ctx, it, f.x + 10, f.y + 24, f.w - 20);
      textButton("ok", { x: f.x + f.w / 2 - 40, y: f.y + f.h - 28, w: 80, h: 22 }, "steel", "FERMER", close, { silent: true });
    },

    forge(ctx) {
      const S = St.S;
      const f = modalFrame(ctx, 226, 214);
      region("modalPanel", f, null, { silent: true });
      P.panel(ctx, f.x, f.y, f.w, f.h, "stone", "#ff9a3c");
      title(ctx, f, "FORGE NIVEAU " + S.forgeLevel);
      const maxed = S.forgeLevel >= D.FORGE_MAX;
      const a = D.forgeOdds(S.forgeLevel), b = D.forgeOdds(S.forgeLevel + 1);
      P.text(ctx, "CHANCES DE RARETÉ", f.x + 12, f.y + 25, "#9a8aa0");
      if (!maxed) P.text(ctx, "NV." + (S.forgeLevel + 1), f.x + f.w - 12, f.y + 25, "#7ee05a", { align: "right" });
      D.RARITIES.forEach((r, i) => {
        const y = f.y + 37 + i * 15;
        P.rect(ctx, f.x + 10, y - 2, f.w - 20, 13, i % 2 ? "#18121e" : "#1f1726");
        P.rect(ctx, f.x + 12, y + 1, 6, 6, "#0b0810");
        P.rect(ctx, f.x + 13, y + 2, 4, 4, r.color);
        P.text(ctx, r.name, f.x + 22, y + 1, a[i] > 0 || b[i] > 0 ? r.color : "#4a3a55");
        const fmtp = (v) => (v <= 0 ? "-" : v < 1 ? v.toFixed(2) + "%" : v.toFixed(1).replace(/\.0$/, "") + "%");
        P.text(ctx, fmtp(a[i]), f.x + 148, y + 1, "#e8d8c0", { align: "right" });
        if (!maxed) {
          const up = b[i] > a[i] + 0.001, dn = b[i] < a[i] - 0.001;
          P.text(ctx, fmtp(b[i]), f.x + f.w - 12, y + 1, up ? "#7ee05a" : dn ? "#ff8a7a" : "#9a8aa0", { align: "right" });
        }
      });
      const by = f.y + f.h - 34;
      if (maxed) {
        P.text(ctx, "NIVEAU MAXIMUM ATTEINT !", f.x + f.w / 2, by + 8, "#ffd04a", { align: "center" });
      } else {
        const cost = D.forgeCost(S.forgeLevel);
        const ok = S.gold >= cost;
        button("upgrade", { x: f.x + 14, y: by, w: f.w - 28, h: 26 }, ok ? "fire" : "grey", () => {
          if (S.gold < cost) {
            A.play("nope");
            return;
          }
          S.gold -= cost;
          S.forgeLevel++;
          A.play("upgrade");
          A.play("levelup");
          FX.shake(3, 0.4);
          const r = G.forge.layoutRects();
          FX.burst(r.anvil.x, r.anvil.y - 40, 60, ["#ffd04a", "#fff6d3", "#ff9a3c"], { min: 30, max: 140, g: 60, glow: 3, zone: "forge", lifeMax: 1.2 });
          toast("FORGE NIVEAU " + S.forgeLevel + " !", "#ffd04a");
          St.save();
        }, (x, y, w, h) => {
          const tc = ok ? "#2b0f05" : "#b8b0c0";
          const label = "AMÉLIORER";
          const cl = U.fmt(cost);
          const tw = P.textWidth(label) + 10 + P.textWidth(cl) + 10;
          let px = x + w / 2 - tw / 2;
          P.text(ctx, label, px, y + 8, tc, { shadow: ok ? "#ffd27a" : "#2a252f" });
          px += P.textWidth(label) + 10;
          P.icon(ctx, "coin", px, y + 6);
          P.text(ctx, cl, px + 10, y + 8, ok ? "#2b0f05" : "#ff8a7a", { shadow: ok ? "#ffd27a" : "#2a252f" });
        }, { silent: true });
      }
    },

    train(ctx) {
      const S = St.S;
      const f = modalFrame(ctx, 226, 150);
      region("modalPanel", f, null, { silent: true });
      P.panel(ctx, f.x, f.y, f.w, f.h, "stone", "#b866ff");
      title(ctx, f, "ENTRAÎNEMENT", "#d8a8ff");
      ["atk", "hp"].forEach((k, i) => {
        const T = D.TRAIN[k];
        const lvl = S.train[k];
        const y = f.y + 26 + i * 50;
        P.rect(ctx, f.x + 10, y, f.w - 20, 44, "#18121e");
        P.icon(ctx, T.icon, f.x + 16, y + 6, 2);
        P.text(ctx, `${T.name} NV.${lvl}`, f.x + 38, y + 6, "#f0e6d8");
        P.text(ctx, `+${lvl * T.per}% ${T.stat}  ▶ +${(lvl + 1) * T.per}%`, f.x + 38, y + 17, "#9a8aa0");
        const cost = D.trainCost(lvl);
        const ok = S.gold >= cost;
        button("train_" + k, { x: f.x + 38, y: y + 26, w: f.w - 58, h: 16 }, ok ? "purple" : "grey", () => {
          if (S.gold < cost) {
            A.play("nope");
            return;
          }
          S.gold -= cost;
          S.train[k]++;
          A.play("levelup", { vol: 0.7 });
          G.battle.refreshHero();
        }, (x, yy, w) => {
          const cl = U.fmt(cost);
          const tw = P.textWidth(cl) + 10;
          P.icon(ctx, "coin", x + w / 2 - tw / 2, yy + 3);
          P.text(ctx, cl, x + w / 2 - tw / 2 + 10, yy + 4, ok ? "#fff1ff" : "#ff8a7a");
        }, { silent: true, repeat: true });
      });
      textButton("ok", { x: f.x + f.w / 2 - 40, y: f.y + f.h - 26, w: 80, h: 20 }, "steel", "FERMER", close, { silent: true });
    },

    settings(ctx, d) {
      const S = St.S;
      const f = modalFrame(ctx, 200, 196);
      region("modalPanel", f, null, { silent: true });
      P.panel(ctx, f.x, f.y, f.w, f.h, "stone");
      title(ctx, f, "RÉGLAGES");
      const toggle = (id, y, icon, label, on, fn) => {
        P.icon(ctx, icon, f.x + 16, y + 4);
        P.text(ctx, label, f.x + 30, y + 6, "#e8d8c0");
        textButton(id, { x: f.x + f.w - 66, y, w: 52, h: 20 }, on ? "green" : "grey", on ? "OUI" : "NON", fn, { silent: true });
      };
      toggle("sfx", f.y + 26, "sound", "EFFETS", S.sfx, () => {
        S.sfx = !S.sfx;
        A.setSfx(S.sfx);
        A.play(S.sfx ? "on" : "off");
      });
      toggle("music", f.y + 50, "music", "MUSIQUE", S.music, () => {
        S.music = !S.music;
        A.setMusic(S.music);
        A.play(S.music ? "on" : "off");
      });
      P.text(ctx, `OBJETS FORGÉS : ${U.fmt(S.forged)}`, f.x + 16, f.y + 80, "#9a8aa0");
      P.text(ctx, `MEILLEURE ÉTAPE : ${St.stageLabel(S.best)}`, f.x + 16, f.y + 91, "#9a8aa0");
      P.text(ctx, "IMAGES : SPRITECOOK", f.x + 16, f.y + 106, "#6a5a70");
      P.text(ctx, "SONS UI : SOUNDWEAVER", f.x + 16, f.y + 116, "#6a5a70");
      if (d.confirm) {
        textButton("reset2", { x: f.x + 14, y: f.y + f.h - 56, w: f.w - 28, h: 22 }, "red", "SÛR ? TOUT EFFACER", () => {
          St.reset();
          G.battle.restart();
          A.setSfx(true);
          close();
        }, { silent: true });
      } else {
        textButton("reset", { x: f.x + 14, y: f.y + f.h - 56, w: f.w - 28, h: 22 }, "grey", "RÉINITIALISER", () => (d.confirm = true));
      }
      textButton("ok", { x: f.x + f.w / 2 - 40, y: f.y + f.h - 28, w: 80, h: 20 }, "steel", "FERMER", close, { silent: true });
    },

    offline(ctx, d) {
      const f = modalFrame(ctx, 200, 128);
      region("modalPanel", f, null, { silent: true });
      P.panel(ctx, f.x, f.y, f.w, f.h, "stone", "#ffd04a");
      title(ctx, f, "BON RETOUR !");
      const h = Math.floor(d.secs / 3600), m = Math.floor((d.secs % 3600) / 60);
      P.text(ctx, `ABSENT ${h ? h + "H " : ""}${m}MIN`, f.x + f.w / 2, f.y + 26, "#9a8aa0", { align: "center" });
      P.text(ctx, "TON HÉROS A COMBATTU :", f.x + f.w / 2, f.y + 38, "#c0b0a0", { align: "center" });
      P.icon(ctx, "coin", f.x + 50, f.y + 52, 2);
      P.text(ctx, "+" + U.fmt(d.gold), f.x + 70, f.y + 55, "#ffd04a", { scale: 1 });
      P.icon(ctx, "hammer", f.x + 50, f.y + 70, 2);
      P.text(ctx, "+" + U.fmt(d.hammers), f.x + 70, f.y + 74, "#e8d8c0");
      textButton("collect", { x: f.x + 30, y: f.y + f.h - 30, w: f.w - 60, h: 22 }, "fire", "RÉCUPÉRER", () => {
        St.S.gold += d.gold;
        St.S.hammers += d.hammers;
        A.play("coins");
        close();
      }, { silent: true });
    },
  };

  // ---------------------------------------------------------- toast
  function toast(text, color = "#ffd04a") {
    toastMsg = { text, color, t: 0 };
  }
  function drawToast(ctx) {
    if (!toastMsg) return;
    toastMsg.t += G.dt;
    if (toastMsg.t > 2) {
      toastMsg = null;
      return;
    }
    const y = G.forge.F.area.y + 8 - Math.min(4, toastMsg.t * 20);
    if (toastMsg.t > 1.6 && Math.floor(toastMsg.t * 20) % 2) return;
    P.text(ctx, toastMsg.text, G.W / 2, y, toastMsg.color, { align: "center", outline: "#0b0810" });
  }

  // ---------------------------------------------------------- frame
  function begin() {
    regions = [];
  }
  function drawChallenge(ctx) {
    const S = St.S;
    if (!S.farm) return;
    const a = G.battle.B.area;
    const r = { x: a.x + a.w - 70, y: a.y + a.h - 24, w: 66, h: 20 };
    textButton("challenge", r, "red", "DÉFIER " + St.stageLabel(S.stage), () => G.battle.challenge(), { icon: null });
    if (Math.floor(G.time * 2) % 2) P.icon(ctx, "skullBoss", r.x - 11, r.y + 5);
  }

  return {
    EQ, region, down, up, hold, button, textButton, begin, drawTopBar, drawEquip, drawModal, drawToast, drawChallenge,
    open, close, modalOpen, openItem, openForgeLevel, toast, slotRect,
  };
})();
