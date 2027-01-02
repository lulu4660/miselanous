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

/// Le symétrique à gauche : les deux côtés du corps sont pareils.
fn a_gauche(p: Vec3) -> Vec3 {
    Vec3::new(p.x.abs(), p.y, p.z)
}

/// Un tronc de femme adulte : cage, taille, bassin, poitrine, fesses, épaules et cou.
/// `tendu` est la distance sur laquelle un tissu passe d'un sein à l'autre, ou d'une fesse à
/// l'autre, sans suivre le creux.
fn buste(p: Vec3, tendu: f32) -> f32 {
    let g = a_gauche(p);
    let boule = |c: Vec3, r: Vec3| ellipsoide(g, c, r);
    // Les deux côtés se rejoignent sans pli au milieu.
    let paire = |c: Vec3, r: Vec3| {
        let autre = ellipsoide(g, miroir(c, -1.0), r);
        op_smooth_union(boule(c, r), autre, tendu)
    };
    let cage = boule(
        Vec3::new(0.0, 1.265, -0.006),
        Vec3::new(0.141, 0.190, 0.098),
    );
    let taille = boule(Vec3::new(0.0, 1.09, 0.0), Vec3::new(0.119, 0.15, 0.085));
    let bassin = boule(
        Vec3::new(0.0, 0.935, -0.004),
        Vec3::new(0.168, 0.125, 0.102),
    );
    let ventre = boule(Vec3::new(0.0, 1.0, 0.045), Vec3::new(0.095, 0.095, 0.058));
    let fesses = paire(
        Vec3::new(0.070, 0.897, -0.062),
        Vec3::new(0.082, 0.086, 0.076),
    );
    let seins = paire(
        Vec3::new(0.071, 1.258, 0.072),
        Vec3::new(0.062, 0.066, 0.061),
    );
    let barre = Vec3::new(0.118, 1.388, -0.006);
    let epaules = membre(p, barre, miroir(barre, -1.0), [0.046; 2]);
    let cou = membre(
        p,
        Vec3::new(0.0, 1.38, -0.008),
        Vec3::new(0.0, 1.56, 0.004),
        [0.056, 0.045],
    );
    let milieu = op_smooth_union(op_smooth_union(cage, taille, 0.08), bassin, 0.10);
    let bas = op_smooth_union(op_smooth_union(milieu, ventre, 0.05), fesses, 0.035);
    let haut = op_smooth_union(bas, op_smooth_union(epaules, cou, 0.055), 0.07);
    op_smooth_union(haut, seins, 0.015 + 0.5 * tendu)
}

fn tronc(p: Vec3, tendu: f32) -> f32 {
    let tete = ellipsoide(
        p,
        Vec3::new(0.0, 1.64, 0.012),
        Vec3::new(0.076, 0.112, 0.092),
    );
    op_smooth_union(buste(p, tendu), tete, 0.03)
}

