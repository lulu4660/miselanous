// The page around the Rust game: loads the engine (WebGPU build when the browser has an adapter,
// WebGL2 otherwise), then runs the interface — touch/keyboard controls, garage, menu, credits,
// minimap, speed pill, fps counter — and talks to the engine through the hp_* exports.
// The controls and the vehicle data are the JS game's own modules (../hors-piste/src).
import { createInput } from '../../../hors-piste/src/input.js';
import { VEHICLES, VEHICLE_ORDER } from '../../../hors-piste/src/vehicles.js';
import { liveryFor } from './livery.js';
import CREDITS from '../../game/assets/credits.json';

const $ = (id) => document.getElementById(id);
const store = { get: (k) => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* private mode */ } } };
const SURF_FR = ['Asphalte', 'Terre', 'Neige damée', 'Herbe', 'Sable', 'Neige', 'Rocher', 'Glace'];

async function pickBuild() {
  // WebGL2 by default (the build tested here); WebGPU on request (?gpu) until checked on phones
  if (!new URLSearchParams(location.search).has('gpu')) return 'gl';
  try { if (sessionStorage.getItem('hp-gpu-failed')) return 'gl'; } catch { /* storage off */ }
  try { if (navigator.gpu && (await navigator.gpu.requestAdapter())) return 'gpu'; } catch { /* no WebGPU */ }
  return 'gl';
}

async function loadEngine(progress) {
  const build = await pickBuild();
  const dir = `./pkg/${build}/`;
  progress(0.1, 'Les montagnes se lèvent…');
  const mod = await import(/* @vite-ignore */ dir + 'hp.js');
  const res = await fetch(dir + 'hpz.wasm');
  if (!res.ok) throw new Error('wasm ' + res.status);
  // download with progress, then gunzip in the browser
  const total = +res.headers.get('content-length') || 0, reader = res.body.getReader(), parts = [];
  let got = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    parts.push(value); got += value.length;
    if (total) progress(0.1 + 0.6 * got / total);
  }
  progress(0.72, 'Les routes se tracent…');
  const wasm = await new Response(new Blob(parts).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  window.__mbStarted = true;
  try { await mod.default({ module_or_path: wasm }); } catch (e) { if (!String(e).includes('Using exceptions for control flow')) throw e; }
  return { mod, build };
}

