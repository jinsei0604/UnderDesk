class_name RBMCreatorStepVictory
extends Control

## RPG BOSS MAKER — HARDCORE だけの STEP「勝利条件」（2026-10-29 ユーザー確定）。行動の次・攻略パーティの前（4STEP目）。
## 挑戦者がどうすれば勝つかを決める（行動の発動条件とは別の項目、draft.victory_condition）。
##   ボスを撃破する（初期値） … ボスの HP を0にすれば勝利
##   指定ターンを生き残る     … 指定したターン目の終わりに味方が1人でも生きていれば勝利。ボスは HP0 でも行動を続ける
## 2026-12-21（パソコンとカセットの世界、試作の 12）: 紙の上に大きな札が2枚（左=ボスを撃破する・右=指定ターンを生き残る）。
## 選んでいる札は紫の太い縁と印。生き残るを選んだ時だけ、下に「生き残るターン数」。

const STEP_COLOR := Color("a8429a")
const TURNS_SPIN_MIN_SIZE := Vector2(184.0, 48.0)

var draft: RBMCreatorDraft
var main: Node

var _defeat_button: Button
var _survive_button: Button
var _turns_block: HBoxContainer
var _turns_spin: SpinBox
var _defeat_thumb: DefeatThumb
var _survive_thumb: TurnGrid

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

func _build_ui() -> void:
	var paper := PanelContainer.new()
	paper.name = "VictoryCard"
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.offset_right = -6
	paper.offset_bottom = -8
	paper.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	paper.set_meta("desktop_styles", true)
	add_child(paper)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	paper.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "VictoryColumn"
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	RBMCreatorStep1Basic.paper_heading(column, tr("挑戦する人の勝ちかた"), "", STEP_COLOR)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(pad)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	pad.add_child(body)
	var cards := HBoxContainer.new()
	cards.name = "VictoryChoices"
	cards.add_theme_constant_override("separation", 20)
	body.add_child(cards)
	var group := ButtonGroup.new()
	_defeat_thumb = DefeatThumb.new()
	_defeat_button = _choice(cards, group, "VictoryDefeatBossButton", _defeat_thumb, tr("ボスを撃破する"), tr("ボスの HP を 0 にすると勝利です。"), "VictoryDefeatBossNote", _on_defeat_pressed)
	_survive_thumb = TurnGrid.new()
	_survive_button = _choice(cards, group, "VictorySurviveTurnsButton", _survive_thumb, tr("指定ターンを生き残る"), tr("決めたターンの終わりまで、味方が1人でも残れば勝利です。ボスの HP を 0 にしても戦いは続きます。"), "VictorySurviveTurnsNote", _on_survive_pressed)

	var rule := ColorRect.new()
	rule.color = RBMDesktop.PAPER_RULE
	rule.custom_minimum_size = Vector2(0, 2)
	rule.set_meta("desktop_styles", true)
	body.add_child(rule)

	_turns_block = HBoxContainer.new()
	_turns_block.name = "SurviveTurnsBlock"
	_turns_block.add_theme_constant_override("separation", 24)
	body.add_child(_turns_block)
	var turns_label := Label.new()
	turns_label.name = "SurviveTurnsLabel"
	turns_label.text = tr("生き残るターン数")
	turns_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(turns_label, RBMDesktop.INK, true)
	turns_label.set_meta("desktop_styles", true)
	_turns_block.add_child(turns_label)
	_turns_spin = SpinBox.new()
	_turns_spin.name = "SurviveTurnsSpin"
	_turns_spin.min_value = RBMActionPatternRules.SURVIVE_TURNS_MIN
	_turns_spin.max_value = RBMActionPatternRules.SURVIVE_TURNS_MAX
	_turns_spin.step = 1
	_turns_spin.custom_minimum_size = TURNS_SPIN_MIN_SIZE
	_turns_spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RBMCreatorStep2Stats.style_dot_spin(_turns_spin)
	_turns_spin.value_changed.connect(_on_turns_changed)
	_turns_block.add_child(_turns_spin)
	var range_label := Label.new()
	range_label.name = "SurviveTurnsRange"
	range_label.text = tr("ターン（%d〜%d）") % [RBMActionPatternRules.SURVIVE_TURNS_MIN, RBMActionPatternRules.SURVIVE_TURNS_MAX]
	range_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(range_label, RBMDesktop.GRAY, false)
	range_label.set_meta("desktop_styles", true)
	_turns_block.add_child(range_label)

	## 公開設定との関係（新しい公開項目は作らない）: 既存の「勝利条件」の公開設定でそのまま見せる/隠す。
	var note := Label.new()
	note.name = "VictoryVisibilityNote"
	note.text = tr("勝ちかたを挑戦する人に見せるかは、最終確認の「公開する情報」で決められます。")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(note, RBMDesktop.GRAY, false, true)
	note.set_meta("desktop_styles", true)
	body.add_child(note)

