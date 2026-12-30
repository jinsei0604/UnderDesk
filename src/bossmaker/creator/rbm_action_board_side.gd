class_name RBMActionBoardSide
extends RefCounted
## 「行動」の画面（SIMPLE・HARDCORE）の基板の表と裏（2026-12-30 ユーザー確定「案A 裏返す」）。
## 表 = 今までの行動（緑）。裏 = 覚醒した後の行動（紫）。覚醒の条件は裏の一番上に置く（表には出さない）。
## 一覧の部品は1組だけで、refresh() のたびに apply() が今の面に合わせて並び・言葉・色を直す。
## 裏が空の時は「まだ何も入っていません」と2つのボタンだけを出す（空のままなら覚醒しても表と同じ行動を使う）。覚醒できない外見なら、それも出さない。

const EMPTY_NAME := "BackEmptyBox"
## refresh() が自分で出したり隠したりする部品（ここでは隠すだけで、出すのは refresh() に任せる）
const OWN_VISIBILITY := ["NormalActionCapacityNotice", "ScriptedActionCapacityNotice", "PercentageTotalLabel"]

var back := false
## 裏が空のまま「＋ 覚醒後の行動を作る」を押した（空の一覧と追加のボタンを出しておく）
var started := false
var _draft: RBMCreatorDraft
var _list: VBoxContainer
var _awakening: Array[Control] = []
var _empty: VBoxContainer
var _copy: Button
var _unused_note: Label
var _texts: Dictionary
var _painted_back := false

## texts = {Label の名前: [表の言葉, 裏の言葉]}（翻訳した後の文）
func _init(draft: RBMCreatorDraft, list: VBoxContainer, texts: Dictionary, on_make: Callable, on_copy: Callable) -> void:
	_draft = draft
	_list = list
	_texts = texts
	var head := list.get_node("AwakeningHeaderRow") as Control
	var separator := list.get_child(head.get_index() - 1) as Control
	_unused_note = Label.new()
	_unused_note.name = "BackUnusedNote"
	_unused_note.text = TranslationServer.translate("覚醒を追加するまで裏の行動は使われません")
	_unused_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_unused_note, Color("ffd0a0"), false, true)
	_unused_note.set_meta("desktop_styles", true)
	list.add_child(_unused_note)
	_awakening = [head, list.get_node("AwakeningRow") as Control, list.get_node("AwakeningUnsupportedNote") as Control, _unused_note, separator]
	_empty = _build_empty(on_make, on_copy)
	list.add_child(_empty)

func _build_empty(on_make: Callable, on_copy: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = EMPTY_NAME
	box.add_theme_constant_override("separation", 16)
	box.set_meta("desktop_styles", true)
	for line in [["", 36], ["まだ何も入っていません", 0], ["空のままなら覚醒しても表と同じ行動を使います", 0], ["", 12]]:
		if str(line[0]).is_empty():
			var gap := Control.new()
			gap.custom_minimum_size.y = float(line[1])
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(gap)
			continue
		var label := Label.new()
		label.text = TranslationServer.translate(str(line[0]))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var first := box.get_child_count() == 1
		RBMDesktop.style_label(label, RBMDesktopBoard.BACK_TITLE if first else RBMDesktopBoard.BACK_HINT, first)
		label.set_meta("desktop_styles", true)
		box.add_child(label)
	_button(box, "＋ 覚醒後の行動を作る", "BackMakeButton", "main", on_make)
	_copy = _button(box, "表の行動をコピーして始める", "BackCopyButton", "sub", on_copy)
	return box

func _button(box: Control, text: String, node_name: String, kind: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = TranslationServer.translate(text)
	b.custom_minimum_size = Vector2(420, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	RBMDesktop.style_button(b, kind, RBMDesktop.SIZE, 12.0)
	b.add_theme_font_override("font", RBMDesktop.font_bold())
	b.set_meta("desktop_styles", true)
	b.pressed.connect(on_pressed)
	box.add_child(b)
	return b

## 裏が空で、まだ何も作り始めていない
func is_empty_back() -> bool:
	return back and not started and not _draft.has_awakened_actions()

## 並び・言葉・色を今の面に合わせる（一覧を作り直した後に毎回呼ぶ）。
func apply() -> void:
	if _draft.has_awakened_actions() or not back:
		started = false  # 裏の行動を全部消したら、最初の「まだ何も入っていません」へ戻る
	var empty := is_empty_back()
	for i in range(_awakening.size()):
		_list.move_child(_awakening[i], i if back else _list.get_child_count() - 1)
	for child: Control in _list.get_children():
		if child == _empty or _awakening.has(child):
			continue
		if not OWN_VISIBILITY.has(str(child.name)):
			child.visible = not empty
		elif empty:
			child.visible = false
	_list.move_child(_empty, _list.get_child_count() - 1)
	_empty.visible = empty and _draft.supports_awakening()
	_copy.disabled = not _draft.can_copy_front_actions_to_back()
	_copy.tooltip_text = TranslationServer.translate("これ以上ボスの行動を追加できません") if _copy.disabled and _draft.has_front_actions_to_copy() else ""
	for i in [0, 1, 4]:
		_awakening[i].visible = back
	_awakening[2].visible = back and _awakening[2].visible
	_unused_note.visible = back and not _draft.has_awakening() and _draft.has_awakened_actions()
	for node_name: String in _texts:
		var label := _list.find_child(node_name, true, false) as Label
		if label != null:
			label.text = str(_texts[node_name][1 if back else 0])
	if back or _painted_back:
		RBMDesktopBoard.paint(_list, back)
	_painted_back = back
