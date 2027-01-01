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

## Le buste 3D

`Bust.kt` ajuste un dôme (pente douce en haut, arrondi en bas, pli dessous) aux 19 points au repos, puis le déplace avec eux. Entre les points,
la surface est une interpolation lisse, pas un résultat du modèle. Le débardeur est un habillage : il reste affiché
quel que soit le maintien choisi.

Le corps sans la poitrine (`app/src/main/resources/body.bin`) est sculpté par `python3 tools/body.py app/src/main/resources/body.bin`.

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

## Tests

`gradlew.bat :natupy:test` compare les 36 cas aux valeurs de référence d'origine (écart maximal admis : 1e-6 mm).

## Limites du modèle d'origine

Version expérimentale, comparée à des simulations et non à des mesures sur des personnes. Ne pas s'en servir pour
des décisions médicales ni pour vanter un vêtement. Les résultats « brassière de sport » ne sont pas fiables.
Bras levés, contact, position allongée ou tête en bas ne sont pas modélisés.