/// Bras, avant-bras avec la main, cuisse, tibia et pied du côté gauche.
fn membres_gauches(p: Vec3) -> [f32; 5] {
    let doigts = POIGNET + (POIGNET - COUDE).normalize() * 0.13 + Vec3::Z * 0.01;
    let avant_bras = membre(p, COUDE, POIGNET, [0.038, 0.027]);
    let mollet = ellipsoide(
        p,
        Vec3::new(0.099, 0.37, -0.016),
        Vec3::new(0.050, 0.115, 0.052),
    );
    let main = membre(p, POIGNET, doigts, [0.03, 0.022]);
    [
        membre(p, EPAULE, COUDE, [0.048, 0.038]),
        op_smooth_union(avant_bras, main, 0.02),
        membre(p, HANCHE, GENOU, [0.087, 0.056]),
        op_smooth_union(membre(p, GENOU, CHEVILLE, [0.053, 0.038]), mollet, 0.03),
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
        tronc(p, 0.03),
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

/// Le corps dessiné sous la jupe et la veste, un peu rentré, avec les bottes.
pub fn corps_visible(p: Vec3) -> f32 {
    let g = a_gauche(p);
    let membres = membres_gauches(g);
    let tige = membre(g, Vec3::new(0.0975, 0.25, -0.004), CHEVILLE, [0.056, 0.049]).max(g.y - 0.25);
    // Le corps de la simulation est plus grossier : rester en dessous évite tout affleurement.
    let rentre = 0.002 + 0.005 * smoothstep(0.35, 0.5, p.y);
    let jambes = op_smooth_union(membres[2], membres[3], 0.02) + rentre;
    let bottes = op_smooth_union(botte(g), tige, 0.03);
    (buste(p, 0.03) + 0.004).min(jambes).min(bottes)
}

/// Positif là où ce corps est caché pour de bon : les hanches, et le cou sous l'écharpe.
pub fn corps_cache(p: Vec3) -> f32 {
    (1.0 - p.y).min(p.y - 0.84).max(p.y - 1.47)
}

/// Une main détendue et son avant-bras, qui finit dans la manche.
pub fn main_gauche(p: Vec3) -> f32 {
    let axe = (POIGNET - COUDE).normalize();
    // Le pouce est devant ; les doigts se plient vers la cuisse.
    let (large, pli) = (Vec3::Z, Vec3::new(-axe.y, axe.x, 0.0).normalize() * -1.0);
    let lieu = |long: f32, l: f32, e: f32| POIGNET + axe * long + large * l + pli * e;
    let q = p - lieu(0.048, 0.0, 0.0);
    let paume = ellipsoide(
        Vec3::new(q.dot(pli), q.dot(axe), q.dot(large)),
        Vec3::ZERO,
        Vec3::new(0.0155, 0.052, 0.037),
    );
    let mut main = op_smooth_union(membre(p, COUDE, POIGNET, [0.036, 0.0235]), paume, 0.022);
    for (l, long) in [
        (0.0265, 0.064),
        (0.0088, 0.072),
        (-0.0088, 0.066),
        (-0.0255, 0.051),
    ] {
        let base = lieu(0.078 - 9.0 * l * l, l, 0.002);
        let milieu = base + axe * (0.55 * long) + pli * 0.006 + large * (0.10 * l);
        let bout = milieu + axe * (0.45 * long) + pli * 0.016;
        let doigt = op_smooth_union(
            membre(p, base, milieu, [0.0086, 0.0078]),
            membre(p, milieu, bout, [0.0078, 0.0066]),
            0.003,
        );
        main = op_smooth_union(main, doigt, 0.006);
    }
    let coude = lieu(0.052, 0.045, 0.010);
    let pouce = op_smooth_union(
        membre(p, lieu(0.016, 0.018, 0.004), coude, [0.0125, 0.0095]),
        membre(p, coude, lieu(0.084, 0.052, 0.018), [0.0095, 0.0075]),
        0.003,
    );
    op_smooth_union(main, pouce, 0.010)
}

/// Positif dans la manche, où l'avant-bras ne se voit plus.
pub fn main_cachee(p: Vec3) -> f32 {
    0.11 - (p - COUDE).dot((POIGNET - COUDE).normalize())
}

/// Un pull fin et ajusté.
pub fn pull(p: Vec3) -> f32 {
    let g = a_gauche(p);
    let manche = op_smooth_union(
        membre(g, EPAULE, COUDE, [0.055, 0.046]),
        membre(g, COUDE, POIGNET, [0.046, 0.034]),
        0.02,
    );
    let long = (g - COUDE).dot((POIGNET - COUDE).normalize());
    let manche = manche.max(long - 0.262);
    // Il flotte un peu plus en bas, pour passer par-dessus le pantalon.
    let ample = 0.009 + 0.011 * smoothstep(1.07, 0.96, p.y);
    let corps = op_smooth_union(buste(p, 0.075) - ample, manche, 0.035);
    // L'ourlet et les poignets sont resserrés par des côtes.
    let cotes = smoothstep(0.985, 0.972, p.y).max(smoothstep(0.222, 0.232, long));
    (corps + 0.0025 * cotes).max(OURLET - p.y).max(p.y - 1.47)
}
pub const OURLET: f32 = 0.945;

/// Un pantalon droit, du haut des hanches aux bottines.
pub fn pantalon(p: Vec3) -> f32 {
    let g = a_gauche(p);
    let cuisse = membre(g, HANCHE, GENOU, [0.0905, 0.064]);
    let bas = membre(g, GENOU, Vec3::new(0.1, 0.10, -0.012), [0.064, 0.063]);
    let jambe = op_smooth_union(cuisse, bas, 0.03);
    let autre = miroir(g, -1.0);
    let autre = membre(autre, HANCHE, GENOU, [0.0905, 0.064]);
    let bassin = buste(p, 0.045) - 0.004;
    let tout = op_smooth_union(bassin, op_smooth_union(jambe, autre, 0.012), 0.035);
    tout.max(p.y - 1.03).max(0.085 - p.y)
}

/// Les bottines qui dépassent du pantalon.
pub fn bottines(p: Vec3) -> f32 {
    let g = a_gauche(p);
    let tige = membre(g, Vec3::new(0.099, 0.17, -0.006), CHEVILLE, [0.046, 0.047]);
    op_smooth_union(botte(g), tige, 0.03)
}

/// Pull, pantalon et bottines d'un seul tenant : ils suivent le corps sans simulation.
pub fn ajuste(p: Vec3) -> f32 {
    pull(p).min(pantalon(p)).min(bottines(p))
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

/// Plus une partie est proche, plus son os compte. Un `flou` plus grand, en m, étale les plis
/// des genoux et des coudes.
pub fn poids(os: &Skeleton, points: &[Vec3], flou: f32) -> Res<SkinWeights> {
    let lignes = points.iter().map(|&p| {
        let (tronc, membres) = morceaux(p);
        let proche = membres.iter().fold(tronc, |a, &b| a.min(b));
        let pres = |d: f32| (1.0 - (d - proche) / flou).max(0.0);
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
    [
        tronc(p, 0.08) - 0.014,
        manche(p).min(manche(miroir(p, -1.0))),
    ]
}

pub fn veste(p: Vec3) -> f32 {
    let [tronc, manches] = veste_parties(p);
    op_smooth_union(tronc, manches, 0.03)
}

/// Positif où la veste est ouverte : sous l'ourlet, au cou, après les poignets et devant.
pub fn veste_ouverte(p: Vec3) -> f32 {
    let [tronc, manches] = veste_parties(p);
    let ourlet = (1.07 - p.y).min(manches - tronc);
    // L'encolure reste sous l'écharpe et ne touche pas au dessus des épaules.
    let q = p - Vec3::new(0.0, 1.475, 0.012);
    let autour = 0.090 - q.x.hypot(q.z);
    let cou = (0.085 - q.length()).max((p.y - 1.45).min(autour));
    let g = miroir(p, p.x.signum());
    let poignet = (g - COUDE).dot((POIGNET - COUDE).normalize()) - 0.19;
    let devant = (0.007 - p.x.abs()).min(p.z);
    ourlet.max(cou).max(poignet).max(devant)
}

/// Une jupe évasée sous le genou.
pub fn jupe(p: Vec3) -> f32 {
    let hanches = 0.183 - 0.05 * smoothstep(0.92, 1.05, p.y);
    let rayon = hanches + 0.30 * (0.92 - p.y).max(0.0);
    let cone = (p.x * p.x + 1.44 * p.z * p.z).sqrt() - rayon;
    // La ceinture suit la taille, et le tissu passe à l'écart des hanches et des fesses.
    op_smooth_union(cone, buste(p, 0.08) - 0.010, 0.03)
}

pub fn jupe_ouverte(p: Vec3) -> f32 {
    (p.y - 1.05).max(0.47 - p.y)
}
