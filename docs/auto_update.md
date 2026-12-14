# 自動アップデート(Loading 画面の中で、閉じずに更新)

RELIQUIAE(wwwnd/Game3D)で作ったしくみ。名前と配る先は `game/boot/opening_config.gd`(APP_NAME・UPDATE_URL・RELEASE_REPO)。下の <名前> = APP_NAME。


### 遊ぶ人の流れ
1. <名前>.exe を開く → ロゴ(飛ばせない)。その間に裏で新しい版を確かめはじめる。
2. **Loading 画面**(いつも出る・4.6 秒より短くはならない)。新しい版があれば、その場で変わった分だけとって入れかえる(進み具合のゲージと MB)。**ゲームは閉じない。**
3. 本体を読んで、タイトルへ。つながらないときは今の版で始まる。
4. 入口の zip を開いた直後(本体がまだ無い)も同じ:Loading の中で本体をとって、そのままタイトルへ。つながらなければ、つながるまで待つ。
5. 起動し直しになるのは、**入口そのもの**が変わった版だけ(めったにない。下の「入口」)。
6. 新しい版が始められなかったとき:Loading で気づいて止まり(まっ黒にしない)、次の起動でひとつ前の版にもどる。その版は、次の版が出るまで取り直さない。

### しくみ:ゲームを 2 つに分けた
| | 中身 | 置き場所 | 変わったとき |
|---|---|---|---|
| **入口** | ロゴ・Loading 画面・更新の係・オープニングの設定・その字と絵(`game/boot/`・logo.tscn・loading.tscn・書き出しの「… Entrance」)。サンプルで約 5MB | <名前>.exe・<名前>.pck | 起動し直し |
| **本体** | ゲームの全部(土台 `_update/base.pck` + 差分 `_update/patch.pck`) | 隠しフォルダ `_update/` | **閉じずに入れかえ** |
- 起動のときに Godot が読むのは入口だけ。本体は、Loading 画面で更新を確かめたあとに `Updater.load_body()` で読む(`ProjectSettings.load_resource_pack`)。
  まだ読んでいないファイルなので、動いたまま取りかえられる。
- **入口の決まり:`game/boot/` のコードは、本体(`scripts/` の UiTheme・I18n・Gfx など)を 1 つも使わない。** Godot 4.7.2 で確かめたこと:
  動いている途中で読んだ pck は、まだ読んでいないスクリプトと新しい class_name には効く。**もう読んだスクリプトと autoload は古いまま**。
  入口が本体の部品を先に読むと、その部品だけ古い版のまま残る。だから Loading 画面は、色・字・フォントを入口の設定(`boot/opening_config.gd`)から読む。本体(UiTheme・タイトル)が同じ設定を読むのはよい(入口のほうが先に読まれているだけ)。
- 同じ理由で、autoload は入口の `Updater` だけ。`Keys`(操作の割り当て)は autoload をやめ、`Keys.i.…` で初めて使われたときに作る形にした
  (あとから autoload を足す方法は、スクリプトが「Keys を知らない」で読めず、だめだった)。本体の入口(title.gd・main.gd)が `Keys.ensure()` を最初に呼ぶ。
- **C# を使うゲーム**:書き出すと exe のとなりに `data_<名前>_…/`(.NET の部品)ができる。起動のときに読まれるので入口と同じあつかい = **C# を直した版は起動し直し**。
  配る道具が一覧に入れ、入口の zip にも入れる(調べる用の .pdb は配らない)。中身が前と同じファイルは、とり直さない。GDScript だけの直しは閉じずに入る(2026-12-05・`test_hot_update.py` の F・G)。
- project.godot の設定(窓・描き方・入力)は入口の pck が持つ。変えると入口が変わる = その版は起動し直し。
- 何が起きたかは `_update/log.txt` に 1 行ずつ残る(作者の PC ではターミナルを見られないので、調べるときはこれを読む)。

### 中身
- `game/boot/updater.gd`(autoload = Updater):一覧を見る・とる・sha256 を確かめる・入れかえる(本体だけ = `_apply_hot`/入口も = `_apply_restart` のスクリプト)・
  本体を読む(`load_body`)・ひとつ前にもどす(`_restore_backup`・`bad_version`)。
- `game/boot/logo_intro.gd` + `logo.tscn`:ロゴの演出 → いつも Loading へ。
- `game/boot/loading_screen.gd` + `loading.tscn`:Loading 画面。`game/boot/loading_bg.gdshader` と `game/boot/bg/`:背景(下の「Loading の背景」)。
- `tools/release.py`:全部入りの書き出し → 入口の pck → 土台と差分(Godot の --export-patch)→ 配る前の点検(入口+土台+差分を Linux で本当に起動して指紋を比べる)→
  45MB ごとに分けて dl/f/ → manifest.json・入口の zip・ページ。終わりに「閉じずに更新」か「起動し直しの更新」かを言う。
  入口の pck は、中身が前の版と同じなら前の物をそのまま使う(むだに起動し直しにしない)。
- 土台を新しくするのは、差分が 40MB より大きいとき・点検で合わなかったときだけ(project.godot・class_name が変わっても、もう土台は変えなくてよい)。

- **入口に新しいファイルを足したら `python3 tools/apply_config.py`**(`export_presets.cfg` の「… Entrance」の export_files を作り直す)。preload で読むスクリプトも自動では入らない
  (RELIQUIAE で ambience.gd を書き忘れて、書き出した版だけ Loading が動かなかった。エディタからの起動では気づけない → 通しの試し `test_hot_update.py` で見つかる)。

### 確かめ方
- **通しの試し(合格の線つき・約 3 分)**:`python3 tools/fetch_templates.py --linux` → `python3 tools/test_hot_update.py`。終わりに「OK 17・NG 0」。
  A 入口の zip から閉じずにタイトルまで/B 本体の字を変えた差分/B2 新しい class_name/C つながらない/D こわれた版(気づく・もどる・取り直さない・直した版は入る)/E 入口(設定の字)が変わると起動し直し。
- 画面だけ:`godot --path game --rendering-driver opengl3 -- --loading-test=check|dl|restart|offline|wait|broken|load --loading-shot=/tmp/a.png`(`--lang=ja`)。
- `--no-update` で確かめない。`--update-url=…` で置き場所を変える。

### Loading の背景
`docs/loading_bg.md`。
