extends Control
## 通報の紙（2027-01-01）: 理由を1つ選んで、HAMAL に知らせる。「知らせる」で sent が出るので、送るのは呼ぶ側。
## 届いたら accept() で「受付」の判子が押されて閉じ、届かなければ refuse() で理由を出して、もう一度押せるようにする。
signal sent(reason: String)
signal closed

const K := RBMDesktop.K
const Sound := preload("res://src/bossmaker/rbm_audio.gd")
const Escape := preload("res://src/bossmaker/rbm_escape.gd")
const AT := Rect2(184, 74, 272, 218)
const REASONS := [["words", "不快な名前や言葉"], ["personal", "個人の情報"], ["copied", "ほかの人の物の無断使用"], ["other", "そのほか"]]
const STAMP := Color("d6372b")
const MORE := 12.0  # 届かなかった理由が1行に入らない時に、紙を伸ばす分

var boss_name := ""
var choice := ""
var _paper: Control
var _send: Button
var _stamp := -1.0
var _sending := false
var _notice: Label
var _cancel: Button
var _more := 0.0
var _mark: Control
var _slide := 0.0

## 紙を出している間、top の中の後ろの物はキーボードでも選べなくする。
static func open(host: Control, p_name: String, top: Control = null) -> Control:
	var c := (load("res://src/bossmaker/social/rbm_report_card.gd") as GDScript).new() as Control
	c.boss_name = p_name
	host.add_child(c)
	RBMDesktop.guard_focus(c, top if top != null else host)
	return c

func _ready() -> void:
	name = "ReportCard"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_paper = Control.new()
	_paper.position = AT.position * K
	_paper.size = AT.size * K
	_paper.mouse_filter = Control.MOUSE_FILTER_PASS
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	_label(tr("通報"), Rect2(12, 3, 120, 18), Color.WHITE, true)
	_label(tr("「%s」について HAMAL に知らせます") % boss_name, Rect2(12, 30, 248, 15), RBMDesktop.INK, false, RBMDesktop.text_width(tr("「%s」について HAMAL に知らせます") % boss_name) > 246)
	_label(tr("作った人には だれが知らせたか伝わりません"), Rect2(12, 46, 248, 12), RBMDesktop.GRAY, false, true)
	for i in REASONS.size():
		var b := Button.new()
		b.name = "Reason_%s" % REASONS[i][0]
		b.text = ""
		b.focus_mode = Control.FOCUS_ALL
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		b.position = Vector2(14, 66 + i * 24) * K
		b.size = Vector2(244, 21) * K
		var key: String = REASONS[i][0]
		var words := tr(REASONS[i][1])
		RBMMenuUi.accessible_name(b, words)
		b.draw.connect(func():
			var on := choice == key
			RBMDesktop.round_rect(b, 0, 0, 244, 21, RBMDesktop.INK if on else RBMDesktop.PAPER_LINE, 1)
			RBMDesktop.round_rect(b, 1, 1, 242, 19, Color("ffe9a8") if on else (Color("fffdf4") if not b.is_hovered() else Color("fff6d8")), 1)
			RBMDesktop.disc(b, 13, 10.5, 6, RBMDesktop.INK)
			RBMDesktop.disc(b, 13, 10.5, 5, Color.WHITE)
			if on:
				RBMDesktop.disc(b, 13, 10.5, 3, RBMDesktop.RED)
			RBMDesktop.draw_text(b, 26, 4, words, 12, RBMDesktop.INK, on))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		b.pressed.connect(choose.bind(key))
		_paper.add_child(b)
	_send = _button(tr("知らせる"), Rect2(140, 184, 118, 22), "red")
	_send.name = "ReportSend"
	_send.disabled = true
	_send.pressed.connect(send)
	_notice = _label("", Rect2(12, 168, 248, 14), RBMDesktop.RED, false, true)
	_notice.name = "ReportNotice"
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cancel = _button(tr("やめる"), Rect2(14, 184, 118, 22), "sub")
	_cancel.name = "ReportCancel"
	_cancel.pressed.connect(_close)
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.draw.connect(_draw_stamp)
	_paper.add_child(_mark)
	set_process(true)

func choose(key: String) -> void:
	if _sending or _stamp >= 0.0:
		return
	choice = key
	_send.disabled = false
	for c in _paper.get_children():
		c.queue_redraw()

