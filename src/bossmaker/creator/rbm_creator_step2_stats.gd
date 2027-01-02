class_name RBMCreatorStep2Stats
extends Control

## Phase 1 Step 4 §2 — STEP 2: HP/ATK/SPD (slider+数値入力を完全同期) + 弱点/耐性
## 複数選択（同属性を反対側へ選ぶと自動的に元側解除）.
##
## 能力工程は常時編集。変更を作成中データへ即時反映し、保存は最終確認で行う。
##
## §2-4: ranges come straight from RBMDefinitionLoader's own constants, never
## redefined here.

var draft: RBMCreatorDraft
var main: Node

var _hp_slider: HSlider
var _hp_spin: SpinBox
var _atk_slider: HSlider
var _atk_spin: SpinBox
var _spd_slider: HSlider
var _spd_spin: SpinBox
var _weak_buttons: Dictionary = {}   # attribute(String) -> Button
var _resist_buttons: Dictionary = {}

var _edit_panel: Control

## Display values synchronized from the draft.
var _staged_hp := 0
var _staged_atk := 0
var _staged_spd := 0
var _staged_weak: Array = []
var _staged_resist: Array = []

## Reentrancy guard: refresh() programmatically writes .value onto BOTH the
## slider and its paired spinbox to keep them in sync, which itself re-fires
## value_changed on whichever control was just written. Without this guard,
## a value that HSlider/SpinBox internally round/step to a slightly different
## float than what was requested (a real risk near a Range's min/max/step
## boundaries) can make the "already equal, skip" check in _sync_control()
## never actually converge, so the two controls keep re-triggering each other
## forever. Setting this true for the duration of refresh()'s own writes, and
## having every value_changed handler bail out immediately while it's true,
## cuts the loop off unconditionally after one level, regardless of any float
## precision mismatch. (Discovered by an actual runaway hang while testing
## this exact drag-a-slider scenario — not a hypothetical risk.)
var _syncing := false

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

## 2026-12-21（パソコンとカセットの世界、試作の 05 STEP2）: 「強さ」の紙に HP・ATK・SPD のバー（目盛りつき）と数の欄、
## 「属性」の紙に弱点・耐性の丸いシール（押すと貼られ、もう一度押すとはがれる）。
## バーを手で動かした時は、HP は 100・ATK は 10・SPD は 5 ずつにそろう（5000 にしたいのに 5241 になる、のを防ぐ）。
## 数の欄では今まで通り 1 ずつ決められる。
const STAT_ROWS := [
	["HP", "体力", Color("c9543f")],
	["ATK", "攻撃力", Color("c98429")],
	["SPD", "素早さ", Color("3b7ba6")],
]
const DRAG_STEPS := {"HP": 100, "ATK": 10, "SPD": 5}
const STEP_COLOR := Color("c98429")

