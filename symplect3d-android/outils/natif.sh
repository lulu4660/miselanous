#!/usr/bin/env bash
# Récupère symplect3d à sa version exacte et compile tout le natif vers app/src/main/jniLibs.
# Usage : ANDROID_NDK_HOME=… outils/natif.sh [arm64-v8a] [x86_64]
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=v0.6.1
COMMIT=d434afbd159194f361d4b2fe141b46e6d54b3835
[ -d moteur ] || git clone --quiet --depth 1 --branch "$VERSION" https://github.com/tuzuminami/symplect3d moteur
[ "$(git -C moteur rev-parse HEAD)" = "$COMMIT" ] || { echo "moteur/ n'est pas au commit $COMMIT" >&2; exit 1; }
BIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$BIN/aarch64-linux-android29-clang"
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$BIN/x86_64-linux-android29-clang"
# Android 15 et suivants peuvent utiliser des pages de 16 Ko.
export RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384"
export CARGO_PROFILE_RELEASE_STRIP=symbols
CIBLE="${CARGO_TARGET_DIR:-$PWD/natif/target}"
for abi in "${@:-arm64-v8a}"; do
  case $abi in arm64-v8a) triple=aarch64-linux-android;; x86_64) triple=x86_64-linux-android;; *) echo "ABI inconnue : $abi" >&2; exit 1;; esac
  sortie=app/src/main/jniLibs/$abi; rm -rf "$sortie"; mkdir -p "$sortie"
  cargo build --locked --release --target $triple --target-dir "$CIBLE" --manifest-path natif/Cargo.toml
  # Les exemples n'ont pas besoin de wgpu, sauf un : sans lui ils restent petits.
  cargo build --locked --release --target $triple --target-dir "$CIBLE/cpu" --manifest-path moteur/Cargo.toml --examples
  cargo build --locked --release --target $triple --target-dir "$CIBLE/gpu" --manifest-path moteur/Cargo.toml --features wgpu --bin symplect3d --example gpu_particles
  cp "$CIBLE/$triple/release/libpont.so" "$sortie/"
  # Android n'autorise à lancer que les programmes installés comme des bibliothèques lib*.so.
  cp "$CIBLE/gpu/$triple/release/symplect3d" "$sortie/libsymplect3d.so"
  for source in moteur/examples/*.rs; do
    nom=$(basename "$source" .rs); dossier=cpu; [ "$nom" = gpu_particles ] && dossier=gpu
    cp "$CIBLE/$dossier/$triple/release/examples/$nom" "$sortie/libex_$nom.so"
  done
  du -sh "$sortie"
done
