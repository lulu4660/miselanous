//! Les réglages de la silhouette.
//!
//! Chaque réglage est un champ de déplacement dans l'espace autour d'un os : il pousse tout
//! ce qui s'y trouve, le corps comme les vêtements. Un tel champ ne replie jamais l'espace
//! sur lui-même, donc deux surfaces séparées le restent, et la foulée déjà simulée sert pour
//! toutes les silhouettes.

use symplect3d::glam::{Affine3A, DAffine3, Quat, Vec3, Vec3A};
use symplect3d::math::smoothstep;

use crate::marche::*;

/// Chaque réglage va de -1 à 1 ; 0 est la silhouette du fichier.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Mensurations {
    pub poitrine: f32,
    pub epaules: f32,
    pub bras: f32,
    pub taille: f32,
    pub ventre: f32,
    pub hanches: f32,
    pub fesses: f32,
    pub jambes: f32,
}

impl Mensurations {
    pub const NOMBRE: usize = 8;

    /// Dans l'ordre des champs. Une valeur absente ou hors bornes est ramenée dedans.
    pub fn depuis(v: &[f32]) -> Self {
        let v = |i: usize| {
            let x = v.get(i).copied().unwrap_or(0.0);
            if x.is_finite() {
                x.clamp(-1.0, 1.0)
            } else {
                0.0
            }
        };
        Self {
            poitrine: v(0),
            epaules: v(1),
            bras: v(2),
            taille: v(3),
            ventre: v(4),
            hanches: v(5),
            fesses: v(6),
            jambes: v(7),
        }
    }
}

enum Forme {
    /// Pousse dans une direction, autour d'un centre.
    Bosse {
        centre: Vec3,
        rayons: Vec3,
        vers: Vec3,
    },
    /// Gonfle autour d'un centre. `rayon` est la distance où la poussée est la plus forte.
    Boule {
        centre: Vec3,
        rayon: f32,
        force: f32,
    },
    /// Élargit autour de la verticale, entre deux hauteurs estompées.
    Tour {
        y: f32,
        flou: [f32; 2],
        demi: [f32; 2],
        force: [f32; 2],
    },
    /// Élargit autour d'un os, sur une partie de sa longueur.
    Manchon {
        a: Vec3,
        b: Vec3,
        rayon: f32,
        force: f32,
        fin: f32,
    },
    /// Écarte les épaules et les bras entiers.
    Carrure(f32),
}

/// Une poussée nulle au centre, la plus forte à 1 puis de plus en plus faible. Sa pente reste
/// entre -0,74 et 1,65 : une force sous 0,6 fois le rayon ne replie donc rien.
fn poussee(x2: f32) -> f32 {
    (0.5 * (1.0 - x2)).exp()
}

impl Forme {
    /// Au-delà de cette boîte, le déplacement ne se voit plus.
    fn loin(&self, p: Vec3) -> bool {
        match *self {
            Self::Bosse { centre, rayons, .. } => ((p - centre) / rayons).length_squared() > 9.0,
            Self::Boule { centre, rayon, .. } => {
                (p - centre).length_squared() > 16.0 * rayon * rayon
            }
            Self::Tour { y, flou, .. } => p.y > y + 3.0 * flou[1] || p.y < y - 3.0 * flou[0],
            Self::Manchon { a, b, rayon, .. } => {
                let m = 0.5 * (a + b);
                let r = 0.65 * a.distance(b) + 4.0 * rayon;
                (p - m).length_squared() > r * r
            }
            Self::Carrure(_) => false,
        }
    }

    fn pousse(&self, p: Vec3) -> Vec3 {
        if self.loin(p) {
            return Vec3::ZERO;
        }
        match *self {
            Self::Bosse {
                centre,
                rayons,
                vers,
            } => vers * (-((p - centre) / rayons).length_squared()).exp(),
            Self::Boule {
                centre,
                rayon,
                force,
            } => {
                let u = (p - centre) / rayon;
                u * (force * poussee(u.length_squared()))
            }
            Self::Tour {
                y,
                flou,
                demi,
                force,
            } => {
                let haut = p.y - y;
                let h = haut / flou[usize::from(haut > 0.0)];
                let u = Vec3::new(p.x / demi[0], 0.0, p.z / demi[1]);
                let k = poussee(u.length_squared()) * (-h * h).exp();
                u * Vec3::new(force[0], 0.0, force[1]) * k
            }
            Self::Manchon {
                a,
                b,
                rayon,
                force,
                fin,
            } => {
                let axe = b - a;
                let t = (p - a).dot(axe) / axe.length_squared();
                let u = (p - a - axe * t) / rayon;
                let long = smoothstep(-0.25, 0.25, t) * (1.0 - smoothstep(fin - 0.35, fin, t));
                u * (force * long * poussee(u.length_squared()))
            }
            Self::Carrure(force) => {
                // Sous l'aisselle, seuls les bras s'écartent, pas les côtes.
                let bord = 0.17 - 0.11 * smoothstep(1.22, 1.36, p.y);
                let x = smoothstep(bord, bord + 0.12, p.x.abs()) * p.x.signum();
                Vec3::X * (force * x * (1.0 - smoothstep(1.43, 1.52, p.y)))
            }
        }
    }
}

