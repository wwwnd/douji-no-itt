# 通信の数字はここだけに書く(ルールの数字は rules/data/)。
extends RefCounted

const VERSION := 3               # メッセージの形の版。変えたら上げる(ちがう版の客は切る)。2 = もう一度(again・leave)・3 = 決定の取り消し(unselect)・ターンの秒(create の turn_seconds)
const PORT := 8910               # サーバーの WebSocket のポート(手もとの試し)
const SERVER_URL := "ws://127.0.0.1:8910"  # 画面がつなぐサーバーの既定(変えるのはここだけ。試しは --server=…、ブラウザ版はページの ?server=…)
const REJOIN_SECONDS := 60.0     # 切れた人が同じあいことばで戻れる時間
const REMATCH_SECONDS := 120.0   # 勝ち負けのあと部屋を残す時間(2 人とも「もう一度」で同じ部屋の 2 戦目)
const HANDSHAKE_SECONDS := 5.0   # つないでから WebSocket が開くまでの待ち
const MAX_MSG_BYTES := 4096      # 1 通の大きさの上限(超えたら切る)
const RATE_PER_SEC := 10.0       # 1 秒に送れる数(ならし)
const RATE_BURST := 20.0         # まとめて送れる数(超えたら切る)
const MAX_PLAYS := 10            # 1 ターンに送れるカードの数の上限(形の点検)
const MAX_PEERS := 200           # 同時につなげる数
const KICK_DELAY := 0.2          # 切る知らせを送ってから閉じるまで(秒)
const CODE_DIGITS := 4           # あいことばのけた数
