// Dumps golden vehicle/physics data from the JS reference (cannon-es) for the Rust port tests.
// Run from hors-piste-rs: node golden/dump-vehicle.mjs   (writes golden/vehicle/*.json + map11.json)
//
// It replays the scenarios of hors-piste/test/vehicles.test.mjs and of hors-piste/dev/handling.mjs
// for the 4 vehicles (raw numbers, not rounded like the console output), a few reverse / start /
// engine-braking probes, per-step traces (settle, launch), short scripted trajectories on flat
// ground and a "thumb driver" run on the real map (seed 11), with the window of the real map the
// scenarios use so the Rust tests can rebuild the same ground.
import { writeFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { createPhysics, STEP } from '../../hors-piste/src/physics.js';
import { VEHICLES, VEHICLE_ORDER, S, SURF_GRIP } from '../../hors-piste/src/vehicles.js';
import { createWorld } from '../../hors-piste/src/world.js';
import { flatMap } from '../../hors-piste/test/flatmap.mjs';

const out = join(dirname(fileURLToPath(import.meta.url)), 'vehicle');
mkdirSync(out, { recursive: true });
const r6 = (v) => Math.round(v * 1e6) / 1e6;
const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a));
const run = (phys, seconds, fn) => { for (let k = 0; k < seconds / STEP; k++) { fn && fn(); phys.update(STEP); } };
const SURFS = [['asphalt', S.ASPHALT], ['dirt', S.DIRT], ['snowroad', S.SNOWROAD]];
const write = (name, obj) => writeFileSync(join(out, name), JSON.stringify(obj));

// ------------------------------------------------------------------ meta
const meta = {};
for (const id of VEHICLE_ORDER) {
  const spec = VEHICLES[id];
  const phys = createPhysics(flatMap());
  const car = phys.addVehicle(spec);
  car.reset(0, 0, 0);
  meta[id] = {
    mass: spec.mass,
    inertia: [car.body.inertia.x, car.body.inertia.y, car.body.inertia.z],
    maxSuspensionForce: car.vehicle.wheelInfos[0].maxSuspensionForce,
    torqueSplitNote: spec.drive,
    startY: car.pos.y,
  };
}

// ------------------------------------------------------------------ per-step traces
function trace(id, kind) {
  const spec = VEHICLES[id];
  const phys = createPhysics(flatMap({ surf: S.ASPHALT, size: 600, n: 240 }));
  const car = phys.addVehicle(spec, { player: true });
  car.reset(0, kind === 'settle' ? 0 : -100, 0);
  const rows = [];
  for (let k = 0; k < 150; k++) {
    if (kind === 'launch') car.input.throttle = 1;
    if (kind === 'steer') { car.input.throttle = 1; car.input.steer = k > 60 ? 1 : 0; }
    phys.update(STEP);
    const wi = car.vehicle.wheelInfos;
    rows.push([k + 1, car.pos.x, car.pos.y, car.pos.z, car.vel.x, car.vel.y, car.vel.z, car.angVel.x, car.angVel.y, car.angVel.z,
      car.q.x, car.q.y, car.q.z, car.q.w,
      ...wi.map((w) => w.suspensionLength), ...wi.map((w) => w.suspensionForce)].map(r6));
  }
  return { cols: 'step,px,py,pz,vx,vy,vz,wx,wy,wz,qx,qy,qz,qw,suspLen0-3,suspForce0-3', rows };
}
const traces = {};
for (const id of VEHICLE_ORDER) traces[id] = { settle: trace(id, 'settle'), launch: trace(id, 'launch'), steer: trace(id, 'steer') };
write('traces.json', traces);

// ------------------------------------------------------------------ vehicles.test.mjs scenarios
function testScenarios(id) {
  const spec = VEHICLES[id];
  const o = {};
  { // settle
    const phys = createPhysics(flatMap());
    const car = phys.addVehicle(spec, { player: true });
    car.reset(0, 0, 0);
    run(phys, 4);
    o.settle = { grounded: car.groundedCount, compression: car.wheels.map((w) => w.compression), speed: Math.hypot(car.vel.x, car.vel.y, car.vel.z), y: car.pos.y };
  }
  { // 12 degree slope
    const phys = createPhysics(flatMap({ surf: S.ASPHALT, h: 5, slope: Math.tan(12 * Math.PI / 180) }));
    const car = phys.addVehicle(spec);
    car.reset(0, 0, Math.PI / 2);
    run(phys, 3);
    const x0 = car.pos.x;
    run(phys, 4);
    o.slope = { creep: car.pos.x - x0 };
  }
  { // top speed + braking per surface
    o.top = {};
    for (const [name, surf] of SURFS) {
      const phys = createPhysics(flatMap({ surf, size: 2400, n: 300 }));
      const car = phys.addVehicle(spec);
      car.reset(0, -1100, 0);
      car.input.throttle = 1;
      let minUp = 1, airborne = 0, tt = 0, t25 = null, t27 = null, t50 = null, d100 = null, t = 0;
      const z0 = car.pos.z;
      run(phys, 32, () => {
        tt += STEP; t += STEP;
        if (tt > 1) { minUp = Math.min(minUp, car.R[4]); if (car.groundedCount < 2) airborne++; }
        if (t25 === null && car.forwardSpeed >= 25) t25 = t;
        if (t27 === null && car.forwardSpeed >= 100 / 3.6) t27 = t;
        if (t50 === null && car.forwardSpeed >= 50 / 3.6) t50 = t;
        if (d100 === null && car.pos.z - z0 >= 100) d100 = t;
      });
      const vtop = car.forwardSpeed;
      car.reset(0, -1100, 0); car.input.throttle = 1;
      run(phys, 0.5);
      while (car.forwardSpeed < 25) phys.update(STEP);
      const zb = car.pos.z;
      car.input.throttle = -1;
      let tb = 0;
      while (car.forwardSpeed > 0.5) { phys.update(STEP); tb += STEP; }
      o.top[name] = { vtop, minUp, airborne, t25, t100kmh: t27, t50kmh: t50, t100m: d100, brakeDist: car.pos.z - zb, brakeTime: tb };
    }
  }
  { // centred after full lock
    const phys = createPhysics(flatMap({ surf: S.ASPHALT }));
    const car = phys.addVehicle(spec);
    car.reset(0, -150, 0);
    car.input.throttle = 0.6;
    run(phys, 2.5);
    car.input.steer = -1; run(phys, 1.5);
    const yawRate = car.angVel.y;
    car.input.steer = 0; run(phys, 2.0);
    const y0 = car.headingYaw(); run(phys, 1.0);
    o.recover = { yawDrift: wrap(car.headingYaw() - y0), up: car.R[4], yawRateInTurn: yawRate };
  }
  { // drives off after settling
    const phys = createPhysics(flatMap({ surf: S.ASPHALT }));
    const car = phys.addVehicle(spec, { player: true });
    car.reset(0, 0, 0);
    run(phys, 2, () => { car.input.throttle = 0; car.input.brake = 0.12; });
    car.body.velocity.z -= 0.01;
    run(phys, 2, () => { car.input.throttle = 1; car.input.brake = 0; });
    o.driveOff = { speed: car.forwardSpeed };
  }
  { // corners at the tyres' grip
    o.corner = {};
    for (const [name, surf] of [['asphalt', S.ASPHALT], ['dirt', S.DIRT], ['snowroad', S.SNOWROAD]]) {
      const phys = createPhysics(flatMap({ surf, size: 1400, n: 140 }));
      const car = phys.addVehicle(spec, { player: true });
      car.assist = 1;
      car.reset(-550, -550, Math.PI / 4);
      run(phys, 10, () => { car.input.throttle = car.forwardSpeed < 20 ? 1 : 0.4; car.input.steer = 0; });
      let maxBeta = 0, v = 0, n = 0, turned = 0, prev = null;
      for (let k = 0; k < 3 / STEP; k++) {
        car.input.throttle = car.forwardSpeed < 18 ? 1 : 0.4; car.input.steer = 1; phys.update(STEP);
        maxBeta = Math.max(maxBeta, Math.abs(car.beta));
        const h = Math.atan2(car.vel.x, car.vel.z);
        if (k * STEP > 1.5) { if (prev !== null) turned += Math.abs(wrap(h - prev)); v += Math.hypot(car.vel.x, car.vel.z); n++; }
        prev = h;
      }
      const vm = v / n, R = (vm * n * STEP) / Math.max(1e-6, turned), mu = SURF_GRIP[surf] * spec.grip[surf];
      o.corner[name] = { vm, R, latG: (vm * vm) / R / 9.81, mu, maxBeta, up: car.R[4] };
    }
  }
  { // rights itself from the roof
    const phys = createPhysics(flatMap());
    const car = phys.addVehicle(spec);
    car.reset(0, 0, 0);
    car.q.set(0, 0, 1, 0); car.pos.y += 1;
    let t = 0, up = -1;
    run(phys, 7, () => { t += STEP; if (up < 0 && car.R[4] > 0.9 && t > 1) up = t; });
    o.roof = { upAt: up };
  }
  return o;
}
const tests = {};
for (const id of VEHICLE_ORDER) tests[id] = testScenarios(id);

{ // car-to-car impacts
  const phys = createPhysics(flatMap({ surf: S.ASPHALT }));
  const a = phys.addVehicle(VEHICLES.mistral), b = phys.addVehicle(VEHICLES.bison), c = phys.addVehicle(VEHICLES.criquet);
  a.reset(0, -30, 0); b.reset(0.4, 30, Math.PI); c.reset(-30, 0, Math.PI / 2);
  run(phys, 1);
  a.input.throttle = 1; b.input.throttle = 1; c.input.throttle = 1;
  let maxY = 0, minUp = 1;
  const evs = [];
  run(phys, 6, () => {
    for (const k of [a, b, c]) { maxY = Math.max(maxY, k.pos.y - (0.5 - k.spec.box.minY + 0.35)); minUp = Math.min(minUp, k.R[4]); }
    for (const e of phys.events) evs.push({ t: phys.time, type: e.type, car: e.car && e.car.spec.id, intensity: e.intensity });
    phys.events.length = 0;
  });
  tests.carCar = {
    maxRise: maxY, minUp, finite: [a, b, c].every((k) => Number.isFinite(k.pos.x + k.pos.y + k.pos.z)),
    events: evs.filter((e) => e.type === 'carCar' || e.type === 'carHit').map((e) => ({ ...e, t: r6(e.t), intensity: r6(e.intensity) })),
    final: [a, b, c].map((k) => [k.pos.x, k.pos.y, k.pos.z, k.vel.x, k.vel.z].map(r6)),
  };
}
write('tests.json', { meta, tests });

// ------------------------------------------------------------------ handling.mjs bench (raw numbers)
function release(phys, car) {
  for (let k = 0; k < 4 / STEP; k++) {
    car.input.steer = 0; car.input.handbrake = false; car.input.throttle = 0.6;
    phys.update(STEP);
    const hd = car.headingYaw(), b = wrap(Math.atan2(car.vel.x, car.vel.z) - hd);
    if (Math.abs(b) < 0.087 && Math.abs(car.angVel.y) < 0.1) return k * STEP;
  }
  return null;
}
function probe(id, surf, v0, steer, opts = {}) {
  const phys = createPhysics(flatMap({ surf, size: 1200, n: 120 }));
  const car = phys.addVehicle(VEHICLES[id], { player: true });
  car.reset(-450, -450, Math.PI / 4);
  let t = 0;
  while (car.forwardSpeed < v0 && t < 30) { car.input.throttle = 1; car.input.steer = 0; phys.update(STEP); t += STEP; }
  let yawRate = 0, beta = 0, maxBeta = 0, rSum = 0, n = 0, t90 = null, h0 = car.headingYaw(), spun = false, minUp = 1;
  const T = opts.T || 4;
  let totalTurn = 0, hPrev = h0;
  for (let k = 0; k < T / STEP; k++) {
    const tt = k * STEP;
    const v = car.forwardSpeed;
    car.input.steer = opts.flick && tt < 0.35 ? -steer * 0.7 : steer;
    car.input.handbrake = !!(opts.hb && tt < opts.hb);
    car.input.throttle = opts.lift ? 0 : Math.max(-1, Math.min(1, (v0 - v) * 0.6 + 0.3));
    phys.update(STEP);
    const vx = car.vel.x, vz = car.vel.z, sp = Math.hypot(vx, vz);
    const hd = car.headingYaw();
    totalTurn += wrap(hd - hPrev); hPrev = hd;
    const b = sp > 2 ? wrap(Math.atan2(vx, vz) - hd) : 0;
    maxBeta = Math.max(maxBeta, Math.abs(b));
    const turned = Math.abs(wrap(hd - h0));
    if (t90 === null && turned > Math.PI / 2) t90 = tt;
    if (Math.abs(b) > 2.2) spun = true;
    minUp = Math.min(minUp, car.R[4]);
    if (tt > T - 1.5) { rSum += Math.abs(car.angVel.y); n++; beta += Math.abs(b); }
  }
  yawRate = rSum / n; beta /= n;
  const sp = Math.hypot(car.vel.x, car.vel.z);
  return { v: sp, R: sp / Math.max(1e-3, yawRate), latG: sp * yawRate / 9.81, beta, maxBeta, t90, spun, up: minUp, straight: release(phys, car), totalTurn, yawRate };
}
const bench = {};
for (const id of VEHICLE_ORDER) {
  bench[id] = {};
  for (const [sn, s] of SURFS) {
    const b = {};
    b.full12 = probe(id, s, 12, 1);
    b.full22 = probe(id, s, 22, 1);
    b.hb14 = probe(id, s, 14, 1, { hb: 0.6, T: 2.5 });
    b.lift22 = probe(id, s, 22, 1, { lift: true, T: 2.5 });
    b.flick20 = probe(id, s, 20, 1, { flick: true, T: 2.5 });
    bench[id][sn] = b;
  }
}
write('bench.json', bench);

// ------------------------------------------------------------------ extras: reverse, standing start, coast, counter-steer
const extras = {};
for (const id of VEHICLE_ORDER) {
  const spec = VEHICLES[id];
  const e = {};
  { // reverse from rest, 6 s
    const phys = createPhysics(flatMap({ surf: S.ASPHALT, size: 1200, n: 120 }));
    const car = phys.addVehicle(spec);
    car.reset(0, 0, 0);
    run(phys, 1);
    const z0 = car.pos.z;
    let vmin = 0;
    run(phys, 6, () => { car.input.throttle = -1; vmin = Math.min(vmin, car.forwardSpeed); });
    e.reverse = { v: car.forwardSpeed, vmin, dist: car.pos.z - z0, gear: car.gear };
    // then forward again (brake then drive)
    car.input.throttle = 1; run(phys, 1.0);
    e.reverseThenForward = { v: car.forwardSpeed };
  }
  { // standing start: distance after 3 s full throttle, gear trace
    const phys = createPhysics(flatMap({ surf: S.ASPHALT, size: 1200, n: 120 }));
    const car = phys.addVehicle(spec);
    car.reset(0, -500, 0);
    run(phys, 1);
    const z0 = car.pos.z;
    const gears = [];
    run(phys, 6, () => { car.input.throttle = 1; });
    e.start6s = { v: car.forwardSpeed, dist: car.pos.z - z0, gear: car.gear, rpm: car.rpm };
  }
  { // coast: lift at 30 m/s (or 90% top speed), decel over 3 s
    const phys = createPhysics(flatMap({ surf: S.ASPHALT, size: 2400, n: 300 }));
    const car = phys.addVehicle(spec);
    car.reset(0, -1100, 0);
    const v0 = Math.min(30, spec.topSpeed * 0.8);
    while (car.forwardSpeed < v0) { car.input.throttle = 1; phys.update(STEP); }
    const z0 = car.pos.z, vs = car.forwardSpeed;
    car.input.throttle = 0;
    run(phys, 3);
    e.coast = { v0: vs, v3s: car.forwardSpeed, dist: car.pos.z - z0, gear: car.gear };
  }
  { // counter-steer: kick the tail out with a flick on dirt, then centre the wheel and hold the throttle
    const phys = createPhysics(flatMap({ surf: S.DIRT, size: 1200, n: 120 }));
    const car = phys.addVehicle(spec);
    car.reset(-450, -450, Math.PI / 4);
    while (car.forwardSpeed < 20) { car.input.throttle = 1; phys.update(STEP); }
    let maxB = 0;
    run(phys, 0.35, () => { car.input.steer = -0.7; car.input.throttle = 0.6; });
    run(phys, 0.5, () => { car.input.steer = 1; car.input.throttle = 0.6; maxB = Math.max(maxB, Math.abs(car.beta)); });
    let tRec = null, t = 0;
    run(phys, 4, () => { car.input.steer = 0; car.input.throttle = 0.6; t += STEP; maxB = Math.max(maxB, Math.abs(car.beta)); if (tRec === null && Math.abs(car.beta) < 0.087 && Math.abs(car.angVel.y) < 0.1) tRec = t; });
    e.counterSteer = { maxBeta: maxB, recoverT: tRec, finalBeta: car.beta, up: car.R[4] };
  }
  extras[id] = e;
}
write('extras.json', extras);