/// Les deux côtés du corps à la fois, pour que le résultat soit symétrique.
struct Champ {
    vers_os: Affine3A,
    depuis_os: Affine3A,
    formes: Vec<Forme>,
}

pub struct Champs(Vec<Champ>);

impl Mensurations {
    /// Les champs à un instant, d'après la place de chaque os.
    pub fn champs(&self, os: &[DAffine3]) -> Champs {
        let simple = |i: usize| {
            let (_, tourne, place) = os[i].to_scale_rotation_translation();
            (tourne.as_quat(), place.as_vec3())
        };
        // Le ventre suit à moitié le bassin et à moitié le buste, autour du nombril.
        let ventre = {
            let ((a, pa), (b, pb)) = (simple(BASSIN), simple(BUSTE));
            let b = if a.dot(b) < 0.0 { -b } else { b };
            let tourne = Quat::normalize(a * 0.5 + b * 0.5);
            let nombril = 0.5 * (a * NOMBRIL + pa + b * NOMBRIL + pb);
            (tourne, nombril - tourne * NOMBRIL)
        };
        let mut champs = Vec::new();
        let mut ajouter = |(tourne, place): (Quat, Vec3), formes: Vec<Forme>| {
            let depuis_os = Affine3A::from_rotation_translation(tourne, place);
            champs.push(Champ {
                vers_os: depuis_os.inverse(),
                depuis_os,
                formes,
            });
        };
        let force = |v: f32, moins: f32, plus: f32| if v < 0.0 { v * moins } else { v * plus };
        let deux = |f: &dyn Fn(f32) -> Forme| vec![f(1.0), f(-1.0)];

        if self.jambes != 0.0 {
            for (cote, premier) in [(1.0, GAUCHE), (-1.0, GAUCHE + MEMBRES.len())] {
                let m = |p| miroir(p, cote);
                ajouter(
                    simple(premier + 2),
                    vec![Forme::Manchon {
                        a: m(HANCHE),
                        b: m(GENOU),
                        rayon: 0.088,
                        force: force(self.jambes, 0.011, 0.022),
                        fin: 1.25,
                    }],
                );
                ajouter(
                    simple(premier + 3),
                    vec![Forme::Manchon {
                        a: m(GENOU),
                        b: m(CHEVILLE),
                        rayon: 0.060,
                        force: force(self.jambes, 0.006, 0.010),
                        fin: 0.95,
                    }],
                );
            }
        }
        if self.hanches != 0.0 {
            ajouter(
                simple(BASSIN),
                vec![Forme::Tour {
                    y: 0.925,
                    flou: [0.15, 0.10],
                    demi: [0.175, 0.125],
                    force: [
                        force(self.hanches, 0.020, 0.044),
                        force(self.hanches, 0.006, 0.016),
                    ],
                }],
            );
        }
        if self.fesses != 0.0 {
            ajouter(
                simple(BASSIN),
                deux(&|cote| Forme::Boule {
                    centre: miroir(Vec3::new(0.070, 0.897, -0.070), cote),
                    rayon: 0.080,
                    force: force(self.fesses, 0.016, 0.024),
                }),
            );
            ajouter(
                simple(BASSIN),
                vec![Forme::Bosse {
                    centre: Vec3::new(0.0, 0.905, -0.135),
                    rayons: Vec3::new(0.145, 0.105, 0.095),
                    vers: Vec3::NEG_Z * force(self.fesses, 0.010, 0.022),
                }],
            );
        }
        if self.taille != 0.0 {
            ajouter(
                ventre,
                vec![Forme::Tour {
                    y: 1.095,
                    flou: [0.105, 0.105],
                    demi: [0.140, 0.110],
                    force: [
                        force(self.taille, 0.014, 0.034),
                        force(self.taille, 0.009, 0.022),
                    ],
                }],
            );
        }
        if self.ventre != 0.0 {
            // Une taille large avance déjà le ventre.
            let reste = 1.0 - 0.25 * self.taille.max(0.0);
            ajouter(
                ventre,
                vec![Forme::Bosse {
                    centre: Vec3::new(0.0, 1.025, 0.120),
                    rayons: Vec3::new(0.145, 0.135, 0.150),
                    vers: Vec3::new(0.0, -0.08, 1.0) * force(self.ventre, 0.014, 0.060 * reste),
                }],
            );
        }
        if self.poitrine != 0.0 {
            ajouter(
                simple(BUSTE),
                deux(&|cote| Forme::Boule {
                    centre: miroir(Vec3::new(0.071, 1.258, 0.072), cote),
                    rayon: 0.064,
                    force: force(self.poitrine, 0.016, 0.020),
                }),
            );
            ajouter(
                simple(BUSTE),
                deux(&|cote| Forme::Bosse {
                    centre: miroir(Vec3::new(0.072, 1.252, 0.130), cote),
                    rayons: Vec3::new(0.075, 0.080, 0.080),
                    vers: Vec3::new(0.10 * cote, -0.10, 1.0) * force(self.poitrine, 0.009, 0.018),
                }),
            );
        }
        if self.bras != 0.0 {
            for (cote, premier) in [(1.0, GAUCHE), (-1.0, GAUCHE + MEMBRES.len())] {
                let m = |p| miroir(p, cote);
                ajouter(
                    simple(premier),
                    vec![Forme::Manchon {
                        a: m(EPAULE),
                        b: m(COUDE),
                        rayon: 0.052,
                        force: force(self.bras, 0.006, 0.013),
                        fin: 1.25,
                    }],
                );
                ajouter(
                    simple(premier + 1),
                    vec![Forme::Manchon {
                        a: m(COUDE),
                        b: m(POIGNET),
                        rayon: 0.044,
                        force: force(self.bras, 0.004, 0.008),
                        fin: 0.95,
                    }],
                );
            }
        }
        // Des bras ou un tronc plus forts écartent aussi les bras du corps.
        let place = 0.008 * self.bras.max(0.0)
            + 0.010 * self.taille.max(0.0)
            + 0.010 * self.hanches.max(0.0);
        let carrure = force(self.epaules, 0.014, 0.018) + place;
        if carrure != 0.0 {
            ajouter(simple(BUSTE), vec![Forme::Carrure(carrure)]);
        }
        Champs(champs)
    }
}

