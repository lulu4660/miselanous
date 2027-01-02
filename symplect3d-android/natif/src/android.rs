//! Les fonctions appelées par `Moteur.kt`.

use std::ffi::{c_int, c_void};
use std::io;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::ptr::null_mut;
use std::sync::atomic::Ordering;

use jni::objects::{JClass, JFloatArray, JObject};
use jni::sys::{jboolean, jint, jobject, jstring, JNIEnv as BrutEnv};
use jni::JNIEnv;
use symplect3d::render::{ImageBuffer, RenderConfig};

use crate::promenade::Allure;
use crate::rendu::{decrire_gpu, rendre, Decor, Demande, ANNULE, PROGRES};

#[repr(C)]
#[derive(Default)]
struct InfoBitmap {
    width: u32,
    height: u32,
    stride: u32,
    format: i32,
    flags: u32,
}
const RGBA_8888: i32 = 1;

#[link(name = "jnigraphics")]
extern "C" {
    fn AndroidBitmap_getInfo(env: *mut BrutEnv, bitmap: jobject, info: *mut InfoBitmap) -> c_int;
    fn AndroidBitmap_lockPixels(env: *mut BrutEnv, bitmap: jobject, p: *mut *mut c_void) -> c_int;
    fn AndroidBitmap_unlockPixels(env: *mut BrutEnv, bitmap: jobject) -> c_int;
}

/// Copie une bande RVB dans un bitmap `ARGB_8888`, à partir de la ligne `y`.
fn copier(env: &JNIEnv, bitmap: &JObject, y: u32, bande: &ImageBuffer) -> io::Result<()> {
    let (env, bitmap) = (env.get_raw(), bitmap.as_raw());
    let refus = || io::Error::other("le bitmap ne convient pas");
    let mut info = InfoBitmap::default();
    let mut pixels = null_mut();
    // SAFETY: `env` et `bitmap` sont valides pendant tout l'appel JNI. Les lignes écrites sont
    // dans le bitmap d'après `info`, et les pixels restent verrouillés pendant l'écriture.
    unsafe {
        if AndroidBitmap_getInfo(env, bitmap, &mut info) != 0
            || info.format != RGBA_8888
            || info.width != bande.width
            || y + bande.height > info.height
            || AndroidBitmap_lockPixels(env, bitmap, &mut pixels) != 0
        {
            return Err(refus());
        }
        let pas = info.stride as usize;
        for (i, ligne) in bande.rgb.chunks_exact(bande.width as usize * 3).enumerate() {
            let debut = pixels.cast::<u8>().add((y as usize + i) * pas);
            let cible = std::slice::from_raw_parts_mut(debut, bande.width as usize * 4);
            for (c, s) in cible.chunks_exact_mut(4).zip(ligne.chunks_exact(3)) {
                c.copy_from_slice(&[s[0], s[1], s[2], 255]);
            }
        }
        AndroidBitmap_unlockPixels(env, bitmap);
    }
    Ok(())
}

/// Rend un texte à Java, ou lève une `IOException`. Une panique ne traverse jamais JNI.
fn repondre(env: &mut JNIEnv, action: impl FnOnce(&mut JNIEnv) -> io::Result<String>) -> jstring {
    let resultat = catch_unwind(AssertUnwindSafe(|| action(env))).unwrap_or_else(|panique| {
        let texte = panique
            .downcast_ref::<String>()
            .map(String::as_str)
            .or_else(|| panique.downcast_ref::<&str>().copied());
        Err(io::Error::other(
            texte.unwrap_or("panique du moteur").to_owned(),
        ))
    });
    match resultat {
        Ok(texte) => env.new_string(texte).map_or(null_mut(), |t| t.into_raw()),
        Err(e) => {
            let _ = env.throw_new("java/io/IOException", e.to_string());
            null_mut()
        }
    }
}

#[no_mangle]
extern "system" fn Java_fr_portage_symplect3d_Moteur_gpu(mut env: JNIEnv, _: JClass) -> jstring {
    repondre(&mut env, |_| decrire_gpu())
}

#[no_mangle]
extern "system" fn Java_fr_portage_symplect3d_Moteur_progres(_: JNIEnv, _: JClass) -> jint {
    PROGRES.load(Ordering::Relaxed) as jint
}

#[no_mangle]
extern "system" fn Java_fr_portage_symplect3d_Moteur_annuler(_: JNIEnv, _: JClass, numero: jint) {
    ANNULE.fetch_max(numero, Ordering::Relaxed);
}

/// Le rapport QA en JSON, ou un texte vide si le rendu a été annulé.
#[no_mangle]
#[allow(clippy::too_many_arguments)]
extern "system" fn Java_fr_portage_symplect3d_Moteur_rendre(
    mut env: JNIEnv,
    _: JClass,
    numero: jint,
    scene: jint,
    gpu: jboolean,
    image: jint,
    echantillons: jint,
    obturateur: jint,
    allure: JFloatArray,
    beauty: JObject,
    clay: JObject,
) -> jstring {
    repondre(&mut env, |env| {
        let refus = |e: jni::errors::Error| io::Error::other(e.to_string());
        let n = env.get_array_length(&allure).map_err(refus)?;
        let mut reglages = vec![0.0; n.max(0) as usize];
        env.get_float_array_region(&allure, 0, &mut reglages)
            .map_err(refus)?;
        let scene = Decor::numero(scene as usize, Allure::depuis(&reglages))
            .ok_or_else(|| io::Error::other("scène inconnue"))?;
        let mut info = InfoBitmap::default();
        // SAFETY: `env` et `beauty` viennent de cet appel JNI.
        if unsafe { AndroidBitmap_getInfo(env.get_raw(), beauty.as_raw(), &mut info) } != 0 {
            return Err(io::Error::other("bitmap illisible"));
        }
        let demande = Demande {
            numero,
            scene,
            gpu: gpu != 0,
            cfg: RenderConfig {
                width: info.width,
                height: info.height,
                frame: image.max(0) as u32,
                fps: 30,
                samples: echantillons.max(1) as u32,
            },
            obturateur: obturateur.max(0) as u32,
        };
        let qa = rendre(&demande, |y, b, c| {
            copier(env, &beauty, y, b)?;
            copier(env, &clay, y, c)
        })?;
        Ok(qa.map(|qa| qa.to_json()).unwrap_or_default())
    })
}