func send() -> void:
	if choice == "" or _sending or _stamp >= 0.0:
		return
	_sending = true
	_send.disabled = true
	_notice.text = ""
	sent.emit(choice)

func accept() -> void:
	_sending = false
	_stamp = 0.0
	Sound.for_owner(self).play_sound("desk_stamp", 0.0)

func refuse(reason: String) -> void:
	_sending = false
	_send.disabled = false
	_notice.text = reason
	_notice.tooltip_text = reason
	if RBMDesktop.font_small().get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x > _notice.size.x:
		_make_room()

## 理由を2行で全部読めるように、紙を下へ伸ばしてボタンを下げる（1度だけ）。
func _make_room() -> void:
	if _more > 0.0:
		return
	_more = MORE
	_paper.size.y += _more * K
	_notice.size.y += _more * K
	for b: Button in [_send, _cancel]:
		b.position.y += _more * K
	_paper.queue_redraw()

func _close() -> void:
	visible = false  # 後ろの画面を選べる状態に戻してから、終わりを知らせる
	closed.emit()
	queue_free()

## Esc は、この紙だけを閉じる（箱は開いたまま）。
func _unhandled_input(event: InputEvent) -> void:
	if Escape.pressed(self, event):
		Escape.consume(self)
		if not _sending and _stamp < 0.0:
			_close()

func _process(delta: float) -> void:
	_slide = minf(1.0, _slide + delta / 0.16)
	var k := 1.0 - pow(1.0 - _slide, 3.0)
	var top := AT.position.y - _more / 2.0
	_paper.position = Vector2(AT.position.x, roundf(lerpf(372.0, top, k))) * K
	if _stamp >= 0.0:
		_stamp += delta
		if _stamp > 1.5:
			_paper.position.y = roundf(lerpf(top, 372.0, pow(clampf((_stamp - 1.5) / 0.22, 0.0, 1.0), 2.0))) * K
		if _stamp > 1.75:
			set_process(false)
			_close()
			return
		_mark.queue_redraw()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.03, 0.55 * minf(_slide, 1.0 if _stamp < 1.5 else clampf(1.0 - (_stamp - 1.5) / 0.22, 0.0, 1.0))))

func _draw_paper() -> void:
	var w := AT.size.x
	var h := AT.size.y + _more
	RBMDesktop.round_rect(_paper, 5, 6, w, h, Color(0, 0, 0, 0.4), 2)
	RBMDesktop.round_rect(_paper, 0, 0, w, h, RBMDesktop.PAPER, 2)
	RBMDesktop.rect(_paper, 2, 2, w - 4, 20, Color("8e3b2f"))
	RBMDesktop.rect(_paper, 2, 21, w - 4, 1, Color("5f241b"))
	RBMDesktop.rect(_paper, 12, 60, w - 24, 1, RBMDesktop.PAPER_RULE)
	RBMDesktop.rect(_paper, 12, 166, w - 24, 1, RBMDesktop.PAPER_RULE)

func _draw_stamp() -> void:
	if _stamp >= 0.0:
		var g := lerpf(2.2, 1.0, clampf(_stamp / 0.067, 0.0, 1.0))
		_mark.draw_set_transform(Vector2(196, 116) * K, deg_to_rad(-12), Vector2(g, g))
		var t := tr("受付")
		var f := RBMDesktop.font_bold()
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		var box := Rect2(-tw / 2.0 - 18, -40, tw + 36, 80)
		_mark.draw_rect(box, STAMP)
		_mark.draw_rect(box.grow(-6), Color("f8f0dd"))
		_mark.draw_string(f, Vector2(-tw / 2.0, 20), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, STAMP)
		_mark.draw_set_transform(Vector2.ZERO)

func _label(value: String, r: Rect2, color: Color, bold := false, small := false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(l, color, bold, small)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position * K
	l.size = r.size * K
	l.text = value
	_paper.add_child(l)
	l.size = r.size * K
	return l

func _button(value: String, r: Rect2, kind: String) -> Button:
	var b := Button.new()
	b.text = value
	RBMDesktop.style_button(b, kind)
	b.position = r.position * K
	b.size = r.size * K
	_paper.add_child(b)
	return b
