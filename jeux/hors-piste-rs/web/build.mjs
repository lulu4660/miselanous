// Bundles the interface (web/src/ui.js + the JS game's input/vehicle modules) into the page,
// and lays out the artifact: dist/index.html + dist/pkg/{gl,gpu}/{hp.js,hp.wasm.gz}.
// node web/build.mjs   (after tools/build-web.sh)
import * as esbuild from '../tools/node_modules/esbuild/lib/main.js';
import { readFileSync, writeFileSync, mkdirSync, cpSync, existsSync, rmSync } from 'node:fs';
import { resolve } from 'node:path';
const here = import.meta.dirname, dist = resolve(here, 'dist');
const res = await esbuild.build({
  entryPoints: [resolve(here, 'src/ui.js')], bundle: true, format: 'esm', write: false, minify: true,
  target: ['es2022', 'safari16'], legalComments: 'none', loader: { '.json': 'json' },
  external: ['./pkg/*'],
});
const js = res.outputFiles[0].text.replace(/<\/script/gi, '<\\/script');
const page = readFileSync(resolve(here, 'src/template.html'), 'utf8').replace('<!--BUNDLE-->', () => `<script type="module">${js}</script>`);
rmSync(dist, { recursive: true, force: true });
mkdirSync(dist, { recursive: true });
writeFileSync(resolve(dist, 'index.html'), page);
for (const b of ['gl', 'gpu']) if (existsSync(resolve(here, 'pkg', b))) cpSync(resolve(here, 'pkg', b), resolve(dist, 'pkg', b), { recursive: true });
// local full-document wrapper (the artifact host adds the document skeleton itself)
writeFileSync(resolve(dist, 'play.html'), `<!doctype html>\n<html lang="fr">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover, user-scalable=no">\n</head>\n<body>\n${page}\n</body>\n</html>\n`);
console.log(`dist/index.html ${(page.length / 1024).toFixed(1)} KB`);
