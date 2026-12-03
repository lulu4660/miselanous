//! Car paint: the livery colour (StandardMaterial base, clearcoat) plus twin rally stripes in the
//! livery's second colour and a dirt line rising from the sills, as in the JS game. The mesh
//! carries (lateral x, height above the body floor) in UV_1 for both.
use bevy::{
    asset::embedded_asset,
    pbr::{ExtendedMaterial, MaterialExtension},
    prelude::*,
    render::render_resource::AsBindGroup,
    shader::ShaderRef,
};

pub type PaintMaterial = ExtendedMaterial<StandardMaterial, PaintExt>;

#[derive(Asset, AsBindGroup, Reflect, Debug, Clone)]
pub struct PaintExt {
    /// rgb stripe colour, w: 1 = stripes on
    #[uniform(100)]
    pub stripe: Vec4,
    /// rgb dirt colour (linear), w: dirt amount 0..1
    #[uniform(100)]
    pub dirt: Vec4,
    /// x: stripe inner edge, y: outer edge (m from the centre line), z, w: unused
    #[uniform(100)]
    pub params: Vec4,
}

impl PaintExt {
    pub fn new(secondary: Option<Color>, _floor: f32) -> Self {
        let s = secondary.map(|c| c.to_linear()).unwrap_or(LinearRgba::BLACK);
        Self {
            stripe: Vec4::new(s.red, s.green, s.blue, if secondary.is_some() { 1.0 } else { 0.0 }),
            dirt: Vec4::new(0.26, 0.15, 0.07, 0.0),
            params: Vec4::new(0.07, 0.21, 0.0, 0.0),
        }
    }
}

impl MaterialExtension for PaintExt {
    fn fragment_shader() -> ShaderRef {
        "embedded://hors_piste/shaders/paint.wesl".into()
    }
}

pub struct PaintPlugin;
impl Plugin for PaintPlugin {
    fn build(&self, app: &mut App) {
        embedded_asset!(app, "shaders/paint.wesl");
        app.add_plugins(MaterialPlugin::<PaintMaterial>::default());
    }
}
