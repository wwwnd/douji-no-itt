extends RefCounted
class_name Gfx
## 表示の設定(言葉・画質)。言葉は English / 日本語(はじめは English)。画質の段は 低・中・高・最高。はじめは「高」。user://graphics.json に覚えておく。
## 「最高」は style_lab の --hq と同じ数字(1.5 倍で描く・MSAA 4x+TAA・影 8192・SSAO/SSIL 高)。
## ブラウザ版(Compatibility の描き方)では TAA・影の細かさ・SSAO などは使えないので、描く大きさとギザギザ消しだけ当てる。
## 自動の試し(クラウド)は「低」で回す(no_save = true にして、作者の設定ファイルは読まない・書かない)。

const PATH := "user://graphics.json"
const VERSION := 1             # 設定のファイルの形の版(SaveFile。変えたら _migrate に 1 段足す)
const TIER_ORDER := ["low", "mid", "high", "ultra"]
const TIER_NAMES := {"low": "低", "mid": "中", "high": "高", "ultra": "最高"}
const TIER_NOTES := {      # 短い 1 行だけ(説明しすぎない)
	"low": "軽さを優先。",
	"mid": "ふつうの PC 向け。",
	"high": "きれいさ優先(はじめの値)。",
	"ultra": "いちばんきれい。とても重い。",
}
const TIERS := {
	"low":   {"scale": 0.75, "msaa": Viewport.MSAA_DISABLED, "fxaa": true,  "taa": false, "aniso": Viewport.ANISOTROPY_4X,
			  "shadow": 2048, "soft": RenderingServer.SHADOW_QUALITY_HARD, "ssao": false, "ssao_q": RenderingServer.ENV_SSAO_QUALITY_LOW, "ssil": false},
	"mid":   {"scale": 1.0, "msaa": Viewport.MSAA_2X, "fxaa": false, "taa": false, "aniso": Viewport.ANISOTROPY_8X,
			  "shadow": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "ssao": true, "ssao_q": RenderingServer.ENV_SSAO_QUALITY_MEDIUM, "ssil": false},
	"high":  {"scale": 1.0, "msaa": Viewport.MSAA_4X, "fxaa": false, "taa": true, "aniso": Viewport.ANISOTROPY_16X,
			  "shadow": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "ssao": true, "ssao_q": RenderingServer.ENV_SSAO_QUALITY_HIGH, "ssil": false},
	"ultra": {"scale": 1.5, "msaa": Viewport.MSAA_4X, "fxaa": false, "taa": true, "aniso": Viewport.ANISOTROPY_16X,
			  "shadow": 8192, "soft": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "ssao": true, "ssao_q": RenderingServer.ENV_SSAO_QUALITY_HIGH, "ssil": true},
}

## text_size = 字の大きさ(small/mid/large。scripts/ui/battle_theme.gd の TEXT_SIZES)・reduce_motion = 動きを減らす・
## turn_seconds = 部屋を作るときの 1 ターンの秒(rules/data の TURN_SECONDS_CHOICES)・strong_marks = 予告の模様を濃く(盤が読む)・
## sfx_volume = 効果音の大きさ(SFX_VOLUMES の % → Sfx.user_db)・bgm_volume = BGM の大きさ(BGM_VOLUMES の % → Bgm.user。0 = なし)・sfx_mute = 前の「音を消す」(設定の窓には無い。読むと BGM・効果音の「なし」に移す)
const DEFAULTS := {"tier": "high", "fullscreen": true, "vsync": true, "lang": "en", "text_size": "small", "reduce_motion": false, "turn_seconds": 20,
	"strong_marks": false, "sfx_volume": 100, "bgm_volume": 100, "sfx_mute": false}
const SFX_VOLUMES := [0, 50, 100]      # 設定の「効果音」なし・小・ふつう(0 = 鳴らさない)
const BGM_VOLUMES := [0, 50, 100]      # 設定の「BGM」なし・小・ふつう
static var settings := DEFAULTS.duplicate()   # 言葉ははじめ English(作者)
static var no_save := false      # 自動の試し・見本を撮るときは true
static var _loaded := false

