# symplect3d pour Android

Portage **non officiel** de [symplect3d](https://github.com/tuzuminami/symplect3d) v0.6.1, le moteur de rendu et de physique en Rust de tuzumi minami (licence MIT, voir `app/src/main/assets/licences.txt`). Le moteur n'est pas modifié : il est téléchargé à son commit exact, puis compilé pour Android.

Android 10 ou plus récent, en arm64. Aucune permission demandée, pas d'accès à Internet.

## Ce que fait l'application

| Onglet | Contenu |
| --- | --- |
| Scènes | Un personnage habillé qui marche, ajouté par ce portage et calculé par le processeur, avec deux tenues et huit réglages de silhouette. Les deux scènes du moteur, par le processeur ou le GPU (Vulkan ou OpenGL ES). Aperçu animé, comparaison Beauty/Clay au doigt, rendu jusqu'en 3840 × 2160, annulation, enregistrement PNG |
| Exemples | Les 35 exemples d'origine : eau, rochers, tissus, matières, mesures |
| Sons | Les 11 bruitages et 4 ambiances, avec leurs réglages |
| Console | Le programme `symplect3d` d'origine, avec toutes ses commandes |

L'option `adult-motion` du moteur n'est pas incluse.

## Compiler

Il faut Rust avec la cible `aarch64-linux-android`, le SDK Android 36, un NDK (essayé avec 27.2), Java 17 ou plus et Gradle 8.13 ou 8.14.

```bash
rustup target add aarch64-linux-android
export ANDROID_HOME=…            # le SDK
export ANDROID_NDK_HOME=…        # le NDK
outils/natif.sh arm64-v8a        # télécharge et compile le moteur, environ 5 minutes
gradle :app:assembleRelease      # app/build/outputs/apk/release/app-release.apk
```

Pour un émulateur x86_64 : `outils/natif.sh x86_64`, puis `gradle :app:assembleRelease -Pabi=x86_64`.

L'APK est signé avec la clé de débogage de la machine. Une version compilée ailleurs ne peut donc pas remplacer celle qui est installée : il faut d'abord désinstaller l'ancienne.

## Comment c'est fait

- `natif/` est le pont JNI des scènes. Il rend l'image par bandes pour montrer la progression et pouvoir annuler. Un essai vérifie que le résultat du processeur a les mêmes bits que l'image d'un seul tenant.
- `personnage/` fabrique le personnage : formes, squelette, pas et vêtements. Le bassin et le buste suivent le module `gait` du moteur, les jambes sont calculées pour que les pieds ne glissent pas. La jupe, la veste et le pan de l'écharpe sont simulés par `SkinnedClothWorld`, trop lent pour le direct. Une foulée de 32 images est donc gardée dans `natif/src/marcheur.bin`, et `natif/src/promenade.rs` la relit et dessine la scène.
- `personnage/src/formes.rs` règle la silhouette. Chaque curseur déplace l'espace autour d'un os, et pousse donc le corps et les vêtements ensemble sans rien resimuler. Ces déplacements ne replient jamais l'espace, ce qu'un essai vérifie. Deux surfaces séparées le restent donc, sauf des plis presque collés, que des triangles trop grands peuvent croiser : `controler` les cherche. Le pull et le pantalon suivent le squelette sans simulation.
- `outils/natif.sh` compile aussi les exemples et la ligne de commande. Ils portent des noms `lib*.so`, car Android ne laisse une application lancer que les programmes installés avec ses bibliothèques.
- `app/src/main/assets/exemples.json` décrit les exemples et leurs arguments. L'application et `outils/essai_exemples.py` lisent le même fichier.

Pour refaire la foulée après un changement dans `personnage/`, compter un quart d'heure sur 4 cœurs :

```bash
(cd personnage && cargo run --release -- simuler /tmp/suite.bin \
  && cargo run --release -- boucler /tmp/suite.bin ../natif/src/marcheur.bin)
(cd natif && cargo run --release --example promenade -- 960 540 4 /tmp/promenade 0 8 16 24)   # pour regarder
```

Si seul le corps, la tête, les mains, le pull ou le pantalon change, `redessiner ../natif/src/marcheur.bin` suffit et prend quelques secondes. Dans tous les cas, `controler ../natif/src/marcheur.bin` cherche ensuite des traversées pour les silhouettes extrêmes.

## Essais

```bash
(cd natif && cargo test --release)          # bandes, annulation, boucle, GPU si un pilote est présent
(cd personnage && cargo test --release)     # pieds au sol, fichier de marche, aucune traversée
(cd moteur && cargo build --release --features wgpu --examples)
python3 outils/essai_exemples.py moteur/target/release/examples /tmp/exemples [nom…]
```
