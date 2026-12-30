#!/bin/bash
# Fabrique l'application à envoyer : essais/exporte.sh /dossier/wisti-0.24.0.apk
# La clé est donnée par GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER et _PASSWORD, jamais écrite ici.
# CLE=d060… : début de l'empreinte attendue ; avec une autre clé, le téléphone refuserait la mise à jour.
cd "$(dirname "$0")/.." || exit 2
A=${1:?où ranger l\'application ?}
CLE=${CLE:-d060b7cf05f5f5cf}
OUTILS=${OUTILS:-$(ls -d /opt/android-sdk/build-tools/* "$ANDROID_HOME"/build-tools/* 2> /dev/null | sort -V | tail -1)}
rate() { echo "ECHEC  $*"; exit 1; }

python3 essais/fait_cuisson.py || rate "liste des ombreurs"
# Godot garde les ombreurs déjà préparés, même quand un fichier qu'ils partagent (.gdshaderinc) a changé :
# le téléphone les referait à la première ouverture. On repart donc toujours de zéro.
rm -rf .godot/exported
# les notifications sont un petit module Android (atelier/carillon) : l'application est donc assemblée par Gradle
J=$(mktemp)
xvfb-run -a -s "-screen 0 800x600x24" godot --path . --rendering-method mobile --audio-driver Dummy --install-android-build-template --export-release apk "$A" > "$J" 2>&1 < /dev/null
grep "SCRIPT ERROR\|SHADER ERROR\|Parse Error" "$J" && rate "erreurs pendant l'export, voir $J"
[ -s "$A" ] || rate "pas d'application, voir $J"
n=$(unzip -l "$A" | grep -c "shader_cache/SceneForwardMobile")
[ "$n" -ge "$(find shaders -name '*.gdshader' | wc -l)" ] || rate "ombreurs non préparés ($n)"
unzip -l "$A" | grep -q "assets/essais/\|assets/atelier/" && rate "des fichiers de travail sont dans l'application"
unzip -l "$A" | grep -q "assets/prive/marche_\|assets/prive/assis_" && rate "les photos découpées sont dans l'application"
B=$("$OUTILS/aapt2" dump badging "$A" 2> /dev/null)
grep -q "application-debuggable" <<< "$B" && rate "c'est le moteur de travail, pas le moteur rapide"
for p in VIBRATE POST_NOTIFICATIONS RECEIVE_BOOT_COMPLETED; do grep -q "permission.$p'" <<< "$B" || rate "il manque la permission $p"; done
"$OUTILS/dexdump" -l plain "$A" 2> /dev/null | grep -q "carillon" || unzip -p "$A" 'classes*.dex' | grep -qa "Carillon" || rate "le module des notifications n'y est pas"
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
grep -q "versionName='$V'" <<< "$B" || rate "la version de l'application n'est pas $V"
S=$("$OUTILS/apksigner" verify --print-certs "$A" 2> /dev/null | sed -n 's/.*SHA-256 digest: //p' | head -1)
[[ "$S" == "$CLE"* ]] || rate "signée avec une autre clé ($S)"
echo "PRETE  $A : $V, $(du -m "$A" | cut -f1) Mo, $n ombreurs préparés, même clé"
