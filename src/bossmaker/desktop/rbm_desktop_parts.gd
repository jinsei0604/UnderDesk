class_name RBMDesktopParts
extends RefCounted
## パソコンとカセットの世界の画面の部品: デスクトップの地・上の帯・工程の札（2026-12-21 ユーザー決定の試作と同じ寸法）。
## 表示だけ。押した時は呼び出し側の関数を呼ぶ。

## 青緑のデスクトップの地（試作の ground）。画面いっぱいに敷く。
class Ground:
	extends Control
	func _init() -> void:
		name = "DesktopGround"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		RBMDesktop.ground(self, size)

## 画面の上の帯（試作の bar・hbar）。左にソフトの印と名前、その右に押せる文字（ガイド・作成を終了など）、
## 右に開いているファイルの名前と時計。高さ 18 ドット（36px）。
class Bar:
	extends Control
	const HEIGHT := 36.0
	var title := "":
		set(v):
			title = v
			_layout()
	var file_text := "":
		set(v):
			file_text = v
			queue_redraw()
	var show_clock := true
	## ホーム・アカウント・BGM・挑戦の帯（試作の hbar）: 押せる字ごとに前に区切りの線、時計は右端（区切りの線なし）。
	## false はボス作成の帯（試作の bar）: 区切りは名前の後だけ、時計の左に区切りの線と開いているファイルの名前。
	var home_style := false:
		set(v):
			home_style = v
			queue_redraw()
	var _menu: Array[Button] = []
	var _clock := ""
	var _clock_timer := 0.0

	func _init() -> void:
		name = "DesktopBar"
		set_meta("desktop_skip", true)
		mouse_filter = Control.MOUSE_FILTER_PASS
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		custom_minimum_size = Vector2(0, HEIGHT)
		_clock = _now()

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		offset_bottom = HEIGHT
		_layout()

	## 帯に押せる文字を足す（今あるボタンを移してもよい）。
	func add_menu(b: Button) -> void:
		if b.get_parent() != null:
			b.get_parent().remove_child(b)
		add_child(b)
		_menu.append(b)
		style_menu(b)
		if not b.visibility_changed.is_connected(_layout):
			b.visibility_changed.connect(_layout)
		_layout()

	static func style_menu(b: Button) -> void:
		b.flat = false
		b.icon = null
		b.custom_minimum_size = Vector2.ZERO
		b.theme_type_variation = ""
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 6
		empty.content_margin_right = 6
		var hover := StyleBoxFlat.new()
		hover.bg_color = Color(RBMDesktop.PH, 0.9)
		hover.content_margin_left = 6
		hover.content_margin_right = 6
		var down := StyleBoxFlat.new()
		down.bg_color = Color("b9b1a0")
		down.content_margin_left = 6
		down.content_margin_right = 6
		b.add_theme_stylebox_override("normal", empty)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", down)
		b.add_theme_stylebox_override("hover_pressed", down)
		b.add_theme_stylebox_override("disabled", empty)
		b.add_theme_stylebox_override("focus", RBMDesktop.focus_box_inside())  # 画面の上の端なので、枠は内側に
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(key, RBMDesktop.PX)
		b.add_theme_color_override("font_disabled_color", RBMDesktop.PD)
		b.add_theme_font_override("font", RBMDesktop.font_regular())
		b.add_theme_font_size_override("font_size", RBMDesktop.SIZE)

	func _layout() -> void:
		var x := 22.0 + RBMDesktop.text_width(title, true) + 14.0
		for b in _menu:
			if not b.visible:
				continue
			var w := RBMDesktop.text_width(b.text) + 6.0
			b.position = Vector2((x - 3.0) * RBMDesktop.K, 1 * RBMDesktop.K)
			b.size = Vector2(w * RBMDesktop.K, 16 * RBMDesktop.K)
			x += RBMDesktop.text_width(b.text) + 14.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not show_clock:
			return
		_clock_timer -= delta
		if _clock_timer <= 0.0:
			_clock_timer = 1.0
			var now := _now()
			if now != _clock:
				_clock = now
				queue_redraw()

	static func _now() -> String:
		var t := Time.get_datetime_dict_from_system()
		return "%02d:%02d" % [int(t.hour), int(t.minute)]

	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		RBMDesktop.rect(self, 0, 0, w, 18, RBMDesktop.PF)
		RBMDesktop.rect(self, 0, 0, w, 1, RBMDesktop.PH)
		RBMDesktop.rect(self, 0, 17, w, 1, RBMDesktop.PX)
		RBMDesktop.rect(self, 0, 16, w, 1, RBMDesktop.PD)
		RBMDesktop.disc(self, 11, 8, 5, Color("e9e4da"))
		RBMDesktop.rect(self, 8, 5, 7, 5, Color("1d3f73"))
		RBMDesktop.rect(self, 12, 5, 2, 2, Color("78b7e8"))
		RBMDesktop.draw_text(self, 22, 3, title, 12, RBMDesktop.PX, true)
		var x := 22.0 + RBMDesktop.text_width(title, true) + 14.0
		var first := true
		for b in _menu:
			if not b.visible:
				continue
			if first or home_style:
				RBMDesktop.rect(self, x - 7, 3, 1, 11, RBMDesktop.PD)
				first = false
			x += RBMDesktop.text_width(b.text) + 14.0
		var right := w - 12.0
		if show_clock and home_style:
			RBMDesktop.draw_dots(self, w - 40, 5, _clock, RBMDesktop.PX)
			right = w - 50.0
		elif show_clock:
			RBMDesktop.draw_dots(self, w - 50, 5, _clock, RBMDesktop.PX)
			RBMDesktop.rect(self, w - 62, 3, 1, 11, RBMDesktop.PD)
			right = w - 72.0
		if file_text != "":
			var fw := RBMDesktop.text_width(file_text, true)
			RBMDesktop.draw_text(self, right - fw, 3, file_text, 12, RBMDesktop.PX, true)

