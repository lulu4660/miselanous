//! Le pont entre l'application Android et symplect3d, qui n'est pas modifié.

pub mod promenade;
pub mod rendu;

#[cfg(target_os = "android")]
mod android;
