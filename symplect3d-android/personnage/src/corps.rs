//! Le corps, le visage et les vêtements, en fonctions de distance.
//!
//! Le corps simple (`trunk`, `left_limbs`), la veste et la jupe sont adaptés de l'exemple
//! `dressed_mannequin` de symplect3d v0.6.1, licence MIT, Copyright (c) 2026 tuzumi minami.

use symplect3d::glam::Vec3;
use symplect3d::math::smoothstep;
use symplect3d::sdf::op_smooth_union;
use symplect3d::skinning::{Skeleton, SkinWeights};

use crate::marche::*;

pub fn ellipsoide(p: Vec3, centre: Vec3, rayons: Vec3) -> f32 {
    let q = (p - centre) / rayons;
    let pente = (q / rayons).length().max(1e-6);
    q.length() * (q.length() - 1.0) / pente
}

/// Un membre dont le rayon change régulièrement d'un bout à l'autre.
pub fn membre(p: Vec3, a: Vec3, b: Vec3, rayons: [f32; 2]) -> f32 {
    let v = b - a;
    let t = ((p - a).dot(v) / v.length_squared()).clamp(0.0, 1.0);
    (p - a - v * t).length() - (rayons[0] + (rayons[1] - rayons[0]) * t)
}

fn buste(p: Vec3) -> f32 {
    let torse = ellipsoide(p, Vec3::new(0.0, 1.27, 0.0), Vec3::new(0.155, 0.19, 0.105));
    let taille = ellipsoide(p, Vec3::new(0.0, 1.08, 0.0), Vec3::new(0.118, 0.16, 0.088));
    let hanches = ellipsoide(p, Vec3::new(0.0, 0.92, 0.0), Vec3::new(0.16, 0.125, 0.108));
    let barre = Vec3::new(0.115, 1.385, 0.0);
    let epaules = membre(p, barre, miroir(barre, -1.0), [0.05; 2]);
    let cou = membre(
        p,
        Vec3::Y * 1.38,
        Vec3::new(0.0, 1.56, 0.004),
        [0.055, 0.045],
    );
    let bas = op_smooth_union(op_smooth_union(torse, taille, 0.09), hanches, 0.09);
    op_smooth_union(bas, op_smooth_union(epaules, cou, 0.05), 0.07)
}

fn tronc(p: Vec3) -> f32 {
    let tete = ellipsoide(
        p,
        Vec3::new(0.0, 1.64, 0.012),
        Vec3::new(0.076, 0.112, 0.092),
    );
    op_smooth_union(buste(p), tete, 0.03)
}

/// Bras, avant-bras avec la main, cuisse, tibia et pied du côté gauche.
fn membres_gauches(p: Vec3) -> [f32; 5] {
    let doigts = POIGNET + (POIGNET - COUDE).normalize() * 0.13 + Vec3::Z * 0.01;
    let avant_bras = membre(p, COUDE, POIGNET, [0.04, 0.028]);
    let main = membre(p, POIGNET, doigts, [0.03, 0.022]);
    [
        membre(p, EPAULE, COUDE, [0.05, 0.041]),
        op_smooth_union(avant_bras, main, 0.02),
        membre(p, HANCHE, GENOU, [0.083, 0.057]),
        membre(p, GENOU, CHEVILLE, [0.056, 0.042]),
        botte(p),
    ]
}

/// Le pied chaussé, à plat sur le sol.
fn botte(p: Vec3) -> f32 {
    let avant = ellipsoide(
        p,
        Vec3::new(0.106, 0.046, 0.052),
        Vec3::new(0.044, 0.056, 0.108),
    );
    let talon = ellipsoide(
        p,
        Vec3::new(0.1, 0.05, -0.02),
        Vec3::new(0.038, 0.062, 0.046),
    );
    op_smooth_union(avant, talon, 0.03).max(-p.y)
}

fn morceaux(p: Vec3) -> (f32, [f32; 10]) {
    let [g, d] = [1.0, -1.0].map(|cote| membres_gauches(miroir(p, cote)));
    (
        tronc(p),
        std::array::from_fn(|i| if i < 5 { g[i] } else { d[i - 5] }),
    )
}

fn assembler(tronc: f32, m: &[f32; 10]) -> f32 {
    let mut distance = tronc;
    for i in [0, 5] {
        let bras = op_smooth_union(m[i], m[i + 1], 0.02);
        let jambe = op_smooth_union(op_smooth_union(m[i + 2], m[i + 3], 0.02), m[i + 4], 0.025);
        distance = op_smooth_union(op_smooth_union(distance, bras, 0.035), jambe, 0.035);
    }
    distance
}

