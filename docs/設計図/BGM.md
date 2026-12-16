# BGM の設計図 v0.1 — 2026-12-15(作者の試聴待ち)

- 曲:作者の Suno(v6.1・歌なし・MAX ON・Weirdness 40 %。作者の契約は Premier)。ワークスペース「スマホゲーム用」。元の WAV はリポジトリに入れない。
- 作り方:`python3 tools/make_bgm.py <WAV のフォルダ>` → `game/assets/bgm/<名前>.ogg`。くり返す曲は似た所どうしを重ねてつなぐ。出てきた「もどり先」を `game/scripts/bgm.gd` の LOOP_FROM に書く。
- 鳴らす所:`Bgm.play(self, "名前")`・`Bgm.stop(self)`(`game/scripts/bgm.gd` だけ)。場面が変わっても続き、入れかわりは 1.2 秒で重なる。
- 大きさ:ファイルは -20 LUFS にそろえ、VOLUME_DB -12 → 約 -32 LUFS。効果音より控えめ。Loading の環境音は無音(opening_config.gd の AMBIENCE_DB -80)。
- ブラウザ版:BGM は Godot で鳴らさず、ページの Web Audio に OGG をそのまま渡す(`bgm.gd` の WEB_JS。ほどく・くり返し(loopStart = もどり先)・入れかわりの坂は Web Audio が別のスレッドで)。絵が重くても とぎれない。OGG は `importer="keep"`(make_bgm.py が .import も書く。`game/.gitignore` で この .import だけ commit する)。
- ブラウザ版の音の道は latencyHint "playback"(多めにためて、スマホで絵が重い瞬間に ガビっと とぎれない)。ほどいた曲は 2 つまで持つ(メモリ)。
- Godot の鳴らし方を使わない理由:STREAM は 1 フレームごとに混ぜるので絵が重いと とぎれる/SAMPLE は曲の頭で全部ほどいて止まる(戦いの入りで +0.2 秒)・もどり先を使わず頭から/途中で音の道(バス)を足すと全部無音(-117 dB。前の「ほぼ無音」の原因)。
- 設定の「BGM」なし/小/ふつう(bgm_volume 0・50・100 %・`画面とボタン_タイトル.md`)。

| 名前 | 流れる所 | もどり先 | Suno の id |
|---|---|---|---|
| title | タイトル・部屋の画面 | 33.1 秒 | f731a8d6 |
| explore | 地図・ごほうび・休む・店・ふしぎ | 2.8 秒 | 7729e84f |
| battle | 戦い(ボス戦のほか) | 22.3 秒 | 6ca0541e |
| boss | ボス戦(章の boss のマス) | 2.0 秒 | 88c5ed47 |
| win | 勝ち(効果音 reward の代わり。BGM なしのときは reward) | くり返さない | 3fe5401c |
| lose | 負け | くり返さない | c38d1895 |

- 参考作品:なし(参考作品の一覧はまだ決まっていない)。