## 大きな札（押すと選ぶ）。上に絵、真ん中に題、下に説明。
func _choice(parent: Control, group: ButtonGroup, node_name: String, picture: Control, title: String, text: String, note_name: String, on_pressed: Callable) -> Button:
	var b := ChoiceCard.new()
	b.name = node_name
	b.toggle_mode = true
	b.button_group = group
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 312)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(on_pressed)
	RBMMenuUi.accessible_name(b, title)
	parent.add_child(b)
	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 20
	inner.offset_right = -20
	inner.offset_top = 20
	inner.offset_bottom = -16
	inner.add_theme_constant_override("separation", 10)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inner)
	picture.custom_minimum_size = Vector2(0, 136)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(picture)
	var title_label := Label.new()
	title_label.name = node_name + "Title"
	title_label.text = title
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(title_label, RBMDesktop.INK, true)
	title_label.set_meta("desktop_styles", true)
	inner.add_child(title_label)
	var note := Label.new()
	note.name = note_name
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(note, RBMDesktop.GRAY, false, true)
	note.set_meta("desktop_styles", true)
	inner.add_child(note)
	b.set_meta("title_label", title_label)
	return b

## 札の見た目（紙のカード。選んでいる時は紫の太い縁と右上の印）。
class ChoiceCard:
	extends Button
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		toggled.connect(func(_on: bool): queue_redraw())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.18))
		draw_rect(r, Color("fffaf0") if not is_hovered() else Color.WHITE)
		if button_pressed:
			var c := RBMCreatorStepVictory.STEP_COLOR
			draw_rect(r.grow(-3), c, false, 6.0)
			var at := Vector2(size.x - 34, 34)
			draw_circle(at, 18, c)
			RBMDesktop.draw_icon(self, "ok", roundf((at.x - 10) / 2.0), roundf((at.y - 8) / 2.0), Color.WHITE, 1)
		else:
			draw_rect(r.grow(-1), RBMDesktop.PAPER_LINE, false, 2.0)
			draw_rect(Rect2(2, size.y - 6, size.x - 4, 4), RBMDesktop.PAPER_CELL)

## 左の札の絵（戦闘の背景・ボス・減ったHPのバー）。
class DefeatThumb:
	extends Control
	var boss := "":
		set(v):
			if boss == v:
				return
			boss = v
			_bg = RBMCassette._load(RBMCassette.BG_DIR + boss + "/background.png") if boss != "" else null
			_sprite = RBMCassette._load(RBMCassette.CART_DIR + "boss/boss_%s.png" % boss) if boss != "" else null
			queue_redraw()
	var _bg: Texture2D
	var _sprite: Texture2D
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		resized.connect(queue_redraw)
	func _draw() -> void:
		var h := size.y
		var w := minf(size.x, roundf(h * 2.08))
		var box := Rect2(floorf((size.x - w) / 2.0), 0, w, h)
		draw_rect(box, RBMDesktop.INK)
		var inner := box.grow(-3)
		if _bg != null:
			var src_h := float(_bg.get_height()) * 0.62
			var src_w := src_h * inner.size.x / inner.size.y
			draw_texture_rect_region(_bg, inner, Rect2((_bg.get_width() - src_w) * 0.5, _bg.get_height() * 0.2, src_w, src_h))
		else:
			draw_rect(inner, Color("3f6468"))
		if _sprite != null:
			var k := floorf(inner.size.y / float(_sprite.get_height()))
			var s := Vector2(_sprite.get_width(), _sprite.get_height()) * maxf(1.0, k)
			draw_texture_rect(_sprite, Rect2(inner.position.x + (inner.size.x - s.x) / 2.0, inner.end.y - s.y, s.x, s.y), false)
		var bar := Rect2(inner.position.x + 22, inner.end.y - 16, inner.size.x - 44, 10)
		draw_rect(bar, Color(0.1, 0.08, 0.08, 0.85))
		draw_rect(Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * 0.22, bar.size.y - 4)), Color("d23c2c"))

