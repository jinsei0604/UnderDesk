class_name RBMSavedBossDetailPanel
extends Control

## 保存したボス戦の一覧の右側「選んでいるボス戦の詳細」（2026-12-21「パソコンとカセットの世界」の試作 18）。
## 紙の板に、上からカセット・ボスの名前と SIMPLE/HARDCORE の札・情報の行（ステージID・最終更新・ボスHP・公開・
## クリアチェック・攻略パーティの顔）、下に「オンラインに公開する」（まだ公開していなくてクリアチェック済みの時だけ）と
## 「削除」「編集する」。押された操作は edit_pressed / delete_pressed / publish_pressed で知らせるだけ
## （開く・削除の確認・公開は RBMCreatorEntry が行う）。
##
## summary: RBMCreatorEntry._saved_entries() の1件（stage_id/boss_name/creator_mode/status/online_published/
## online_boss_id/updated_unix_time/awakening/appearance_id）。

signal edit_pressed()
signal delete_pressed()
signal publish_pressed()

const HudStyle := preload("res://src/bossmaker/rbm_battle_hud_style.gd")
const OK_COLOR := Color("3c7a34")
const CAPTION_X := 20.0
const VALUE_X := 176.0

var _content: Control

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("desktop_styles", true)

func _ready() -> void:
	if _content == null:
		show_empty(false)

func _draw() -> void:
	draw_rect(Rect2(Vector2(6, 8), size), Color(0, 0, 0, 0.22))
	draw_style_box(RBMDesktop.paper_box(0.0), Rect2(Vector2.ZERO, size))

func _reset() -> Control:
	if _content != null:
		remove_child(_content)
		_content.queue_free()
	_content = Control.new()
	_content.name = "DetailContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	return _content

