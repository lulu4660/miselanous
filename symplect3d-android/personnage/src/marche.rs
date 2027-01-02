//! Le squelette et sa marche : le bassin et le buste suivent `Gait`, les pieds sont posés au
//! sol et les jambes s'y adaptent. Tout est dans un repère qui avance avec le personnage.

use std::error::Error;
use std::f32::consts::TAU;

use symplect3d::gait::{Gait, GaitConfig};
use symplect3d::glam::{Quat, Vec3};
use symplect3d::skinning::{BonePose, Skeleton};

pub type Res<T> = Result<T, Box<dyn Error>>;

/// Images d'une foulée (deux pas), à 30 par seconde.
pub const IMAGES: usize = 32;
pub const FOULEE_S: f32 = IMAGES as f32 / 30.0;
pub const FOULEE_M: f32 = 1.05;

// Articulations du côté gauche en m. Le personnage regarde vers Z, sa gauche est en X positif.
pub const NOMBRIL: Vec3 = Vec3::new(0.0, 1.06, 0.0);
pub const NUQUE: Vec3 = Vec3::new(0.0, 1.47, 0.0);
pub const EPAULE: Vec3 = Vec3::new(0.165, 1.39, 0.0);
pub const COUDE: Vec3 = Vec3::new(0.262, 1.13, 0.0);
pub const POIGNET: Vec3 = Vec3::new(0.348, 0.89, 0.015);
pub const HANCHE: Vec3 = Vec3::new(0.085, 0.9, 0.0);
pub const GENOU: Vec3 = Vec3::new(0.095, 0.5, 0.0);
pub const CHEVILLE: Vec3 = Vec3::new(0.1, 0.1, -0.01);

pub const BASSIN: usize = 0;
pub const BUSTE: usize = 1;
pub const TETE: usize = 2;
pub const GAUCHE: usize = 3;
pub const MEMBRES: [(Vec3, usize); 5] = [
    (EPAULE, BUSTE),
    (COUDE, GAUCHE),
    (HANCHE, BASSIN),
    (GENOU, GAUCHE + 2),
    (CHEVILLE, GAUCHE + 3),
];

/// Part de la foulée où un pied touche le sol.
const APPUI: f32 = 0.62;
/// Avance de la cheville sur le bassin quand le talon se pose.
const POSE_Z: f32 = 0.29;
/// Le talon et l'avant du pied sous la cheville.
const TALON: Vec3 = Vec3::new(0.0, -0.1, -0.05);
const AVANT: Vec3 = Vec3::new(0.0, -0.1, 0.11);

pub fn miroir(p: Vec3, cote: f32) -> Vec3 {
    Vec3::new(p.x * cote, p.y, p.z)
}

/// Sans rotation au repos : les os tournent autour des axes de l'espace.
pub fn squelette() -> Res<Skeleton> {
    let mut os = vec![
        (Vec3::Y * HANCHE.y, None),
        (NOMBRIL, Some(BASSIN)),
        (NUQUE, Some(BUSTE)),
    ];
    for (cote, premier) in [(1.0, 0), (-1.0, MEMBRES.len())] {
        os.extend(MEMBRES.map(|(place, parent)| {
            let parent = if parent < GAUCHE {
                parent
            } else {
                parent + premier
            };
            (miroir(place, cote), Some(parent))
        }));
    }
    let repos = os.iter().map(|&(place, parent)| BonePose {
        translation: place - parent.map_or(Vec3::ZERO, |p: usize| os[p].0),
        ..BonePose::IDENTITY
    });
    let parents = os.iter().map(|o| o.1).collect();
    Ok(Skeleton::new(parents, repos.collect())?)
}