## 右の札の絵（ターンの数字の並び。決めたターンを紫に）。
class TurnGrid:
	extends Control
	var turns := 8:
		set(v):
			turns = v
			queue_redraw()
	var on := false:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		resized.connect(queue_redraw)
	func _draw() -> void:
		var cell := minf(64.0, floorf((size.y - 4) / 2.0))
		var gap := 4.0
		var total_w := cell * 4 + gap * 3
		var x0 := floorf((size.x - total_w) / 2.0)
		var first := maxi(1, turns - 7)
		var font := RBMDesktop.dot_font()
		for i in 8:
			var n := first + i
			var r := Rect2(x0 + (i % 4) * (cell + gap), (i / 4) * (cell + gap), cell, cell)
			var hit := n == turns
			draw_rect(r, RBMCreatorStepVictory.STEP_COLOR if hit and on else (Color("b9a9b6") if hit else Color("e8dcc0")))
			draw_rect(r, Color("cdbf9f") if not hit else RBMDesktop.INK, false, 2.0)
			var text := str(n)
			var fs := RBMDesktop.DOT_SIZE * 2
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var color := Color.WHITE if hit and on else (RBMDesktop.GRAY if n > turns else RBMDesktop.INK)
			draw_string(font, Vector2(r.position.x + (cell - tw) / 2.0, r.position.y + cell / 2.0 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

func _on_defeat_pressed() -> void:
	draft.set_victory_defeat_boss()
	_changed()

func _on_survive_pressed() -> void:
	draft.set_victory_survive_turns(int(_turns_spin.value) if draft.is_survival_victory() else RBMActionPatternRules.SURVIVE_TURNS_DEFAULT)
	_changed()

func _on_turns_changed(value: float) -> void:
	if not draft.is_survival_victory():
		return
	draft.set_victory_survive_turns(int(value))
	_changed()

func _changed() -> void:
	refresh()
	if is_instance_valid(main) and main.has_method("_refresh"):
		main.call("_refresh")

func refresh() -> void:
	var survive := draft.is_survival_victory()
	_defeat_button.set_pressed_no_signal(not survive)
	_survive_button.set_pressed_no_signal(survive)
	for b in [_defeat_button, _survive_button]:
		var title := (b as Button).get_meta("title_label") as Label
		title.add_theme_color_override("font_color", STEP_COLOR if (b as Button).button_pressed else RBMDesktop.INK)
		(b as Button).queue_redraw()
	_turns_block.visible = survive
	_turns_spin.set_value_no_signal(draft.survive_turns() if survive else RBMActionPatternRules.SURVIVE_TURNS_DEFAULT)
	_defeat_thumb.boss = RBMVisualAssets.boss_asset(str(draft.appearance_id))
	_survive_thumb.turns = draft.survive_turns() if survive else RBMActionPatternRules.SURVIVE_TURNS_DEFAULT
	_survive_thumb.on = survive

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。
func guide_page_id() -> String:
	return "hard_victory"

func is_step_valid() -> bool:
	if not draft.is_survival_victory():
		return true
	var turns := draft.survive_turns()
	return turns >= RBMActionPatternRules.SURVIVE_TURNS_MIN and turns <= RBMActionPatternRules.SURVIVE_TURNS_MAX

func validation_message() -> String:
	return "" if is_step_valid() else tr("生き残るターン数を%d〜%dで設定してください") % [RBMActionPatternRules.SURVIVE_TURNS_MIN, RBMActionPatternRules.SURVIVE_TURNS_MAX]
