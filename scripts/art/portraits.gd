class_name Portraits
## Conversation portraits for the campaign's talk scenes (first test, 2026-12-10), engraved after Urs Graf the
## Elder's busts and Landsknechte (c. 1515-25), at four times the battle's pixel density: a pixel a design unit.
##
## They are painted by the Node scripts in tools/portraits (smooth shapes inked where they meet; lines that
## wrap round each form, bare where it is lit and swelling and crossed in the shade; beards of hooked locks,
## curls, a wash laid a pixel off the print) and baked into PortraitData (node bake.js). This decodes a bust and
## puts its eyes (open, half, shut) and mouth (shut, half, open) on, so it can blink and talk.

const W := 256
const H := 296
const SCALE := 1 ## design units a pixel
enum {EYES_OPEN, EYES_HALF, EYES_SHUT}
enum {MOUTH_SHUT, MOUTH_HALF, MOUTH_OPEN}

## Who can be drawn: the player looks to the right at the lieutenant, the lieutenant to the left.
const WHO := ["rook", "hadrik", "dark_knight"]

static var _cache := {}


static func texture(who: String, eyes: int, mouth: int) -> Texture2D:
	var key := "%s%d%d" % [who, eyes, mouth]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(image(who, eyes, mouth))
	return _cache[key]


## The bust with its eyes and mouth.
static func image(who: String, eyes: int, mouth: int) -> Image:
	var bust: Dictionary = PortraitData.BUSTS[who]
	var img := _base(who).duplicate() as Image
	_patch(img, bust["eyes"], eyes)
	_patch(img, bust["mouth"], mouth)
	return img


static func _base(who: String) -> Image:
	var key := "base" + who
	if not _cache.has(key):
		_cache[key] = _decode(PortraitData.BUSTS[who]["base"], W, H)
	return _cache[key]


## Puts a feature's state on: p is [x, y, w, h, [the pixels of each state]].
static func _patch(img: Image, p: Array, state: int) -> void:
	var at := Rect2i(p[0], p[1], p[2], p[3])
	var states: Array = p[4]
	img.blit_rect(_decode(states[state], at.size.x, at.size.y), Rect2i(Vector2i.ZERO, at.size), at.position)


static func _decode(packed: String, w: int, h: int) -> Image:
	var data := Marshalls.base64_to_raw(packed).decompress(w * h * 4, FileAccess.COMPRESSION_DEFLATE)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
