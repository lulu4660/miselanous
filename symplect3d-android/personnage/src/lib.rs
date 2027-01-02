//! Un personnage habillé qui marche, avec le moteur symplect3d.
//!
//! Le programme `personnage` simule les vêtements et écrit une foulée dans un fichier.
//! `Personnage` relit ce fichier et donne les maillages à n'importe quel instant.

pub mod corps;
pub mod maillage;
pub mod marche;

use marche::*;
use symplect3d::cloth::{count_mesh_intersections, count_self_intersections};
use symplect3d::glam::{DVec3, Vec3};
use symplect3d::skinning::{Skeleton, SkinWeights};

const ENTETE: &[u8; 8] = b"MARCHE02";
/// Les points sont au 1/32 de millimètre, entre -1 et +1 m autour du bassin.
const CENTRE: Vec3 = Vec3::new(0.0, 0.9, 0.0);
const GRAIN: f32 = 32000.0;

/// Les parties du personnage, dans l'ordre du fichier.
pub const CORPS: usize = 0;
pub const TETE_VUE: usize = 1;
pub const COL: usize = 2;
pub const JUPE: usize = 3;
pub const VESTE: usize = 4;
pub const PAN: usize = 5;

/// Une partie au repos. Sans images, elle suit le squelette ; avec, c'est un tissu simulé.
#[derive(Clone)]
pub struct Piece {
    pub repos: Vec<Vec3>,
    pub triangles: Vec<[u32; 3]>,
    pub images: Vec<Vec<Vec3>>,
}

pub fn ecrire(pieces: &[Piece]) -> Res<Vec<u8>> {
    let mut o = ENTETE.to_vec();
    o.extend((pieces.len() as u32).to_le_bytes());
    for p in pieces {
        for n in [p.repos.len(), p.triangles.len(), p.images.len()] {
            o.extend(u32::try_from(n)?.to_le_bytes());
        }
        for point in p.repos.iter().chain(p.images.iter().flatten()) {
            for v in ((*point - CENTRE + 1.0) * GRAIN).round().to_array() {
                if !(0.0..=65535.0).contains(&v) {
                    return Err(format!("point hors du cadre : {point}").into());
                }
                o.extend((v as u16).to_le_bytes());
            }
        }
        for i in p.triangles.iter().flatten() {
            o.extend(u16::try_from(*i)?.to_le_bytes());
        }
    }
    Ok(o)
}

/// Lit la suite du fichier, ou rien s'il est trop court.
struct Lecteur<'a>(&'a [u8]);

impl Lecteur<'_> {
    fn octets(&mut self, n: usize) -> Res<&[u8]> {
        let (a, b) = self
            .0
            .split_at_checked(n)
            .ok_or("fichier de marche tronqué")?;
        self.0 = b;
        Ok(a)
    }

    fn nombre(&mut self) -> Res<usize> {
        Ok(u32::from_le_bytes(self.octets(4)?.try_into()?) as usize)
    }

    fn triplets(&mut self, n: usize) -> Res<Vec<[u16; 3]>> {
        let brut = self.octets(n.checked_mul(6).ok_or("fichier de marche abîmé")?)?;
        let u = |c: &[u8], i: usize| u16::from_le_bytes([c[2 * i], c[2 * i + 1]]);
        Ok(brut
            .chunks_exact(6)
            .map(|c| [u(c, 0), u(c, 1), u(c, 2)])
            .collect())
    }

    fn points(&mut self, n: usize) -> Res<Vec<Vec3>> {
        let point = |p: [u16; 3]| Vec3::from(p.map(f32::from)) / GRAIN - 1.0 + CENTRE;
        Ok(self.triplets(n)?.into_iter().map(point).collect())
    }
}

pub struct Personnage {
    pub pieces: Vec<Piece>,
    poids: Vec<Option<SkinWeights>>,
    os: Skeleton,
    marche: Marche,
}

impl Personnage {
    pub fn lire(fichier: &[u8]) -> Res<Self> {
        let mut l = Lecteur(fichier);
        if l.octets(8)? != ENTETE {
            return Err("ce n'est pas un fichier de marche".into());
        }
        let os = squelette()?;
        let (mut pieces, mut poids) = (Vec::new(), Vec::new());
        for i in 0..l.nombre()? {
            let (points, triangles, images) = (l.nombre()?, l.nombre()?, l.nombre()?);
            let repos = l.points(points)?;
            let images = (0..images)
                .map(|_| l.points(points))
                .collect::<Res<Vec<_>>>()?;
            let triangles = l.triplets(triangles)?;
            poids.push(match (i, images.len()) {
                (_, IMAGES) => None,
                (COL, 0) => Some(SkinWeights::normalize(
                    &os,
                    vec![vec![(BUSTE, 1.0)]; points],
                    1,
                )?),
                (_, 0) => Some(corps::poids(&os, &repos)?),
                _ => return Err("la foulée n'a pas le bon nombre d'images".into()),
            });
            let triangles = triangles.into_iter().map(|t| t.map(u32::from)).collect();
            pieces.push(Piece {
                repos,
                triangles,
                images,
            });
        }
        Ok(Self {
            pieces,
            poids,
            os,
            marche: Marche::new()?,
        })
    }

