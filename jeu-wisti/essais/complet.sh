#!/bin/bash
# Le contrôle complet avant chaque mise à jour, en une commande. Finit par « TOUT VA BIEN », ou dit ce qui cloche.
#   essais/complet.sh                  tout (sept à huit minutes sur quatre cœurs)
#   essais/complet.sh code jeu         seulement ces morceaux : code, jeu, deux, maison, folies, farces, mains, balade, mesures
#   PARTIES="pages caresses" essais/complet.sh jeu      seulement ces parties d'un morceau
# Les relevés restent dans le dossier affiché au début. Rien ne touche à la partie du joueur.
cd "$(dirname "$0")/.." || exit 2
D=${RELEVES:-$(mktemp -d)}; mkdir -p "$D"; export D; echo "relevés : $D"
ENSEMBLE=${ENSEMBLE:-4}   # essais lancés en même temps
: > "$D/echecs"
echec() { echo "ECHEC  $*" | tee -a "$D/echecs"; }

# un essai : nom, scène, partie ; chacun a son propre dossier de sauvegarde
essai() {
	local f="$D/$1.txt" t=$SECONDS
	mkdir -p "$D/partie_$1"
	XDG_DATA_HOME="$D/partie_$1" timeout "${ATTENTE:-170}" godot --headless --fixed-fps "${4:-30}" --path . "res://essais/$2.tscn" -- $3 > "$f" 2>&1 < /dev/null
	if grep -q "^ECHECS 0" "$f" && ! grep -q "SCRIPT ERROR\|SHADER ERROR\|Parse Error\|^ECHEC " "$f"; then
		echo "ok     $1 ($(grep -c '^OK' "$f") vérifications, $((SECONDS - t)) s)"
	else
		echo "ECHEC  $1 : $(grep -h 'ECHEC \|SCRIPT ERROR\|SHADER ERROR\|Parse Error' "$f" | head -4 | tr '\n' ' ')$(grep -q '^ECHECS' "$f" || echo 'ne va pas au bout')"
	fi
}
export -f essai
# « nom scène partie » par ligne, ENSEMBLE à la fois
lance() { xargs -P "$ENSEMBLE" -I{} bash -c 'set -- {}; essai "$@"' | tee "$D/lot"; grep -a '^ECHEC' "$D/lot" >> "$D/echecs"; }

