# CLAUDE.md(ともしといと・Lantern & Thread)

2 人協力・同時ターン・カードのダンジョン。スマホ横持ちのブラウザ版 → いずれ App Store。公開:https://wwwnd.github.io/douji-no-itt/

## 読む順
1. 自分の役の指示 1 枚:`docs/指示/`。
2. 要る設計図だけ:`docs/設計図/`(ルール・章と地図・カード・敵・部屋(物語・会話・2 人の部屋)・作り方・通信・公開・画面とボタン(_タイトル・_PC)・見た目・HAKOで作る物・VFXで作る物・BGM・効果音)。
3. 札・敵・章・曲・画面などを足す:`docs/設計図/足し方.md`。
4. `docs/記録/` は同じ失敗をしたとき・昔の理由を聞かれたときだけ。

## 文書の決まり
- 指示・設計図は「いまの姿」だけ。直した理由は `docs/記録/CHANGELOG.md` に 1 件 1〜3 行。
- 同じことは 1 か所だけ(ほかはリンク 1 行)。命令はこの紙、撮る物は `画面とボタン.md` の終わり。
- 上限:この紙 60 行・指示 40 行・設計図 80 行・1 行 300 字。超えるなら分ける。
- 話し方・OK の取り方は スキル game-dev-workflow。

## 作業の決まり
- 数字は `game/rules/data/` だけ。画面のコードに数字を書かない(UI = `scripts/ui/battle_theme.gd`・`scripts/ui_theme.gd`、盤 = `scripts/battle/board_config.gd`)。
- ルールの仕組みは、合格の条件を先にテストに書いてから作る。
- main に入れるのはディレクター。ほかは `<役>/<内容>` のブランチ。push の前に `git pull --rebase`。
- 起動〜タイトルはテンプレート(wwwnd/GameDev-Notes)。さわるのは `game/boot/opening_config.gd` だけ → `python3 tools/apply_config.py`。`game/boot/` から `game/scripts/` の class を使わない。
- ブラウザ版のプリセットは `tools/apply_extra.py` に書く。

## 確かめ方
- **確かめは作者が遊んでする。テストは回さない。** 下の命令は作者が言ったときだけ。
- 絵・GLB・シェーダー・`class_name` を足したら先に `~/.tools/godot/godot --headless --path game --import`
- 全部:`bash tools/test_all.sh`(約 25 分。`--quick` 約 5 分。1 つだけ `ONLY="rules ui" bash tools/test_all.sh`)
- ルール:`bash tools/setup_cloud.sh && ~/.tools/godot/godot --headless --path game -s res://tests/run_tests.gd`
- 画面の点検:`bash tools/test_ui.sh`(`/tmp/ui_sheet.png`・`/tmp/ui_sheet_pc.png`)
- サーバー:`~/.tools/godot/godot --headless --path game -s res://server/server_main.gd -- --port 8910`
- 通信なし:`godot --path game res://main.tscn -- --local`(`--stage=c1_boss`・`--stage=map2`・`--fresh-cards`)
- 釣り合い:`~/.tools/godot/godot --headless --path game -s res://tools/balance_sim.gd -- --runs=300 2>&1 | grep -E "ターン|クリア"`(目安は `章と地図.md`)
- オープニング:`python3 tools/apply_config.py --check`・録画 `bash tools/record_opening.sh /tmp/opening.mp4 36`
- ブラウザ版:止まり `bash tools/test_web_stall.sh`(300 ms 未満。温めは `scripts/battle/battle_warm.gd`)・重さ `bash tools/test_web_perf.sh`
- 書き出し:`cd game && godot --headless --path . --export-release "Web" ../build/web/index.html && python3 ../tools/patch_web.py ../build/web/index.js`(build/ は commit しない)
- 撮る・技の光・曲・効果音の命令:`画面とボタン.md` の終わり・`VFXで作る物.md`・`足し方.md`
