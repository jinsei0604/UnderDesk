extends Control
## はこのうらのカセットの右下に貼る「いいね」のハートのシール（2027-01-01。貼るのは自分のシール1枚だけ・2027-01-02 ユーザー決定）。
## play(from): ボタンからシールが飛んで、カセットに貼りつく。remove(): はがれて落ちる。表示だけ（数を変えるのは呼ぶ側）。
signal landed

const Heart := preload("res://src/bossmaker/social/rbm_heart.gd")
const BIG := 28
## カセット（100 の大きさ）の中の場所（右下）。
const MINE := Vector2(203, 184)
const FLY := 17.0
const SQUASH := 7.0
const BURST := 30.0

var cart: Control
var liked := false
var _from := Vector2.ZERO
var _f := -1.0
var _falling := -1.0
var _hit := false
var _bits: Array = []

func _init() -> void:
	name = "LikeSticker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)

func show_state(p_liked: bool) -> void:
	liked = p_liked
	_f = -1.0
	queue_redraw()

## 飛んでいる途中（まだ貼りついていない）か。
func flying() -> bool:
	return _f >= 0.0 and not _hit

func target() -> Vector2:
	return (cart.position / RBMDesktop.K if is_instance_valid(cart) else Vector2(34, 54)) + MINE

func play(from: Vector2) -> void:
	_from = from
	_f = 0.0
	_hit = false
	liked = true
	_falling = -1.0
	_bits.clear()
	set_process(true)

func remove() -> void:
	_falling = 0.0
	liked = false
	_f = -1.0
	set_process(true)

func _process(delta: float) -> void:
	if _f >= 0.0:
		_f += delta * 60.0
		if _f >= FLY and not _hit:
			_hit = true
			for i in 9:
				var a := TAU * (i + 0.5) / 9.0
				_bits.append([Vector2(cos(a), sin(a) * 0.8) * (1.5 if i % 2 == 0 else 1.0), 7 if i % 3 == 0 else 5])
			landed.emit()
		if _f >= FLY + BURST:
			_f = -1.0
	if _falling >= 0.0:
		_falling += delta * 60.0
		if _falling > 26.0:
			_falling = -1.0
	if _f < 0.0 and _falling < 0.0:
		set_process(false)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(cart):
		return
	var to := target()
	if _f >= 0.0 and _f < FLY:
		var k := _f / FLY
		k = k * k * (3.0 - 2.0 * k)
		var p := _from.lerp(to, k) + Vector2(0, -34.0 * sin(k * PI))
		var s := lerpf(0.55, 1.35, minf(1.0, k * 1.6)) if k < 0.62 else lerpf(1.35, 1.0, (k - 0.62) / 0.38)
		Heart.draw(self, p, BIG, "sticker", Vector2(s, s), lerpf(2.0, 7.0, sin(k * PI)))
	elif liked:
		var s := Vector2.ONE
		if _f >= FLY and _f < FLY + SQUASH:
			var q := (_f - FLY) / SQUASH
			s = Vector2(1.0 + 0.2 * (1.0 - q), 1.0 - 0.16 * (1.0 - q))
		Heart.draw(self, to, BIG, "sticker", s, 1.0)
	elif _falling >= 0.0:
		var q := _falling / 26.0
		Heart.draw(self, to + Vector2(6.0 * q, -14.0 * q + 90.0 * q * q), BIG, "sticker", Vector2.ONE, 3.0, Color(1, 1, 1, 1.0 - smoothstep(0.6, 1.0, q)))
	if _f >= FLY:
		var q := (_f - FLY) / BURST
		var away := 1.0 - (1.0 - q) * (1.0 - q)
		for b: Array in _bits:
			var at := to + (b[0] as Vector2) * (10.0 + 17.0 * away) + Vector2(0, 8.0 * q * q)
			if q < 0.55 or int(_f) % 3 != 0:
				Heart.draw(self, at, b[1], "plain", Vector2.ONE, 0.0, Color(1, 1, 1, 1.0 - smoothstep(0.75, 1.0, q)))