static func ensure_loaded() -> void:
	if _loaded: return
	_loaded = true
	if OS.has_feature("web"): settings.fullscreen = false
	if no_save:
		settings = DEFAULTS.duplicate()
		settings.merge({"tier": "low", "fullscreen": false, "vsync": false}, true)
		for s in OS.get_cmdline_user_args():      # 試しで日本語の画面を撮る:--lang=ja/字の大きさ:--text-size=large/動きを減らす:--reduce-motion
			if s.begins_with("--lang="): settings.lang = s.substr(7)
			if s.begins_with("--text-size="): settings.text_size = s.substr(12)
			if s == "--reduce-motion": settings.reduce_motion = true
		apply_sound()
		return
	var d := SaveFile.read(PATH, VERSION, _migrate)
	for k in d.keys():
		if settings.has(k) and SaveFile.same_kind(d[k], DEFAULTS[k]): settings[k] = d[k]
	if not TIERS.has(settings.tier): settings.tier = "high"
	apply_sound()

## 古い設定を今の形へ(SaveFile.read が呼ぶ)。版 0 = 版のない前の形
static func _migrate(d: Dictionary, from: int) -> Dictionary:
	if from < 1 and bool(d.get("sfx_mute", false)):      # 前の「音を消す」(いまは設定の窓に無い)→ BGM と効果音を「なし」に移す
		d["sfx_mute"] = false; d["sfx_volume"] = 0; d["bgm_volume"] = 0
	return d

## 音の設定を Sfx(scripts/sfx.gd)と Bgm(scripts/bgm.gd)に当てる
static func apply_sound() -> void:
	Sfx.user_db = linear_to_db(clampf(float(settings.get("sfx_volume", 100)) / 100.0, 0.01, 1.0))
	Sfx.muted = bool(settings.get("sfx_mute", false)) or int(settings.get("sfx_volume", 100)) <= 0
	Bgm.user = clampf(float(settings.get("bgm_volume", 100)) / 100.0, 0.0, 1.0)
	Bgm.muted = bool(settings.get("sfx_mute", false))

static func set_value(key: String, v, tree: SceneTree) -> void:
	ensure_loaded()
	settings[key] = v
	if key.begins_with("sfx_") or key.begins_with("bgm_"): apply_sound()
	elif key != "turn_seconds": apply(tree)      # ターンの時間は部屋を作るときに読むだけ(画面に当てる物は無い)
	if no_save: return
	SaveFile.write(PATH, settings, VERSION)

static func full_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

## タイトル用の軽い版:言葉と窓(全画面・vsync)だけ。画質(MSAA・TAA・描く大きさ)は当てない。
## タイトルは 2D なので画質はいらず、当てると描く準備がやり直しになって、Loading からタイトルへの切りかわりで一瞬止まる(作者 2026-12-04「Loading が終わったあと一瞬カクつく」)。
static func apply_light(tree: SceneTree) -> void:
	ensure_loaded()
	I18n.set_lang(str(settings.lang))
	_apply_window()

static func _apply_window() -> void:
	if not OS.has_feature("web") and not no_save:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
		var fs := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if bool(settings.fullscreen) != fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

## いまの段を、画面(viewport)・影・空気(Environment)に当てる。場面が変わったら呼び直す
static func apply(tree: SceneTree) -> void:
	ensure_loaded()
	I18n.set_lang(str(settings.lang))
	var p: Dictionary = TIERS[settings.tier]
	var vp := tree.root
	vp.msaa_3d = p.msaa
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if p.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = p.scale
	if full_renderer():
		vp.use_taa = p.taa
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if p.scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.anisotropic_filtering_level = p.aniso
		vp.positional_shadow_atlas_size = p.shadow
		RenderingServer.directional_shadow_atlas_set_size(p.shadow, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(p.soft)
		RenderingServer.positional_soft_shadow_filter_set_quality(p.soft)
		RenderingServer.environment_set_ssao_quality(p.ssao_q, true, 0.5, 2, 50, 300)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, true, 0.5, 4, 50, 300)
		for we in tree.root.find_children("*", "WorldEnvironment", true, false):
			var env: Environment = we.environment
			if env: env.ssao_enabled = p.ssao; env.ssil_enabled = p.ssil
	if not OS.has_feature("web") and not no_save:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
		var fs := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if bool(settings.fullscreen) != fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
