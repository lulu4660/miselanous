//! What the vehicles and the physics need to know about the ground (the JS `map` object:
//! `heightAt`, `normalAt`, `surfaceAt`). `world::World` implements it; tests can use `Flat`.

/// Surface ids, same values as `S` in `../hors-piste/src/vehicles.js`.
pub type Surface = u8;

pub trait Ground {
    /// Terrain height at (x, z), same triangulation as the render mesh.
    fn height_at(&self, x: f32, z: f32) -> f32;
    /// Unit normal and height at (x, z).
    fn normal_at(&self, x: f32, z: f32) -> ([f32; 3], f32);
    /// Surface id at (x, z) (road surface on the carriageway, else the ground's).
    fn surface_at(&self, x: f32, z: f32) -> Surface;
}

/// A flat plane at height 0 with one surface (tests).
pub struct Flat(pub Surface);
impl Ground for Flat {
    fn height_at(&self, _x: f32, _z: f32) -> f32 { 0.0 }
    fn normal_at(&self, _x: f32, _z: f32) -> ([f32; 3], f32) { ([0.0, 1.0, 0.0], 0.0) }
    fn surface_at(&self, _x: f32, _z: f32) -> Surface { self.0 }
}
