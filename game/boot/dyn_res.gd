extends RefCounted
## 動的解像度(多くのゲームがする軽くし方):フレームが間に合わない端末では 3D を描く大きさを自動で下げ、間に合えば もどす。
## 字・札・ボタン(2D)は いつも画面の細かさのまま。3D だけを下げ、画面へは なめらかに のばす(盤のふちが少し やわらかくなるだけ)。
## 使う所:boot/title_world.gd(タイトルの世界)・scripts/battle/board_view.gd(戦いの盤)。数字は それぞれの config の DYN_*。
## 使い方:var d := DynRes.new(cfg) → 毎フレーム step(dt) が true を返したら d.k(0〜1)を掛けて描く大きさを決め直す。

var k := 1.0                 # 上限(RENDER_MAX_H)に掛ける倍率
var _cfg                     # DYN_* を持つ config(board_config.gd・title_world_config.gd)
var _cap := 1.0              # これより上げない(上げたらすぐ遅くなった段で止める)
var _sum := 0.0
var _n := 0
var _win := 0.0              # いまの測りの窓の経過秒
var _fast := 0.0             # 速いままの秒
var _since_up := 999.0       # 上げてからの秒
var _wait := 0.0             # 大きさを変えた直後・見え始めの 測らない秒

func _init(cfg) -> void:
	_cfg = cfg
	_wait = cfg.DYN_WAIT_SEC

## 大きさを変えたあと・画面が切りかわったあとに呼ぶ(作り直しのひっかかりを数えない)
func settle() -> void:
	_wait = _cfg.DYN_WAIT_SEC; _sum = 0.0; _n = 0; _win = 0.0

## 1 フレームぶん数える。k を変えたら true
func step(dt: float) -> bool:
	_since_up += dt
	if _wait > 0.0:
		_wait -= dt; return false
	_sum += minf(dt, 0.1); _n += 1; _win += dt     # 読みこみの大きな止まりは 0.1 秒までに
	if _win < _cfg.DYN_CHECK_SEC: return false
	var avg := _sum / maxf(1.0, float(_n))
	var win := _win
	_sum = 0.0; _n = 0; _win = 0.0
	if avg > 1.0 / _cfg.DYN_SLOW_FPS and k > _cfg.DYN_MIN_K:
		if _since_up < _cfg.DYN_LOCK_SEC: _cap = k * _cfg.DYN_STEP     # 上げたら遅くなった:この段より上へは もう行かない
		k = maxf(_cfg.DYN_MIN_K, k * _cfg.DYN_STEP); _fast = 0.0; settle()
		return true
	_fast = _fast + win if avg < 1.0 / _cfg.DYN_FAST_FPS else 0.0
	if _fast >= _cfg.DYN_UP_SEC and k < _cap:
		k = minf(_cap, k / _cfg.DYN_STEP); _fast = 0.0; _since_up = 0.0; settle()
		return true
	return false
