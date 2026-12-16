extends RefCounted
## 画面から画面へ渡す物を 1 か所に(タイトル ⇄ ゲームの本体 main.gd)。画面は場面ごとに作り直すので、渡す物はここに置く。
## 遊ぶ人の物だけ。ゲームの進み(地図・戦い)はサーバーが持つ(rules/match.gd)。2 人の部屋は scripts/nest.gd。

## タイトルで押した物(title.gd が入れ、main.gd が部屋の画面に渡す)
static var join_how := "create"     # "create"(部屋を作る)/"join"(あいことばで入る)/"link"(招待のリンク)
static var invite_code := ""        # 招待のリンクのあいことば(join_how = "link")

## ゲームからタイトルへ戻るとき(main.gd が入れ、title.gd が使って空にする)
static var title_notice := ""       # ボタンの上に出す知らせ(部屋が無い・相棒が出た など)
static var title_skip_intro := false   # 部屋から「もどる」:題名はもう出ているので、出る動きを飛ばす