function createMinimap(canvas, hp) {
  const ctx = canvas.getContext('2d');
  const SZ = hp.hp_minimap_size(), base = document.createElement('canvas');
  base.width = base.height = SZ;
  const b = base.getContext('2d');
  let ready = false, half = 500, size = 1000;
  const build = () => {
    const px = hp.hp_minimap_base();
    if (!px.length) return false;
    b.putImageData(new ImageData(new Uint8ClampedArray(px.buffer, px.byteOffset, px.byteLength), SZ, SZ), 0, 0);
    const toPx = (v) => ((v + half) / size) * SZ;
    const r = hp.hp_roads();
    b.lineCap = 'round'; b.lineJoin = 'round';
    for (const [w, col] of [[7, 'rgba(40,30,45,0.55)'], [4, null]]) {
      let o = 1;
      for (let k = 0; k < r[0]; k++) {
        const closed = r[o], n = r[o + 1]; o += 2;
        for (let i = 0; i < n - 1 + closed; i++) {
          const p = o + i * 3, q = o + ((i + 1) % n) * 3;
          b.strokeStyle = col || ['#000', '#3b3b44', '#8a5a36', '#f7fbff'][r[p + 2]];
          b.lineWidth = w;
          b.beginPath(); b.moveTo(toPx(r[p]), toPx(r[p + 1])); b.lineTo(toPx(r[q]), toPx(r[q + 1])); b.stroke();
        }
        o += n * 3;
      }
    }
    return true;
  };
  return {
    draw(x, z, yaw) {
      if (!ready) ready = build();
      if (!ready) return;
      const W = canvas.width, H = canvas.height, R = W / 2, toPx = (v) => ((v + half) / size) * SZ;
      ctx.save(); ctx.clearRect(0, 0, W, H);
      ctx.beginPath(); ctx.arc(R, R, R - 1, 0, Math.PI * 2); ctx.clip();
      ctx.translate(R, R); ctx.rotate(Math.PI + yaw);
      const s = (W / 260) * (size / SZ);
      ctx.scale(s, s); ctx.translate(-toPx(x), -toPx(z));
      ctx.drawImage(base, 0, 0);
      const o = hp.hp_others();
      for (let i = 0; i + 4 < o.length; i += 5) {
        ctx.fillStyle = `rgb(${o[i + 2] * 255},${o[i + 3] * 255},${o[i + 4] * 255})`;
        ctx.strokeStyle = 'rgba(30,20,35,0.9)'; ctx.lineWidth = 1.2 / s;
        ctx.beginPath(); ctx.arc(toPx(o[i]), toPx(o[i + 1]), 4.2 / s, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
      }
      ctx.restore();
      ctx.fillStyle = '#fff4e2'; ctx.strokeStyle = '#2b2233'; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(R, R - 9); ctx.lineTo(R + 6.5, R + 7); ctx.lineTo(R, R + 3.5); ctx.lineTo(R - 6.5, R + 7); ctx.closePath(); ctx.fill(); ctx.stroke();
      const a = -Math.PI / 2 + Math.PI + yaw, rr = R - W * 0.09;
      ctx.fillStyle = '#ffc94a'; ctx.font = `800 ${Math.round(W * 0.11)}px system-ui, sans-serif`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
      ctx.fillText('N', R + Math.cos(a) * rr, R + Math.sin(a) * rr);
    },
  };
}

async function boot() {
  const bar = $('bar').firstElementChild;
  const progress = (p, text) => { bar.style.width = `${Math.round(p * 100)}%`; if (text) $('loadText').textContent = text; };
  const { mod: hp, build } = await loadEngine(progress);
  window.__hp = hp;
  // wait for the first frames (the world is built during the engine's start-up)
  progress(0.9, 'Le moteur chauffe…');
  // the WebGPU build can fail on some drivers after start-up: if no frame comes, reload on WebGL2
  const fallback = () => { try { sessionStorage.setItem('hp-gpu-failed', '1'); } catch { /* storage off */ } location.replace(location.href.replace(/([?&])gpu\b/, '$1gl')); };
  const watchdog = build === 'gpu' ? setTimeout(fallback, 20000) : 0;
  await new Promise((res) => { const t = () => (hp.hp_hud()[7] ? res() : requestAnimationFrame(t)); t(); });
  clearTimeout(watchdog);
  if (build === 'gpu') { // the engine stops if the GPU device is lost: no new frame for 3 s in the first 30 s
    let last = hp.hp_hud()[8], seen = performance.now();
    const iv = setInterval(() => { const f = hp.hp_hud()[8]; if (f !== last) { last = f; seen = performance.now(); } else if (performance.now() - seen > 3000) { clearInterval(iv); fallback(); } }, 500);
    setTimeout(() => clearInterval(iv), 30000);
  }
  progress(1);

  const input = createInput({ wheel: $('wheel'), wheelKnob: $('wheelKnob'), pedals: $('pedals'), gas: $('gasP'), brake: $('brakeP'), hbrake: $('hbP'), horn: $('horn') });
  const touchUI = !matchMedia('(hover: hover) and (pointer: fine)').matches;
  $('how').innerHTML = touchUI
    ? '<b>À gauche</b> : glisse ou touche les flèches pour tourner. <b>À droite</b> : Avancer, Frein pour freiner puis reculer, Frein à main pour pivoter dans les épingles.'
    : '<b>Flèches</b> ou <b>ZQSD / WASD</b> · <b>Espace</b> frein à main · <b>K</b> klaxon · <b>C</b> vue';
  const minimap = createMinimap($('minimap'), hp);
  const toast = (() => { let t = 0; return (big, small = '', ms = 2200) => { $('toastBig').textContent = big; $('toastSmall').textContent = small; $('toast').classList.add('on'); clearTimeout(t); t = setTimeout(() => $('toast').classList.remove('on'), ms); }; })();

  // ---- garage
  const game = { mode: 'garage', started: false };
  let carId = store.get('hp-car') || 'cabri';
  if (!VEHICLES[carId]) carId = 'cabri';
  let paint = Math.min(3, Math.max(0, +(store.get('hp-paint') || 0)));
  let gIdx = VEHICLE_ORDER.indexOf(carId);
  const swap = (id, k) => { const lv = liveryFor(id, k); hp.hp_swap_car(id, k, lv.primary, lv.secondary); carId = id; paint = k; store.set('hp-car', id); store.set('hp-paint', String(k)); };
  const STAT_LABELS = [['vitesse', 'Vitesse'], ['accel', 'Accélération'], ['adherence', 'Adhérence'], ['toutTerrain', 'Tout-terrain']];
  function renderGarage() {
    const spec = VEHICLES[VEHICLE_ORDER[gIdx]];
    $('carName').textContent = spec.name;
    $('carTag').textContent = /4×4|propulsion/.test(spec.tagline) ? spec.tagline : `${spec.tagline} · ${spec.drive === 'awd' ? '4×4' : 'propulsion'}`;
    $('stats').innerHTML = STAT_LABELS.map(([k, l]) => `<span>${l}</span><div class="bar"><i style="width:${Math.round(spec.stats[k] * 100)}%"></i></div>`).join('');
    $('paints').innerHTML = [0, 1, 2, 3].map((k) => { const lv = liveryFor(spec.id, k); return `<button type="button" data-k="${k}" aria-label="Peinture ${k + 1}" aria-pressed="${k === paint}" style="background:linear-gradient(135deg, ${lv.primary} 0 55%, ${lv.secondary} 55% 80%, ${lv.accent} 80%)"></button>`; }).join('');
    $('go').textContent = game.started ? 'Retour en piste' : 'Rouler';
  }
  const pickGarage = (idx, k) => {
    gIdx = (idx + VEHICLE_ORDER.length) % VEHICLE_ORDER.length;
    swap(VEHICLE_ORDER[gIdx], k);
    const focused = document.activeElement?.closest?.('#paints button[data-k]')?.dataset.k;
    renderGarage();
    if (focused !== undefined) $('paints').querySelector(`button[data-k="${focused}"]`)?.focus();
  };
  $('prevCar').addEventListener('click', () => pickGarage(gIdx - 1, 0));
  $('nextCar').addEventListener('click', () => pickGarage(gIdx + 1, 0));
  $('paints').addEventListener('click', (e) => { const b = e.target.closest('button[data-k]'); if (b) pickGarage(gIdx, +b.dataset.k); });
  swap(carId, paint);
  renderGarage();
  hp.hp_mode('garage');

  const start = () => {
    game.mode = 'play'; game.started = true; input.enabled = true;
    hp.hp_mode('play');
    document.body.classList.add('playing');
    $('garage').classList.add('gone');
    setTimeout(() => { if (game.mode === 'play') $('garage').hidden = true; }, 500);
    $('hud').classList.add('on');
    document.activeElement?.blur?.();
    toast(VEHICLES[carId].name, 'La carte est à toi : routes, neige, poussière.', 2600);
    try { navigator.wakeLock?.request?.('screen').catch(() => {}); } catch { /* optional */ }
  };
  const openGarage = () => {
    game.mode = 'garage'; input.enabled = false; input.reset?.();
    hp.hp_mode('garage');
    $('hud').classList.remove('on'); document.body.classList.remove('playing');
    $('garage').hidden = false; requestAnimationFrame(() => $('garage').classList.remove('gone'));
    $('menu').hidden = true; $('btnMenu').setAttribute('aria-expanded', 'false');
    gIdx = VEHICLE_ORDER.indexOf(carId); renderGarage();
  };
  $('go').addEventListener('click', (e) => { e.currentTarget.blur(); start(); });
  window.addEventListener('keydown', (e) => { if (game.mode === 'garage' && e.code === 'Enter' && !(e.target instanceof Element && e.target.closest('button'))) { e.preventDefault(); start(); } });

  // ---- views
  const VIEWS = ['chase', 'high', 'bonnet'], VIEW_FR = { chase: 'Poursuite', high: 'Plongée', bonnet: 'Embarquée' };
  let view = store.get('hp-view') || 'chase';
  if (!VIEWS.includes(view)) view = 'chase';
  hp.hp_view(view);
  const cycleView = () => { view = VIEWS[(VIEWS.indexOf(view) + 1) % VIEWS.length]; hp.hp_view(view); store.set('hp-view', view); toast(VIEW_FR[view], '', 900); };
  $('btnCam').addEventListener('click', (e) => { cycleView(); e.currentTarget.blur(); });
  window.addEventListener('keydown', (e) => { if (e.code === 'KeyC' && game.mode === 'play') cycleView(); });

  // ---- menu
  let fx = store.get('hp-fx') === '0' ? 0 : 3;
  hp.hp_fx(fx);
  const setMenuStates = () => {
    $('mFxState').textContent = fx > 0 ? 'Oui' : 'Non';
    $('mSoundState').textContent = 'Bientôt';
    $('mPerfState').textContent = $('perf').hidden ? 'Non' : 'Oui';
  };
  $('btnMenu').addEventListener('click', (e) => { const open = $('menu').hidden; $('menu').hidden = !open; e.currentTarget.setAttribute('aria-expanded', String(open)); setMenuStates(); e.currentTarget.blur(); });
  $('mGarage').addEventListener('click', openGarage);
  $('mReset').addEventListener('click', () => { $('menu').hidden = true; hp.hp_respawn(); toast('Retour sur la route', '', 1400); });
  $('mFx').addEventListener('click', () => { fx = fx > 0 ? 0 : 3; hp.hp_fx(fx); store.set('hp-fx', fx ? '1' : '0'); setMenuStates(); });
  $('perf').hidden = store.get('hp-perf') === '0';
  const togglePerf = () => { $('perf').hidden = !$('perf').hidden; store.set('hp-perf', $('perf').hidden ? '0' : '1'); setMenuStates(); };
  $('mPerf').addEventListener('click', togglePerf);
  $('speed').addEventListener('click', togglePerf);
  document.addEventListener('pointerdown', (e) => { if (!$('menu').hidden && !e.target.closest('#menu') && !e.target.closest('#btnMenu')) { $('menu').hidden = true; $('btnMenu').setAttribute('aria-expanded', 'false'); } });
  // credits of the licensed models (CC BY: title, author, link, licence, modified)
  {
    const USE = { pine: 'Arbres, buissons et rochers', mesa: 'Formations rocheuses', cactus: 'Cactus' };
    for (const c of CREDITS) {
      const li = document.createElement('li');
      const use = document.createElement('span'); use.className = 'use'; use.textContent = VEHICLES[c.for] ? 'Voiture « ' + VEHICLES[c.for].name + ' »' : USE[c.for] || c.for;
      const b = document.createElement('b'); b.textContent = c.name;
      const a = document.createElement('a'); a.href = c.url; a.target = '_blank'; a.rel = 'noopener noreferrer'; a.textContent = c.url.replace(/^https?:\/\//, '');
      const lic = /CC0|public domain/i.test(c.license) ? 'CC0' : 'CC BY 4.0';
      li.append(use, b, 'par ' + c.author + ' — ' + lic + ' — ', a);
      $('creditsList').append(li);
    }
    const close = () => { if ($('credits').hidden) return; $('credits').hidden = true; if (game.mode === 'play') input.enabled = true; $('btnMenu').focus({ preventScroll: true }); };
    $('mCredits').addEventListener('click', () => { $('menu').hidden = true; $('btnMenu').setAttribute('aria-expanded', 'false'); $('credits').hidden = false; input.enabled = false; input.reset?.(); $('creditsList').scrollTop = 0; $('creditsClose').focus({ preventScroll: true }); });
    $('creditsClose').addEventListener('click', close);
    $('credits').addEventListener('click', (e) => { if (e.target === e.currentTarget) close(); });
    window.addEventListener('keydown', (e) => { if (e.code === 'Escape' && !$('credits').hidden) close(); });
  }

  // ---- per frame: controls in, HUD out
  // the counter shows the average fps, the render scale and the worst frame of the last second
  // (an average hides the jerks)
  let perfT = 0, lastSurf = -1, lastT = 0, worst = 0, nF = 0;
  const frame = (t) => {
    if (lastT) { worst = Math.max(worst, t - lastT); nF++; }
    lastT = t;
    const inp = input.read();
    const live = game.mode === 'play' && input.enabled;
    hp.hp_input(live ? inp.steer : 0, live ? inp.throttle : 0, live && inp.handbrake, live && inp.horn);
    const h = hp.hp_hud(); // [kmh, gear, surface, x, z, heading, fps, ready]
    $('kmh').textContent = Math.round(h[0]);
    $('gear').textContent = h[1] < 0 ? 'R' : String(Math.max(1, h[1]));
    if (h[2] !== lastSurf) { lastSurf = h[2]; $('surf').textContent = SURF_FR[h[2]] || ''; }
    if (t - perfT > 1000) {
      if (!$('perf').hidden) $('perf').innerHTML = `<b>${Math.round(nF * 1000 / (t - perfT))}</b> i/s · pire ${Math.round(worst)} ms · ×${h[9].toFixed(1)}`;
      perfT = t; worst = 0; nF = 0;
    }
    if (game.mode === 'play') minimap.draw(h[3], h[4], h[5]);
    requestAnimationFrame(frame);
  };
  requestAnimationFrame(frame);
  $('garagePerf').textContent = build === 'gpu' ? 'WebGPU' : 'WebGL2';
  window.__mbBooted = true;
  $('loading').classList.add('gone');
  setTimeout(() => { $('loading').hidden = true; }, 600);
}

boot().catch((e) => { console.error(e); window.__mbShowError?.(e && (e.stack || e.message) || e); });
