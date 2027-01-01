# NatuPy pour Android

Portage Kotlin de [NatuPy 0.1.0](https://github.com/mino-minomushi/NatuPy) de るー (commit `603e17b`), licence MIT.
Le modèle calcule, image par image, le déplacement de 19 points de la poitrine d'un avatar 3D à partir du
mouvement du thorax. **Corps adultes uniquement.**

- `natupy/` : la bibliothèque, en Kotlin pur, sans dépendance
- `app/` : une appli de démo (buste 3D de mannequin adulte habillé, rendu réaliste ou anime, carte des déplacements, 19 points, réglages, mouvements prédéfinis ou capteurs du téléphone)

## Lancer la démo

1. Décompresser le dossier et l'ouvrir dans Android Studio.
2. Attendre la fin de la synchronisation Gradle (elle télécharge le SDK et les outils).
3. Activer le débogage USB sur le téléphone, le brancher, puis cliquer sur Run.

Pour obtenir un APK : `gradlew.bat :app:assembleDebug`, puis `app/build/outputs/apk/debug/app-debug.apk`.
Android 8.0 ou plus récent.

## Le corps 3D

Le corps est celui d'une femme adulte, habillée d'un débardeur et d'un legging. Il vient de
[MakeHuman](https://github.com/makehumancommunity/mpfb2) (maillage et morphologies en CC0) et se fabrique avec
`python3 tools/body.py <dossier mpfb2> app/src/main/resources/body.bin` (numpy et scipy). La peau sous les vêtements
n'est pas dans le fichier.

`Bust.kt` choisit la taille de la poitrine selon le volume, puis la fait suivre les 19 points de NatuPy. Entre les
points, c'est une moyenne lisse, pas un résultat du modèle. `Pose.kt` balance les bras, `body.frag` dessine la peau,
le tissu et les ombres.

Les mouvements (`Motions.kt`) sont inventés, pas mesurés : rebond, balancement, torsion et inclinaison du tronc, phase
des bras et des jambes. Le balancement des vêtements amples (`Sway`) est un simple pendule, sans lien avec NatuPy.

## La garde-robe

`Outfit.kt` décrit les vêtements : encolure, manches, longueur, ampleur, tissu, motif, fermeture. `cut.glsl` les découpe
dans un haut et un pantalon près du corps, `Bust.kt` les fait tomber, `body.frag` dessine la matière. Pour ajouter un
haut, une ligne dans `Top` et son nom dans `strings.xml` suffisent. Tous les vêtements sont couvrants.

## Utiliser la bibliothèque

```kotlin
val drives = driveFromPoses(positions, rotations, fps = 60.0, loop = true)
val model = SwayModel(400.0, Condition.BRA, adult = true, side = Side.LEFT)
for (d in drives) {
    val moved = model.step(1.0 / 60, d, arm = 0.0)   // mètres, repère du thorax
    println(moved[BodyPoint.N3])                     // x = gauche, y = haut, z = avant
}
```

Une instance par côté et par mouvement, ou `reset()` entre deux mouvements. 60 images par seconde au minimum.

## Différences avec la version Python

- Les noms suivent Kotlin : `driveFromPoses`, `armSwing`, `BodyPoint.N3`, `Side.LEFT`.
- `adult` est obligatoire ; `false` lève `NotAdultException`.
- L'outil en ligne de commande et les scripts de validation FEM ne sont pas repris.
- `SwayBlend` accepte tout volume entre 100 et 984,55 mL en mélangeant les deux tailles voisines. Ce mélange est un ajout de
  ce portage ; il n'a pas été comparé aux simulations d'origine.

## Tests

`gradlew.bat :natupy:test` compare les 36 cas aux valeurs de référence d'origine (écart maximal admis : 1e-6 mm).

## Limites du modèle d'origine

Version expérimentale, comparée à des simulations et non à des mesures sur des personnes. Ne pas s'en servir pour
des décisions médicales ni pour vanter un vêtement. Les résultats « brassière de sport » ne sont pas fiables.
Bras levés, contact, position allongée ou tête en bas ne sont pas modélisés.
