# HAKO で作る物 v0.3 — 2026-12-14

決まり:大きさは HAKO の「人 = 1 の箱」。描き方は ふつうの 3D(ドット絵の加工なし)。色は 見た目.md のパレットの役わりから。作ったら GLB で書き出し、ゲームの `game/assets/3d/` に置く。
置く順(基準を先に):1 → 2 を「正解」にしてから、ほかを同じ光で並べて見る。

| 順 | 物 | カテゴリ(HAKO) | 大きさ(横×奥×高) | パーツ | 色の役わり |
|---|---|---|---|---|---|
| 1 | ランタ(ランタンの子) | 人 | 0.6 × 0.5 × 1.0(頭が大きい 2 頭身) | 頭・体・手・ランタン | 服=くすんだ青、ランタンの火だけ暖色 |
| 2 | ツムギ(はさみの子) | 人 | 0.6 × 0.5 × 1.0 | 頭・体・手・大きなはさみ | 服=灰紫、はさみ=古い真ちゅう |
| 3 | 盤のマス | 地形 | 1 × 1 × 0.15(5 × 5 枚) | 上の面・ふち | 古い紙の黄と、うすい青の 2 種を交互 |
| 4 | 祭壇 | 小物 | 0.6 × 0.6 × 0.7 | 台・屋根・まん中の穴 | 石の灰。色がもどると金 |
| 5 | 影ねずみ | 敵 | 0.5 × 0.9 × 0.5 | 体・耳・しっぽ | 黒い布、目だけ小さく光る |
| 6 | 錆びた兵隊 | 敵 | 0.45 × 0.4 × 1.25 | 体・帽子・銃・ねじまき | はげたブリキの赤茶 |
| 7 | 盤のまわりの景色 | 地形・木 | 盤の外 3 マス分 | 丘・草・木 2 本 | 夕方の地の色 |

- 顔は点 2 つくらい。素材の印は 1 体に 1 か所だけ(縫い目・つめ など)。
- まだ作らない:ダンジョンの地図(いまは 2D の札)。

## できた物(2026-12-14・HAKO ブランチ claude/lantern-thread-objects)
形は GameDev-Notes `道具/shape-lab/objects/<カテゴリ>/<キー>/make.js`(サブカテゴリ「ともしといと」)。GLB は `game/assets/3d/<キー>.glb`(人 = 1 m・原点 = 足もと・色 = 点の色)。

| キー | 物 | カテゴリ | 三角形 |
|---|---|---|---|
| tomoshi_mori | ランタ | person | 2,360 |
| hariko | ツムギ | person | 1,988 |
| board_paper・board_blue | 盤のマス(紙・青) | terrain | 216 |
| altar | 祭壇 | prop | 1,244 |
| shadow_rat・rust_soldier | 影ねずみ・錆びた兵隊 | enemy | 2,010・1,684 |
| book_hill | 古い本を積んだ丘(タイトル。丸い背・金の帯・小口のすじ・しおり・てっぺんにひらいた本) | terrain | 2,648 |
| spool・street_lantern・needle_fence | 糸巻き・ランタンの街灯・針の柵(タイトル) | prop | 900・1,080・910 |
| paper_house・far_tower | 紙の家(木の骨組み・うろこ屋根・丸窓の戸・つぎあて)・遠くの塔(タイトル) | building | 2,280・996 |
| dead_tree・button_stone | 枯れかけの木・ボタンの石(タイトル) | deco | 2,098・472 |
| flower_tuft・yarn_ball | 花と草のしげみ・糸玉(タイトル) | deco | 984・1,318 |
| thread_bunting・ink_bottle | 糸の旗・倒れたインク瓶(タイトル) | prop | 392・624 |
| symbol_library・symbol_canal・symbol_circus | 3〜5 章の象徴:ひらいた本と月・紙の舟と灯台・テントと回転木馬(タイトルの奥。1 章 rat_king・2 章 wind_general と並べる) | prop | 412・424・948 |
| title_letters | タイトルの字「Lantern & Thread」(1 字 = 1 パーツ・& は金。ブランチ claude/hako-title-letters-20261214) | prop | 2,036 |

- 作り込み:今の形を 4 方向で撮り、作者の PC の ComfyUI(WAI170 の img2img)で塗った手本に合わせて make.js に形を足す(HAKO ブランチ claude/title-props-detail の `研究/title-props-comfy/`)。三角形は今と同じくらいまで。
- 7(盤のまわりの景色)は専用の物を作らず、タイトルの物を並べた(`board_config.gd` の PROPS)。地面は章の絵 1 枚(GROUND_ART。1 章 夕ぐれの野原・2 章 ブリキの町。`python3 tools/make_battle_ground.py` で作る)。

## 2 章のボスまでの敵(2026-12-14・HAKO ブランチ claude/lantern-thread-objects)
置き方は `board_config.gd` の ENEMY_KEYS(ルールの kind = GLB の名前。無い GLB は影ねずみで代わり)。盤の上の大きさは ACTOR_SCALE 1.2 で今の 2 体とそろう。撮る:`res://tests/enemy_shot.tscn`。
| キー | 物 | 三角形 | メモ |
|---|---|---|---|
| shimi_moth・ink_hand・big_shadow_rat | しみ蛾・インクの手・大きな影ねずみ(1 章) | 1,144・1,265・3,170 | 蛾は宙にうく |
| rat_king・rat_king_side・rat_king_tail | ねずみの王さま(まん中・王冠)・家来・しっぽの結び目 | 2,118・1,688・1,096 | しっぽは マスの左右のはしで つながる。右の家来は "mirror": true |
| wind_dog・music_dancer・tin_cannon | ぜんまい犬・オルゴールの踊り子・ブリキの大砲(2 章) | 1,642・1,492・2,464 | — |
| wind_general | ぜんまい将軍(2 × 2 マス) | 4,135 | pos = 左上のマス。せなかの鍵は `wind_key(i, true)` で回る |
| gear_tile | 歯車のマス | 2,872 | `set_gear_tiles([マス…])` で盤のマスと入れかえる |


## UI の板(2026-12-14・HAKO の prop:ui_plate・ui_plate_main・ui_panel・ui_card)
- 押す板(夜の布・紙色の縫い目)/決定の板(ランタン色の布・真ちゅうの角)/窓の枠(暗い木と真ちゅう)/手札の台。
- ゲームでは 3D のまま置かず、`tools/bake_ui.tscn` で正面から撮って `assets/ui/<名前>_<状態>.png`(5 状態)→ `scripts/ui/ui_skin.gd` が 9 分割で使う。作り直し:GLB を置きかえて `xvfb-run -a godot --path game --rendering-driver opengl3 res://tools/bake_ui.tscn` → `--import`。
