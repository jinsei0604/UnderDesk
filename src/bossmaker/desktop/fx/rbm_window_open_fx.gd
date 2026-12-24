class_name RBMWindowOpenFx
extends RBMDeskFx
## アイコンから窓が開く（承認済みの 9 の前半）: 押したアイコンから四角い枠が広がり、窓の形になったところでページが出る（0.2秒）。
## ページは先に開いておき（前もって作ってある・中の処理は今までどおり）、枠が広がる間だけ見えなくしておく。

const OPEN := 12.0
const SPREAD := 9.0
const RINGS := 5
var icon := Rect2(594, 144, 26, 26)
var page: Control
var windows: Array[Rect2] = []

## 開いたページ p_page の上に重ねる。icon_px = 押したアイコンの場所（1280×720）。
static func play(host: Control, p_page: Control, icon_px: Rect2) -> void:
	if not enabled() or not is_instance_valid(p_page) or not p_page.visible:
		return
	var fx := RBMWindowOpenFx.new()
	fx.page = p_page
	fx.icon = Rect2(icon_px.position / K, icon_px.size / K)
	fx.windows = windows_of(p_page)
	fx.length = OPEN
	fx.cues = [[0, "desk_window_open", 0.0]]
	fx.start(host)

## ページの中の窓（ドット）。
static func windows_of(p_page: Control) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for n in p_page.find_children("*", "Control", true, false):
		if (n is RBMDesktopParts.PcWindow or n.has_meta("fx_window")) and (n as Control).is_visible_in_tree():
			var r := (n as Control).get_global_rect()
			out.append(Rect2(r.position / K, r.size / K))
	return out

func _step(_f: float) -> void:
	fade(page, 0.0)

func _paint(f: float) -> void:
	for w in windows:
		for e in RINGS:
			var k := p(f - e * 1.1, 0.0, SPREAD)
			if k <= 0.0 or k >= 1.0:
				continue
			var r := lr(icon, w, io(k) * 0.4 + k * 0.6)
			var a := Rect2(r.position.round(), r.size.round())
			_ring(a, Color(0, 0, 0, 0.55))
			_ring(a.grow(1.0), Color(1, 1, 1, 0.95 - e * 0.16))

func _ring(r: Rect2, col: Color) -> void:
	box(self, r.position.x, r.position.y, r.size.x, 1, col)
	box(self, r.position.x, r.end.y - 1.0, r.size.x, 1, col)
	box(self, r.position.x, r.position.y + 1.0, 1, r.size.y - 2.0, col)
	box(self, r.end.x - 1.0, r.position.y + 1.0, 1, r.size.y - 2.0, col)