func _build_ui() -> void:
	var column := VBoxContainer.new()
	column.name = "Step2Column"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_right = -6
	column.add_theme_constant_override("separation", 16)
	add_child(column)

	var card := PanelContainer.new()
	card.name = "StatsCard"
	card.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	card.set_meta("desktop_styles", true)
	column.add_child(card)
	var margin := _paper_margin(card)
	var card_column := VBoxContainer.new()
	card_column.add_theme_constant_override("separation", 4)
	margin.add_child(card_column)
	RBMCreatorStep1Basic.paper_heading(card_column, tr("強さ"), "", STEP_COLOR)

	_edit_panel = VBoxContainer.new()
	_edit_panel.name = "StatsEditPanel"
	_edit_panel.visible = true
	_edit_panel.add_theme_constant_override("separation", 12)
	card_column.add_child(_edit_panel)
	var stat_pad := MarginContainer.new()
	stat_pad.add_theme_constant_override("margin_left", 24)
	_edit_panel.add_child(stat_pad)
	var stat_rows := VBoxContainer.new()
	stat_rows.name = "StatRows"
	stat_rows.add_theme_constant_override("separation", 16)
	stat_pad.add_child(stat_rows)

	var hp_row := _build_synced_row(stat_rows, "HP", RBMDefinitionLoader.BOSS_HP_MIN, RBMDefinitionLoader.BOSS_HP_MAX)
	_hp_slider = hp_row[0]
	_hp_spin = hp_row[1]
	_hp_slider.value_changed.connect(_on_hp_control_changed)
	_hp_spin.value_changed.connect(_on_hp_control_changed)
	var atk_row := _build_synced_row(stat_rows, "ATK", RBMDefinitionLoader.BOSS_ATK_MIN, RBMDefinitionLoader.BOSS_ATK_MAX)
	_atk_slider = atk_row[0]
	_atk_spin = atk_row[1]
	_atk_slider.value_changed.connect(_on_atk_control_changed)
	_atk_spin.value_changed.connect(_on_atk_control_changed)
	var spd_row := _build_synced_row(stat_rows, "SPD", RBMDefinitionLoader.BOSS_SPD_MIN, RBMDefinitionLoader.BOSS_SPD_MAX)
	_spd_slider = spd_row[0]
	_spd_spin = spd_row[1]
	_spd_slider.value_changed.connect(_on_spd_control_changed)
	_spd_spin.value_changed.connect(_on_spd_control_changed)

	var attr_card := PanelContainer.new()
	attr_card.name = "AttributeCard"
	attr_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	attr_card.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	attr_card.set_meta("desktop_styles", true)
	column.add_child(attr_card)
	var attr_margin := _paper_margin(attr_card)
	var attr_column := VBoxContainer.new()
	attr_column.add_theme_constant_override("separation", 4)
	attr_margin.add_child(attr_column)
	RBMCreatorStep1Basic.paper_heading(attr_column, tr("属性"), tr("押すとシールが貼られます。もう一度押すとはがせます"), STEP_COLOR)

	var weak_group := _build_attribute_row(attr_column, "Weak", tr("弱点"), tr("受けるダメージが増える"), _weak_buttons, _on_weak_button_pressed)
	weak_group.name = "WeakGroup"
	var rule := HSeparator.new()
	rule.add_theme_stylebox_override("separator", RBMDesktop.rule_box(RBMDesktop.PAPER_LINE))
	rule.add_theme_constant_override("separation", 8)
	rule.set_meta("desktop_styles", true)
	attr_column.add_child(rule)
	var resist_group := _build_attribute_row(attr_column, "Resist", tr("耐性"), tr("受けるダメージが減る"), _resist_buttons, _on_resist_button_pressed)
	resist_group.name = "ResistGroup"

func _paper_margin(card: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)
	return margin

## 弱点・耐性の1行（太字の見出し・小さな説明・5つの丸いシール）。
func _build_attribute_row(parent: Control, prefix: String, title: String, hint: String, buttons: Dictionary, on_pressed: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	parent.add_child(row)
	var labels: BoxContainer = HBoxContainer.new()
	labels.custom_minimum_size = Vector2(312, 0)
	labels.add_theme_constant_override("separation", 12)
	row.add_child(labels)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(12, 0)
	labels.add_child(pad)
	# 見出しと説明が横に並びきらない時（英語など）は、説明を見出しの下へ回す
	var need := RBMDesktop.font_bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x \
		+ RBMDesktop.font_small().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x + 36.0
	if need > 312.0:
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 0)
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		labels.add_child(stack)
		labels = stack
	var caption := Label.new()
	caption.name = "%sCaptionLabel" % prefix
	caption.text = title
	RBMDesktop.style_label(caption, RBMDesktop.INK, true)
	caption.set_meta("desktop_styles", true)
	labels.add_child(caption)
	var sub := Label.new()
	sub.text = hint
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(sub, RBMDesktop.GRAY, false, true)
	sub.set_meta("desktop_styles", true)
	labels.add_child(sub)
	var seals := HBoxContainer.new()
	seals.name = "%sRow" % prefix
	seals.add_theme_constant_override("separation", 32)
	row.add_child(seals)
	for attribute in RBMDefinitionLoader.VALID_ATTRIBUTES:
		var button := ElementSealButton.new()
		button.name = "%s_%s" % [prefix, attribute]
		button.element = str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute, attribute))
		button.text = tr(button.element)
		button.tooltip_text = tr(button.element)
		button.pressed.connect(on_pressed.bind(attribute))
		seals.add_child(button)
		buttons[attribute] = button
	return row

