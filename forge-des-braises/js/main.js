// Boot, asset loading, layout, input and the main loop.
(() => {
  const U = G.util, P = G.px, St = G.state, A = G.audio;
  const SPRITES = [
    "hero", "anvil", "bg1", "bg2", "bg3", "bg4",
    "m_slime", "m_mushroom", "m_wolf", "m_goblin", "m_kobold", "m_bat", "m_golem", "m_skelminer",
    "m_skeleton", "m_ghost", "m_witch", "m_zombie", "m_imp", "m_magma", "m_salamander", "m_obsidian",
    "b_treant", "b_golemking", "b_lich", "b_dragon",
  ];
  for (const s of ["weapon"]) for (let i = 0; i < 8; i++) SPRITES.push(`i_${s}${i}`);
  for (const s of ["helm", "armor", "gloves", "boots", "amulet", "ring", "belt"]) for (let i = 0; i < 4; i++) SPRITES.push(`i_${s}${i}`);

  const cv = document.getElementById("game");
  const ctx = cv.getContext("2d", { alpha: false });
  G.ctx = ctx;
  G.W = 256;
  G.H = 455;
  G.time = 0;
  G.dt = 0.016;
  G.img = {};

  function layout() {
    const vw = window.innerWidth, vh = window.innerHeight;
    const aspect = vh / vw;
    G.H = Math.round(U.clamp(G.W * aspect, 420, 620));
    cv.width = G.W;
    cv.height = G.H;
    ctx.imageSmoothingEnabled = false;
    // fit inside the viewport
    const scale = Math.min(vw / G.W, vh / G.H);
    cv.style.width = Math.floor(G.W * scale) + "px";
    cv.style.height = Math.floor(G.H * scale) + "px";
    G.scale = scale;
    // vertical layout: top bar 16 | battle 146+ | equipment 144 | forge rest
    const extra = Math.max(0, G.H - 455);
    const bh = 146 + Math.floor(extra * 0.45);
    G.battle.B.area = { x: 0, y: 16, w: G.W, h: bh };
    G.ui.EQ.y = 16 + bh;
    G.forge.F.area = { x: 0, y: 16 + bh + 144, w: G.W, h: G.H - (16 + bh + 144) };
  }

  function toGame(e) {
    const r = cv.getBoundingClientRect();
    return [((e.clientX - r.left) / r.width) * G.W, ((e.clientY - r.top) / r.height) * G.H];
  }
  cv.addEventListener("pointerdown", (e) => {
    e.preventDefault();
    A.unlock();
    const [x, y] = toGame(e);
    G.ui.down(x, y);
  });
  window.addEventListener("pointerup", (e) => {
    const [x, y] = toGame(e);
    G.ui.up(x, y);
  });
  cv.addEventListener("contextmenu", (e) => e.preventDefault());
  window.addEventListener("resize", layout);
  window.addEventListener("keydown", (e) => {
    if (e.code === "Space") {
      A.unlock();
      G.forge.strike();
    }
  });

  function loadImages() {
    return Promise.all(
      SPRITES.map(
        (n) =>
          new Promise((res, rej) => {
            const im = new Image();
            im.onload = () => {
              G.img[n] = im;
              res();
            };
            im.onerror = () => rej(new Error("image " + n));
            im.src = `assets/sprites/${n}.png`;
          })
      )
    );
  }

  let lastSave = 0;
  function frame(ts) {
    const t = ts / 1000;
    G.dt = Math.min(0.05, Math.max(0.001, t - (G._last || t)));
    G._last = t;
    G.time += G.dt;

    G.ui.hold();
    G.battle.update(G.dt);
    G.forge.update(G.dt);
    G.fx.update(G.dt);
    // passive hammer income: 1 every 20 s
    const S = St.S;
    S.hammerTimer += G.dt;
    if (S.hammerTimer >= 20) {
      S.hammerTimer -= 20;
      S.hammers += 1;
    }
    if (G.time - lastSave > 5) {
      lastSave = G.time;
      St.save();
    }

    G.ui.begin();
    ctx.fillStyle = "#07050a";
    ctx.fillRect(0, 0, G.W, G.H);
    G.battle.draw(ctx);
    G.ui.drawChallenge(ctx);
    G.forge.draw(ctx);
    G.ui.drawEquip(ctx);
    G.ui.drawTopBar(ctx);
    G.fx.drawParts(ctx, "front", "ui");
    G.fx.drawFlyers(ctx);
    G.ui.drawToast(ctx);
    G.ui.drawModal(ctx);
    requestAnimationFrame(frame);
  }

  function drawLoading(p) {
    ctx.fillStyle = "#07050a";
    ctx.fillRect(0, 0, G.W, G.H);
    P.text(ctx, "FORGE DES BRAISES", G.W / 2, G.H / 2 - 20, "#ffb02e", { align: "center", scale: 2, outline: "#0b0810" });
    P.rect(ctx, G.W / 2 - 60, G.H / 2 + 4, 120, 6, "#2a1f2e");
    P.rect(ctx, G.W / 2 - 60, G.H / 2 + 4, Math.round(120 * p), 6, "#ff9a3c");
  }

  async function boot() {
    layout();
    drawLoading(0.2);
    St.load();
    A.setSfx(St.S.sfx);
    A.setMusic(St.S.music);
    await loadImages();
    drawLoading(1);
    layout();
    const off = St.offline();
    if (off && (off.gold > 0 || off.hammers > 0)) G.ui.open("offline", off);
    window.addEventListener("pagehide", () => St.save());
    document.addEventListener("visibilitychange", () => document.hidden && St.save());
    requestAnimationFrame(frame);
  }
  boot().catch((e) => {
    drawLoading(0);
    P.text(ctx, "ERREUR DE CHARGEMENT", G.W / 2, G.H / 2 + 20, "#ff6a5a", { align: "center" });
    console.error(e);
  });
})();
