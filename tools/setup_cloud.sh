#!/usr/bin/env bash
# クラウド(Linux)に Godot 4.7 を入れる。リポジトリの外 ~/.tools/godot に置く。
# 使い方:bash tools/setup_cloud.sh  → ~/.tools/godot/godot ができる
set -euo pipefail
VER="4.7-stable"
DIR="$HOME/.tools/godot"
BIN="$DIR/godot"
if [ -x "$BIN" ]; then echo "もう入っている:$BIN"; exit 0; fi
mkdir -p "$DIR"
URL="https://github.com/godotengine/godot/releases/download/${VER}/Godot_v${VER}_linux.x86_64.zip"
CA="$HOME/.ccr/ca-bundle.crt"
CURL_CA=()
if [ -f "$CA" ]; then CURL_CA=(--cacert "$CA"); fi  # クラウドの proxy 用
curl -fL "${CURL_CA[@]}" -o "$DIR/godot.zip" "$URL"
unzip -o -q "$DIR/godot.zip" -d "$DIR"
mv "$DIR/Godot_v${VER}_linux.x86_64" "$BIN"
rm "$DIR/godot.zip"
chmod +x "$BIN"
"$BIN" --version