func _build_synced_row(parent: Control, label_text: String, min_value: int, max_value: int, _spin_min_size: Vector2 = Vector2.ZERO) -> Array:
	var info: Array = STAT_ROWS[["HP", "ATK", "SPD"].find(label_text)]
	var group := HBoxContainer.new()
	group.name = "%sGroup" % label_text
	group.add_theme_constant_override("separation", 0)
	parent.add_child(group)
	var names := VBoxContainer.new()
	names.custom_minimum_size = Vector2(96, 0)
	names.add_theme_constant_override("separation", RBMDesktop.tight(-4))
	group.add_child(names)
	var caption := Label.new()
	caption.name = "%sCaptionLabel" % label_text
	caption.text = label_text
	caption.add_theme_font_override("font", RBMDesktop.font_bold())
	caption.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	caption.add_theme_color_override("font_color", RBMDesktop.INK)
	caption.set_meta("desktop_styles", true)
	names.add_child(caption)
	var sub := Label.new()
	sub.text = tr(str(info[1]))
	RBMDesktop.style_label(sub, RBMDesktop.GRAY, false, true)
	sub.set_meta("desktop_styles", true)
	names.add_child(sub)

	var row := HBoxContainer.new()
	row.name = "%sRow" % label_text
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 24)
	group.add_child(row)
	var slider := StatBar.new()
	slider.name = "%sSlider" % label_text
	slider.fill = info[2]
	slider.drag_step = int(DRAG_STEPS[label_text])
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = 1
	slider.custom_minimum_size = Vector2(320, 60)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var spin := SpinBox.new()
	spin.name = "%sSpin" % label_text
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.update_on_text_changed = true
	spin.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	spin.custom_minimum_size = Vector2(184, 48)
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_dot_spin(spin)
	row.add_child(spin)
	return [slider, spin]

## 数の欄（試作の 05: へこんだ白い欄にドットの数字、右寄せ）。STEP3 の使用率でも使う。
static func style_dot_spin(spin: SpinBox, small: bool = false) -> void:
	spin.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var edit := spin.get_line_edit()
	edit.add_theme_font_override("font", RBMDesktop.dot_font())
	edit.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE * (1 if small else 2))
	edit.add_theme_color_override("font_color", RBMDesktop.INK)
	edit.add_theme_stylebox_override("normal", RBMDesktop.inset_box(RBMDesktop.FIELD, 10.0, 2.0))
	edit.add_theme_stylebox_override("focus", RBMDesktop.inset_box(RBMDesktop.FIELD, 10.0, 2.0))
	edit.set_meta("desktop_styles", true)
	spin.set_meta("desktop_styles", true)
	RBMDesktopControls.arrow_box(spin)

