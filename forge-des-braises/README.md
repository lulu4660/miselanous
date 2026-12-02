# Forge des Braises

Jeu idle « forge & combat » en pixel art, jouable dans le navigateur (mobile d'abord).

- Forge des équipements aléatoires (8 emplacements, 7 raretés : Commun → Divin).
- Ton héros combat automatiquement les monstres de 4 chapitres (40 étapes, boss à chaque 10e étape), puis la boucle recommence en plus difficile.
- L'or sert à améliorer la forge (meilleures chances de rareté) et à l'entraînement (ATQ / PV permanents).
- Mode AUTO : forge en continu, vend ce qui est moins bon et s'arrête sur les meilleurs objets.
- Gains hors-ligne (jusqu'à 8 h), sauvegarde automatique (localStorage).

## Lancer

Le jeu charge ses fichiers par HTTP (pas en `file://`) :

```bash
cd forge-des-braises
python3 -m http.server 8000
# puis ouvrir http://localhost:8000
```

## Structure

| Dossier | Contenu |
|---|---|
| `js/` | moteur (rendu pixel, police bitmap, effets), données d'équilibrage, combat, forge, interface |
| `assets/raw/` | planches générées avec SpriteCook (ids dans `spritecook-assets.json`) |
| `assets/sprites/` | sprites découpés et mis à l'échelle par `tools/slice_sheets.py` |
| `assets/audio/` | effets et musique pré-rendus par `tools/make_audio.py` ; `ui/` = sons SoundWeaver |

Régénérer les ressources :

```bash
python3 tools/slice_sheets.py   # découpe des planches SpriteCook
python3 tools/make_audio.py     # sons + musique (numpy + ffmpeg)
```
