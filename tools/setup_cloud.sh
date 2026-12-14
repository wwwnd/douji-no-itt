#!/usr/bin/env bash
# クラウドの作業場に Godot 4.7.2 と書き出しテンプレート(ブラウザ用 Web と Linux = 更新の通しの試し用)を入れる。
# もとはオープニングのテンプレートの物。このゲームでは ~/.tools/godot/godot(ルールのテストの命令)も同じ Godot につなぐ。
# ゲームに C#(game/*.csproj)があるときは、Godot の C# 版と .NET 8 を入れる(無いときは標準版)。
set -e
GV=4.7.2
D=~/.cache/godot_dl
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
MONO=""; ls "$GAME"/*.csproj >/dev/null 2>&1 && MONO=1
mkdir -p "$D"
if [ -n "$MONO" ]; then
  command -v dotnet >/dev/null || { apt-get update -qq && apt-get install -y -qq dotnet-sdk-8.0; }
  if ! godot --version 2>/dev/null | grep -q "$GV.stable.mono"; then
    [ -s "$D/godot_mono.zip" ] || curl -fsSL -o "$D/godot_mono.zip" "https://github.com/godotengine/godot/releases/download/${GV}-stable/Godot_v${GV}-stable_mono_linux_x86_64.zip"
    unzip -oq "$D/godot_mono.zip" -d "$D"
    # C# 版は、となりの GodotSharp フォルダを使う。リンクではなく、呼び出すだけの小さなスクリプトを置く
    printf '#!/bin/sh\nexec %s/Godot_v%s-stable_mono_linux_x86_64/Godot_v%s-stable_mono_linux.x86_64 "$@"\n' "$D" "$GV" "$GV" > /usr/local/bin/godot
    chmod +x /usr/local/bin/godot
  fi
else
  if ! godot --version 2>/dev/null | grep "$GV" | grep -qv mono; then
    [ -s "$D/godot.zip" ] || curl -fsSL -o "$D/godot.zip" "https://github.com/godotengine/godot/releases/download/${GV}-stable/Godot_v${GV}-stable_linux.x86_64.zip"
    unzip -oq "$D/godot.zip" -d "$D"
    rm -f /usr/local/bin/godot; ln -sf "$D/Godot_v${GV}-stable_linux.x86_64" /usr/local/bin/godot
  fi
fi
godot --version
mkdir -p ~/.tools/godot && rm -f ~/.tools/godot/godot && ln -sf "$(readlink -f "$(command -v godot)")" ~/.tools/godot/godot
python3 "$(dirname "$0")/fetch_templates.py" --version "$GV" --linux
[ -n "$MONO" ] && (cd "$GAME" && dotnet build -nologo -v q 2>&1 | tail -3)
cd "$GAME" && timeout 300 godot --headless --path . --import >/dev/null 2>&1 || true
echo "用意できた"
