//! Hors Piste simulation (no rendering): world generation, physics, vehicles, AI.
//! Ported from the JS game in `../hors-piste/src`, which stays the reference: `golden/` holds
//! data dumped from it and the tests in `sim/tests` compare against it.

pub mod ground;
pub mod noise;
pub mod world;
pub mod vehicles;
pub mod physics;
pub mod scenery;
pub mod vehicle;

pub use ground::Ground;
