# CLAUDE.md(ともしといと・Lantern & Thread)

最初にこれだけ読む。2 人協力・同時ターン・カードのダンジョン(スマホ・ブラウザ → いずれ App Store)。

## 読む順
1. 自分の役の指示:`docs/指示/`(ディレクター・プログラマー・デザイナー)。自分の役の 1 枚だけ読む。
2. 要る設計図だけ:`docs/設計図/ルール.md`・`章と地図.md`・`カード.md`・`敵.md`(1 回の流れ・札・敵をさわるとき)・`作り方.md`・`見た目.md`・`画面とボタン.md`(UI をさわるとき。パソコンは `画面とボタン_PC.md`・タイトルと部屋と設定は `画面とボタン_タイトル.md`)・`HAKOで作る物.md`・`VFXで作る物.md`・`通信.md`(つなぐ所をさわるとき)。
3. 札・敵・章・遺物・できごと・曲・効果音・設定・画面を足すときは `docs/設計図/足し方.md`(さわるファイルと行の形)。
4. `docs/記録/` はふだん読まない(同じ失敗をしたとき・昔の理由を聞かれたときだけ)。

## 文書の決まり
- 指示・設計図は「いまの姿」だけ。古い行は書きかえる。直した記録と理由は `docs/記録/CHANGELOG.md` に 1 件 1〜3 行。
- 長さの上限:この紙 60 行・指示 1 枚 40 行・設計図 1 枚 80 行。超えそうなら分ける。
- 作者のための決まり(話し方・OK の取り方)は スキル game-dev-workflow に従う。

## 作業の決まり
- ルールの数字は `game/rules/data/` にだけ書く。画面のコードに数字を直接書かない。
- ルールの仕組みは、先に合格の条件をテストに書いてから作る。
- main に入れるのはディレクター。ほかの役は `<役>/<内容>` のブランチで出す。
- push の前に `git pull --rebase`。
- 起動〜タイトルはオープニングのテンプレート(wwwnd/GameDev-Notes)。差しかえは `game/boot/opening_config.gd` だけ(書いたら `python3 tools/apply_config.py`)。流れと動き・ロゴとアイコンは変えない。ただしタイトルのメニューは作者の決定で大きなボタン 2 つ(あそぶ・設定・`game/scripts/title.gd`)、部屋の画面はタイトルの延長(背景の世界と曲を止めない・`main.gd`)。入口 `game/boot/` から `game/scripts/` の class を使わない。くわしくは `docs/別のゲームにする手順.md`・`docs/auto_update.md`。背景の 3D の世界の置き方は `game/boot/title_world_config.gd`(`docs/loading_bg.md`)。
- ブラウザ版のプリセットは `tools/apply_extra.py` に持つ(`export_presets.cfg` は apply_config.py が書き直す)。

## 確かめ方
- **全部を 1 つで**:`bash tools/test_all.sh`(速い物 → 遅い物・最後に合計の「OK n・NG m」・記録 `/tmp/test_all/`)。ブラウザ版と入口の更新を省く:`--quick`(約 5 分・全部は約 15 分)。下は 1 つずつ。
- 新しい絵・GLB・シェーダー・`class_name` が入ったあとは、先に `~/.tools/godot/godot --headless --path game --import`(しないとテストが NG を出す)
- ルールのテスト(クラウド):`bash tools/setup_cloud.sh && ~/.tools/godot/godot --headless --path game -s res://tests/run_tests.gd`(最後に「OK n・NG m」、NG があれば終了コード 1。全部の .gd が読めるか・データの表のつながり `test_data`・保存の版 `test_save` も)
- 通信のテスト(サーバーを立てて 2 人で勝ち負けまで):`bash tools/test_online.sh`(最後に「OK n・NG m」)。サーバーだけ動かす:`~/.tools/godot/godot --headless --path game -s res://server/server_main.gd -- --port 8910`
- 画面の点検(3 つの iPhone の大きさ+パソコン 5 つ(16:9・16:10・21:9)×字の大きさ「小」「大」で押せる物・扇・盤のマス・字・色の差・設定・キーとマウス・縦に細い窓を数字で・画面を撮る):`bash tools/test_ui.sh`(最後に「OK n・NG m」・一覧 `/tmp/ui_sheet.png`・`/tmp/ui_sheet_pc.png`)
- 2 人の画面を並べて撮る(同じ場面のともし守りと針子・ステージ 1 と 3):`xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/split_shot.tscn -- --out=/tmp/split`(`/tmp/split/sheet.png`)
- クロスプレイの試し(Web 版=スマホ 844×390・タッチ ⇄ サーバー ⇄ ネイティブ=PC 1920×1080・キーボードで 1 戦):`bash tools/test_crossplay.sh`(最後に「OK n・NG m」・絵 `/tmp/cross/phone_*.png`・`pc_*.png`)
- 画面つきの通し(サーバー + 窓つきの客 2 つが自動で部屋 → 勝ち負け → 次へでステージ 3 まで、通信なしでわざと負ける `--lose` → /tmp/lose.png):`bash tools/test_play2.sh`/ブラウザ版も:`bash tools/test_web.sh`(書き出し → 頭なしの Chrome ⇄ サーバー ⇄ Godot)
- 敵とボスの形・技の光を盤で撮る:`xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/enemy_shot.tscn -- --out=/tmp/enemy`
- 盤の見た目と演出を撮る(入り・攻撃・色がもどる・夜・切り替わり・敵とマスの明るさの差):`xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/board_shot.tscn -- --out=/tmp/fx`
- 技の光を作り直す:skill-vfx-forge で `effects/tomoshi/*.json` を直し、`xvfb-run -a build/bin/skill_vfx_forge --export-godot effects/tomoshi <このリポジトリ>/game`(ログ `godot export result: OK`)→ `--import`
- 画面だけ通信なしで試す:`godot --path game res://main.tscn -- --local`(手もとのルール + 自動の相棒。1 章の地図から。`--stage=c1_boss` などでその戦いから・`--stage=map2` で 2 章の地図・`--fresh-cards` で はじめての札の窓をもう一度)
- 釣り合いの試し(敵・札・章の数字を直したとき):`~/.tools/godot/godot --headless --path game -s res://tools/balance_sim.gd -- --runs=300 2>&1 | grep -E "ターン|クリア"`(戦いごとの平均ターン・HP の減り・1 章と 2 章のボスまでの通しのクリアの割合。目安は `docs/設計図/章と地図.md`)
- 効果音を作り直す(合成・`game/assets/sfx/*.ogg`):`python3 tools/make_sfx.py`(試聴用の wav も:`--wav /tmp/sfx`)。一覧は `docs/設計図/効果音.md`
- BGM を作り直す(作者の Suno の WAV → `game/assets/bgm/*.ogg`):`python3 tools/make_bgm.py <WAV のフォルダ>`。場面との割り当ては `docs/設計図/BGM.md`
- オープニングの設定の点検:`python3 tools/apply_config.py --check`(OK / NG)
- オープニングの通しの録画:`bash tools/record_opening.sh /tmp/opening.mp4 36`(一覧の絵 `/tmp/opening_sheet.png`)
- 入口・更新のしくみをさわったとき:`python3 tools/test_hot_update.py`(約 5 分・終わりに「OK 17・NG 0」)
- 公開の形(Web 版どうし:スマホ 844×390 タッチ ⇄ サーバー ⇄ PC 1920×1080 キー・効果音が鳴るか):`bash tools/test_web_pair.sh`。置き場所(Pages・Render・Docker)は `docs/設計図/公開.md`
- ブラウザ版で戦いに入るときの止まり(頭なしの Chrome・スマホのつもり。部屋→1 章の 1 戦目・地図→戦い・2 章のボス):`bash tools/test_web_stall.sh`(最後に「一番長い止まり n ms」・目標 300 ms 未満・「OK n・NG m」)。止まりをなくす温めは `scripts/battle/battle_warm.gd`(戦いの物を足したら そこに入るか見る)
- ブラウザ版の書き出し:`cd game && godot --headless --path . --export-release "Web" ../build/web/index.html`(build/ は commit しない)
