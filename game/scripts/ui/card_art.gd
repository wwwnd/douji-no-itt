extends RefCounted
## 札の絵(手札の扇のまん中)。絵は assets/cards/<札の id>.webp(強くした札「+」も同じ絵)。無い札は null(名前の字を出す)。
## 作り方:作者の PC の ComfyUI(Qwen-Image-Edit)で、本物のランタとツムギの絵を下敷きに「青の時代」の油絵ふうに描かせる(docs/設計図/カード.md)。

const DIR := "res://assets/cards/"
static var _cache := {}

static func of(card: Dictionary) -> Texture2D:
	var id := str(card.get("base", ""))
	if _cache.has(id): return _cache[id]
	var path := DIR + id + ".webp"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var img: Image = (load(path) as Texture2D).get_image()
		img.generate_mipmaps()        # 512 の絵を手札の小ささへ縮めても ギザギザ・ちらつきが出ない(project.godot の 2D の絵の拡大縮小 = ミップマップつき)
		tex = ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex
