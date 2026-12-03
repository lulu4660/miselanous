// Converts the JS game's generated asset modules (licensed models, see ../hors-piste/assets/CREDITS.md)
// into files the Rust game embeds: a JSON manifest + one binary blob per set, and the textures as
// image files. Geometry arrays are copied byte for byte (little endian, as in the JS modules):
// positions/uv f32, normals i8 (normalised), vertex colours u8 (sqrt-encoded linear), indices u16/u32.
// node tools/export-assets.mjs   (from jeux/hors-piste-rs)
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
const root = resolve(import.meta.dirname, '..');
const js = resolve(root, '../hors-piste/src/assets');
const out = resolve(root, 'game/assets');
mkdirSync(resolve(out, 'tex'), { recursive: true });
const { TEXTURES, CAR_ASSETS, CREDITS } = await import(resolve(js, 'cars.gen.js'));
const { PROP_ASSETS, PROP_CREDITS } = await import(resolve(js, 'props.gen.js'));

function blobWriter() {
  const chunks = []; let len = 0;
  return {
    add(b64) { // returns [offset, byteLength], 4-byte aligned
      const buf = Buffer.from(b64, 'base64');
      const pad = (4 - (len % 4)) % 4;
      if (pad) { chunks.push(Buffer.alloc(pad)); len += pad; }
      const off = len; chunks.push(buf); len += buf.length;
      return [off, buf.length];
    },
    bytes: () => Buffer.concat(chunks),
  };
}

const texFiles = TEXTURES.map((uri, i) => {
  const m = uri.match(/^data:image\/(jpeg|png);base64,(.*)$/);
  if (!m) throw new Error('texture ' + i + ' is not a jpeg/png data URI');
  const name = `tex/${i}.${m[1] === 'jpeg' ? 'jpg' : 'png'}`;
  writeFileSync(resolve(out, name), Buffer.from(m[2], 'base64'));
  return name;
});

const cb = blobWriter();
const cars = {};
for (const [id, A] of Object.entries(CAR_ASSETS)) {
  cars[id] = {
    mats: A.mats, wheels: A.wheels, bounds: A.bounds,
    parts: A.parts.map((p) => ({ slot: p.slot, mat: p.mat, n: p.n, i32: !!p.i32, pos: cb.add(p.pos), nrm: cb.add(p.nrm), uv: cb.add(p.uv), idx: cb.add(p.idx) })),
  };
}
writeFileSync(resolve(out, 'cars.bin'), cb.bytes());
writeFileSync(resolve(out, 'cars.json'), JSON.stringify({ textures: texFiles, cars }));

const pb = blobWriter();
const props = {};
for (const [kind, list] of Object.entries(PROP_ASSETS)) {
  props[kind] = list.map((p) => ({ name: p.name, h: p.h, w: p.w, n: p.n, i32: !!p.i32, pos: pb.add(p.pos), nrm: pb.add(p.nrm), col: pb.add(p.col), idx: pb.add(p.idx) }));
}
writeFileSync(resolve(out, 'props.bin'), pb.bytes());
writeFileSync(resolve(out, 'props.json'), JSON.stringify(props));
writeFileSync(resolve(out, 'credits.json'), JSON.stringify([...CREDITS, ...PROP_CREDITS], null, 1));
console.log('textures', texFiles.length, 'cars.bin', cb.bytes().length, 'props.bin', pb.bytes().length);
