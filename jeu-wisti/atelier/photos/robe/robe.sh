#!/bin/bash
# Le visage, le cou et la robe de Wisti d'après ses deux photos de référence. Usage : WISTI_PHOTOS=/dossier ./robe.sh ETAPE
#   contour  : la silhouette exacte de sa tête            -> photos/contour.npz
#   gorge    : la mâchoire droite et le cou mince          -> photos/gorge.npz (puis l'ombre sous la mâchoire)
#   nuque    : la nuque ronde ; avant.glb = le modèle de la version 0.15.1, et wisti.glb construit sans nuque.npz -> nuque.npz
#   levee    : la nuque quand il relève la tête            -> photos/nuque_haute.npz
#   iris     : ses deux iris, la clarté des deux côtés à demi rééquilibrée -> prive/iris.png
#   pelage   : le sens et la pente de chaque poil, trouvés pour que la lumière du salon redonne la photo -> prive/visage.png
# Après chaque étape de forme : python3 atelier/9_dessin.py glb, puis « pelage ».
# Le dossier de travail (atelier/out/robe, ignoré par Git) contient les os de chaque posture (pose/os_*.json), les masques et la place des photos.
set -e; ICI="$(cd "$(dirname "$0")" && pwd)"; T="$ICI/../../out/robe"; mkdir -p "$T"; cd "$T"; export PYTHONPATH="$ICI"
case "$1" in
	contour) python3 "$ICI/contour.py" "$ICI/../../../modeles/wisti.glb";;
	gorge) python3 "$ICI/gorge2.py" tout; python3 "$ICI/ombre_cou.py"; python3 "$ICI/pli_cou.py";;
	nuque) python3 "$ICI/nuque.py" 1:20000; cp nuque.npz "$ICI/..";;
	levee) python3 "$ICI/nuque_haute.py"; cp nuque_haute.npz "$ICI/..";;
	pelage) python3 "$ICI/robe5.py";;
	iris) python3 "$ICI/iris.py";;
	*) echo "étapes : contour, gorge, nuque, levee, pelage, iris"; exit 1;;
esac