code() {
	local avant; avant=$(cat shaders/tous.tscn 2> /dev/null)
	python3 essais/fait_cuisson.py > /dev/null
	[ "$avant" = "$(cat shaders/tous.tscn)" ] || echo "note   shaders/tous.tscn mis à jour : l'ajouter à la livraison"
	XDG_DATA_HOME="$D" timeout 170 godot --headless --path . --import > "$D/import.txt" 2>&1 < /dev/null
	grep "SCRIPT ERROR\|Parse Error\|SHADER ERROR" "$D/import.txt" | sort -u | grep . && echec "erreurs à la préparation"
	if command -v gdlint > /dev/null; then
		gdformat -l 100 --check $(git ls-files -co --exclude-standard '*.gd' | grep -v "scripts/poses.gd") > "$D/forme.txt" 2>&1 || echec "mise en forme : $(grep would "$D/forme.txt" | head -3)"
		gdlint $(git ls-files -co --exclude-standard 'scripts/*.gd' | grep -v "muscles_regles.gd") > "$D/style.txt" 2>&1 || echec "style : $(grep Error "$D/style.txt" | head -3)"
	fi
	echo "base test_base" | lance
}
jeu() { for q in ${PARTIES:-vie siestes poses ouverture pages caresses appel jeu porter prises pattes doux}; do echo "$q test_jeu $q"; done | lance; }
# son corps qui pèse et qui tombe, le carton, le gobelet, le miroir, les bulles, le carnet, l'album
folies() { for q in ${PARTIES:-plis porte lache chutes folie jouets carton gobelet souvenirs souris balle partout}; do echo "folies_$q test_folies $q 60"; done | lance; }
# la lumière selon l'heure, et les bêtises qui vont avec
farces() { for q in ${PARTIES:-rouleau lumiere rideau papillon ecran heures reglage minuit}; do echo "farces_$q test_farces $q 60"; done | lance; }
# une vraie main, maladroite, n'importe où sur lui : on le prend, et jamais sans le vouloir
# Wisti et Bibou ensemble
deux() { for q in ${PARTIES:-doigt soins partie sortie vie jouets}; do echo "deux_$q test_deux $q"; done | lance; }
# la maison : aménager au doigt et au hasard, puis y vivre, dans des pièces plus ou moins pleines
# leur vie : la chatière, les absences, les nouvelles
eux() { for q in ${PARTIES:-chatiere appel lieux absence nouvelles anciennes longtemps meteo visiteurs envies}; do echo "eux_$q test_vie $q"; done | lance; }
maison() { for q in ${PARTIES:-regles doigt pieces neuf vie0 vie1 vie2 vie3}; do echo "maison_$q test_maison $q"; done | lance; }
# leur coin à eux : le bac, ses visites, et le petit jeu de la pelle
ciel() { echo "ciel_temps test_ciel" | lance; }
# le chien du voisin : il saute la clôture, il vient à la fenêtre, et ils filent
balou() { echo "balou_visite test_balou" | lance; }
# les petites surprises cachées
surprises() { for q in ${PARTIES:-sons nouvel_an fete lettre scenes objets}; do echo "surprises_$q test_surprises $q"; done | lance; }
litiere() { for q in ${PARTIES:-coin note visites petits nettoie quitte sale}; do echo "litiere_$q test_litiere $q"; done | lance; }
mains() { for q in ${PARTIES:-maison avec plumeau balle souris brosse croquettes erreurs lancement}; do echo "mains_$q test_mains $q"; done | lance; }
# le tout début : le refuge, l'adoption, puis les chatons qui grandissent
refuge() { for q in ${PARTIES:-debut quitte grandir anciens luciano}; do echo "refuge_$q test_refuge $q"; done | lance; }
balade() { for q in ${PARTIES:-entiere conduite rencontres carte}; do echo "balade_$q test_balade $q"; done | lance; }
# seules sur la machine, pour que les temps veuillent dire quelque chose
mesures() {
	echo "calculs calculs tout 60" | ENSEMBLE=1 lance
	command -v xvfb-run > /dev/null || { echo "note   pas d'écran virtuel : triangles et mémoire non mesurés"; return; }
	for q in ${PARTIES:-avec porte refuge balade}; do
		XDG_DATA_HOME="$D/partie_budget" timeout 120 xvfb-run -a -s "-screen 0 800x1400x24" godot --path . --rendering-method mobile --fixed-fps 60 --audio-driver Dummy --resolution 216x482 res://essais/budget.tscn -- "$q" > "$D/budget_$q.txt" 2>&1 < /dev/null
		if grep -q "^ECHECS 0" "$D/budget_$q.txt"; then echo "ok     $(grep "^$q" "$D/budget_$q.txt")"
		else echec "budget $q : $(grep "ECHEC \|ERROR" "$D/budget_$q.txt" | head -3)"; fi
	done
	XDG_DATA_HOME="$D/partie_rayons" timeout 400 xvfb-run -a -s "-screen 0 800x1400x24" godot --path . --rendering-method mobile --fixed-fps 60 --audio-driver Dummy --resolution 216x482 res://essais/test_rayons.tscn > "$D/rayons.txt" 2>&1 < /dev/null
	if grep -q "^ECHECS 0" "$D/rayons.txt"; then echo "ok     rayons ($(grep -c ^OK "$D/rayons.txt") vérifications)"
	else echec "rayons : $(grep "ECHEC \|ERROR" "$D/rayons.txt" | head -3)"; fi
}
# le vrai jeu, dessiné pour de bon à la taille d'un téléphone, dans une maison meublée, à chaque heure : il s'ouvre et ne s'arrête pas
ouvre() {
	command -v xvfb-run > /dev/null || { echo "note   pas d'écran virtuel : ouverture non essayée"; return; }
	for q in ${PARTIES:-matin jour or soir nuit}; do
		local p="$D/ouvre_$q"; mkdir -p "$p"
		XDG_DATA_HOME="$p" timeout 60 godot --headless --path . -s essais/maison_ancienne.gd -- "$q" > "$p.txt" 2>&1 < /dev/null
		XDG_DATA_HOME="$p" timeout 200 xvfb-run -a -s "-screen 0 540x1205x24" godot --path . --rendering-method mobile --fixed-fps 30 --audio-driver Dummy --resolution 540x1205 --quit-after 30 >> "$p.txt" 2>&1 < /dev/null
		if [ $? = 0 ] && ! grep -q "handle_crash\|SCRIPT ERROR" "$p.txt"; then echo "ok     ouvre $q"
		else echec "ouvre $q : $(grep "handle_crash\|SCRIPT ERROR" "$p.txt" | head -2)"; fi
	done
}
for m in ${@:-code ciel balou surprises refuge jeu deux eux maison litiere folies farces mains balade ouvre mesures}; do echo "== $m"; "$m"; done
echo; if [ ! -s "$D/echecs" ]; then echo "TOUT VA BIEN"; else echo "$(wc -l < "$D/echecs") PROBLEME(S), voir $D"; cat "$D/echecs"; exit 1; fi
