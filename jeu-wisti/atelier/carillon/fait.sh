#!/bin/bash
# Fabrique addons/carillon/carillon.aar, le petit module qui donne des nouvelles des chats, jeu fermé.
# Il faut : le kit Android (ANDROID_HOME ou /opt/android-sdk) et les modèles d'export de Godot.
set -e
cd "$(dirname "$0")"
KIT=${ANDROID_HOME:-/opt/android-sdk}
MODELES=${MODELES:-$(ls -d ~/.local/share/godot/export_templates/* | tail -1)}
D=$(mktemp -d); trap 'rm -rf "${D:?}"' EXIT
unzip -q -j "$MODELES/android_source.zip" libs/release/godot-lib.template_release.aar -d "$D"
unzip -q -j "$D/godot-lib.template_release.aar" classes.jar -d "$D"
mkdir -p "$D/classes" "$D/aar"
javac -nowarn --release 17 -d "$D/classes" -cp "$(ls -d "$KIT"/platforms/android-*/android.jar | tail -1):$D/classes.jar" $(find src -name "*.java")
jar cf "$D/aar/classes.jar" -C "$D/classes" .
cp AndroidManifest.xml "$D/aar/"; cp -r res "$D/aar/"
echo "int drawable carillon_patte 0x0" > "$D/aar/R.txt"
rm -f ../../addons/carillon/carillon.aar
(cd "$D/aar" && zip -q -r -X - .) > ../../addons/carillon/carillon.aar
ls -l ../../addons/carillon/carillon.aar | awk '{print "carillon.aar", $5, "octets"}'
