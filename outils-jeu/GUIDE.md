# Jeu Android « esprit Nintendo » : outils et règles de qualité

## Réinstaller les outils

`bash outils-jeu/installer.sh` installe Godot 4.8, ses modèles d'export Android et web, le SDK Android 36,
Java 17, Blender 5.2 LTS, Inkscape, SoX, FluidSynth et `gdlint`.

## Commandes utiles (à lancer dans le dossier du projet Godot)

| But | Commande |
|---|---|
| Importer les fichiers | `godot --headless --import` |
| Vérifier le code | `gdlint .` |
| APK d'essai pour téléphone | `godot --headless --export-debug <préréglage> jeu.apk` |
| AAB pour Google Play | même commande, préréglage Gradle en AAB, sortie `jeu.aab` |
| Capture d'écran sans écran | `xvfb-run -a godot --rendering-method gl_compatibility --write-movie f.png --quit-after 60` |

La clé de signature d'essai ne sert qu'aux tests. La clé de publication est à créer par le propriétaire du jeu,
à sauvegarder hors du dépôt et à ne jamais committer.

## Règles de qualité

1. **Une idée centrale.** Un seul verbe de jeu, agréable même dans une pièce vide.
2. **Apprendre sans texte.** Chaque niveau présente une idée sans danger, la développe, la retourne, puis la conclut.
3. **Un pouce suffit.** Réponse visible dès l'image qui suit le toucher, cibles d'au moins 48 dp, zones basses de l'écran.
4. **Indulgence cachée.** Saut accepté juste après le bord, appui mémorisé juste avant le sol, dangers plus petits que leur dessin.
5. **Tout réagit.** Chaque action a une image, un son et, si utile, une vibration. Les effets restent proportionnés.
6. **Lisible en une seconde.** Silhouettes rondes et nettes, couleurs franches, décor moins contrasté que le jeu.
7. **Échec sans punition.** Reprise en moins d'une seconde, parties courtes, sauvegarde automatique.
8. **Fluide.** 60 images par seconde sur un téléphone moyen, mesurées sur un vrai appareil.
9. **Pour tous.** Son, vibrations, secousses et flashs réglables ; jamais d'information par la couleur seule.

## Création originale

On s'inspire des principes, jamais des œuvres : aucun personnage, nom, musique, son, niveau ou visuel de Nintendo.
Chaque image, son ou police ajouté doit avoir une source et une licence notées.

## Origine des skills (`.claude/skills/`)

Copies non modifiées, figées à une version précise ; la licence est dans chaque dossier.

- 26 skills Godot : `jame581/GodotPrompter`, licence MIT, version `27fb5b2`.
- 9 skills de conception (`game-feel`, `level-design`, `game-visuals`, `audio-design`, `game-ui-ux`, `create-game-assets`,
  `platformer`, `puzzle`, `godot-gdscript-headless-testing`) : `gamedev-skills/awesome-gamedev-agent-skills`, licence Apache 2.0, version `2edd54a`.
- 15 skills Blender (`blender-*`, sauf `blender-image-to-3d`) : `EL4CTEO/blender-skills`, licence MIT, version `164b01d`.
- 1 skill photo vers 3D (`blender-image-to-3d`) : `majidmanzarpour/blender-game-skills`, licence MIT, version `f5a1a73`.
