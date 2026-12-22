#!/bin/bash
# Outils pour créer un jeu Android avec Godot. Relançable sans risque.
set -euo pipefail
GODOT=4.8
BLENDER=5.2.6
CLT=17093898
CLT_SHA1=004febf4fc1c08a429c3a8bb9811ce5b48c69652
SDK=/opt/android-sdk
JDK=/usr/lib/jvm/java-17-openjdk-amd64
TPL="$HOME/.local/share/godot/export_templates/$GODOT.stable"
W=$(mktemp -d)

paquets() {
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
    openjdk-17-jdk-headless sox libsox-fmt-all fluidsynth fluid-soundfont-gm inkscape \
    optipng unzip xz-utils libxi6 libxxf86vm1 libxfixes3 libxkbcommon0 libsm6 libgl1 libegl1
  pip install -q gdtoolkit==4.8.0
}
godot_editeur() {
  [ -x /usr/local/bin/godot ] && return 0
  curl -fsSL -o "$W/g.zip" "https://downloads.godotengine.org/?version=$GODOT&flavor=stable&slug=linux.x86_64.zip&platform=linux.64"
  verifier g.zip linux.x86_64.zip
  unzip -qo "$W/g.zip" -d "$W/g"
  install -m755 "$W/g/Godot_v$GODOT-stable_linux.x86_64" /usr/local/bin/godot
}
godot_modeles() {
  [ -f "$TPL/android_source.zip" ] && return 0
  curl -fsSL -o "$W/t.tpz" "https://downloads.godotengine.org/?version=$GODOT&flavor=stable&slug=export_templates.tpz&platform=templates"
  verifier t.tpz export_templates.tpz
  mkdir -p "$TPL"
  unzip -qojd "$TPL" "$W/t.tpz" 'templates/android_*' templates/version.txt 'templates/web_*'
}
verifier() {
  local s
  s=$(curl -fsSL "https://github.com/godotengine/godot-builds/releases/download/$GODOT-stable/SHA512-SUMS.txt" |
    awk -v f="Godot_v$GODOT-stable_$2" '$2==f{print $1}')
  echo "$s  $W/$1" | sha512sum -c --quiet
}
android_outils() {
  [ -d "$SDK/cmdline-tools/latest" ] && return 0
  curl -fsSL -o "$W/c.zip" "https://dl.google.com/android/repository/commandlinetools-linux-${CLT}_latest.zip"
  echo "$CLT_SHA1  $W/c.zip" | sha1sum -c --quiet
  unzip -qo "$W/c.zip" -d "$W/c"
  mkdir -p "$SDK/cmdline-tools"
  mv "$W/c/cmdline-tools" "$SDK/cmdline-tools/latest"
}
blender_3d() {
  [ -x /opt/blender/blender ] && return 0
  local u=https://download.blender.org/release/Blender${BLENDER%.*} f=blender-$BLENDER-linux-x64.tar.xz
  curl -fsSL -o "$W/$f" "$u/$f"
  (cd "$W" && curl -fsSL "$u/blender-$BLENDER.sha256" | grep "$f" | sha256sum -c --quiet)
  mkdir -p /opt/blender
  tar xf "$W/$f" -C /opt/blender --strip-components=1
  ln -sf /opt/blender/blender /usr/local/bin/blender
}
en_parallele() {
  local p pids=()
  for p in "$@"; do "$p" & pids+=($!); done
  for p in "${pids[@]}"; do wait "$p"; done
}

en_parallele paquets godot_editeur godot_modeles android_outils blender_3d
export JAVA_HOME=$JDK
(yes || true) | "$SDK/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null 2>&1 || true
"$SDK/cmdline-tools/latest/bin/sdkmanager" platform-tools "platforms;android-36" "build-tools;36.1.0" >/dev/null
mkdir -p "$HOME/.android" "$HOME/.config/godot"
CLE="$HOME/.android/debug.keystore"
[ -f "$CLE" ] || "$JDK/bin/keytool" -genkeypair -keystore "$CLE" -storepass android -keypass android \
  -alias androiddebugkey -dname "CN=Android Debug,O=Android,C=US" -keyalg RSA -keysize 2048 -validity 10000
R="$HOME/.config/godot/editor_settings-$GODOT.tres"
[ -f "$R" ] || cat > "$R" <<FIN
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JDK"
export/android/android_sdk_path = "$SDK"
export/android/debug_keystore = "$CLE"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
FIN
rm -rf "${W:?}"
echo "Outils de jeu installés."
