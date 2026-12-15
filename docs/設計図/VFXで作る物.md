# SKILLVFXFORGE で作る物 v0.1 — 2026-12-14

決まり:数字は skill-vfx-forge の `effects/tomoshi/*.json`(ゲーム専用の部品は `parts/tomoshi/`)。forge のリポジトリで `xvfb-run -a build/bin/skill_vfx_forge --export-godot effects/tomoshi <douji-no-itt>/game`(ログ `godot export result: OK`)→ このリポジトリで `--import`。
`game/vfx_forge/` に書き出す(中の .gd・シェーダーは forge の物。直さない)。
- 出すのは `scripts/battle/board_fx.gd`、場所と大きさは board_config.gd の VFX_SCALE・VFX_SPOTS。色は夕暮れの地に合わせる(パレットはまだ)。光る物はランタンと味方の技だけ(敵は暗い色)。
時間は 予兆 → ヒット → 余韻 の 3 つに分ける。ターンの解決は速く見せたいので、1 つ 0.6 秒以内。

| 順 | エフェクト | いつ | ねらい |
|---|---|---|---|
| 1 | 縫う | ツムギの攻撃 | 糸が走って、敵に縫い目が残る |
| 2 | 灯す | ランタの守り | ランタンの光の輪が人形を包む |
| 3 | 照らす | 敵の予告を 1 マスずらす | 光が予告のマスを押す |
| 4 | 連携 | 2 人が同じ敵を攻撃 | 2 つの技が重なって一段大きく(1.5 倍の手ごたえ) |
| 5 | 敵の一撃(ねずみ・兵隊) | 敵の行動 | 暗い色。予告のマスにだけ落ちる |
| 6 | 色がもどる | 戦いに勝った | 勝ったマスから外へ、色が 1 段ずつ広がる(色の広がりは盤の仕上げで済み。粒や光を足すなら forge で) |
| 7 | 予告のマス | ずっと | マスの色が ゆっくり息をする(記号は使わない)(盤の印のシェーダーで済み) |

## できた物(2026-12-14・forge のブランチ claude/project-thread-jphek9。書き出しの仕組みは forge の claude/project-thread-bit63n)
| 名前 | 中身(forge の部品) | 出る所 |
|---|---|---|
| sew | 糸の縫い目 3 本(tomoshi/thread/stitch)・当たりの火花・光の星・輪 | 攻撃が当たった敵(攻撃の向きに) |
| combo | 切り上げ + 縫い目 + 大きな星と輪 | 連携の攻撃 |
| light | 足もとの光の輪・光の幕・のぼる火の粉・またたく星(ランタンの色) | 灯すの人形 |
| shine | 広がる輪・のぼる光の線(紙の黄) | ずらした後の予告のマス |
| enemy_hit | 暗いむらさきの輪 2 つと影の煙(tomoshi/enemy/drop) | 敵の一撃の予告のマス |
| restore | 金の輪・はじける光・星 | 色がもどる始まり(最後にたおした敵のマス) |
| rat_crush | 暗い輪 3 重と横へ広がる影の煙(tomoshi/enemy/drop・crush) | ねずみの王さまの 3 体重ねの予告のマス |
| general_cross | さびた歯車の火花と輪(tomoshi/enemy/gear_burst) | ぜんまい将軍の十字の予告のマス |
| winding | 真ちゅうの輪がゆっくり広がり、粒がのぼる(tomoshi/enemy/winding・2.4 秒・点滅なし) | ねじを巻く将軍の足もと(`fx_enemy("winding", i)`)。ねらいどきの合図 |
