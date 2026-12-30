class_name RBMCreatorSaveView
extends Control

## Phase 1 Step 6 §38/§39/§40 — 保存フロー画面。RBMCreatorMainの兄弟ビューと
## して実装（RBMCreatorTestBattleView/RBMCreatorClearCheckViewと同じ既存
## パターン）。実際のRepository呼び出しはすべてmain.press_save_as_new()/
## main.press_overwrite_save()/main.boss_name_already_saved_elsewhere()
## 経由——このビュー自身はUI提示のみを担う。
##
## 見た目は「パソコンとカセットの世界」（2026-12-21 ユーザー決定、試作 17・17b・17c）: 左の紙の台に緑の作業台と大きなカセット、
## 右に大きな見出し（保存／保存しました／完成！）・状態の紙（公開・クリアチェック・保存の日時）・ボタン、左下に
## 「保存したボス戦の一覧へ」、右下に「ホームへ戻る」。
## 保存した後、まだ公開していなくてクリアチェックが済んでいれば「オンラインに公開する」（押すと公開の演出 RBMPublishTransferFx）。
## 公開しているボスを保存した時は「完成！」（公開ID と「写す」）。名前の付いた部品（SaveNewButton など）と押した時の処理は今までどおり。

signal return_to_creator_requested

## 実機プレイ改善③ item4: 保存成功画面専用の戻り先シグナル。既存の
## return_to_creator_requested（選択画面の「戻る」——保存せずSTEP7へ戻る、
## 無改修）とは意図的に別のシグナルにした——保存"成功後"だけ、STEP7を経由
## せずクリエイター一覧へ直帰させるため。
signal return_to_creator_list_requested

const Escape = preload("res://src/bossmaker/rbm_escape.gd")
const Audio = preload("res://src/bossmaker/rbm_audio.gd")

const LEFT_PAPER := Rect2(40, 72, 620, 570)
const RIGHT_X := 700.0
const RIGHT_W := 540.0
const INFO_RECT := Rect2(700, 224, 540, 220)
const TITLE_COLOR := Color("f3d77a")
const TITLE_SHADOW := Color("23392d")
const SUB_COLOR := Color("f2f0e4")
const OK_COLOR := Color("3c7a34")
const ERROR_COLOR := Color("ffb4a8")
const CART_WIDTH := 456.0
## 「写しました」を出しておく長さ（秒）
const COPIED_SECONDS := 2.5

var main: Node  # RBMCreatorMain

var _content: Control
var _cart: RBMCassette
## 保存した後に、左の紙の中に出る木の棚（2026-12-24 ユーザー承認の動画「保存した時」）
var _shelf: RBMSavedShelf
var _boss_name_label: Label

var _choice_panel: Control
var _save_new_button: Button       # §39 新規stage: [保存する]
var _overwrite_button: Button      # §39 保存済みstage: [上書き保存]
var _save_as_new_button: Button    # §39 保存済みstage: [新しいボスとして保存]
var _back_button: Button
var _error_label: Label

var _same_name_panel: Control
var _same_name_message_label: Label
var _same_name_confirm_button: Button
var _same_name_cancel_button: Button
var _pending_same_name_action: String = ""

var _success_panel: Control
var _success_title: Label
var _success_sub: Label
var _success_rows: VBoxContainer
var _success_stage_id_label: Label
var _success_return_button: Button
var _home_button: Button
var _publish_button: Button
var _publish_hint_label: Label
var _test_battle_button: Button
var _test_battle_note: Label
var _edit_button: Button
var _edit_note: Label
var _publishing := false
var _saved_unix_time := 0
## 公開IDをクリップボードに入れる（テストで差し替える。設定画面の RBMSettingsPanel.copy_text と同じ）
var copy_text: Callable = func(text: String) -> void: DisplayServer.clipboard_set(text)

## 実機プレイ改善①§12: RBMCreatorStep1Basicと同じ理由・同じ技法。
var _generation := 0

func setup(p_main: Node) -> void:
	main = p_main
	_build_ui()