impl Champs {
    pub fn deformer(&self, points: &mut [Vec3]) {
        for champ in &self.0 {
            for point in points.iter_mut() {
                let p = champ.vers_os.transform_point3a(Vec3A::from(*point));
                let p = Vec3::from(p);
                let pousse: Vec3 = champ.formes.iter().map(|f| f.pousse(p)).sum();
                if pousse != Vec3::ZERO {
                    *point += champ.depuis_os.transform_vector3(pousse);
                }
            }
        }
    }
}

#[cfg(test)]
mod essais {
    use super::*;

    /// Le volume d'un petit cube garde son signe partout : l'espace ne se replie pas.
    #[test]
    fn aucun_reglage_ne_replie_l_espace() {
        let os = vec![DAffine3::IDENTITY; GAUCHE + 2 * MEMBRES.len()];
        let mut essais = vec![
            Mensurations::depuis(&[1.0; 8]),
            Mensurations::depuis(&[-1.0; 8]),
        ];
        for i in 0..Mensurations::NOMBRE {
            for v in [-1.0, 1.0] {
                let mut r = [0.0; Mensurations::NOMBRE];
                r[i] = v;
                essais.push(Mensurations::depuis(&r));
            }
        }
        for m in essais {
            let champs = m.champs(&os);
            let mut pire = f32::INFINITY;
            for i in 0..40 * 75 * 24 {
                let c = Vec3::new((i % 40) as f32, (i / 40 % 75) as f32, (i / 3000) as f32);
                let p = Vec3::new(-0.4, 0.1, -0.24) + c * 0.02;
                let e = 1e-3;
                let mut q = [p, p + Vec3::X * e, p + Vec3::Y * e, p + Vec3::Z * e];
                champs.deformer(&mut q);
                let [x, y, z] = [q[1] - q[0], q[2] - q[0], q[3] - q[0]].map(|v| v / e);
                pire = pire.min(x.cross(y).dot(z));
            }
            assert!(pire > 0.08, "{m:?} : volume {pire}");
        }
        // Et rien ne bouge sans réglage.
        let mut p = [Vec3::new(0.1, 1.2, 0.1)];
        Mensurations::default().champs(&os).deformer(&mut p);
        assert_eq!(p[0], Vec3::new(0.1, 1.2, 0.1));
        assert_eq!(Mensurations::depuis(&[f32::NAN, 7.0]).epaules, 1.0);
    }
}
