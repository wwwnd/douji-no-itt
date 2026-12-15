# CLAUDE.md(ともしといと・Lantern & Thread)

最初にこれだけ読む。2 人協力・同時ターン・カードのダンジョン。スマホ横持ちのブラウザ版 → いずれ App Store。公開:https://wwwnd.github.io/douji-no-itt/

## 読む順
1. 自分の役の指示 1 枚だけ:`docs/指示/`(ディレクター・プログラマー・デザイナー)。
2. 要る設計図だけ(`docs/設計図/`):
   - ルール:`ルール.md`(戦い・見える情報)・`章と地図.md`(流れ・釣り合い)・`カード.md`・`敵.md`
   - 作り:`作り方.md`・`通信.md`(つなぐ所)・`公開.md`(Pages・Render)
   - 画面:`画面とボタン.md`(スマホ・戦い・まだの所・撮り方)・`画面とボタン_タイトル.md`(タイトル・部屋・設定)・`画面とボタン_PC.md`
   - 見た目と音:`見た目.md`・`HAKOで作る物.md`・`VFXで作る物.md`・`BGM.md`・`効果音.md`
3. 札・敵・章・遺物・できごと・曲・効果音・設定・画面を足す:`docs/設計図/足し方.md`。
4. `docs/記録/` は、同じ失敗をしたとき・昔の理由を聞かれたときだけ。

## 文書の決まり
- 指示・設計図は「いまの姿」だけ。古い行は書きかえ、直した記録と理由は `docs/記録/CHANGELOG.md` に 1 件 1〜3 行。
- 同じことは 1 か所だけ(ほかは 1 行のリンク)。命令はこの紙の「確かめ方」、撮る物は `画面とボタン.md` の終わり。
- 上限:この紙 60 行・指示 40 行・設計図 80 行・1 行 300 字。超えそうなら分ける(行をつなげて減らさない)。
- 話し方・OK の取り方は スキル game-dev-workflow。

## 作業の決まり
- ルールの数字は `game/rules/data/` だけ。画面のコードに数字を書かない(UI = `scripts/ui/battle_theme.gd`・`scripts/ui_theme.gd`、盤 = `scripts/battle/board_config.gd`)。
- ルールの仕組みは、合格の条件を先にテストに書いてから作る。
- main に入れるのはディレクター。ほかの役は `<役>/<内容>` のブランチ。push の前に `git pull --rebase`。
- 起動〜タイトルはオープニングのテンプレート(wwwnd/GameDev-Notes)。差しかえは `game/boot/opening_config.gd` だけ(書いたら `python3 tools/apply_config.py`)。`game/boot/` から `game/scripts/` の class を使わない(`docs/別のゲームにする手順.md`)。
- ブラウザ版のプリセットは `tools/apply_extra.py`(`export_presets.cfg` は apply_config.py が書き直す)。

## 確かめ方
- **確かめは作者が遊んでする。テストは回さない。** 下の命令は作者が言ったときだけ使う。
- 新しい絵・GLB・シェーダー・`class_name` のあとは先に `~/.tools/godot/godot --headless --path game --import`(しないと NG)。
- 全部:`bash tools/test_all.sh`(約 25 分・最後に「OK n・NG m」・記録 `/tmp/test_all/`)。`--quick` でブラウザ版と入口を省く(約 5 分)。1 つだけ:`ONLY="rules ui" bash tools/test_all.sh`(名前は test_all.sh の頭)。
- ルール(クラウド):`bash tools/setup_cloud.sh && ~/.tools/godot/godot --headless --path game -s res://tests/run_tests.gd`(全 .gd の読み込み・`test_data`・`test_save` も)。
- 画面の点検(iPhone 3+PC 5 × 字の小・大):`bash tools/test_ui.sh`(`/tmp/ui_sheet.png`・`/tmp/ui_sheet_pc.png`。中身は `画面とボタン.md` の終わり)。
- サーバーだけ:`~/.tools/godot/godot --headless --path game -s res://server/server_main.gd -- --port 8910`
- 通信なしで画面:`godot --path game res://main.tscn -- --local`(手もとのルール+自動の相棒。`--stage=c1_boss` でその戦いから・`--stage=map2` で 2 章の地図・`--fresh-cards` で はじめての札の窓)。
- 釣り合い(敵・札・章の数字を直したとき):`~/.tools/godot/godot --headless --path game -s res://tools/balance_sim.gd -- --runs=300 2>&1 | grep -E "ターン|クリア"`(目安は `章と地図.md`)。
- オープニングの設定:`python3 tools/apply_config.py --check`。通しの録画:`bash tools/record_opening.sh /tmp/opening.mp4 36`
- 画面・技の光・曲・効果音を撮る/作り直す命令:`画面とボタン.md` の終わり・`VFXで作る物.md`・`足し方.md`。
- ブラウザ版の戦いに入るときの止まり:`bash tools/test_web_stall.sh`(目標 300 ms 未満)。温めは `scripts/battle/battle_warm.gd`(戦いに物を足したら入るか見る)。
- ブラウザ版の重さと曲のとぎれ:`bash tools/test_web_perf.sh`(タイトル・部屋・戦い × 3 つの大きさ。目標は sh の頭)。
- 書き出し:`cd game && godot --headless --path . --export-release "Web" ../build/web/index.html && python3 ../tools/patch_web.py ../build/web/index.js`(build/ は commit しない)。
