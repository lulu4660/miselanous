# Hors Piste — Rust

Rust port of `../hors-piste` (Three.js), in progress. The JS game stays the reference ("oracle")
until this one reaches parity.

- `sim/` — `hp-sim`: world generation, physics (rapier3d), vehicles, AI. Pure Rust, no rendering,
  tested natively with `cargo test -p hp-sim` against golden data dumped from the JS game (`golden/`).
- `game/` — the Bevy 0.20 app (rendering, camera, effects), built for the browser (WebAssembly).
- `web/` — the page that loads the game: compressed wasm (`.wasm.gz`, decompressed in the browser),
  and the HTML/CSS interface (touch controls, HUD, garage, credits) kept as a thin JS layer.

Two builds: WebGPU when the browser offers it, WebGL2 otherwise (Bevy picks one backend at compile time).
