// Web Audio playback of pre-rendered sound files (game SFX + SoundWeaver UI sounds + music loop).
G.audio = (() => {
  const SFX = {
    anvil: "assets/audio/anvil.wav", anvil2: "assets/audio/anvil2.wav", slash: "assets/audio/slash.wav",
    hit: "assets/audio/hit.wav", crit: "assets/audio/crit.wav", death: "assets/audio/death.wav",
    roar: "assets/audio/roar.wav", reveal0: "assets/audio/reveal0.wav", reveal1: "assets/audio/reveal1.wav",
    reveal2: "assets/audio/reveal2.wav", reveal3: "assets/audio/reveal3.wav", equip: "assets/audio/equip.wav",
    whoosh: "assets/audio/whoosh.wav", upgrade: "assets/audio/upgrade.wav",
    // SoundWeaver UI library (recommended volumes from its manifest)
    click: "assets/audio/ui/click-soft-tap.wav", open: "assets/audio/ui/modal-open-rise.wav",
    close: "assets/audio/ui/modal-close-fall.wav", coin: "assets/audio/ui/coin-collect.wav",
    coins: "assets/audio/ui/coin-double.wav", levelup: "assets/audio/ui/level-up.wav",
    achievement: "assets/audio/ui/achievement.wav", victory: "assets/audio/ui/success-warm-chime.wav",
    defeat: "assets/audio/ui/error-soft-thud.wav", nope: "assets/audio/ui/disabled-blip.wav",
    tab: "assets/audio/ui/tab-switch.wav", on: "assets/audio/ui/toggle-switch-on.wav",
    off: "assets/audio/ui/toggle-switch-off.wav",
  };
  const VOL = {
    click: 0.35, open: 0.34, close: 0.32, coin: 0.32, coins: 0.42, levelup: 0.5, achievement: 0.5,
    victory: 0.48, defeat: 0.4, nope: 0.32, tab: 0.32, on: 0.4, off: 0.38,
    anvil: 0.55, anvil2: 0.5, slash: 0.32, hit: 0.42, crit: 0.55, death: 0.38, roar: 0.6,
    reveal0: 0.3, reveal1: 0.38, reveal2: 0.48, reveal3: 0.6, equip: 0.5, whoosh: 0.35, upgrade: 0.6,
  };
  const MUSIC_LEN = 40; // seconds, exact musical loop length

  let ac = null, master = null, sfxGain = null, musicGain = null;
  const buffers = {};
  let musicBuf = null, musicSrc = null;
  const last = {};
  let sfxOn = true, musicOn = true;

  function init() {
    if (ac) return;
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    ac = new AC();
    master = ac.createGain();
    master.gain.value = 0.9;
    master.connect(ac.destination);
    sfxGain = ac.createGain();
    sfxGain.connect(master);
    musicGain = ac.createGain();
    musicGain.gain.value = 0;
    musicGain.connect(master);
    for (const [k, url] of Object.entries(SFX)) load(url).then((b) => (buffers[k] = b)).catch(() => {});
    load("assets/audio/music.mp3").then((b) => {
      musicBuf = b;
      if (musicOn) startMusic();
    }).catch(() => {});
  }
  async function load(url) {
    const r = await fetch(url);
    const ab = await r.arrayBuffer();
    return await new Promise((res, rej) => ac.decodeAudioData(ab, res, rej));
  }
  // Must be called from a user gesture (autoplay policy).
  function unlock() {
    init();
    if (ac && ac.state === "suspended") ac.resume();
  }

  function play(name, opts = {}) {
    if (!ac || !sfxOn) return;
    const b = buffers[name];
    if (!b) return;
    const now = ac.currentTime;
    // throttle identical sounds so rapid events stay clean
    if (last[name] && now - last[name] < (opts.gap ?? 0.04)) return;
    last[name] = now;
    const src = ac.createBufferSource();
    src.buffer = b;
    src.playbackRate.value = opts.rate || 1;
    const g = ac.createGain();
    g.gain.value = (VOL[name] ?? 0.4) * (opts.vol ?? 1);
    src.connect(g).connect(sfxGain);
    src.start();
  }

  function startMusic() {
    if (!ac || !musicBuf || musicSrc) return;
    musicSrc = ac.createBufferSource();
    musicSrc.buffer = musicBuf;
    musicSrc.loop = true;
    musicSrc.loopStart = 0;
    musicSrc.loopEnd = Math.min(MUSIC_LEN, musicBuf.duration);
    musicSrc.connect(musicGain);
    musicSrc.start();
    musicGain.gain.cancelScheduledValues(ac.currentTime);
    musicGain.gain.setTargetAtTime(0.42, ac.currentTime, 0.8);
  }
  function stopMusic() {
    if (!musicSrc) return;
    const s = musicSrc;
    musicSrc = null;
    musicGain.gain.setTargetAtTime(0, ac.currentTime, 0.2);
    setTimeout(() => { try { s.stop(); } catch (e) {} }, 800);
  }
  function setSfx(on) { sfxOn = on; }
  function setMusic(on) {
    musicOn = on;
    if (on) startMusic(); else stopMusic();
  }
  function duck(v) {
    if (musicGain && musicSrc) musicGain.gain.setTargetAtTime(v * 0.42, ac.currentTime, 0.15);
  }

  document.addEventListener("visibilitychange", () => {
    if (!ac) return;
    if (document.hidden) ac.suspend(); else ac.resume();
  });

  return { unlock, play, setSfx, setMusic, duck };
})();
