# CLAUDE.md(ともしといと・Lantern & Thread)

最初にこれだけ読む。2 人協力・同時ターン・カードのダンジョン(スマホ横持ちのブラウザ → いずれ App Store)。公開:https://wwwnd.github.io/douji-no-itt/

## 読む順
1. 自分の役の指示:`docs/指示/`(ディレクター・プログラマー・デザイナー)。自分の役の 1 枚だけ読む。
2. 要る設計図だけ(`docs/設計図/`):
   - ルール:`ルール.md`(戦い・見える情報)・`章と地図.md`(1 回の流れ・釣り合い)・`カード.md`・`敵.md`
   - 作り:`作り方.md`・`通信.md`(つなぐ所)・`公開.md`(Pages・Render)
   - 画面:`画面とボタン.md`(スマホの決まり・戦い・まだの所・撮り方)・`画面とボタン_タイトル.md`(タイトル・部屋・設定)・`画面とボタン_PC.md`
   - 見た目と音:`見た目.md`・`HAKOで作る物.md`・`VFXで作る物.md`・`BGM.md`・`効果音.md`
3. 札・敵・章・遺物・できごと・曲・効果音・設定・画面を足すときは `docs/設計図/足し方.md`(さわるファイルと行の形)。
4. `docs/記録/` はふだん読まない(同じ失敗をしたとき・昔の理由を聞かれたときだけ)。

## 文書の決まり
- 指示・設計図は「いまの姿」だけ。古い行は書きかえる。直した記録と理由は `docs/記録/CHANGELOG.md` に 1 件 1〜3 行。
- 同じことは 1 か所にだけ書く(ほかは 1 行のリンク)。命令はこの紙の「確かめ方」か、撮る物は `画面とボタン.md` の終わり。
- 長さの上限:この紙 60 行・指示 1 枚 40 行・設計図 1 枚 80 行。超えそうなら分ける。
- 作者のための決まり(話し方・OK の取り方)は スキル game-dev-workflow に従う。

## 作業の決まり
- ルールの数字は `game/rules/data/` にだけ書く。画面のコードに数字を直接書かない(UI は `scripts/ui/battle_theme.gd`・`scripts/ui_theme.gd`、盤は `scripts/battle/board_config.gd`)。
- ルールの仕組みは、先に合格の条件をテストに書いてから作る。
- main に入れるのはディレクター。ほかの役は `<役>/<内容>` のブランチで出す。push の前に `git pull --rebase`。
- 起動〜タイトルはオープニングのテンプレート(wwwnd/GameDev-Notes)。差しかえは `game/boot/opening_config.gd` だけ(書いたら `python3 tools/apply_config.py`)。入口 `game/boot/` から `game/scripts/` の class を使わない。くわしくは `docs/別のゲームにする手順.md`。
- ブラウザ版のプリセットは `tools/apply_extra.py` に持つ(`export_presets.cfg` は apply_config.py が書き直す)。

## 確かめ方
- **全部を 1 つで**:`bash tools/test_all.sh`(最後に合計の「OK n・NG m」・記録 `/tmp/test_all/`・約 25 分)。ブラウザ版と入口の更新を省く:`--quick`(約 5 分)。1 つだけ:`ONLY="rules ui" bash tools/test_all.sh`(名前と中の命令は test_all.sh の頭)。
- **回す量は 3 段**(全部は重いので何度も回さない):直している間 = さわった所だけ(`ONLY="rules"` など)/ブランチを出す前 = `--quick` を 1 回/main に入れる前 = 全部を 1 回(ディレクターだけ)。通ったあと何も変えていなければ もう一度は回さない。
- 新しい絵・GLB・シェーダー・`class_name` が入ったあとは、先に `~/.tools/godot/godot --headless --path game --import`(しないとテストが NG を出す)
- ルールのテスト(クラウド):`bash tools/setup_cloud.sh && ~/.tools/godot/godot --headless --path game -s res://tests/run_tests.gd`(「OK n・NG m」。全部の .gd が読めるか・`test_data`・`test_save` も)
- 画面の点検(iPhone 3 つ+パソコン 5 つ×字の「小」「大」):`bash tools/test_ui.sh`(一覧 `/tmp/ui_sheet.png`・`/tmp/ui_sheet_pc.png`)。中身は `画面とボタン.md` の終わり
- サーバーだけ動かす:`~/.tools/godot/godot --headless --path game -s res://server/server_main.gd -- --port 8910`
- 画面だけ通信なしで試す:`godot --path game res://main.tscn -- --local`(手もとのルール + 自動の相棒。`--stage=c1_boss` などでその戦いから・`--stage=map2` で 2 章の地図・`--fresh-cards` で はじめての札の窓をもう一度)
- 釣り合いの試し(敵・札・章の数字を直したとき):`~/.tools/godot/godot --headless --path game -s res://tools/balance_sim.gd -- --runs=300 2>&1 | grep -E "ターン|クリア"`(目安は `章と地図.md`)
- オープニングの設定の点検:`python3 tools/apply_config.py --check`(OK / NG)。通しの録画:`bash tools/record_opening.sh /tmp/opening.mp4 36`
- 画面を撮る(タイトル・盤・敵・2 人の画面)・技の光・曲・効果音を作り直す命令:`画面とボタン.md` の終わり・`VFXで作る物.md`・`足し方.md`
- ブラウザ版で戦いに入るときの止まり:`bash tools/test_web_stall.sh`(「一番長い止まり n ms」・目標 300 ms 未満)。温めは `scripts/battle/battle_warm.gd`(戦いに物を足したら そこに入るか見る)
- ブラウザ版の重さと曲のとぎれ:`bash tools/test_web_perf.sh`(タイトル・部屋・戦い × 1920×1080・2560×1440・スマホ。フレームの平均・95%・最長と BGM の大きさ・とぎれ。目標は sh の頭)
- ブラウザ版の書き出し:`cd game && godot --headless --path . --export-release "Web" ../build/web/index.html && python3 ../tools/patch_web.py ../build/web/index.js`(縦持ちの横画面。build/ は commit しない)
