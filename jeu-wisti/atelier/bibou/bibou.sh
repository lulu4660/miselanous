#!/bin/bash
# Bibou, d'après ses photos, sur la peau de Wisti. Usage : BIBOU=/dossier ./bibou.sh ETAPE
#   place  : où était l'appareil pour chaque photo, d'après les repères relevés à la main (reperes.py)
#   forme  : sa tête, puis son corps                     -> forme.npz, puis ../13_bibou.py la met dans modeles/wisti.glb
#   lampe  : ses photos sans leur éclairage              -> R_*.npz
#   robe   : noir, blanc et rose, poil par poil          -> prive/bibou_robe.png
#   iris   : ses deux iris                               -> prive/bibou_iris.png
#   voir   : un rendu simple de la robe, assis et debout -> robe.png
# Le dossier BIBOU n'est jamais dans Git : ph/ (ses photos), cadres.json (sa tête dans chacune), masque_*.npz (son contour).
# assis.json, debout.json : ses os dans ces deux postures. La bande de sa cuisse se dessine dans cette posture, sinon un pli la coupe en deux.
set -e; ICI="$(cd "$(dirname "$0")" && pwd)"; JEU="$ICI/../.."; : "${BIBOU:?dossier de travail}"
mkdir -p "$BIBOU/py" "$BIBOU/poses"; cp -n "$ICI/"{assis,debout}.json "$BIBOU/poses/" || true; cd "$BIBOU/py"; export PYTHONPATH="$ICI"
case "$1" in
	place) python3 "$ICI/cale.py";;
	forme) for k in forme forme2 forme3 forme4 forme5 forme6 forme7 pose_forme; do python3 "$ICI/$k.py"; done; cd "$ICI/.."; python3 13_bibou.py;;
	lampe) python3 "$ICI/lampe.py";;
	robe) python3 "$ICI/pose_robe.py" "${N:-4096}"; python3 "$ICI/couleur.py" "${N:-4096}" "$JEU/prive/bibou_robe.png";;
	iris) python3 "$ICI/iris.py"; cp ../bibou_iris.png "$JEU/prive/";;
	voir) python3 "$ICI/pli.py";;
	*) echo "étapes : place, forme, lampe, robe, iris, voir"; exit 1;;
esac
