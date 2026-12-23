# Wisti

Jeu Android (Godot 4.8) : vivre avec Wisti, un chat noir, dans l'esprit des jeux de compagnie réalistes.

État : première version, pour valider la ressemblance et les caresses.

- **Caresser** : glisser le doigt sur lui. Tête, menton et cou sont ses endroits préférés.
- **Jouer** : bouton « Plumeau », puis bouger le doigt.
- **Regarder** : glisser à côté de lui pour tourner, pincer pour zoomer.

| Dossier | Contenu |
|---|---|
| `scripts/` | `chat.gd` humeur et décisions, `vivant.gd` regard, paupières, oreilles, `salon.gd` caméra et gestes, `piece.gd` décor et lumière, `menu.gd` |
| `shaders/` | pelage (peau, photo et duvet), poils fins du contour, moustaches, yeux, tapis, sol, décor |
| `decor/` | le salon : modèles, matières et lumière calculée d'avance |
| `atelier/` | reconstruction du modèle 3D : `./construire.sh` (Blender 5.2) ; `postures.py` tient les poses, `chair.py` la chair de chaque pose, `7_fourrure.py` la fourrure |
| `atelier/src/anatomie.npz` | la vraie chair d'un chat, debout, assis et couché : mesurée sur des reconstructions 3D de photos de chats du domaine public, puis ajustée aux proportions de Wisti (aucune photo dedans) |
| `atelier/verifie_formes.py` | contrôle que la peau ne s'étire dans aucune posture |
| `essais/mesure.tscn`, `essais/passages.tscn`, `essais/film.tscn` | coût de chaque niveau de qualité ; photos des passages d’une pose à l’autre ; film de toutes les postures, caméra tournante, ou plan serré du visage avec `PORTRAIT=1` |
| `essais/lisse.tscn` | mesure les à-coups de ses mouvements (sans écran, `--fixed-fps 60`) |
| `atelier/piece/` | refait le salon : `./piece.sh` (Cycles, quelques minutes) |
| `atelier/photos/` | pose le vrai pelage et les vrais iris de Wisti : `WISTI_PHOTOS=/dossier ./photos.sh` |
| `atelier/tout.sh` | les deux à la suite : modèle puis vraies textures |
| `atelier/photos/superposer.sh` | filme le chat du jeu depuis l'angle de chaque photo et les superpose (résultat dans `atelier/out/`) |
| `prive/` | textures tirées de ses photos, ignorées par Git ; sans elles, le jeu utilise un pelage calculé |
| `essais/` | test automatique, captures et film ; non inclus dans l'APK |

```bash
godot --headless --import
godot --headless --fixed-fps 30 --resolution 1080x1920 res://essais/test_jeu.tscn   # doit finir par « ECHECS 0 »
godot --headless --export-debug apk wisti.apk
```

Les photos du vrai Wisti, et les textures qui en sont tirées, ne sont pas dans le dépôt (il est public).

## Crédits

Meubles, plantes, matières et ciel du salon : [Poly Haven](https://polyhaven.com), licence CC0.