/// Le corps contre lequel les vêtements sont simulés.
pub fn corps(p: Vec3) -> f32 {
    let (tronc, membres) = morceaux(p);
    assembler(tronc, &membres)
}

/// Le corps dessiné : rentré sous les vêtements, avec des mains et des tiges de bottes.
pub fn corps_visible(p: Vec3) -> f32 {
    let g = miroir(p, if p.x < 0.0 { -1.0 } else { 1.0 });
    let (_, membres) = morceaux(p);
    let axe = (POIGNET - COUDE).normalize();
    let paume = ellipsoide(
        g,
        POIGNET + axe * 0.055 + Vec3::Z * 0.004,
        Vec3::new(0.021, 0.05, 0.036),
    );
    let doigts = ellipsoide(
        g,
        POIGNET + axe * 0.115 + Vec3::Z * 0.012,
        Vec3::new(0.017, 0.052, 0.031),
    );
    let pouce = membre(
        g,
        POIGNET + axe * 0.03 + Vec3::Z * 0.02,
        POIGNET + axe * 0.085 + Vec3::Z * 0.048,
        [0.013, 0.0095],
    );
    let bras = op_smooth_union(
        membre(g, COUDE, POIGNET, [0.037, 0.025]),
        op_smooth_union(op_smooth_union(paume, doigts, 0.02), pouce, 0.012),
        0.018,
    );
    let tige = membre(g, Vec3::new(0.0975, 0.25, -0.004), CHEVILLE, [0.056, 0.049]).max(g.y - 0.25);
    // Sous la jupe, les jambes rentrent un peu : le corps de la simulation est plus grossier.
    let rentre = 0.002 + 0.005 * smoothstep(0.35, 0.5, p.y);
    let jambes =
        op_smooth_union(membres[2].min(membres[7]), membres[3].min(membres[8]), 0.02) + rentre;
    let bottes = op_smooth_union(botte(g), tige, 0.03);
    (buste(p) + 0.003).min(bras).min(jambes).min(bottes)
}

/// Positif là où le corps dessiné est caché pour de bon : bras dans les manches, hanches,
/// et cou sous l'écharpe.
pub fn corps_cache(p: Vec3) -> f32 {
    let g = miroir(p, if p.x < 0.0 { -1.0 } else { 1.0 });
    let long = (g - COUDE).dot((POIGNET - COUDE).normalize());
    let manche = (0.11 - long).min(membre(g, COUDE, POIGNET, [0.05, 0.09]) * -1.0);
    let hanches = (1.0 - p.y).min(p.y - 0.84).min(0.2 - g.x);
    manche.max(hanches).max(p.y - 1.47)
}

pub fn crane(p: Vec3) -> f32 {
    let g = Vec3::new(p.x.abs(), p.y, p.z);
    let boite = ellipsoide(
        p,
        Vec3::new(0.0, 1.668, -0.004),
        Vec3::new(0.072, 0.092, 0.090),
    );
    let machoire = ellipsoide(
        p,
        Vec3::new(0.0, 1.598, 0.026),
        Vec3::new(0.050, 0.062, 0.058),
    );
    let joues = ellipsoide(
        g,
        Vec3::new(0.030, 1.622, 0.046),
        Vec3::new(0.032, 0.034, 0.034),
    );
    let nez = membre(
        p,
        Vec3::new(0.0, 1.650, 0.082),
        Vec3::new(0.0, 1.622, 0.097),
        [0.005, 0.0095],
    );
    let oreille = ellipsoide(
        g,
        Vec3::new(0.071, 1.632, -0.002),
        Vec3::new(0.009, 0.026, 0.016),
    );
    let levres = ellipsoide(
        p,
        Vec3::new(0.0, 1.590, 0.077),
        Vec3::new(0.020, 0.0085, 0.009),
    );
    let cou = membre(p, Vec3::Y * 1.40, Vec3::new(0.0, 1.58, 0.0), [0.054, 0.046]);
    let tete = op_smooth_union(op_smooth_union(boite, machoire, 0.05), joues, 0.03);
    let tete = op_smooth_union(op_smooth_union(tete, nez, 0.014), levres, 0.01);
    op_smooth_union(op_smooth_union(tete, oreille, 0.008), cou, 0.03)
}

