class_name RBMDesktopDialog
extends Control
## パソコンの世界の確かめる窓（2026-12-21 ユーザー決定。ゲーム終了の確認など）: 画面を少し暗くして、真ん中に窓。
## 字は真ん中にそろえる（「ゲーム終了画面は画像いらないから文字だけ真ん中に合わせて」）。
## ConfirmationDialog と同じ使い方ができる（confirmed・canceled、popup_centered、get_ok_button・get_cancel_button、
## title・dialog_text・ok_button_text・cancel_button_text）。Esc は「やめる」。
## お知らせだけの窓は cancel_button_text を空にする（ボタンは ok_button_text の1つだけ。AcceptDialog の代わり）。

signal confirmed
signal canceled

const K := RBMDesktop.K
## 窓の大きさ（試作のドット。ゲーム終了の試作 pwin(180,116,280,124)）
var window_size := Vector2(280, 124)
## 窓の高さを、文の長さに合わせる（何行もある文の窓）。幅は window_size のまま。
var fit_height := false
var title := "":
	set(v):
		title = v
		queue_redraw()
var dialog_text := "":
	set(v):
		dialog_text = v
		_refresh()
## 2行目の小さな灰色の字（無ければ空）
var sub_text := "":
	set(v):
		sub_text = v
		_refresh()
var ok_button_text := "":
	set(v):
		ok_button_text = v
		_refresh()
var cancel_button_text := "":
	set(v):
		cancel_button_text = v
		_refresh()

var _text: Label
var _sub: Label
var _ok: Button
var _cancel: Button

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	set_meta("desktop_skip", true)
	set_meta("world_skip", true)
	_text = Label.new()
	_text.name = "DialogText"
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_text, RBMDesktop.PX, false)
	add_child(_text)
	_sub = Label.new()
	_sub.name = "DialogSubText"
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_sub, Color("6b6355"), false, true)
	add_child(_sub)
	_cancel = Button.new()
	_cancel.name = "DialogCancelButton"
	RBMDesktop.style_pc_button(_cancel, RBMDesktop.SIZE, true)
	_cancel.pressed.connect(func():
		hide()
		canceled.emit())
	add_child(_cancel)
	_ok = Button.new()
	_ok.name = "DialogOkButton"
	RBMDesktop.style_pc_button(_ok, RBMDesktop.SIZE, false)
	_ok.pressed.connect(func():
		hide()
		confirmed.emit())
	add_child(_ok)
	# 窓が出ている間、Tab・矢印で後ろの画面のボタンへ動かないよう、2つのボタンの間だけで動かす
	for pair in [[_cancel, _ok], [_ok, _cancel]]:
		var from: Button = pair[0]
		var other := from.get_path_to(pair[1])
		for side in ["focus_neighbor_left", "focus_neighbor_right", "focus_next", "focus_previous"]:
			from.set(side, other)
		from.focus_neighbor_top = NodePath(".")
		from.focus_neighbor_bottom = NodePath(".")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_refresh()

func get_ok_button() -> Button:
	return _ok

func get_cancel_button() -> Button:
	return _cancel

## ConfirmationDialog と同じ呼び方（大きさは使わない。窓は window_size）。
func popup_centered(_size: Variant = null) -> void:
	_refresh()
	visible = true
	move_to_front()
	(_cancel if _cancel.visible else _ok).grab_focus()

func _refresh() -> void:
	if _text == null:
		return
	_text.text = dialog_text
	_sub.text = sub_text
	_sub.visible = not sub_text.is_empty()
	_ok.text = ok_button_text
	_cancel.text = cancel_button_text
	_cancel.visible = not cancel_button_text.is_empty()
	_layout()
	queue_redraw()

func _window_rect() -> Rect2:
	var s := window_size * K
	return Rect2(((size - s) / 2.0).round(), s)

func _layout() -> void:
	var pad := 12.0 * K
	var text_w := window_size.x * K - pad * 2
	_text.size = Vector2(text_w, 0)
	_sub.size = Vector2(text_w, 0)
	var sub_y := 52.0 * K
	if fit_height:
		sub_y = 28.0 * K + _text.get_minimum_size().y + 6.0 * K
		var bottom := sub_y + _sub.get_minimum_size().y if _sub.visible else sub_y - 6.0 * K
		window_size.y = ceilf((bottom + 48.0 * K) / K)  # 文の下に 14、ボタン 20、その下に 14
	var r := _window_rect()
	_text.position = r.position + Vector2(pad, 28 * K)
	_sub.position = r.position + Vector2(pad, sub_y)
	var bw := 84.0 * K
	var bh := 20.0 * K
	var gap := 20.0 * K
	var y := r.end.y - 34 * K
	_cancel.size = Vector2(bw, bh)
	_ok.size = Vector2(bw, bh)
	_cancel.position = Vector2(r.position.x + r.size.x / 2.0 - gap / 2.0 - bw, y)
	_ok.position = Vector2(r.position.x + r.size.x / 2.0 + (gap / 2.0 if _cancel.visible else -bw / 2.0), y)

func _draw() -> void:
	# 上の帯（18ドット）から下を暗く（試作 rgba(20,24,24,.45)）
	draw_rect(Rect2(0, 18 * K, size.x, size.y - 18 * K), Color(20 / 255.0, 24 / 255.0, 24 / 255.0, 0.45))
	var r := _window_rect()
	RBMDesktop.window(self, r.position.x / K, r.position.y / K, window_size.x, window_size.y, title, true)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
		canceled.emit()