// ------------------------------------------------------------------ scripted trajectories (flat ground)
function scripted(id, surf) {
  const phys = createPhysics(flatMap({ surf, size: 1200, n: 120 }));
  const car = phys.addVehicle(VEHICLES[id], { player: true });
  car.reset(-450, -450, Math.PI / 4);
  const rows = [];
  for (let k = 0; k < 10 / STEP; k++) {
    const t = k * STEP;
    const inp = car.input;
    inp.handbrake = false; inp.brake = 0; inp.steer = 0; inp.throttle = 1;
    if (t >= 3 && t < 5) inp.steer = 1;
    else if (t >= 5 && t < 6) { inp.steer = -1; inp.throttle = 0.5; }
    else if (t >= 6 && t < 7) { inp.handbrake = t < 6.6; }
    else if (t >= 7 && t < 8.5) inp.throttle = -1;
    else if (t >= 8.5) inp.steer = 0.3;
    if (k % 15 === 0) rows.push([t, car.pos.x, car.pos.z, car.headingYaw(), Math.hypot(car.vel.x, car.vel.z), car.forwardSpeed, car.beta, car.gear, car.rpm].map(r6));
    phys.update(STEP);
  }
  rows.push([10, car.pos.x, car.pos.z, car.headingYaw(), Math.hypot(car.vel.x, car.vel.z), car.forwardSpeed, car.beta, car.gear, car.rpm].map(r6));
  return { cols: 't,x,z,heading,speed,forwardSpeed,beta,gear,rpm', rows };
}
const traj = {};
for (const id of VEHICLE_ORDER) traj[id] = { asphalt: scripted(id, S.ASPHALT), dirt: scripted(id, S.DIRT) };
write('trajectories.json', traj);

// ------------------------------------------------------------------ static obstacles (trees, rocks): head-on and offset hits
const OBST = [
  { name: 'tree', dx: 0, o: { r: 0.4, y0: -1, y1: 6, kind: 'wood' } },
  { name: 'treeOffset', dx: 0.6, o: { r: 0.4, y0: -1, y1: 6, kind: 'wood' } },
  { name: 'rock', dx: 0.3, o: { r: 1.6, y0: -2, y1: 2.5, kind: 'rock', shape: 'sphere' } },
  { name: 'outcrop', dx: 0, o: { r: 3, y0: -2, y1: 8, kind: 'rock' } },
];
const obst = {};
for (const id of VEHICLE_ORDER) {
  obst[id] = {};
  for (const sc of OBST) for (const v0 of [10, 20]) {
    const phys = createPhysics(flatMap({ surf: S.ASPHALT, size: 600, n: 240 }));
    const car = phys.addVehicle(VEHICLES[id], { player: true });
    phys.addObstacle({ x: sc.dx, z: 0, ...sc.o, y0: sc.o.y0 + 0.5, y1: sc.o.y1 + 0.5 });
    phys.resetCar(car, 0, -60, 0);
    let t = 0, tHit = null, ev = null, maxLat = 0, minSpeed = Infinity, vAfter = null, zAfter = null, up = 1;
    const evs = [];
    for (let k = 0; k < 8 / STEP; k++) {
      car.input.throttle = car.forwardSpeed < v0 ? 1 : 0.0;
      car.input.brake = 0;
      phys.update(STEP); t += STEP;
      for (const e of phys.events) if (e.type === 'obstacle') { if (tHit === null) { tHit = t; ev = e; } evs.push(e.intensity); }
      phys.events.length = 0;
      if (tHit !== null) { maxLat = Math.max(maxLat, Math.abs(car.pos.x - sc.dx)); minSpeed = Math.min(minSpeed, car.forwardSpeed); if (vAfter === null && t > tHit + 1) { vAfter = car.forwardSpeed; zAfter = car.pos.z; } up = Math.min(up, car.R[4]); }
    }
    obst[id][`${sc.name}@${v0}`] = { tHit, intensity: ev && ev.intensity, kind: ev && ev.kind, nEvents: evs.length, maxLat, minSpeed, vAfter, zAfter, zEnd: car.pos.z, speedEnd: car.forwardSpeed, up, headingEnd: car.headingYaw() };
  }
}
write('obstacles.json', obst);

