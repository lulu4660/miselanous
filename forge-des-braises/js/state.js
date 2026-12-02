// Persistent game state: save/load, item generation, hero stats, forge, economy.
G.state = (() => {
  const D = G.data;
  const U = G.util;
  const KEY = "forge-des-braises-v1";

  const fresh = () => ({
    v: 1,
    gold: 0,
    hammers: 20,
    forgeLevel: 1,
    stage: 0, // highest stage being attempted (global index)
    farm: false, // true after a defeat: farming stage-1 until challenged again
    equip: {}, // slotId -> item
    forged: 0,
    best: 0,
    hammerTimer: 0,
    lastSave: Date.now(),
    sfx: true,
    music: true,
    auto: false,
    train: { atk: 0, hp: 0 },
    tutorial: 0,
    nextId: 1,
  });

  let S = fresh();

  function load() {
    try {
      const raw = localStorage.getItem(KEY);
      if (raw) S = Object.assign(fresh(), JSON.parse(raw));
    } catch (e) {
      S = fresh();
    }
    return S;
  }
  function save() {
    S.lastSave = Date.now();
    try {
      localStorage.setItem(KEY, JSON.stringify(S));
    } catch (e) {}
  }
  function reset() {
    try { localStorage.removeItem(KEY); } catch (e) {}
    S = fresh();
    return S;
  }

  // ------------------------------------------------------------- items
  function slotById(id) {
    return D.SLOTS.find((s) => s.id === id);
  }
  function rollRarity() {
    return U.weighted(D.forgeOdds(S.forgeLevel));
  }
  function itemIcon(slot, rarity) {
    // Material tier follows rarity (leather -> iron -> gold -> ember), with a little variety.
    const n = slot.icons;
    const t = Math.min(n - 1, Math.floor((rarity / 6) * (n - 0.01) + Math.random() * (n / 4)));
    return t;
  }
  function makeItem(slotId, rarity, level) {
    const slot = slotById(slotId);
    const icon = itemIcon(slot, rarity);
    const roll = U.rand(0.9, 1.1);
    const item = {
      id: S.nextId++,
      slot: slot.id,
      rarity,
      level,
      icon,
      main: Math.max(1, Math.round(D.itemMain(slot, level, rarity, roll))),
      subs: [],
    };
    const keys = D.SUB_KEYS.slice();
    for (let i = 0; i < D.RARITIES[rarity].subs; i++) {
      const k = keys.splice(Math.floor(Math.random() * keys.length), 1)[0];
      item.subs.push({ k, v: Math.round(D.subValue(k, rarity) * U.rand(0.8, 1.2) * 10) / 10 });
    }
    return item;
  }
  function itemName(item) {
    return slotById(item.slot).names[item.icon];
  }
  function itemSprite(item) {
    return D.SLOT_ICON_PREFIX[item.slot] + item.icon;
  }
  function forgeItem() {
    const slot = U.pick(D.SLOTS);
    const rarity = rollRarity();
    const base = playStage() + 1;
    const level = Math.max(1, base + U.randi(-2, 0));
    S.forged++;
    return makeItem(slot.id, rarity, level);
  }

  // ------------------------------------------------------------- stats
  function heroStats(equip = S.equip) {
    const s = Object.assign({}, D.HERO_BASE);
    for (const slot of D.SLOTS) {
      const it = equip[slot.id];
      if (!it) continue;
      s[slot.main] += it.main;
      for (const sub of it.subs) s[sub.k] += sub.v;
    }
    s.atk *= 1 + (S.train.atk * D.TRAIN.atk.per) / 100;
    s.hp *= 1 + (S.train.hp * D.TRAIN.hp.per) / 100;
    for (const k of D.SUB_KEYS) s[k] = Math.min(s[k], D.SUBS[k].cap + (k === "critdmg" ? 150 : 0));
    s.aspd = D.HERO_BASE.aspd * (1 + (s.aspd - D.HERO_BASE.aspd) / 100);
    return s;
  }
  function power(st) {
    const critF = 1 + (st.crit / 100) * (st.critdmg / 100 - 1);
    const dps = st.atk * st.aspd * critF;
    const ehp = (st.hp / (1 - st.dodge / 100)) * (1 + st.lifesteal / 40 + st.regen / 6);
    return Math.round(Math.sqrt(dps * ehp) * 3);
  }
  function powerWith(item) {
    const e = Object.assign({}, S.equip, { [item.slot]: item });
    return power(heroStats(e));
  }

  // ------------------------------------------------------------- progression
  function playStage() {
    return S.farm ? Math.max(0, S.stage - 1) : S.stage;
  }
  function stageLabel(st = playStage()) {
    return `${Math.floor(st / D.STAGES_PER_CHAPTER) + 1}-${(st % D.STAGES_PER_CHAPTER) + 1}`;
  }
  function chapterOf(st = playStage()) {
    return D.CHAPTERS[Math.floor(st / D.STAGES_PER_CHAPTER) % D.CHAPTERS.length];
  }
  function isBossStage(st = playStage()) {
    return st % D.STAGES_PER_CHAPTER === D.STAGES_PER_CHAPTER - 1;
  }

  // Offline earnings since last save (capped at 8h, half efficiency).
  function offline() {
    const secs = Math.min(8 * 3600, Math.max(0, (Date.now() - (S.lastSave || Date.now())) / 1000));
    if (secs < 60) return null;
    const st = playStage();
    const kills = secs / 12;
    const gold = Math.round(kills * D.killGold(st, false) * 0.5);
    const hammers = Math.min(400, Math.floor(secs / 20 + kills * 0.4));
    return { secs, gold, hammers };
  }

  return {
    get S() { return S; },
    load, save, reset, slotById, makeItem, itemName, itemSprite, forgeItem, heroStats, power, powerWith,
    playStage, stageLabel, chapterOf, isBossStage, offline,
  };
})();