## バー（試作の 05: 墨の縁・暗い溝・色の中身・上の明るい線・下の目盛り・赤い線の入ったつまみ）。
## 手で動かしている間だけ drag_step ずつにそろえる。
class StatBar:
	extends HSlider
	var fill := Color("c9543f")
	var drag_step := 1
	var _dragging := false
	var _snapping := false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("slider", empty)
		add_theme_stylebox_override("grabber_area", empty)
		add_theme_stylebox_override("grabber_area_highlight", empty)
		var blank := ImageTexture.create_from_image(Image.create(30, 52, false, Image.FORMAT_RGBA8))
		add_theme_icon_override("grabber", blank)
		add_theme_icon_override("grabber_highlight", blank)
		add_theme_icon_override("grabber_disabled", blank)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		drag_started.connect(func(): _dragging = true)
		drag_ended.connect(func(_changed: bool): _dragging = false)
		for sig in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			sig.connect(queue_redraw)

	## 値が変わった知らせ（value_changed）が出る前に呼ばれる。ここでそろえると、知らせを受ける側（数字の欄・下書き）にも
	## そろえた値だけが届く（2026-12-23: 知らせの中でそろえていた時は、そろえる前の値が後から届き、13231 のような値が残っていた）。
	func _value_changed(v: float) -> void:
		if _dragging and not _snapping and drag_step > 1:
			var snapped_v := clampf(roundf(v / drag_step) * drag_step, min_value, max_value)
			if snapped_v != v:
				_snapping = true
				value = snapped_v
				_snapping = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		# 溝を押した時も（つかむ前の1回目から）そろえる
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_dragging = true

	func _draw() -> void:
		# 試作の1行: つまみ 15×26・溝はつまみの上から 8 ドット下に高さ 10・目盛りは 22 ドット下（ここでは ×2）
		var base := floorf((size.y - 56.0) / 2.0)
		var w := size.x
		var t := 0.0 if max_value <= min_value else clampf((value - min_value) / (max_value - min_value), 0.0, 1.0)
		var track := Rect2(0, base + 16, w, 20)
		draw_rect(track, RBMDesktop.INK)
		var inner := track.grow(-2)
		draw_rect(inner, Color("4a4450"))
		var fw := roundf(inner.size.x * t)
		draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), fill)
		draw_rect(Rect2(inner.position, Vector2(fw, 4)), Color(1, 1, 1, 0.35))
		for i in range(21):
			var tx := roundf(2 + i * (w - 6) / 20.0)
			draw_rect(Rect2(tx, base + 44, 2, 10 if i % 5 == 0 else 6), RBMDesktop.GRAY)
		var gx := clampf(roundf(inner.position.x + fw), 15, w - 15)
		var g := Rect2(gx - 15, base, 30, 52)
		draw_rect(Rect2(g.position + Vector2(2, 0), Vector2(g.size.x - 4, g.size.y)), RBMDesktop.INK)
		draw_rect(Rect2(g.position + Vector2(0, 2), Vector2(g.size.x, g.size.y - 4)), RBMDesktop.INK)
		var face := g.grow(-2)
		draw_rect(face, Color("f3eee2") if (has_focus() or is_hovered()) else Color("e8e2d4"))
		draw_rect(Rect2(face.position.x, face.end.y - 6, face.size.x, 6), Color("b8a987"))
		draw_rect(Rect2(gx - 1, face.position.y + 6, 2, 34), RBMDesktop.RED)

	func is_hovered() -> bool:
		return get_global_rect().has_point(get_global_mouse_position())

## 属性の丸いシール（試作の el）。押してある間は色、外すと薄い紙の色。押した印は文字にも残す（「✓ 炎」）。
class ElementSealButton:
	extends Button
	var element := "炎"
	func _init() -> void:
		toggle_mode = true
		flat = true
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(60, 56)
		clip_text = true  # 字（「✓ 炎」）は読み上げ・テスト用に残すが、幅は丸の大きさで決める
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		toggled.connect(func(_on: bool): queue_redraw())
	func _draw() -> void:
		RBMDesktop.element_seal(self, 1, 1, element, button_pressed)
		if is_hovered() and not button_pressed:
			RBMDesktop.disc(self, 14, 13, 12, Color(1, 1, 1, 0.35))


func _on_hp_control_changed(v: float) -> void:
	if _syncing: return
	draft.hp = clampi(int(v),RBMDefinitionLoader.BOSS_HP_MIN,RBMDefinitionLoader.BOSS_HP_MAX)
	_updated()