/// Un carré court, avec une raie de côté et le visage dégagé.
pub fn cheveux(p: Vec3) -> f32 {
    let calotte = ellipsoide(
        p,
        Vec3::new(0.0, 1.676, -0.014),
        Vec3::new(0.088, 0.101, 0.101),
    );
    let carre = ellipsoide(
        p,
        Vec3::new(0.0, 1.615, -0.030),
        Vec3::new(0.092, 0.095, 0.078),
    );
    let masse = op_smooth_union(calotte, carre, 0.03);
    // La frange descend d'un côté du front.
    let front = 1.694 + 0.25 * (p.x + 0.02).abs().min(0.09) - 0.35 * (p.x - 0.01).abs().max(0.045);
    let visage = (p.z - 0.022 - 0.25 * (p.y - 1.62).max(0.0)).min(front - p.y);
    masse.max(visage).max(1.545 - p.y)
}

pub fn tete(p: Vec3) -> f32 {
    crane(p).min(cheveux(p))
}

/// Les deux tours de l'écharpe autour du cou.
pub fn col(p: Vec3) -> f32 {
    let tour = |centre: Vec3, grand: [f32; 2], petit: f32, pente: f32| {
        let q = p - centre;
        let y = q.y - pente * q.z;
        let angle = f32::atan2(q.x, q.z);
        let pli = 0.0025 * (9.0 * angle + 60.0 * y).sin();
        let bord = (q.x * q.x + (q.z * grand[0] / grand[1]).powi(2)).sqrt() - grand[0];
        (bord * bord + y * y * 0.75).sqrt() - petit + pli
    };
    let bas = tour(Vec3::new(0.0, 1.462, 0.008), [0.083, 0.084], 0.030, -0.25);
    let haut = tour(Vec3::new(0.0, 1.498, 0.008), [0.072, 0.072], 0.023, -0.10);
    op_smooth_union(bas, haut, 0.008)
}

/// Plus une partie est proche, plus son os compte.
pub fn poids(os: &Skeleton, points: &[Vec3]) -> Res<SkinWeights> {
    let lignes = points.iter().map(|&p| {
        let (tronc, membres) = morceaux(p);
        let proche = membres.iter().fold(tronc, |a, &b| a.min(b));
        let pres = |d: f32| (1.0 - (d - proche) / 0.04).max(0.0);
        let haut = smoothstep(1.0, 1.15, p.y);
        let tete = smoothstep(1.46, 1.55, p.y);
        let mut ligne = vec![
            (BASSIN, pres(tronc) * (1.0 - haut)),
            (BUSTE, pres(tronc) * haut * (1.0 - tete)),
            (TETE, pres(tronc) * tete),
        ];
        ligne.extend((0..10).map(|i| (GAUCHE + i, pres(membres[i]))));
        ligne
    });
    Ok(SkinWeights::normalize(os, lignes.collect(), 4)?)
}

/// Le tronc ajusté et les manches larges d'une veste courte.
fn veste_parties(p: Vec3) -> [f32; 2] {
    let manche = |p: Vec3| {
        let coude = COUDE - Vec3::X * 0.012;
        let bout = coude + (POIGNET - Vec3::X * 0.008 - coude) * 1.4;
        let haut = membre(p, EPAULE, coude, [0.062, 0.066]);
        op_smooth_union(haut, membre(p, coude, bout, [0.066, 0.062]), 0.02)
    };
    [tronc(p) - 0.014, manche(p).min(manche(miroir(p, -1.0)))]
}

pub fn veste(p: Vec3) -> f32 {
    let [tronc, manches] = veste_parties(p);
    op_smooth_union(tronc, manches, 0.03)
}

/// Positif où la veste est ouverte : sous l'ourlet, au cou, après les poignets et devant.
pub fn veste_ouverte(p: Vec3) -> f32 {
    let [tronc, manches] = veste_parties(p);
    let ourlet = (1.07 - p.y).min(manches - tronc);
    let cou = (0.085 - (p - Vec3::new(0.0, 1.475, 0.012)).length()).max(p.y - 1.45);
    let g = miroir(p, p.x.signum());
    let poignet = (g - COUDE).dot((POIGNET - COUDE).normalize()) - 0.19;
    let devant = (0.007 - p.x.abs()).min(p.z);
    ourlet.max(cou).max(poignet).max(devant)
}

/// Une jupe évasée sous le genou.
pub fn jupe(p: Vec3) -> f32 {
    let hanches = 0.183 - 0.05 * smoothstep(0.92, 1.05, p.y);
    let rayon = hanches + 0.30 * (0.92 - p.y).max(0.0);
    (p.x * p.x + 1.44 * p.z * p.z).sqrt() - rayon
}

pub fn jupe_ouverte(p: Vec3) -> f32 {
    (p.y - 1.05).max(0.47 - p.y)
}