func _build_ui() -> void:
	# 金への再配色・枠の差し替え（RBMWorldUi.walk）を受けない（この画面は自分で見た目を持つ）
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(RBMDesktopParts.Ground.new())
	var bar := RBMDesktopParts.Bar.new()
	bar.title = tr("ボス作成")
	add_child(bar)
	var guide := Button.new()
	guide.name = "SaveGuideButton"
	guide.text = tr("ガイド")
	guide.pressed.connect(func(): if main != null and main.has_method("open_guide"): main.call("open_guide"))
	bar.add_menu(guide)
	_content = Control.new()
	_content.name = "SaveContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)

	# 左: 紙の台・緑の作業台・大きなカセット（保存した後は、作業台の所が木の棚になる）
	var stage := CartStage.new()
	stage.name = "SaveBossWindow"
	stage.position = LEFT_PAPER.position
	stage.size = LEFT_PAPER.size
	_content.add_child(stage)
	_cart = RBMCassette.new()
	_cart.cart_size = 100
	_cart.show_shadow = false
	stage.add_child(_cart)
	# 試作 17b と同じ大きさ（幅 約456px）に、整数倍で拡大する
	var k := maxf(1.0, floorf(CART_WIDTH / maxf(1.0, _cart.custom_minimum_size.x)))
	_cart.scale = Vector2(k, k)
	_cart.position = Vector2(roundf((LEFT_PAPER.size.x - _cart.custom_minimum_size.x * k) / 2.0), 64.0)
	_shelf = RBMSavedShelf.new()
	_shelf.name = "SavedShelf"
	_shelf.position = Vector2(10, 10) * RBMDesktop.K
	_shelf.visible = false
	stage.add_child(_shelf)
	_boss_name_label = Label.new()
	_boss_name_label.name = "SaveBossNameLabel"
	_boss_name_label.visible = false  # 名前はカセットのラベルに描く（読み上げ・テスト用に文字も持つ）
	stage.add_child(_boss_name_label)

	_build_choice_panel(_content)
	_build_same_name_panel(_content)
	_build_success_panel(_content)

## 左の紙の台（試作の pp と mat2）。
class CartStage:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		RBMDesktop.paper(self, 0, 0, w, h)
		RBMDesktop.rect(self, 10, 10, w - 20, h - 20, Color("5f8f7c"))
		var x := 24.0
		while x < w - 10:
			RBMDesktop.rect(self, x, 10, 1, h - 20, Color("6f9d8a"))
			x += 14.0
		var y := 24.0
		while y < h - 10:
			RBMDesktop.rect(self, 10, y, w - 20, 1, Color("6f9d8a"))
			y += 14.0
		RBMDesktop.ellipse(self, w / 2.0, 247, 112, 7, Color(0, 0, 0, 0.25))

## 3つの欄（選ぶ・同じ名前の確認・できた）の入れ物と、右の見出し・説明。
func _new_panel(parent: Control, node_name: String, title: String, title_name: String) -> Control:
	var p := Control.new()
	p.name = node_name
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := _label(p, title_name, title, Rect2(RIGHT_X + 4, 76, RIGHT_W, 96), RBMDesktop.font_bold(), 72, TITLE_COLOR)
	t.add_theme_color_override("font_shadow_color", TITLE_SHADOW)
	t.add_theme_constant_override("shadow_offset_x", 4)
	t.add_theme_constant_override("shadow_offset_y", 4)
	t.add_theme_constant_override("shadow_outline_size", 0)
	if RBMDesktop.font_bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x > RIGHT_W:
		t.add_theme_font_size_override("font_size", RBMDesktop.SIZE_BIG)
	return p

