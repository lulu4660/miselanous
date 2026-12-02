// Game content and balance formulas.
G.data = (() => {
  const RARITIES = [
    { name: "Commun", color: "#a9b0b8", dark: "#4a4f57", mult: 1.0, subs: 0 },
    { name: "Peu commun", color: "#6fd04f", dark: "#245a1e", mult: 1.45, subs: 0 },
    { name: "Rare", color: "#4aa3ff", dark: "#173f7a", mult: 2.1, subs: 1 },
    { name: "Épique", color: "#b866ff", dark: "#45197a", mult: 3.0, subs: 1 },
    { name: "Légendaire", color: "#ffb02e", dark: "#7a4308", mult: 4.3, subs: 2 },
    { name: "Mythique", color: "#ff4d5e", dark: "#7a1020", mult: 6.2, subs: 3 },
    { name: "Divin", color: "#5ff5e0", dark: "#0f6a66", mult: 9.0, subs: 4 },
  ];

  // Eight equipment slots. main: stat given; base: value at item level 1, rarity Commun.
  const SLOTS = [
    { id: "weapon", name: "Arme", main: "atk", base: 5, icons: 8,
      names: ["Épée rouillée", "Hache de fer", "Masse d'acier", "Lance d'argent", "Épée d'or", "Marteau d'or", "Lame runique", "Grande épée de braise"] },
    { id: "helm", name: "Casque", main: "hp", base: 18, icons: 4,
      names: ["Calotte de cuir", "Heaume de fer", "Heaume cornu", "Heaume de braise"] },
    { id: "armor", name: "Plastron", main: "hp", base: 28, icons: 4,
      names: ["Gilet de cuir", "Cotte de mailles", "Cuirasse d'or", "Armure d'obsidienne"] },
    { id: "gloves", name: "Gants", main: "atk", base: 2.5, icons: 4,
      names: ["Gants de cuir", "Gantelets de fer", "Gantelets d'or", "Poignes de braise"] },
    { id: "boots", name: "Bottes", main: "hp", base: 14, icons: 4,
      names: ["Bottes de cuir", "Grèves de fer", "Bottes ailées", "Bottes de braise"] },
    { id: "belt", name: "Ceinture", main: "hp", base: 16, icons: 4,
      names: ["Ceinture de corde", "Ceinture de cuir", "Ceinture d'or", "Ceinture d'obsidienne"] },
    { id: "amulet", name: "Amulette", main: "atk", base: 2.5, icons: 4,
      names: ["Croc d'os", "Pendentif d'argent", "Amulette de rubis", "Coeur de braise"] },
    { id: "ring", name: "Anneau", main: "atk", base: 2.5, icons: 4,
      names: ["Anneau de cuivre", "Bague de saphir", "Bague d'émeraude", "Anneau de braise"] },
  ];
  const SLOT_ICON_PREFIX = { weapon: "i_weapon", helm: "i_helm", armor: "i_armor", gloves: "i_gloves", boots: "i_boots", belt: "i_belt", amulet: "i_amulet", ring: "i_ring" };

  // Secondary stats rolled on Rare+ items. v: base roll; cap: hard cap on the hero.
  const SUBS = {
    crit: { name: "Critique", short: "CRIT", icon: "crit", v: 2.2, unit: "%", cap: 75 },
    critdmg: { name: "Dégâts crit.", short: "DGT CRIT", icon: "skull", v: 12, unit: "%", cap: 1000 },
    aspd: { name: "Vitesse", short: "VITESSE", icon: "bolt", v: 4, unit: "%", cap: 200 },
    lifesteal: { name: "Vol de vie", short: "VOL VIE", icon: "drop", v: 1.6, unit: "%", cap: 40 },
    regen: { name: "Régénération", short: "REGEN", icon: "regen", v: 0.5, unit: "%/S", cap: 10 },
    dodge: { name: "Esquive", short: "ESQUIVE", icon: "dodge", v: 1.8, unit: "%", cap: 50 },
  };
  const SUB_KEYS = Object.keys(SUBS);

  const CHAPTERS = [
    {
      name: "Bois de Cendre", bg: "bg1", ground: 0.82, tint: "#ff7a2a", ambient: "embers",
      mobs: [
        { id: "m_slime", name: "Limon de lave", hp: 0.8, atk: 0.9, spd: 1.3 },
        { id: "m_mushroom", name: "Champignard", hp: 1.0, atk: 0.9, spd: 1.2 },
        { id: "m_wolf", name: "Loup de cendre", hp: 0.9, atk: 1.2, spd: 0.9 },
        { id: "m_goblin", name: "Gobelin pillard", hp: 1.15, atk: 1.1, spd: 1.1 },
      ],
      boss: { id: "b_treant", name: "Sylvebraise", hp: 1, atk: 1, spd: 1.6 },
    },
    {
      name: "Mines Englouties", bg: "bg2", ground: 0.78, tint: "#4aa3ff", ambient: "crystals",
      mobs: [
        { id: "m_kobold", name: "Kobold mineur", hp: 0.9, atk: 1.0, spd: 1.1 },
        { id: "m_bat", name: "Chauve-cristal", hp: 0.7, atk: 1.1, spd: 0.8, fly: true },
        { id: "m_golem", name: "Golem de roche", hp: 1.4, atk: 0.9, spd: 1.5 },
        { id: "m_skelminer", name: "Squelette mineur", hp: 1.0, atk: 1.15, spd: 1.1 },
      ],
      boss: { id: "b_golemking", name: "Roi Golem de cristal", hp: 1.1, atk: 0.95, spd: 1.8 },
    },
    {
      name: "Marais des Âmes", bg: "bg3", ground: 0.84, tint: "#5ff0d0", ambient: "wisps",
      mobs: [
        { id: "m_skeleton", name: "Squelette guerrier", hp: 1.1, atk: 1.0, spd: 1.1 },
        { id: "m_ghost", name: "Spectre", hp: 0.8, atk: 1.2, spd: 1.0, fly: true },
        { id: "m_witch", name: "Sorcière des tourbes", hp: 0.9, atk: 1.3, spd: 1.2 },
        { id: "m_zombie", name: "Noyé des marais", hp: 1.35, atk: 0.9, spd: 1.4 },
      ],
      boss: { id: "b_lich", name: "Liche souveraine", hp: 0.95, atk: 1.15, spd: 1.5, fly: true },
    },
    {
      name: "Coeur du Volcan", bg: "bg4", ground: 0.85, tint: "#ff4d2a", ambient: "cinders",
      mobs: [
        { id: "m_imp", name: "Diablotin", hp: 0.75, atk: 1.2, spd: 0.8, fly: true },
        { id: "m_magma", name: "Élémentaire de magma", hp: 1.3, atk: 1.0, spd: 1.4 },
        { id: "m_salamander", name: "Salamandre", hp: 0.9, atk: 1.15, spd: 1.0 },
        { id: "m_obsidian", name: "Chevalier d'obsidienne", hp: 1.25, atk: 1.2, spd: 1.2 },
      ],
      boss: { id: "b_dragon", name: "Ignaros le dragon", hp: 1.2, atk: 1.2, spd: 1.7 },
    },
  ];

  const STAGES_PER_CHAPTER = 10;
  const WAVES = 3;

  // ---------------------------------------------------------------- balance
  const ITEM_GROWTH = 1.15;
  const ENEMY_GROWTH = 1.18;
  const HERO_BASE = { atk: 8, hp: 80, aspd: 1.0, crit: 5, critdmg: 150, lifesteal: 0, regen: 0, dodge: 0 };

  function itemMain(slot, level, rarity, roll = 1) {
    return slot.base * Math.pow(ITEM_GROWTH, level - 1) * RARITIES[rarity].mult * roll;
  }
  function subValue(key, rarity) {
    return SUBS[key].v * (1 + 0.32 * (rarity - 2));
  }
  function enemyStats(stage, mob, boss) {
    const f = Math.pow(ENEMY_GROWTH, stage);
    return {
      hp: Math.round(30 * f * mob.hp * (boss ? 9 : 1)),
      atk: Math.round(4.2 * f * mob.atk * (boss ? 2.4 : 1) * 10) / 10,
      spd: mob.spd,
    };
  }
  function killGold(stage, boss) {
    return Math.round(5 * Math.pow(1.11, stage) * (boss ? 14 : 1));
  }
  function sellGold(item) {
    return Math.max(1, Math.round(3 * Math.pow(1.1, item.level - 1) * RARITIES[item.rarity].mult));
  }

  // Forge rarity odds, interpolated between anchor levels. Sum of each row = 100.
  const ODDS = [
    [1, [80, 17, 3, 0, 0, 0, 0]],
    [5, [55, 30, 12, 2.7, 0.3, 0, 0]],
    [10, [30, 33, 22, 11, 3.5, 0.5, 0]],
    [15, [12, 25, 28, 20, 11, 3.5, 0.5]],
    [20, [3, 12, 25, 28, 20, 9.5, 2.5]],
    [25, [0, 4, 15, 28, 28, 18, 7]],
  ];
  const FORGE_MAX = 25;
  function forgeOdds(level) {
    level = Math.max(1, Math.min(FORGE_MAX, level));
    for (let i = 0; i < ODDS.length - 1; i++) {
      const [l0, a] = ODDS[i], [l1, b] = ODDS[i + 1];
      if (level >= l0 && level <= l1) {
        const t = (level - l0) / (l1 - l0);
        return a.map((v, k) => v + (b[k] - v) * t);
      }
    }
    return ODDS[ODDS.length - 1][1];
  }
  function forgeCost(level) {
    return Math.round(70 * Math.pow(2.0, level - 1));
  }

  // Training: permanent +% ATQ / PV bought with gold (an endless gold sink).
  const TRAIN = {
    atk: { name: "Force", stat: "ATQ", icon: "sword", per: 8 },
    hp: { name: "Vigueur", stat: "PV", icon: "heart", per: 8 },
  };
  function trainCost(lvl) {
    return Math.round(120 * Math.pow(1.28, lvl));
  }

  return {
    TRAIN, trainCost,
    RARITIES, SLOTS, SLOT_ICON_PREFIX, SUBS, SUB_KEYS, CHAPTERS, STAGES_PER_CHAPTER, WAVES, HERO_BASE,
    FORGE_MAX, itemMain, subValue, enemyStats, killGold, sellGold, forgeOdds, forgeCost,
  };
})();
