// Dumps golden data from the JS reference world for the Rust port tests.
// Run from hors-piste-rs: node golden/dump-world.mjs
import { writeFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { createWorld } from '../../hors-piste/src/world.js';
import { createNoise2D, fbm, mulberry32 } from '../../hors-piste/src/noise.js';

const out = join(dirname(fileURLToPath(import.meta.url)), 'world');
mkdirSync(out, { recursive: true });

// f32 values printed with 9 significant digits round-trip exactly to f32
const f32 = (v) => Number(v.toPrecision(9));
const strided = (arr, stride, conv = (v) => v) => {
  const o = [];
  for (let k = 0; k < arr.length; k += stride) o.push(conv(arr[k]));
  return o;
};
const rows = (arr, V, js, conv = (v) => v) => Object.fromEntries(js.map((j) => [j, Array.from(arr.subarray(j * V, (j + 1) * V), conv)]));

function dump(seed, { stride, queries, rowList, ptStride }) {
  const w = createWorld(seed);
  const { V } = w;
  const grid = (name, conv) => ({ stride, values: strided(w[name], stride, conv), rows: rows(w[name], V, rowList, conv) });
  const rnd = mulberry32(1234 + seed);
  const q = [];
  const add = (x, z) => q.push([x, z]);
  const uni = Math.round(queries * 0.4);
  for (let i = 0; i < uni; i++) add((rnd() - 0.5) * 1040, (rnd() - 0.5) * 1040); // includes outside the map
  const nearRoad = Math.round(queries * 0.4);
  for (let i = 0; i < nearRoad; i++) {
    const r = w.roads[Math.floor(rnd() * w.roads.length)];
    const p = r.pts[Math.floor(rnd() * r.pts.length)];
    add(p.x + (rnd() - 0.5) * 24, p.z + (rnd() - 0.5) * 24);
  }
  const edge = [-500, -499.9, -499.99, 0, 499.9, 499.99, 500, 520, -520];
  for (let i = 0; i < queries - uni - nearRoad; i++) {
    const e = edge[Math.floor(rnd() * edge.length)], t = (rnd() - 0.5) * 1000;
    if (i % 2) add(e, t); else add(t, e);
  }
  // exact grid nodes / cell centres (triangle-split boundaries)
  add(0, 0); add(-250, -250); add(w.cell * 0.5 - 500, w.cell * 0.5 - 500);
  const res = q.map(([x, z]) => {
    const n = [0, 0, 0];
    const h = w.normalAt(x, z, n);
    return {
      p: [x, z], h: w.heightAt(x, z), nh: h, n, rd: w.roadDistAt(x, z), s: w.surfaceAt(x, z), b: w.biomeAt(x, z),
      bw: w.biomeWeights(x, z), on0: w.isOnRoad(x, z), on2: w.isOnRoad(x, z, 2),
    };
  });
  return {
    seed, N: w.N, V: w.V, cell: w.cell, half: w.half, size: w.size,
    heights: grid('heights', f32), roadDist: grid('roadDist', f32), roadType: grid('roadType'),
    biome: grid('biome'), ground: grid('ground'), roadIdx: grid('roadIdx'),
    bsnow: { stride: stride * 2, values: strided(w.bsnow, stride * 2, f32) },
    basph: { stride: stride * 2, values: strided(w.basph, stride * 2, f32) },
    bdirt: { stride: stride * 2, values: strided(w.bdirt, stride * 2, f32) },
    roads: w.roads.map((r) => ({
      name: r.name, closed: r.closed, length: r.length, count: r.pts.length,
      // [index, x, z, y, type, tx, tz, s]
      pts: r.pts.map((p, i) => [i, p.x, p.z, p.y, p.type, p.tx, p.tz, p.s]).filter((a, i, arr) => i % ptStride === 0 || i === arr.length - 1),
    })),
    loop: w.roads.indexOf(w.loop),
    lake: w.lake, spawn: w.spawn,
    queries: res,
  };
}

function noiseDump() {
  // PRNG outputs as exact integers (value * 2^32): serde_json's float parsing is not always correctly rounded
  const U = (v) => v * 4294967296;
  const r = mulberry32(5); const rnd = [];
  for (let i = 0; i < 8; i++) rnd.push(U(r()));
  const big = mulberry32(4000000000 + 123); const rnd2 = [U(big()), U(big()), U(big())];
  const out = [];
  for (const seed of [1, 11, 3 * 7 + 3, 123456789]) {
    const n = createNoise2D(seed), pr = mulberry32(seed + 99);
    const pts = [];
    for (let i = 0; i < 25; i++) {
      const x = (pr() - 0.5) * 400, y = (pr() - 0.5) * 400;
      pts.push([x, y, n(x, y), fbm(n, x * 0.01, y * 0.01, 4)]);
    }
    out.push({ seed, pts });
  }
  // Math.sin/cos bit patterns (hex), over [0, 2pi) plus small and larger arguments
  const bits = (v) => { const b = new DataView(new ArrayBuffer(8)); b.setFloat64(0, v); return b.getBigUint64(0).toString(16); };
  const tr = mulberry32(77), trig = [];
  for (let i = 0; i < 400; i++) { const a = i < 18 ? (i / 18) * Math.PI * 2 : i < 300 ? tr() * Math.PI * 2 : (tr() - 0.5) * 2000; trig.push([bits(a), bits(Math.cos(a)), bits(Math.sin(a))]); }
  return { trig, mulberry: { seed: 5, values: rnd }, mulberryBig: { seed: 4000000123, values: rnd2 }, noise: out };
}

const d11 = dump(11, { stride: 7, queries: 300, rowList: [0, 133, 200, 400], ptStride: 10 });
const d3 = dump(3, { stride: 31, queries: 60, rowList: [250], ptStride: 25 });
writeFileSync(join(out, 'seed11.json'), JSON.stringify(d11));
writeFileSync(join(out, 'seed3.json'), JSON.stringify(d3));
writeFileSync(join(out, 'noise.json'), JSON.stringify(noiseDump()));
console.log('wrote golden/world/{seed11,seed3,noise}.json');