func _label(parent: Control, node_name: String, text: String, rect: Rect2, font: Font, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = rect.position
	l.size = rect.size
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _new_button(parent: Control, node_name: String, text: String, callback: Callable, kind: String = "sub", rect: Rect2 = Rect2()) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.pressed.connect(callback)
	RBMDesktop.style_button(b, kind)
	b.position = rect.position
	b.size = rect.size
	parent.add_child(b)
	return b

func _sub_text(parent: Control, node_name: String, text: String, y: float) -> Label:
	return _label(parent, node_name, text, Rect2(RIGHT_X + 4, y, RIGHT_W, 36), RBMDesktop.font_regular(), RBMDesktop.SIZE, SUB_COLOR)

func _note(parent: Control, node_name: String, text: String, y: float) -> Label:
	var l := _label(parent, node_name, text, Rect2(RIGHT_X + 4, y, RIGHT_W, 30), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.ON_GROUND)
	l.clip_text = true
	return l

## 状態の紙（行 = [見出し, 中身, 中身の色, 中身の名前]）。
func _info_paper(parent: Control, node_name: String) -> VBoxContainer:
	var paper := PanelContainer.new()
	paper.name = node_name
	paper.position = INFO_RECT.position
	paper.size = INFO_RECT.size
	paper.custom_minimum_size = INFO_RECT.size
	paper.add_theme_stylebox_override("panel", RBMDesktop.paper_box(16.0))
	parent.add_child(paper)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	paper.add_child(rows)
	return rows

func _info_row(rows: VBoxContainer, caption: String, value: String, color: Color, value_name: String) -> Label:
	if rows.get_child_count() > 0:
		var rule := ColorRect.new()
		rule.color = RBMDesktop.PAPER_RULE
		rule.custom_minimum_size = Vector2(0, 2)
		rows.add_child(rule)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	rows.add_child(box)
	var c := Label.new()
	c.text = caption
	c.add_theme_font_override("font", RBMDesktop.font_small())
	c.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	c.add_theme_color_override("font_color", RBMDesktop.GRAY)
	box.add_child(c)
	var v := Label.new()
	v.name = value_name
	v.text = value
	v.clip_text = true
	v.add_theme_font_override("font", RBMDesktop.font_bold())
	v.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	v.add_theme_color_override("font_color", color)
	box.add_child(v)
	return v

func _build_choice_panel(parent: Control) -> void:
	_choice_panel = _new_panel(parent, "SaveChoicePanel", tr("保存"), "SaveTitleLabel")
	_sub_text(_choice_panel, "SaveSubLabel", tr("カセットを棚にしまいます。"), 180)
	_save_new_button = _new_button(_choice_panel, "SaveNewButton", tr("保存する"), _on_save_new_pressed, "main", Rect2(RIGHT_X, 470, RIGHT_W, 48))
	_save_new_button.icon = RBMDesktop.icon_texture("save", RBMDesktop.INK, Color("3b7ba6"), Color("fffaf0"))
	RBMDesktop.icon_beside_text(_save_new_button)
	_overwrite_button = _new_button(_choice_panel, "OverwriteButton", tr("上書き保存"), _on_overwrite_pressed, "main", Rect2(RIGHT_X, 470, RIGHT_W, 48))
	_overwrite_button.icon = _save_new_button.icon
	RBMDesktop.icon_beside_text(_overwrite_button)
	_save_as_new_button = _new_button(_choice_panel, "SaveAsNewButton", tr("新しいボスとして保存"), _on_save_as_new_pressed, "sub", Rect2(RIGHT_X, 530, RIGHT_W, 46))
	_error_label = _label(_choice_panel, "SaveErrorLabel", "", Rect2(RIGHT_X + 4, 584, RIGHT_W, 56), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, ERROR_COLOR)
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_back_button = _new_button(_choice_panel, "SaveBackButton", tr("戻る"), _on_back_pressed, "sub", Rect2(32, 656, 148, 48))
	_back_button.icon = RBMDesktop.icon_texture("L", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(_back_button)

func _build_same_name_panel(parent: Control) -> void:
	_same_name_panel = _new_panel(parent, "SameNameWarningPanel", tr("保存"), "SameNameTitleLabel")
	_same_name_panel.visible = false
	_same_name_message_label = _label(_same_name_panel, "SameNameMessageLabel", tr("同じ名前のボス戦がすでに保存されています。\nそれでも保存しますか？"),
		Rect2(RIGHT_X + 4, 180, RIGHT_W, 100), RBMDesktop.font_regular(), RBMDesktop.SIZE, SUB_COLOR)
	_same_name_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_same_name_confirm_button = _new_button(_same_name_panel, "SameNameConfirmButton", tr("保存する"), _on_same_name_confirmed, "main", Rect2(RIGHT_X, 470, RIGHT_W, 48))
	_same_name_cancel_button = _new_button(_same_name_panel, "SameNameCancelButton", tr("キャンセル"), _on_same_name_cancelled, "sub", Rect2(RIGHT_X, 530, RIGHT_W, 46))

func _build_success_panel(parent: Control) -> void:
	_success_panel = _new_panel(parent, "SaveSuccessPanel", tr("保存しました"), "SaveSuccessTitleLabel")
	_success_panel.visible = false
	_success_title = _success_panel.get_node("SaveSuccessTitleLabel") as Label
	_success_sub = _sub_text(_success_panel, "SaveSuccessSubLabel", "", 180)
	_success_rows = _info_paper(_success_panel, "SaveSuccessInfo")
	_success_stage_id_label = Label.new()
	_success_stage_id_label.name = "SuccessStageIdLabel"
	_success_stage_id_label.visible = false
	_success_panel.add_child(_success_stage_id_label)
	_publish_button = _new_button(_success_panel, "SavePublishOnlineButton", tr("オンラインに公開する"), _on_publish_pressed, "red", Rect2(RIGHT_X, 464, RIGHT_W, 48))
	_publish_button.icon = RBMDesktop.icon_texture("Up", Color.WHITE)
	RBMDesktop.icon_beside_text(_publish_button)
	_publish_hint_label = _note(_success_panel, "PublishHint", tr("世界中の人が、このカセットに挑戦できるようになります"), 516)
	_test_battle_button = _new_button(_success_panel, "SaveTestBattleButton", tr("テストバトルで遊ぶ"), _on_test_battle_pressed, "sub", Rect2(RIGHT_X, 558, 264, 46))
	_test_battle_button.icon = RBMDesktop.icon_texture("play", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(_test_battle_button)
	_test_battle_note = _note(_success_panel, "SaveTestBattleNote", tr("自分で戦って確かめる（記録は残りません）"), 516)
	_edit_button = _new_button(_success_panel, "SaveEditButton", tr("編集に戻る"), _on_back_pressed, "sub", Rect2(RIGHT_X + 276, 558, 264, 46))
	_edit_note = _note(_success_panel, "SaveEditNote", "", 606)
	_success_return_button = _new_button(_success_panel, "SuccessReturnButton", tr("保存したボス戦の一覧へ"), _on_success_return_pressed, "sub", Rect2(32, 656, 372, 48))
	_success_return_button.icon = RBMDesktop.icon_texture("L", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(_success_return_button)
	_home_button = _new_button(_success_panel, "SaveHomeButton", tr("ホームへ戻る"), _on_home_pressed, "sub", Rect2(1012, 656, 236, 48))

## 左のカセットを今のボスで描き直す。
func _refresh_boss() -> void:
	var draft: RBMCreatorDraft = main.draft if main != null and main.get("draft") is RBMCreatorDraft else null
	if draft == null:
		return
	_cart.set_from_draft(draft)
	_boss_name_label.text = draft.boss_name

## 保存した後の右側（公開しているか・クリアチェック・ボタンの並び）。
func _refresh_success() -> void:
	var draft: RBMCreatorDraft = main.draft
	var published := draft.is_online_published()
	var cleared := draft.is_clear_check_currently_valid()
	for c in _success_rows.get_children():
		_success_rows.remove_child(c)
		c.queue_free()
	var public_id := RBMPublicBossId.from_boss_id(draft.online_boss_id()) if published else ""
	# 公開していてクリアチェックも済んでいるボスを保存した時は「完成！」（試作 17）、まだなら「保存しました」（試作 17b）
	var complete := published and cleared and not _publishing_just_done
	_success_title.text = tr("完成！") if complete else tr("保存しました")
	_success_sub.text = tr("カセットができました。") if complete else tr("カセットを棚にしまいました。")
	if complete:
		_info_row(_success_rows, tr("公開"), tr("オンラインに公開しました"), OK_COLOR, "PublishStatus")
		var id_value := _info_row(_success_rows, tr("公開ID"), public_id, RBMDesktop.INK, "PublicIdValue")
		var copy := Button.new()
		copy.name = "CopyPublicIdButton"
		copy.text = tr("写す")
		RBMDesktop.style_button(copy, "sub", RBMDesktop.SIZE_SMALL, 12.0)
		copy.custom_minimum_size = Vector2(120, 36)
		copy.pressed.connect(_on_copy_public_id_pressed.bind(copy, public_id))
		var row := HBoxContainer.new()
		id_value.get_parent().add_child(row)
		id_value.get_parent().remove_child(id_value)
		row.add_child(id_value)
		id_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(copy)
	else:
		var published_text := tr("公開中（ID %s）") % public_id if public_id != "" else tr("公開中")
		_info_row(_success_rows, tr("公開"), published_text if published else tr("まだ公開していません"), OK_COLOR if published else RBMDesktop.INK, "PublishStatus")
	_info_row(_success_rows, tr("クリアチェック"), tr("済み") if cleared else tr("まだです"), OK_COLOR if cleared else RBMDesktop.RED, "ClearCheckStatus")
	if not complete:
		_info_row(_success_rows, tr("保存", "saved_at"), _date_text(_saved_unix_time), RBMDesktop.INK, "SavedAtValue")

	# ボタン: 公開できる（まだ公開していない・クリアチェック済み）なら「オンラインに公開する」と下に2つ並び。
	# それ以外は「テストバトルで遊ぶ」「編集に戻る」を縦に（試作 17）。公開した直後は緑の「✓ 公開中」（試作 17c の終わり）。
	var can_publish := (cleared and not published) or _publishing_just_done
	_publish_button.visible = can_publish
	_publish_hint_label.visible = can_publish
	if _publishing_just_done:
		RBMDesktop.style_button(_publish_button, "green")
		_publish_button.text = tr("公開中")
		_publish_button.icon = RBMDesktop.icon_texture("ok", Color.WHITE)
		_publish_button.disabled = true
		_publish_button.add_theme_color_override("font_disabled_color", Color.WHITE)
		_publish_button.add_theme_stylebox_override("disabled", RBMDesktop.button_box("green"))
		_publish_hint_label.text = tr("世界中の人が、このカセットに挑戦できます")
	else:
		RBMDesktop.style_button(_publish_button, "red")
		_publish_button.text = tr("オンラインに公開する")
		_publish_button.icon = RBMDesktop.icon_texture("Up", Color.WHITE)
		var steam_ok := _steam_available()
		_publish_button.disabled = not steam_ok or _publishing
		_publish_hint_label.text = tr("世界中の人が、このカセットに挑戦できるようになります") if steam_ok else tr("Steamにつながっていないため、今は公開できません")
	if can_publish:
		RBMDesktop.style_button(_test_battle_button, "sub")
		# 2つで右の列の幅を分ける。印の付く左のボタンは字が長いので、右のボタンの字に要る分を残して広く取る
		var edit_w := minf(264.0, RBMDesktop.text_size(_edit_button).x + 16.0)
		_test_battle_button.position = Vector2(RIGHT_X, 558)
		_test_battle_button.size = Vector2(RIGHT_W - 12.0 - edit_w, 46)
		_edit_button.position = Vector2(RIGHT_X + RIGHT_W - edit_w, 558)
		_edit_button.size = Vector2(edit_w, 46)
		_test_battle_note.visible = false
		_edit_note.visible = false
	else:
		RBMDesktop.style_button(_test_battle_button, "main")
		_test_battle_button.position = Vector2(RIGHT_X, 464)
		_test_battle_button.size = Vector2(RIGHT_W, 48)
		_test_battle_note.visible = true
		_edit_button.position = Vector2(RIGHT_X, 552)
		_edit_button.size = Vector2(RIGHT_W, 48)
		_edit_note.visible = true
	_test_battle_note.text = tr("自分で戦って確かめる（記録は残りません）")
	_test_battle_note.add_theme_color_override("font_color", RBMDesktop.ON_GROUND)
	# STEP の数は SIMPLE が5、HARDCORE が6（勝利条件）
	_edit_note.text = tr("作った内容をもう一度直す（STEP1〜%dへ）") % int(main.step_count())

## 「写す」: 公開IDをクリップボードへ。押せたことが分かるよう、少しの間「写しました」にする。
func _on_copy_public_id_pressed(button: Button, public_id: String) -> void:
	copy_text.call(public_id)
	button.text = tr("写しました")
	get_tree().create_timer(COPIED_SECONDS).timeout.connect(_restore_copy_button.bind(weakref(button)))

func _restore_copy_button(button: WeakRef) -> void:
	var b := button.get_ref() as Button
	if b != null:
		b.text = tr("写す")

## 公開の演出の後（同じ画面のまま、公開の行と緑のボタンに変わる）。
var _publishing_just_done := false

static func _date_text(unix_time: int) -> String:
	if unix_time <= 0:
		return "—"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix_time + bias)
	return "%d/%d %02d:%02d" % [d["month"], d["day"], d["hour"], d["minute"]]

func _steam_available() -> bool:
	var summary := _summary()
	if summary == null:
		return false
	summary.call("_ensure_boss_publisher")
	var publisher = summary.get("_boss_publisher")
	return publisher != null and bool(publisher.call("is_steam_available"))

func _summary() -> Node:
	var views = main.get("_step_views") if main != null else null
	if views is Array:
		for v in views:
			if v is RBMCreatorStep7Summary:
				return v
	return null

## panel を出して、最初のフォーカスを focus_button へ。
func _present(panel: Control, focus_button: Button) -> void:
	_generation += 1
	if not is_inside_tree():
		return
	var target := focus_button
	if target == null or not target.visible:
		for c in panel.get_children():
			if c is Button and (c as Button).visible and not (c as Button).disabled:
				target = c
				break
	if target != null:
		var generation := _generation
		(func():
			if generation == _generation and is_instance_valid(target) and target.is_visible_in_tree():
				target.grab_focus()).call_deferred()

## §39: 新規stage(current_stage_id空)か保存済みstageかでボタン構成を切り替える。
func open() -> void:
	_error_label.text = ""
	_pending_same_name_action = ""
	_publishing_just_done = false
	_same_name_panel.visible = false
	_success_panel.visible = false
	_choice_panel.visible = true
	var has_current_stage: bool = not main.current_stage_id.is_empty()
	_save_new_button.visible = not has_current_stage
	_overwrite_button.visible = has_current_stage
	_save_as_new_button.visible = has_current_stage
	_refresh_boss()
	_cart.visible = true
	_shelf.visible = false
	_shelf.prepare(RBMLocalStageRepository.list())
	RBMShelveFx.warm(self)
	RBMBossStickerFx.warm(self)
	# 最初のフォーカスは安全な側（上書きは置かない。UI_UX §12/§13）
	_present(_choice_panel, _back_button if has_current_stage else _save_new_button)

func _on_back_pressed() -> void:
	return_to_creator_requested.emit()

## Esc（PX-13、2026-10-18）: 同じ名前の確認はキャンセル、保存のしかたを選ぶ欄は「戻る」。保存できた画面では何もしない。
func _unhandled_input(event: InputEvent) -> void:
	if not Escape.pressed(self, event):
		return
	if _same_name_panel.visible:
		Escape.consume(self)
		_on_same_name_cancelled()
	elif _choice_panel.visible:
		Escape.consume(self)
		_on_back_pressed()

# --- §23 新規stageの初回保存 / §25 新しいボスとして保存 ---
# Repository視点では同一操作（save_new）——ボタンの見た目だけが異なる。

func _on_save_new_pressed() -> void:
	_try_save_new()

func _on_save_as_new_pressed() -> void:
	_try_save_new()

func _try_save_new() -> void:
	if bool(main.boss_name_already_saved_elsewhere()):
		_pending_same_name_action = "save_new"
		_choice_panel.visible = false
		_same_name_panel.visible = true
		# 確認の最初のフォーカスは安全な側（キャンセル。UI_UX §13）
		_present(_same_name_panel, _same_name_cancel_button)
		return
	_do_save_new()

func _on_same_name_confirmed() -> void:
	_same_name_panel.visible = false
	if _pending_same_name_action == "save_new":
		_do_save_new()
	_pending_same_name_action = ""

func _on_same_name_cancelled() -> void:
	_same_name_panel.visible = false
	_choice_panel.visible = true
	_pending_same_name_action = ""
	_present(_choice_panel, _back_button if _overwrite_button.visible else _save_new_button)

func _do_save_new() -> void:
	var result: Dictionary = main.press_save_as_new()
	if not bool(result.get("ok", false)):
		# 同じ名前の確認から来た時は、選ぶ欄を出し直す
		var was_hidden := not _choice_panel.visible
		_choice_panel.visible = true
		Audio.cue(self, "ui_error")
		_error_label.text = _failure_text(result)
		if was_hidden:
			_present(_choice_panel, _back_button)
		return
	_show_success(str(result.get("stage_id", "")))

# --- §24 上書き保存（自分自身と同名なのは当然なので同名警告なし、§26末尾） ---

func _on_overwrite_pressed() -> void:
	var result: Dictionary = main.press_overwrite_save()
	if not bool(result.get("ok", false)):
		Audio.cue(self, "ui_error")
		_error_label.text = _failure_text(result)
		return
	_show_success(main.current_stage_id)

## 保存できなかった理由（回復量の上限など、理由の文があればそれを出す）。
func _failure_text(result: Dictionary) -> String:
	var message := str(result.get("message", ""))
	return tr("保存に失敗しました") if message.is_empty() else tr("保存できません：%s") % message

func _show_success(stage_id: String) -> void:
	var shot := RBMScreenShot.take(self) if RBMDeskFx.enabled() and is_visible_in_tree() else null
	_choice_panel.visible = false
	_same_name_panel.visible = false
	_success_panel.visible = true
	_success_stage_id_label.text = tr("ステージID：%s") % stage_id
	_saved_unix_time = int(Time.get_unix_time_from_system())
	_publishing_just_done = false
	_refresh_boss()
	_refresh_success()
	# 左の大きなカセットは棚の中へ
	_shelf.arrange(stage_id, _cart.boss_id, _cart.mode)
	_cart.visible = false
	_shelf.visible = true
	_present(_success_panel, _publish_button if _publish_button.visible and not _publish_button.disabled else _success_return_button)
	if shot == null:
		Audio.cue(self, "ui_save")
		return
	var shelve := RBMShelveFx.play(self, shot)
	shelve.finished.connect(shot.queue_free)
	shelve.finished.connect(_play_new_sticker)

## 図鑑のシールが新しく増えた時は、棚にしまい終わった後に、はがして貼る演出（2026-12-30）。
func _play_new_sticker() -> void:
	var id := str(main.get("new_book_sticker")) if main != null else ""
	if id.is_empty() or not is_inside_tree() or not is_visible_in_tree() or not _success_panel.visible:
		return
	main.set("new_book_sticker", "")
	RBMBossStickerFx.play(self, id)

## 「オンラインに公開する」: 最終確認と同じ公開の処理（RBMCreatorStep7Summary.publish_online）を、この画面の上の演出つきで。
func _on_publish_pressed() -> void:
	var summary := _summary()
	if summary == null or _publishing:
		return
	_publishing = true
	_publish_button.disabled = true
	# 公開できた後は「保存したボス戦の一覧へ」に合わせる。できなかった時は、演出の窓が理由と「閉じる」を出して、閉じると押したボタンへ返す
	var ok: bool = await summary.call("publish_online", self, _success_return_button)
	_publishing = false
	if not is_inside_tree():
		return
	_publishing_just_done = ok
	_refresh_success()

func _on_test_battle_pressed() -> void:
	if main == null or not main.has_method("press_test_battle"):
		return
	var result: Dictionary = main.call("press_test_battle")
	if bool(result.get("ok", false)):
		return
	# まだ戦えない（攻略パーティが空など）。この画面には最終確認のような理由の行が無いので、ボタンの下の説明で知らせる
	Audio.cue(self, "ui_error")
	_test_battle_note.text = tr("テストバトルを開始できません（設定を確認してください）")
	_test_battle_note.add_theme_color_override("font_color", ERROR_COLOR)

func _on_home_pressed() -> void:
	if main != null and main.has_method("press_exit_to_home"):
		main.call("press_exit_to_home")

## 実機プレイ改善③ item4: 保存成功後「クリエイター一覧に戻る」は、STEP7等の
## 中間STEPを一切経由せず、保存済みボス一覧（RBMCreatorEntryの「保存した
## ボス戦を編集」一覧画面）へ直接戻る。保存成功→Creator（STEP7）→
## クリエイター一覧、という無駄な1操作を無くすための専用シグナル
## （RBMCreatorMain._on_save_return_to_creator_list()参照）。保存内容・
## stage_id・未保存変更状態はこのシグナル発火より前（_do_save_new()/
## _on_overwrite_pressed()）で既に確定済みのため、ここでは一切触れない。
func _on_success_return_pressed() -> void:
	return_to_creator_list_requested.emit()