func _label(node_name: String, text: String, rect: Rect2, font: Font, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = rect.position
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	# 1行の札は枠の幅で切る。字は最後に入れる（先に入れると、既定の字体の文字の幅まで枠が広がったまま固まる）
	l.clip_text = true
	l.size = rect.size
	l.text = text
	_content.add_child(l)
	return l

## 何も選んでいない時（with_hint: 一覧にボス戦がある時だけ、選ぶよう案内する）。
func show_empty(with_hint: bool) -> void:
	_reset()
	if with_hint:
		var hint := _label("DetailHint", tr("左の一覧から編集するボス戦を選んでください"), Rect2(24, 0, size.x - 48, size.y), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.GRAY)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## 開けなかった時（ファイルが壊れている・消えている）。行の内容は出さず、理由だけを見せる。
func show_open_error(summary: Dictionary) -> void:
	show_error(summary, tr("このボス戦を開けませんでした。\nファイルが壊れている可能性があります。"))

func show_error(summary: Dictionary, message: String) -> void:
	_reset()
	_label("DetailBossName", str(summary.get("boss_name", "")), Rect2(CAPTION_X, 24, size.x - 32, 40), RBMDesktop.font_bold(), RBMDesktop.SIZE_MID, RBMDesktop.INK).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var error := _label("DetailError", message, Rect2(CAPTION_X, 88, size.x - 32, 120), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.RED)
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_actions(false)

func show_boss(summary: Dictionary, draft: RBMCreatorDraft) -> void:
	_reset()
	var mode := "HARDCORE" if str(summary.get("creator_mode", draft.creator_mode)) == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE"
	var cart := RBMCassette.new().setup(RBMVisualAssets.boss_asset(str(summary.get("appearance_id", draft.appearance_id))), str(summary.get("boss_name", "")), mode, 36)
	cart.name = "DetailCassette"
	cart.position = Vector2(roundf((size.x - cart.custom_minimum_size.x) / 2.0), 8)
	_content.add_child(cart)

	# 名前と SIMPLE/HARDCORE の札（覚醒するボスは「覚醒あり」も）
	var tag := Label.new()
	tag.name = "ModeTag"
	tag.text = mode
	tag.add_theme_font_override("font", RBMDesktop.dot_font())
	tag.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	tag.add_theme_color_override("font_color", Color.WHITE)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.custom_minimum_size.y = 28
	var tag_box := StyleBoxFlat.new()
	tag_box.bg_color = (RBMDesktop.MODE_COLORS[mode] as Array)[0]
	tag_box.content_margin_left = 10
	tag_box.content_margin_right = 10
	tag.add_theme_stylebox_override("normal", tag_box)
	_content.add_child(tag)
	tag.size = RBMDesktop.text_size(tag)
	tag.size.y = maxf(tag.size.y, tag.custom_minimum_size.y)
	tag.position = Vector2(size.x - 20 - tag.size.x, 182)
	var name_label := _label("DetailBossName", str(summary.get("boss_name", "")), Rect2(CAPTION_X, 168, tag.position.x - CAPTION_X - 8, 52), RBMDesktop.font_bold(), RBMDesktop.SIZE_BIG, RBMDesktop.INK)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 長い名前は少し小さく、それでも入らなければ小さな字の2行（カセットのラベル＝試作 03b と同じ考え方）
	var fits := false
	for px in [RBMDesktop.SIZE_BIG, RBMDesktop.SIZE_MID, RBMDesktop.SIZE]:
		name_label.add_theme_font_size_override("font_size", px)
		if RBMDesktop.font_bold().get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= name_label.size.x:
			fits = true
			break
	if not fits:
		var two := RBMCassette.two_lines(name_label.text, name_label.size.x / RBMDesktop.K, 10)
		if two != "":
			name_label.add_theme_font_override("font", RBMDesktop.font_for(10, true))
			name_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
			name_label.add_theme_constant_override("line_spacing", 0)
			name_label.text = two
	if bool(summary.get("awakening", false)):
		var aw := _label("DetailAwakeningTag", tr("覚醒あり"), Rect2(0, 0, 0, 0), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, Color("43246a"))
		aw.size = RBMDesktop.text_size(aw)  # clip_text の札の最小の幅は 1 なので、字の幅を測る
		aw.position = Vector2(size.x - 20 - aw.size.x, tag.position.y - aw.size.y - 2)

	# 情報の行
	var published := bool(summary.get("online_published", false))  # オンラインの公開状態（PX-05）
	var status := str(summary.get("status", "draft"))
	var rows := [
		[tr("ステージID"), str(summary.get("stage_id", "")), RBMDesktop.INK, "DetailStageIdValue"],
		[tr("最終更新"), RBMSavedBossCard.full_date_text(int(summary.get("updated_unix_time", 0))), RBMDesktop.INK, "DetailUpdatedValue"],
		[tr("ボスHP"), HudStyle.commas(draft.hp), RBMDesktop.INK, "DetailBossHpValue"],
		[tr("公開"), tr("公開中") if published else tr("まだ公開していません"), OK_COLOR if published else RBMDesktop.RED, "DetailPublishStateValue"],
		[tr("クリアチェック"), _clear_check_text(status), OK_COLOR if status == "clear_checked" else RBMDesktop.RED, "DetailClearCheck"],
	]
	var y := 220.0
	for row in rows:
		_label(str(row[3]) + "Caption", row[0], Rect2(CAPTION_X, y, VALUE_X - CAPTION_X - 4, 26), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.GRAY)
		var v := _label(row[3], row[1], Rect2(VALUE_X, y, size.x - VALUE_X - 12, 26), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, row[2])
		v.clip_text = true
		y += 26.0
	# オンライン公開中なら、挑戦する人が検索に使う公開ID（2026-10-17 PX-03）。手元のステージIDとは別のもの。
	if published:
		var public_id := RBMPublicBossId.from_boss_id(str(summary.get("online_boss_id", "")))
		if public_id != "":
			(_content.get_node("DetailPublishStateValue") as Label).text = tr("公開中（ID %s）") % public_id
	_label("DetailPartyCaption", tr("攻略パーティ"), Rect2(CAPTION_X, y + 12, VALUE_X - CAPTION_X - 4, 24), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.GRAY)
	if draft.party_character_ids.is_empty():
		_label("DetailPartyEmpty", tr("（まだ選ばれていません）"), Rect2(VALUE_X, y + 12, size.x - VALUE_X - 12, 24), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.GRAY)
	else:
		var x := VALUE_X
		for id in draft.party_character_ids:
			var face := RBMBattleUiKit.build_portrait(id, 48, "DetailPartyFace_%s" % id)
			face.position = Vector2(x, y + 2)
			face.size = Vector2(48, 48)
			_content.add_child(face)
			x += 54.0
	_build_actions(status == "clear_checked" and not published)

## 下の操作: 「オンラインに公開する」（can_publish の時だけ）、「削除」と「編集する」。
func _build_actions(can_publish: bool) -> void:
	var bottom := size.y - 16.0
	var edit := Button.new()
	edit.name = "DetailEditButton"
	edit.text = tr("編集する")
	edit.icon = RBMDesktop.icon_texture("R", RBMDesktop.INK)
	edit.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	RBMDesktop.icon_beside_text(edit)
	RBMDesktop.style_button(edit, "main")
	edit.pressed.connect(func(): edit_pressed.emit())
	_content.add_child(edit)
	var delete := Button.new()
	delete.name = "DetailDeleteButton"
	delete.text = tr("削除")
	RBMDesktop.style_button(delete, "red")
	delete.pressed.connect(func(): delete_pressed.emit())
	_content.add_child(delete)
	delete.position = Vector2(16, bottom - 44)
	delete.size = Vector2(maxf(104.0, RBMDesktop.text_size(delete).x), 44)
	edit.position = Vector2(delete.position.x + delete.size.x + 12, bottom - 44)
	edit.size = Vector2(size.x - 16 - edit.position.x, 44)
	if can_publish:
		var publish := Button.new()
		publish.name = "DetailPublishButton"
		publish.text = tr("オンラインに公開する")
		publish.icon = RBMDesktop.icon_texture("Up", Color.WHITE)
		RBMDesktop.icon_beside_text(publish)
		RBMDesktop.style_button(publish, "red")
		publish.pressed.connect(func(): publish_pressed.emit())
		_content.add_child(publish)
		publish.position = Vector2(16, bottom - 44 - 52)
		publish.size = Vector2(size.x - 32, 44)

func _clear_check_text(status: String) -> String:
	match status:
		"clear_checked":
			return tr("済み")
		"playable":
			return tr("まだです")
	return tr("下書き（未完成）")