## パソコンの窓（試作の pwin）を置くだけの Control。大きさはゲームの px（窓の線・見出しは RBMDesktop.window）。
## 中に置く物はこの子にする（位置は窓の左上から）。
class PcWindow:
	extends Control
	var title := "":
		set(v):
			title = v
			queue_redraw()
	var on := true:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		RBMDesktop.window(self, 0, 0, size.x / RBMDesktop.K, size.y / RBMDesktop.K, title, on)

## ボス作成の工程の札（試作の ctabs）。今の工程は色つきで大きく、済んだ工程は白っぽい紙に印、先の工程は灰色。
## 札は Button（押すと on_select(工程の番号)）。
class StepTabs:
	extends Control
	const COLORS := [Color("c9503c"), Color("c98429"), Color("4d8a4a"), Color("3b7ba6"), Color("79569a")]
	const HARD_COLORS := [Color("c9503c"), Color("c98429"), Color("4d8a4a"), Color("a8488a"), Color("3b7ba6"), Color("79569a")]
	var on_select: Callable
	var _buttons: Array[Button] = []
	var _names: Array = []
	var _current := 1
	var _hard := false

	func _init() -> void:
		name = "DesktopStepTabs"
		set_meta("desktop_skip", true)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_steps(names: Array, current: int, hard: bool) -> void:
		if names != _names or hard != _hard:
			_names = names.duplicate()
			_hard = hard
			for b in _buttons:
				b.queue_free()
			_buttons.clear()
			for i in range(names.size()):
				var b := Button.new()
				b.name = "DesktopStepTab_%d" % (i + 1)
				b.focus_mode = Control.FOCUS_ALL
				b.pressed.connect(func(): if on_select.is_valid(): on_select.call(i + 1))
				add_child(b)
				_buttons.append(b)
		_current = current
		_layout()

	func _layout() -> void:
		var x := 14.0
		var colors: Array = HARD_COLORS if _hard else COLORS
		for i in range(_buttons.size()):
			var b := _buttons[i]
			var label := "%d %s" % [i + 1, str(_names[i])]
			var on := i + 1 == _current
			var done := i + 1 < _current
			var w := RBMDesktop.text_width(label, on) + (26.0 if done else 14.0) # 今の工程は太字（中国語の太字は、ふつうの字より幅が広い）
			b.text = label
			b.position = Vector2(x * RBMDesktop.K, (0.0 if on else 2.0) * RBMDesktop.K)
			var fill: Color = colors[i] if on else (Color("e4dac2") if done else Color("b9b29d"))
			var text_color: Color = Color.WHITE if on else (Color("4b4335") if done else Color("6d6654"))
			_style_tab(b, fill, text_color, on, done)
			# 大きさは見た目の後に決める（先に決めると、前の STEP に戻った時、消える前の「✓」の幅より細くできず、次の札に重なる）
			b.size = Vector2(w * RBMDesktop.K, (20.0 if on else 17.0) * RBMDesktop.K)
			x += w + (5.0 if _hard else 8.0)
		queue_redraw()

	func _style_tab(b: Button, fill: Color, text_color: Color, on: bool, done: bool) -> void:
		var p := RBMDesktop.Pix.new(16, 14)
		p.rb(2, 3, 14, 11, Color(0, 0, 0, 0.25), 1)
		p.rb(0, 0, 14, 11, fill, 1)
		if on:
			p.r(1, 1, 12, 1, Color(1, 1, 1, 0.35))
		var s := RBMDesktop._texture_box(p, [2, 2, 4, 5], [7 * RBMDesktop.K, (4 if on else 3) * RBMDesktop.K - 2, (6 if done else 7) * RBMDesktop.K, 0], [0, 0, 2, 3])
		var hover := s.duplicate() as StyleBoxTexture
		hover.modulate_color = Color(1.06, 1.06, 1.06)
		for state in ["normal", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(state, s)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(key, text_color)
		b.add_theme_font_override("font", RBMDesktop.font_bold() if on else RBMDesktop.font_regular())
		b.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = RBMDesktop.icon_texture("ok", RBMDesktop.GREEN) if done else null
		b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_theme_constant_override("h_separation", 4 * RBMDesktop.K)
		for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(key, Color.WHITE)

	func buttons() -> Array[Button]:
		return _buttons
