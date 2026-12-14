#!/bin/bash
# モックの字(Google Fonts・OFL)を fonts/ に入れる。fonts/ は commit しない。
cd "$(dirname "$0")" && mkdir -p fonts
get() { url=$(curl -s "https://fonts.googleapis.com/css2?family=$1" | grep -o 'https://fonts.gstatic.com[^)]*' | head -1); curl -s -o "fonts/$2" "$url"; }
get "Shippori+Mincho" ShipporiMincho.ttf
get "Shippori+Mincho:wght@700" ShipporiMincho-Bold.ttf
get "Klee+One:wght@600" KleeOne.ttf
get "DotGothic16" DotGothic16.ttf
ls -la fonts