    /// Les points de chaque partie à cet instant, dans un repère qui avance avec le bassin.
    pub fn points(&self, temps: f32) -> Res<Vec<Vec<Vec3>>> {
        let phase = (temps / FOULEE_S).rem_euclid(1.0);
        let pose = self.marche.pose(&self.os, phase, 1.0)?;
        let image = phase * IMAGES as f32;
        // Un instant de la cadence tombe juste sur son image, malgré l'arrondi.
        let image = if (image - image.round()).abs() < 2e-3 {
            image.round()
        } else {
            image
        };
        let (i, t) = (image as usize % IMAGES, image.fract());
        let suite = (i + 1) % IMAGES;
        let places = self.os.forward_kinematics(&pose)?;
        let os: Vec<_> = places
            .iter()
            .zip(self.os.inverse_bind())
            .map(|(a, b)| *a * *b)
            .collect();
        let tous = self
            .pieces
            .iter()
            .zip(&self.poids)
            .map(|(piece, poids)| match poids {
                Some(poids) => {
                    let lignes = piece.repos.iter().zip(poids.influences());
                    lignes
                        .map(|(p, ligne)| {
                            let p = p.as_dvec3();
                            let somme: DVec3 = ligne
                                .iter()
                                .map(|&(o, w)| os[o].transform_point3(p) * w)
                                .sum();
                            somme.as_vec3()
                        })
                        .collect()
                }
                None if t == 0.0 => piece.images[i].clone(),
                None => {
                    let deux = piece.images[i].iter().zip(&piece.images[suite]);
                    deux.map(|(a, b)| a.lerp(*b, t)).collect()
                }
            });
        Ok(tous.collect())
    }

    /// Les paires de triangles qui se croisent à une image de la foulée : jupe et corps
    /// dessiné, veste et corps, pan et corps, jupe et veste, pan et veste, pan et jupe, puis
    /// la jupe, la veste et le pan avec eux-mêmes. Le haut du pan est cousu dans le col, qui
    /// n'est donc pas compté.
    pub fn traversees(&self, image: usize) -> Res<[usize; 9]> {
        let points = self.points(image as f32 / 30.0)?;
        let maille = |i: usize| (&points[i][..], &self.pieces[i].triangles[..]);
        let entre = |a, b| count_mesh_intersections(maille(a), maille(b));
        let seul = |a| count_self_intersections(maille(a).0, maille(a).1);
        Ok([
            entre(JUPE, CORPS)?,
            entre(VESTE, CORPS)?,
            entre(PAN, CORPS)?,
            entre(JUPE, VESTE)?,
            entre(PAN, VESTE)?,
            entre(PAN, JUPE)?,
            seul(JUPE)?,
            seul(VESTE)?,
            seul(PAN)?,
        ])
    }
}

#[cfg(test)]
mod essais {
    use super::*;

    fn triangle(images: usize) -> Piece {
        let repos = vec![
            Vec3::new(0.01, 1.0, 0.0),
            Vec3::new(0.05, 1.0, 0.02),
            Vec3::Y * 1.1,
        ];
        let image = |i: usize| {
            repos
                .iter()
                .map(|p| *p + Vec3::X * 0.01 * i as f32)
                .collect()
        };
        Piece {
            images: (0..images).map(image).collect(),
            triangles: vec![[0, 1, 2]],
            repos,
        }
    }

    /// La foulée que l'application contient.
    #[test]
    fn la_foulee_livree_n_a_aucune_traversee() {
        let fichier = include_bytes!("../../natif/src/marcheur.bin");
        let qui = Personnage::lire(fichier).unwrap();
        for image in 0..IMAGES {
            assert_eq!(qui.traversees(image).unwrap(), [0; 9], "image {image}");
        }
    }

    #[test]
    fn le_fichier_se_relit_et_les_images_se_suivent() {
        let fichier = ecrire(&[triangle(0), triangle(0), triangle(0), triangle(IMAGES)]).unwrap();
        let qui = Personnage::lire(&fichier).unwrap();
        let x = |image: f32| qui.points(image / 30.0).unwrap()[3][0].x;
        for (image, attendu) in [
            (0.0, 0.01),
            (5.0, 0.06),
            (5.5, 0.065),
            (31.0, 0.32),
            (37.0, 0.06),
        ] {
            assert!(
                (x(image) - attendu).abs() < 1e-4,
                "image {image} : {}",
                x(image)
            );
        }
        assert!(Personnage::lire(&fichier[..fichier.len() - 1]).is_err());
        assert!(Personnage::lire(b"autre chose").is_err());
        assert!(Personnage::lire(&ecrire(&[triangle(3)]).unwrap()).is_err());
        let loin = Piece {
            repos: vec![Vec3::X * 3.0],
            triangles: vec![],
            images: vec![],
        };
        assert!(ecrire(&[loin]).is_err());
    }
}
