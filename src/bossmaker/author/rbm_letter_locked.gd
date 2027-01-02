extends Control
## 裏の箱に鍵がかかっている時、右側に出る紙（2027-01-01 ユーザー決定「表が全部クリアできたら裏に挑戦できる」）。
## 表の15通のうち、倒した分の角に赤い丸の印がつく（顔には重ねない・2027-01-02）。表示だけ。

signal back_pressed

const K := RBMDesktop.K
const SIZE := Vector2(252, 318)
const ART := "res://assets_bossmaker/ui/author/"

var back: Button
var _entries: Array = []
var _cleared: Array = []
var _faces: Array[Control] = []

func _init() -> void:
	name = "AuthorLockedPaper"
	size = SIZE * K
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadow := ColorRect.new()
	shadow.position = Vector2(5, 6) * K
	shadow.size = SIZE * K
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent = true
	add_child(shadow)
	var paper := TextureRect.new()
	paper.texture = load(ART + "paper.png")
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.size = SIZE * K
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.show_behind_parent = true
	add_child(paper)
	back = Button.new()
	back.name = "LockedBackButton"
	back.text = tr("表の箱にもどる")
	back.position = Vector2(16, 284) * K
	back.size = Vector2(220, 22) * K
	back.focus_mode = Control.FOCUS_ALL
	RBMDesktop.style_button(back, "sub")
	back.pressed.connect(back_pressed.emit)
	add_child(back)

## entries = 先に倒しておく箱の挑戦状、cleared = 倒した id
func show_state(entries: Array, cleared: Array) -> void:
	_entries = entries
	_cleared = cleared
	for f in _faces:
		f.queue_free()
	_faces.clear()
	for i in entries.size():
		var at := Vector2(18 + (i % 5) * 44, 124 + (i / 5) * 46)
		var beaten: bool = cleared.has(entries[i].id)
		var f := RBMAvatar.build_framed(str(entries[i].boss), Rect2(at * K, Vector2(38, 38) * K), Color("9aa3b5") if beaten else Color("b9a67c"), "LockedFace%d" % i, K)
		f.modulate = Color.WHITE if beaten else Color(0.42, 0.38, 0.34, 0.55)
		add_child(f)
		_faces.append(f)
		if beaten:
			var s := Control.new()
			s.name = "LockedDone%d" % i
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.position = (at + Vector2(27, -4)) * K
			s.draw.connect(func():
				RBMDesktop.disc(s, 8, 8, 8, RBMAuthorLetter.STAMP_PAPER)
				RBMDesktop.disc(s, 8, 8, 7, RBMAuthorLetter.STAMP_RED)
				var d := RBMDesktop.icon_size("ok")
				RBMDesktop.draw_icon(s, "ok", roundf(8.0 - d.x / 2.0), roundf(8.0 - d.y / 2.0), RBMAuthorLetter.STAMP_PAPER))
			add_child(s)
			_faces.append(s)
	queue_redraw()

func _draw() -> void:
	var ink := Color("2c2118")
	RBMDesktop.draw_text(self, 16, 16, tr("まだ開けられない箱"), 10, Color("735624"))
	RBMDesktop.rect(self, 16, 29, 220, 1, Color("c9ad74"))
	RBMDesktop.draw_text(self, 16, 36, tr("裏の挑戦状"), 24, ink, true)
	var y := 68.0
	for l in RBMAuthorLetter.lines(tr("表の挑戦状を十五通すべて倒した方に鍵をお送りします。裏はレベルが違います。"), RBMDesktop.font_regular(), RBMDesktop.SIZE, 222.0 * K):
		RBMDesktop.draw_text(self, 16, y, l, 12, Color("3a2f25"))
		y += 16.0
	var beaten := _entries.filter(func(e): return _cleared.has(e.id)).size()
	RBMDesktop.draw_text(self, 16, 264, tr("倒した表の挑戦状"), 12, Color("5f554a"))
	RBMDesktop.draw_text(self, 16, 264, "%d / %d" % [beaten, _entries.size()], 12, ink, true, HORIZONTAL_ALIGNMENT_RIGHT, 220)
