# BGM の設計図 v0.1 — 2026-12-15(仮の組み込み・作者の試聴待ち)

- 曲:作者の Suno(v6.1・歌なし・MAX ON・Weirdness 40 %。作者の契約は Premier)。ワークスペース「スマホゲーム用」。元の WAV はリポジトリに入れない。
- 作り方:`python3 tools/make_bgm.py <WAV のフォルダ>` → `game/assets/bgm/<名前>.ogg`。くり返す曲は似た所どうしを重ねてつなぐ。出てきた「もどり先」を `game/scripts/bgm.gd` の LOOP_FROM に書く。
- 鳴らす所:`Bgm.play(self, "名前")`・`Bgm.stop(self)`(`game/scripts/bgm.gd` だけ)。場面が変わっても続き、入れかわりは 1.2 秒で重なる。
- 大きさ:ファイルは -20 LUFS にそろえ、VOLUME_DB -12 → 約 -32 LUFS。効果音より控えめ。Loading の環境音は PR 6 で無音(AMBIENCE_DB -80)。
- ブラウザ版:BGM のプレイヤーは playback_type = STREAM。既定(sample)だと公開版でタイトルの曲がほぼ無音(-100 dB)だった。同時に、途中で足したバス「Ambience」もやめた(どちらが原因かは分けて調べていない)。
- 設定 → 音:BGM の大きさ なし/25/50/100 %(bgm_volume)。「音を消す」は BGM も消す。

| 名前 | 流れる所 | もどり先 | Suno の id |
|---|---|---|---|
| title | タイトル | 33.1 秒 | f731a8d6 |
| explore | **仮**:部屋の画面(地図がまだ無い) | 2.8 秒 | 7729e84f |
| battle | 戦い(最後のステージより前) | 22.3 秒 | 6ca0541e |
| boss | **仮**:最後のステージ(ボスがまだいない) | 2.0 秒 | 88c5ed47 |
| win | 勝ち(効果音 reward の代わり。BGM なしのときは reward) | くり返さない | 3fe5401c |
| lose | 負け | くり返さない | c38d1895 |

- 地図・ボスができたら:`main.gd` の「仮:」の 2 行を直す。
- 参考作品:なし(参考作品の一覧はまだ決まっていない)。