func _on_atk_control_changed(v: float) -> void:
	if _syncing: return
	draft.atk = clampi(int(v),RBMDefinitionLoader.BOSS_ATK_MIN,RBMDefinitionLoader.BOSS_ATK_MAX)
	_updated()

func _on_spd_control_changed(v: float) -> void:
	if _syncing: return
	draft.spd = clampi(int(v),RBMDefinitionLoader.BOSS_SPD_MIN,RBMDefinitionLoader.BOSS_SPD_MAX)
	_updated()

func _sync_stat_controls() -> void:
	_syncing = true
	_hp_slider.value = _staged_hp
	_hp_spin.value = _staged_hp
	_atk_slider.value = _staged_atk
	_atk_spin.value = _staged_atk
	_spd_slider.value = _staged_spd
	_spd_spin.value = _staged_spd
	_syncing = false

func _on_weak_button_pressed(attribute: String) -> void:
	draft.toggle_weak_attribute(attribute)
	_updated()

func _on_resist_button_pressed(attribute: String) -> void:
	draft.toggle_resist_attribute(attribute)
	_updated()

func _sync_attribute_buttons() -> void:
	for attribute in _weak_buttons.keys():
		_set_attribute_toggle(_weak_buttons[attribute] as Button, attribute, _staged_weak.has(attribute))
	for attribute in _resist_buttons.keys():
		_set_attribute_toggle(_resist_buttons[attribute] as Button, attribute, _staged_resist.has(attribute))

## 2026-11-24 ユーザー指摘「弱点・耐性を選んでも色が少ししか変わらず分かりにくい」: 選んだボタンは
## 文字の頭に「✓」を付ける（色だけに頼らない。ACCESSIBILITY §3）。見た目は丸いシールで、大きさは決まっている（2026-12-21）。
const SELECTED_MARK := "✓ "

func _set_attribute_toggle(button: Button, attribute: String, selected: bool) -> void:
	button.set_pressed_no_signal(selected)
	button.queue_redraw()
	var label := tr(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute, attribute)))
	button.text = (SELECTED_MARK + label) if selected else label

func set_hp(value: int) -> void:
	draft.hp = clampi(value, RBMDefinitionLoader.BOSS_HP_MIN, RBMDefinitionLoader.BOSS_HP_MAX)
	refresh()

func set_atk(value: int) -> void:
	draft.atk = clampi(value, RBMDefinitionLoader.BOSS_ATK_MIN, RBMDefinitionLoader.BOSS_ATK_MAX)
	refresh()

func set_spd(value: int) -> void:
	draft.spd = clampi(value, RBMDefinitionLoader.BOSS_SPD_MIN, RBMDefinitionLoader.BOSS_SPD_MAX)
	refresh()

func toggle_weak(attribute: String) -> void:
	draft.toggle_weak_attribute(attribute)
	refresh()

func toggle_resist(attribute: String) -> void:
	draft.toggle_resist_attribute(attribute)
	refresh()

## Always derive displayed control values from the current draft.
func refresh() -> void:
	_staged_hp = draft.hp
	_staged_atk = draft.atk
	_staged_spd = draft.spd
	_staged_weak = draft.weak_attributes.duplicate()
	_staged_resist = draft.resist_attributes.duplicate()
	_sync_stat_controls()
	_sync_attribute_buttons()

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。
func guide_page_id() -> String:
	return "make_step2"

func is_step_valid() -> bool:
	return draft.step2_is_valid()

func validation_message() -> String:
	return tr("HP/ATK/SPDを範囲内に設定してください")


func _updated() -> void:
	refresh()
	draft.sync_published_with_clear_check()
	if main != null and is_instance_valid(main._boss_profile_panel):
		main._boss_profile_panel.update(draft)
		main._status_label.text = "" if is_step_valid() else validation_message()

