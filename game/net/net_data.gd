# 通信の数字はここだけに書く(ルールの数字は rules/data/)。
extends RefCounted

const VERSION := 8               # メッセージの形の版。変えたら上げる(ちがう版の客は切る)。2 = もう一度(again・leave)・3 = 決定の取り消し(unselect)・ターンの秒・4 = 席ごとに見える物だけ(rules/seat_view.gd)・preview は枚数だけ・5 = 章と地図(run・choose)・6 = 部屋の待ち合い(lobby・begin・人形の見た目)・7 = 2 人の部屋(pal)・8 = 2 人のセーブ(me・offer・begin の resume・run の save)
const PORT := 8910               # サーバーの WebSocket のポート(手もとの試し)
const SERVER_URL := "ws://127.0.0.1:8910"  # 画面がつなぐサーバーの既定(PC 版・手もとの試し。試しは --server=…)
const WEB_SERVER_URL := "wss://lantern-thread.onrender.com"  # ブラウザ版の既定(ページに ?server=… が無いとき)。公開の置き場所(docs/設計図/公開.md)。書き出しのワークフローが repo の変数 SERVER_URL で書きかえる
const REJOIN_SECONDS := 60.0     # 切れた人が同じあいことばで戻れる時間
const REMATCH_SECONDS := 120.0   # 勝ち負けのあと部屋を残す時間(2 人とも「次へ」「もう一度」で同じ部屋のまま続ける)
const HANDSHAKE_SECONDS := 5.0   # つないでから WebSocket が開くまでの待ち
const WAKE_SECONDS := 120.0      # つながらないとき「サーバーを起こしています」でつなぎ直しを続ける時間(無料のサーバーは 15 分だれも来ないと止まり、1 分ほどで起きる)
const WAKE_TRY_SECONDS := 10.0   # 起こしているあいだ、1 回のつなぎの待ち
const WAKE_RETRY_SECONDS := 3.0  # 起こしているあいだ、つなぎ直す間かく
const PING_SECONDS := 25.0       # 客が何も送らないとき、つながりを保つために ping を送る間かく(あいだの proxy に切られないように)
const MAX_MSG_BYTES := 16384     # 1 通の大きさの上限(超えたら切る。2 人のセーブ offer と、セーブつきの run が入る大きさ)
const RATE_PER_SEC := 10.0       # 1 秒に送れる数(ならし)
const RATE_BURST := 20.0         # まとめて送れる数(超えたら切る)
const MAX_ID_LEN := 32           # 端末の印(me)の字の長さの上限
const MAX_PICK_LEN := 40         # choose の pick の字の長さの上限(形の点検)
const PAL_KINDS := ["hi", "nest", "in", "out"]   # pal(2 人の部屋。サーバーは中を見ずに相棒へ渡す)の kind
const MAX_PLAYS := 10            # 1 ターンに送れるカードの数の上限(形の点検)
const MAX_PEERS := 200           # 同時につなげる数
const KICK_DELAY := 0.2          # 切る知らせを送ってから閉じるまで(秒)
const CODE_DIGITS := 4           # あいことばのけた数
const LOOK_COUNT := 4            # 人形の見た目の数(0〜3。形は scripts/battle/board_config.gd の DOLL_LOOKS)
const BUILD := "dev"               # 書き出した版の印(ブラウザ版はワークフローが commit の頭 7 字を入れる)。タイトルの下に小さく出す(古いページ・キャッシュを見分ける)
