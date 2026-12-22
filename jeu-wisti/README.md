# Wisti

Jeu Android (Godot 4.8) : vivre avec Wisti, un chat noir, dans l'esprit des jeux de compagnie réalistes.

État : première version, pour valider la ressemblance et les caresses.

- **Caresser** : glisser le doigt sur lui. Tête, menton et cou sont ses endroits préférés.
- **Jouer** : bouton « Plumeau », puis bouger le doigt.
- **Regarder** : glisser à côté de lui pour tourner, pincer pour zoomer.

| Dossier | Contenu |
|---|---|
| `scripts/` | `chat.gd` humeur et décisions, `vivant.gd` regard, paupières, oreilles, `salon.gd` pièce et gestes, `menu.gd` |
| `shaders/` | pelage en couches, yeux, tapis, coussin |
| `atelier/` | reconstruction du modèle 3D : `./construire.sh` (Blender 5.2) |
| `essais/` | test automatique, captures et film ; non inclus dans l'APK |

```bash
godot --headless --import
godot --headless --fixed-fps 30 --resolution 1080x1920 res://essais/test_jeu.tscn   # doit finir par « ECHECS 0 »
godot --headless --export-debug apk wisti.apk
```

Les photos du vrai Wisti ont servi de modèle et ne sont pas dans le dépôt.