fn doux(a: f32, b: f32, x: f32) -> f32 {
    let t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

/// Une courbe de `a` à `b` qui part et arrive aux vitesses `va` et `vb`.
fn hermite(a: f32, va: f32, b: f32, vb: f32, t: f32) -> f32 {
    let (t2, t3) = (t * t, t * t * t);
    a * (2.0 * t3 - 3.0 * t2 + 1.0)
        + va * (t3 - 2.0 * t2 + t)
        + b * (3.0 * t2 - 2.0 * t3)
        + vb * (t3 - t2)
}

/// Inclinaison du pied, positive quand le talon est levé.
fn inclinaison(phase: f32) -> f32 {
    const POSE: f32 = -0.30;
    const POUSSE: f32 = 0.72;
    if phase < APPUI {
        POSE * (1.0 - doux(-0.06, 0.09, phase)) / (1.0 - doux(-0.06, 0.09, 0.0))
            + POUSSE * doux(0.36, 0.68, phase)
    } else {
        let depart = POUSSE * doux(0.36, 0.68, APPUI);
        let t = (phase - APPUI) / (1.0 - APPUI);
        // Le talon monte encore un peu, puis la pointe se relève avant la pose.
        hermite(depart, 1.0, POSE, -0.3, t)
    }
}

/// Place de la cheville pour un pied à plat, décalée par l'appui sur le talon ou l'avant.
fn cheville_au_sol(phase: f32) -> Vec3 {
    let plat = Vec3::new(0.0, 0.1, POSE_Z - FOULEE_M * phase);
    let angle = inclinaison(phase);
    let pivot = if angle < 0.0 { TALON } else { AVANT };
    plat + pivot - Quat::from_rotation_x(angle) * pivot
}

/// Cheville et inclinaison du pied gauche dans le repère qui avance, sans l'écart en X.
pub fn pied(phase: f32) -> (Vec3, f32) {
    let angle = inclinaison(phase);
    if phase < APPUI {
        return (cheville_au_sol(phase), angle);
    }
    let duree = 1.0 - APPUI;
    let t = (phase - APPUI) / duree;
    let (de, vers) = (cheville_au_sol(APPUI - 1e-5), cheville_au_sol(0.0));
    let pente = |p: f32| (cheville_au_sol(p + 2e-3) - cheville_au_sol(p)) / 2e-3 * duree;
    let (part, arrive) = (pente(APPUI - 3e-3), pente(0.0));
    let leve = 0.035 * (std::f32::consts::PI * t).sin().powi(2);
    let place = Vec3::new(
        0.0,
        hermite(de.y, part.y, vers.y, arrive.y, t) + leve,
        hermite(de.z, part.z, vers.z, arrive.z, t),
    );
    (place, angle)
}

pub struct Marche {
    gait: Gait,
    /// Abaisse le bassin juste assez pour que les deux jambes atteignent le sol.
    baisse: f32,
}

struct Jambe {
    hanche: Vec3,
    cheville: Vec3,
    angle: f32,
}

impl Marche {
    pub fn new() -> Res<Self> {
        let gait = Gait::new(GaitConfig {
            cadence_spm: 120.0 / FOULEE_S,
            stride_length_m: FOULEE_M,
            pelvis_height_m: HANCHE.y,
            thorax_height_m: 1.30,
            bounce_m: 0.014,
            pelvis_sway_m: 0.022,
            pelvis_roll_rad: 0.05,
            arm_swing: 0.42,
            ..GaitConfig::walk()
        })?;
        let mut marche = Self { gait, baisse: 0.0 };
        let longueur = 0.993 * (HANCHE.distance(GENOU) + GENOU.distance(CHEVILLE));
        for i in 0..256 {
            let (_, _, jambes) = marche.bas(i as f32 / 256.0)?;
            for j in jambes {
                let v = j.hanche - j.cheville;
                let haut = (longueur * longueur - v.x * v.x - v.z * v.z).sqrt();
                marche.baisse = marche.baisse.max(v.y + marche.baisse - haut);
            }
        }
        Ok(marche)
    }

    pub fn baisse(&self) -> f32 {
        self.baisse
    }

    /// Le bassin et les deux jambes, à une phase de la foulée.
    fn bas(&self, phase: f32) -> Res<(Vec3, Quat, [Jambe; 2])> {
        let s = self.gait.sample(f64::from(phase * FOULEE_S))?;
        let avance = FOULEE_M * phase;
        let bassin = s.pelvis_position - Vec3::new(0.0, self.baisse, avance);
        let tourne = Quat::from_rotation_y(s.pelvis_yaw) * Quat::from_rotation_z(s.pelvis_roll);
        let jambes = [(1.0, phase), (-1.0, (phase + 0.5).fract())].map(|(cote, phase)| {
            let (mut cheville, angle) = pied(phase);
            cheville.x = cote * 0.078;
            Jambe {
                hanche: bassin + tourne * (miroir(HANCHE, cote) - Vec3::Y * HANCHE.y),
                cheville,
                angle,
            }
        });
        Ok((bassin, tourne, jambes))
    }

    /// La pose de chaque os. `part` va de 0, le repos, à 1, la marche entière.
    pub fn pose(&self, os: &Skeleton, phase: f32, part: f32) -> Res<Vec<BonePose>> {
        let phase = phase.rem_euclid(1.0);
        let (bassin, tourne, jambes) = self.bas(phase)?;
        let s = self.gait.sample(f64::from(phase * FOULEE_S))?;
        let buste = Quat::from_mat3(&s.orientation);
        // Le regard reste droit devant, la tête ne suit que le quart du mouvement.
        let tete = Quat::IDENTITY.slerp(buste, 0.25)
            * Quat::from_rotation_x(-0.015 * (2.0 * TAU * phase).cos());
        let mut tours = vec![tourne, tourne.inverse() * buste, buste.inverse() * tete];
        for (cote, jambe) in [1.0, -1.0].into_iter().zip(jambes) {
            let avant = cote * s.arm_swing;
            let bras = Quat::from_rotation_x(0.04 - avant) * Quat::from_rotation_z(-0.13 * cote);
            let plie = 0.24 + 0.30 * doux(-0.35, 0.42, avant);
            let droit = miroir(HANCHE, cote);
            let (d1, d2) = (
                miroir(GENOU, cote) - droit,
                miroir(CHEVILLE, cote) - miroir(GENOU, cote),
            );
            let genou = genou(&jambe, d1.length(), d2.length());
            let arc =
                |de: Vec3, vers: Vec3| Quat::from_rotation_arc(de.normalize(), vers.normalize());
            let cuisse = arc(d1, genou - jambe.hanche);
            let tibia = arc(d2, jambe.cheville - genou);
            let pied = Quat::from_rotation_y(0.07 * cote) * Quat::from_rotation_x(jambe.angle);
            tours.extend([
                bras,
                Quat::from_rotation_x(-plie),
                tourne.inverse() * cuisse,
                cuisse.inverse() * tibia,
                tibia.inverse() * pied,
            ]);
        }
        let mut pose = os.bind_pose().to_vec();
        for (p, tour) in pose.iter_mut().zip(tours) {
            let tour = if tour.w < 0.0 { -tour } else { tour };
            let (axe, angle) = tour.to_axis_angle();
            (p.axis, p.radians) = (axe, angle * part);
        }
        pose[0].translation = pose[0].translation.lerp(bassin, part);
        Ok(pose)
    }
}

/// Le genou plie vers l'avant.
fn genou(j: &Jambe, l1: f32, l2: f32) -> Vec3 {
    let v = j.cheville - j.hanche;
    let d = v.length().min(0.9999 * (l1 + l2));
    let u = v.normalize();
    let long = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d);
    let cote = (l1 * l1 - long * long).max(0.0).sqrt();
    let devant = (Vec3::Z - u * u.z).normalize();
    j.hanche + u * long + devant * cote
}