// ------------------------------------------------------------------ real map (seed 11): thumb driver
const world = createWorld(11);
const road = world.loop, P = road.pts, nP = P.length;
const MU = [0, 1.05, 0.82, 0.66], DEC = [0, 9.5, 7.5, 5.5];
const thumbRuns = {};
let bbox = [Infinity, Infinity, -Infinity, -Infinity];
const SECONDS = 40;
for (const id of VEHICLE_ORDER) {
  const phys = createPhysics(world);
  const car = phys.addVehicle(VEHICLES[id], { player: true });
  car.assist = 1;
  let idx = world.spawn.idx;
  const p0 = P[idx];
  phys.resetCar(car, p0.x + p0.tz * 2.2, p0.z - p0.tx * 2.2, Math.atan2(p0.tx, p0.tz));
  let t = 0, dist = 0, offT = 0, maxOff = 0, flips = 0, wasUp = true, vmax = 0, vSum = 0, nS = 0;
  const rows = [];
  while (t < SECONDS) {
    let best = idx, bd = Infinity;
    for (let k = -5; k <= 30; k++) { const q = P[(idx + k + nP) % nP]; const d = (q.x - car.pos.x) ** 2 + (q.z - car.pos.z) ** 2; if (d < bd) { bd = d; best = idx + k; } }
    if (best > idx) dist += (best - idx) * 2;
    idx = (best + nP) % nP;
    const v = car.forwardSpeed;
    const look = Math.round((10 + Math.max(0, v) * 0.55) / 2);
    const q = P[(idx + look) % nP];
    const tx = q.x + q.tz * 2.0, tz = q.z - q.tx * 2.0;
    const err = wrap(Math.atan2(tx - car.pos.x, tz - car.pos.z) - car.headingYaw());
    car.input.steer = err > 0.06 ? 1 : err < -0.06 ? -1 : 0;
    let vReq = Infinity;
    for (let k = 2; k < 50; k += 2) {
      const a = P[(idx + k - 2 + nP) % nP], b = P[(idx + k + 2) % nP];
      const d = Math.abs(wrap(Math.atan2(b.tx, b.tz) - Math.atan2(a.tx, a.tz)));
      if (d < 1e-4) continue;
      const R = 8 / d, mu = MU[a.type];
      const vc = Math.sqrt(mu * 9.81 * R);
      vReq = Math.min(vReq, Math.sqrt(vc * vc + 2 * DEC[a.type] * Math.max(0, k * 2 - 6)));
    }
    car.input.throttle = v < 4 ? 1 : v > vReq + 1 || Math.abs(err) > 0.9 ? -1 : v > vReq - 1 || Math.abs(err) > 0.5 ? 0 : 1;
    car.input.brake = car.input.throttle === 0 ? 0.12 : 0;
    if (Math.round(t / STEP) % 30 === 0) rows.push([t, car.pos.x, car.pos.y, car.pos.z, car.headingYaw(), v, dist].map(r6));
    phys.update(STEP); t += STEP;
    const off = Math.sqrt(bd) - 4.2;
    if (off > 1) { offT += STEP; if (off > maxOff) maxOff = off; }
    const up = car.R[4] > 0.3; if (!up && wasUp) flips++; wasUp = up;
    vmax = Math.max(vmax, v); vSum += v; nS++;
    bbox = [Math.min(bbox[0], car.pos.x), Math.min(bbox[1], car.pos.z), Math.max(bbox[2], car.pos.x), Math.max(bbox[3], car.pos.z)];
  }
  thumbRuns[id] = { dist, offT, maxOff, flips, avgV: vSum / nS, vmax, rows, final: [car.pos.x, car.pos.y, car.pos.z].map(r6) };
}
write('thumb.json', thumbRuns);

// the window of the real map those runs used (all of `heights`, the rest only around the path)
{
  const { V, N, cell, half } = world;
  const pad = 60;
  const i0 = Math.max(0, Math.floor((bbox[0] - pad + half) / cell)), i1 = Math.min(N, Math.ceil((bbox[2] + pad + half) / cell));
  const j0 = Math.max(0, Math.floor((bbox[1] - pad + half) / cell)), j1 = Math.min(N, Math.ceil((bbox[3] + pad + half) / cell));
  const w = i1 - i0 + 1, h = j1 - j0 + 1;
  const rd = [], rt = [], gr = [];
  for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const k = j * V + i; rd.push(r6(world.roadDist[k])); rt.push(world.roadType[k]); gr.push(world.ground[k]); }
  write('map11.json', {
    N, V, cell, half, win: { i0, j0, w, h },
    heights: Array.from(world.heights, (v) => Number(v.toPrecision(9))),
    roadDist: rd, roadType: rt.join(''), ground: gr.join(''),
    loop: P.map((p) => [p.x, p.z, p.tx, p.tz, p.type].map((v) => Number(v.toPrecision(9)))),
    spawn: world.spawn, bbox,
  });
}
console.log('vehicle golden written to', out);
