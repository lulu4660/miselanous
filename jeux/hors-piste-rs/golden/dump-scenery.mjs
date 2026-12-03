// Dumps golden data from the JS reference scenery placement (src/gfx/vegetation.js + placeRoadProps)
// for the Rust port tests. Run from hors-piste-rs: node golden/dump-scenery.mjs
// Output: golden/scenery/{high,medium,low}.json and golden/scenery/variants.json (variant table
// h / w / rLow as computed by assetProps.js, embedded in sim/src/scenery.rs).
import { writeFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { createWorld } from '../../hors-piste/src/world.js';
import { createVegetation } from '../../hors-piste/src/gfx/vegetation.js';
import { propVariants } from '../../hors-piste/src/gfx/assetProps.js';
import { placeRoadProps } from '../../hors-piste/src/gfx/objects.js';

const out = join(dirname(fileURLToPath(import.meta.url)), 'scenery');
mkdirSync(out, { recursive: true });

const f32 = (v) => Number(v.toPrecision(9)); // round-trips an f32 exactly
const f64 = (v) => v; // JSON.stringify keeps all 17 digits

// the exact same variant sets (same options) vegetation.js asks for: propVariants caches them, so
// the geometries are the very objects used by the instanced meshes
const SETS = {
  PINE: propVariants('pine', ['TreeV1', 'TreeV2', 'TreeV3'], { swayRef: 7.5 }),
  TREE: propVariants('tree', ['TreeR1', 'TreeR2'], { swayRef: 6.2 }),
  BUSH: propVariants('bush', ['Clump2', 'Clump5', 'Clump6'], { sway: 0.6, swayRef: 0.8, domeNormals: true }),
  AGAVE: propVariants('bush', ['Clump2', 'Clump5', 'Clump6'], { sway: 0.4, swayRef: 0.8, grey: 0.5, domeNormals: true }),
  ROCK: propVariants('rock', ['RG1', 'RG2', 'RG3'], { sway: 0, grey: 0.8 }),
  MESA: propVariants('mesa', ['MRock1', 'MRock3', 'MRock4'], { sway: 0 }),
  CACT: propVariants('cactus', ['cactus_2', 'cactus_7', 'cactus_9'], { sway: 0 }),
};
const SET_GROUP = { TREE: 'tree', BUSH: 'fern', AGAVE: 'agave', ROCK: 'rock', MESA: 'outcrop', CACT: 'cactus' };
const geoName = new Map();
for (const [set, list] of Object.entries(SETS)) for (const v of list) geoName.set(v.geo, [set, v.name]);

function classify(mesh) {
  const hit = geoName.get(mesh.geometry);
  if (hit) {
    const [set, variant] = hit;
    if (set === 'PINE') return [mesh.material.customProgramCacheKey() === 'fir-snow' ? 'firSnow' : 'fir', variant];
    return [SET_GROUP[set], variant];
  }
  const g = mesh.geometry;
  if (mesh.userData.reach === 0.3) return ['flower', ''];
  g.computeBoundingBox();
  const top = g.boundingBox.max.y;
  if (g.attributes.aSway && mesh.userData.reach === 0.45) { // grass tufts: base colour tells green from dry
    return [g.attributes.color.array[0] > 0.1 && g.attributes.color.array[1] > g.attributes.color.array[0] * 1.3 ? 'grassGreen' : 'grassDry', ''];
  }
  if (Math.abs(top - 0.95) < 0.02) return ['reflector', ''];
  if (Math.abs(top - 0.89) < 0.03) return ['fence', ''];
  if (Math.abs(top - 2.0) < 0.02) return ['snowPole', ''];
  throw new Error('unclassified mesh, top ' + top);
}

function dumpTier(name, seed, quality, stride) {
  const world = createWorld(seed);
  const veg = createVegetation(world, quality);
  const groups = new Map();
  for (const top of veg.group.children) {
    for (const mesh of top.children) {
      const [gname, variant] = classify(mesh);
      const key = gname + '/' + variant;
      let G = groups.get(key);
      if (!G) groups.set(key, G = { name: gname, variant, reach: mesh.userData.reach, cast: mesh.castShadow, meshCounts: [], mats: [], cols: [] });
      G.meshCounts.push(mesh.count);
      for (let i = 0; i < mesh.count; i++) {
        G.mats.push(Array.from(mesh.instanceMatrix.array.subarray(i * 16, i * 16 + 16), f32));
        G.cols.push(mesh.instanceColor ? Array.from(mesh.instanceColor.array.subarray(i * 3, i * 3 + 3), f32) : null);
      }
    }
  }
  const outGroups = [];
  for (const G of groups.values()) {
    const count = G.mats.length, idx = [], m = [], c = [];
    for (let i = 0; i < count; i++) if (i % stride === 0 || i === count - 1) { idx.push(i); m.push(G.mats[i]); c.push(G.cols[i]); }
    outGroups.push({ name: G.name, variant: G.variant, reach: G.reach, cast: G.cast, count, meshCounts: G.meshCounts, idx, m, c });
  }
  const obstacles = veg.obstacles.map((o) => [o.x, o.z, o.r, o.y0, o.y1, o.kind, o.shape || 'cylinder']);
  const roadProps = [];
  placeRoadProps(world, { add: (kind, x, z, o) => roadProps.push([kind, x, z, o.yaw]) });
  const data = { seed, quality, stride, groups: outGroups, obstacles, spots: veg.spots, roadProps };
  writeFileSync(join(out, name + '.json'), JSON.stringify(data));
  console.log(name, 'groups', outGroups.length, 'instances', outGroups.reduce((a, g) => a + g.count, 0), 'obstacles', obstacles.length, 'roadProps', roadProps.length);
}

dumpTier('high', 11, { trees: 2600, grass: 5000 }, 5);
dumpTier('medium', 5, { trees: 2000, grass: 3600 }, 7);
dumpTier('low', 11, { trees: 1100, grass: 1500, treeShadows: false }, 3);

const variants = {};
for (const [set, list] of Object.entries(SETS)) variants[set] = list.map((v) => ({ name: v.name, h: v.h, w: v.w, rLow: v.rLow }));
writeFileSync(join(out, 'variants.json'), JSON.stringify(variants, null, 1));
