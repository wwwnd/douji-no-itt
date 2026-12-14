# Loading からタイトルまで続く背景と環境音

RELIQUIAE(wwwnd/Game3D)で作ったしくみ。絵・音・色は `game/boot/opening_config.gd` の 4・5 の節で差しかえる。
RELIQUIAE 版の絵と音の作り方(AI の絵・計算で作る 68 秒の環境音・作者とのやりとり)は、wwwnd/Game3D の `docs/loading_bg.md`(ブランチ `archive/opening-reliquiae-v0.1.20`)。

## しくみ
- 背景と環境音は、場面の外の部品 **`game/boot/ambience.gd`(/root/BootAmbience)** が持つ。Loading 画面が作り、タイトルへ移るときは Loading の字とゲージだけが消える。
- タイトル(本体の title.gd)は、この部品があれば自分の下地を出さず、まん中を少し暗くする幕(C_TITLE_DIM)だけをかける。
- ゲームに入るとき:0.6 秒で背景と音が消え、画面も暗くなってからゲームへ。ゲームの場面は始めに `stop_now()` を呼ぶ。タイトルにもどると、また出る。
- 本体から呼んでよいのは `fade_in(秒)`・`fade_out(秒)`・`stop_now()`・`big_ripple(uv)` だけ(入口の部品なので、名前で探して call する)。

## 絵
- `BG_FILES` の順にめぐる(起動ごとに 1 枚目が変わる・11 秒見せて 3.5 秒かけて次へ)。1 枚だけなら入れかわらない。1 枚も無いときは計算だけの模様。
- 16:9 の JPEG。もともと暗い絵が合う。左下は Loading の字を置くので暗く空ける。窓の形がちがっても、のびずに切りぬかれる。

## 3D の世界(`BG_MODE = "world"`・いまの設定)
- 絵の代わりに、HAKO の GLB(`game/assets/3d/`)だけを並べた夕暮れの小さな世界を出す。作るのは `game/boot/title_world.gd`。
- 置き方の数字(物の場所・地面のマス・カメラのパン・空と霧と光の色・ドットの数・色の段・ディザ)は `game/boot/title_world_config.gd` だけ。
- 640 × 360 ドット(横は画面の形で広げる)の SubViewport に描き、`title_world.gdshader` で最近点の拡大・空のグラデーション・色あせ・まん中を暗く空ける・ランタンのにじみ・波紋・1 色 COLOR_LEVELS 段(いま 12)に丸める(4×4 ディザは DITHER・いま 0 = なし)にして出す。
- 物の陰は `title_world_obj.gdshader`(点の色+4 段の陰)。暖かい光はともし守りのランタン 1 つだけ(拍で少し明るくなる)。
- 色は案 A:世界は色あせ、ランタンのまわりと題名のまわりだけ色。ランタンから色の波がゆっくり広がり、題字にも色の波(数字は title_world_config.gd の SAT_NEAR〜TITLE_WAVE_LOW)。
- 本体から `title_dock(true/false, 秒)` を呼ぶと、題字が小さく上へよける/もどる(部屋の画面など)。
- 題名は HAKO の「タイトルの字」(`TITLE_KEY`)。本体が big_ripple を呼ぶと、2D の題名の場所に灰色の字が 1 字ずつ立ち上がり、& に灯 → 左右へ色がもどる(2D の題名は見えなくするだけで、並びは同じ)。
- 入り方・波紋・消え方は絵のときと同じ(fade_in・big_ripple・fade_out)。ゲームの間は描かない。`BG_MODE = "picture"` で絵にもどる。

## 動き(`game/boot/loading_bg.gdshader`)
- 絵の手前に「透明なかたまりの表面」(なめらかな高さの場)を置き、その傾きで絵を屈折させる。ゆっくりただようかたまり 4 つ+長い波 2 つ+拍ごとに広がる細い波紋。
  ノイズで絵をずらす方法は、線の境目が見えるので使わない(RELIQUIAE で試してやめた)。
- 息づかい(ゆっくり寄ったり引いたり・1 回 = 8 拍)/脈(拍ごとに、絵の赤みの強い所が BG_PULSE_COLOR で少し明るくなり、赤だけにじむ)/霧(BG_FOG_COLOR)/表面のつや(BG_SHINE_COLOR)/粒。
- タイトルが浮かぶとき:`big_ripple(題名の場所)` で大きな波紋が 2 本広がる。
- 強さは設定の BG_STRENGTH・BG_DARK・BEAT_LEN。

## 環境音
- つなぎ目のない輪の .ogg(`AMBIENCE`)。約 3 秒でフェードインし、タイトルまで続く。
- **画面の脈と息づかいは、音の再生位置に合わせてある**(ambience.gd が shader の `beat_t` に渡す)。拍のある音は、拍の秒数を BEAT_LEN と同じにし、輪の長さを「BEAT_LEN × 8 の倍数」にすると、息づかいもつなぎ目なく回る。
- サンプルの音は `tools/make_sample_assets.py amb`(低い和音+空気の音+拍ごとのやわらかい低い音・68 秒)。仮の物。
- Claude は音を耳で聞けない。聞いた感じは作者が決める。

## 確かめ方
- `--frametimes`:毎コマの時間・場面の名前・音の再生位置と音量を `[FT]` で出す(Loading の 0.1 秒目から音が鳴り、約 3 秒で上がるか・切りかわりで重いコマがないか)。
- `--loading-bg=N`:N 枚目の絵から始める(撮る用)。