#[cfg(test)]
mod essais {
    use super::*;

    #[test]
    fn les_pieds_restent_au_sol_et_la_boucle_se_ferme() {
        let (os, marche) = (squelette().unwrap(), Marche::new().unwrap());
        assert!(
            (0.0..0.08).contains(&marche.baisse()),
            "{}",
            marche.baisse()
        );
        let places = |phase: f32| {
            let pose = marche.pose(&os, phase, 1.0).unwrap();
            let tout = os.forward_kinematics(&pose).unwrap();
            [GAUCHE + 4, GAUCHE + 9].map(|i| {
                let place = |p: Vec3| tout[i].transform_point3(p.as_dvec3()).as_vec3();
                [place(Vec3::ZERO), place(TALON), place(AVANT)]
            })
        };
        let n = 200;
        for i in 0..n {
            let phase = i as f32 / n as f32;
            let (ici, apres) = (places(phase), places(phase + 1.0 / n as f32));
            for (cote, (a, b)) in ici.iter().zip(&apres).enumerate() {
                let phase = (phase + 0.5 * cote as f32).fract();
                for p in a {
                    assert!(p.y > -0.004, "sous le sol : {p} à {phase}");
                }
                // L'appui ne glisse pas : il recule exactement à la vitesse de la marche.
                let appui = if phase < 0.08 { 1 } else { 2 };
                if (0.0..0.04).contains(&phase) || (0.1..0.6).contains(&phase) {
                    let recul = (a[appui] - b[appui]).z * n as f32;
                    assert!(
                        (recul - FOULEE_M).abs() < 0.03,
                        "glisse de {recul} à {phase}"
                    );
                    assert!(a[appui].y.abs() < 0.004, "{} à {phase}", a[appui].y);
                }
                // Aucun à-coup, y compris d'une boucle à l'autre.
                assert!(a[0].distance(b[0]) * (n as f32) < 4.5, "saut à {phase}");
            }
        }
    }
}
