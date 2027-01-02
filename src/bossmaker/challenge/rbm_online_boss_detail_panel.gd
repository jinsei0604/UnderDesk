class_name RBMOnlineBossDetailPanel
extends Control

## 挑戦の棚で手に取ったカセットの「はこのうら」（2026-12-21 ユーザー決定「挑戦画面 案A」の試作 02・03、cassette_world_1221/pages/p12.js の
## shopDetail()）。棚を暗くして、左に手に取ったカセット（大）と「前の」「次の」「棚にもどす」、右に箱の裏の紙:
## モードの色の帯（はこのうら・公開ID）、ボス名と SIMPLE/HARDCORE の札（難関）、作者の画像と名前・公開日、挑戦した人・クリア率、
## 勝ちかた・ボスHP・弱点・耐性・行動・作者クリア、作者メッセージ（長い時は欄の中を縦に送る。「スクロールで続きが読めます」）、
## 使う仲間、「このカセットで挑戦する」。
## 左の「くわしく見る」で、紙の下の段を HP・ATK・SPD とボスの技の一覧に替える（2026-10-28 に作った詳細の2ページ目と同じ中身。
## 作者が公開を選んだ項目がここで見える）。もう一度押すと元の段に戻る。
## 非公開の項目（STEP5 の情報公開設定、draft.is_challenge_info_visible）は値を作らず「ひみつ」。
## 押された操作はシグナルで知らせるだけ（詳細の取得・挑戦の開始は一覧の画面 RBMOnlineBossListView が行う）。
## 寸法は試作のドット（×2 = ゲームの px）。

signal challenge_pressed()
signal back_pressed()
signal prev_pressed()
signal next_pressed()
## おまかせ（ランダム）で開いた時の「もう一度引く」
signal reroll_pressed()

const HudStyle := preload("res://src/bossmaker/rbm_battle_hud_style.gd")
const K := RBMDesktop.K
const PAPER_RECT := Rect2(280, 28, 340, 316)
const PAPER_FILL := Color("fbf6e8")
const CELL_FILL := Color("ebe1c8")
const MESSAGE_FILL := Color("fff3c4")
const MUTED := Color("75695a")
const RULE := Color("cdbf9f")
const OK_COLOR := Color("4d8a4a")
const DIM := Color(24 / 255.0, 14 / 255.0, 8 / 255.0, 0.66)
const PALE := Color("f3e3c2")
## 作者メッセージの欄（紙の中、試作のドット）
const MESSAGE_RECT := Rect2(292, 207, 316, 42)
const MESSAGE_LINE_SPACING := 8
## 2ページ目のボスの技の欄
const SKILLS_RECT := Rect2(292, 174, 316, 110)
## 使う仲間の顔の後ろの色
const ALLY_FILLS := {"hero": Color("f2c9b8"), "butler": Color("c3d8ee"), "healer": Color("f0e2a8"), "samurai": Color("cfe4bd"), "tank": Color("e6cfe0")}
## 使う仲間の短い呼び名（正式名は長くて入らない）
const PARTY_SHORT_NAMES := {
	"hero": "勇者", "butler": "老執事", "healer": "少女", "samurai": "侍", "tank": "ハンマー使い",
}
## 使う仲間を並べられる幅（試作のドット。左の端 352 から紙の内側の端まで）。
const PARTY_WIDTH := 262.0
const ELEMENT_KEYS := {"FIRE": "炎", "ICE": "氷", "LIGHTNING": "雷", "WIND": "風", "NONE": "無"}

var _content: Control
var _cart: RBMCassette
var _paper: _Paper
var _message_scroll: ScrollContainer
var _summary: Dictionary = {}
var _draft: RBMCreatorDraft
var _nav_text := ""
var _can_prev := false
var _can_next := false
var _random := false
## 紙の下の段（1=勝ちかた・作者メッセージ・使う仲間、2=HP・ATK・SPD とボスの技）と、その部品の親
var _page := 1
var _body: Control
var _into: Control
## 棚の暗さ（1 = 開いている時の暗さ）。手に取る動き（RBMPickUpFx）が、開く時だけ 0 から上げる
var dim_amount := 1.0:
	set(v):
		if v != dim_amount:
			dim_amount = v
			queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	draw_rect(Rect2(0, RBMDesktopParts.Bar.HEIGHT, size.x, size.y - RBMDesktopParts.Bar.HEIGHT), Color(DIM, DIM.a * dim_amount))

## 暗くしない上の帯（「ガイド」「とじる」）は、箱を出している間もマウスで押せる（キーボードでは前から選べる）。
func _has_point(point: Vector2) -> bool:
	return point.y >= RBMDesktopParts.Bar.HEIGHT

func is_open() -> bool:
	return visible

## 「3 / 42」と、前の・次のが押せるか。random: おまかせで開いた時（前の・次のの代わりに「もう一度引く」）。
func set_navigation(text: String, can_prev: bool, can_next: bool, random: bool) -> void:
	_nav_text = text
	_can_prev = can_prev
	_can_next = can_next
	_random = random
	var nav := get_node_or_null("DetailContent/DetailNavLabel") as Label
	if nav != null:
		_apply_navigation()

func _apply_navigation() -> void:
	var nav := _content.get_node_or_null("DetailNavLabel") as Label
	if nav != null:
		nav.text = _nav_text
		nav.visible = not _random
	for item in [["DetailPrevButton", _can_prev], ["DetailNextButton", _can_next]]:
		var b := _content.get_node_or_null(item[0]) as Button
		if b != null:
			b.visible = not _random
			b.disabled = not bool(item[1])
	var reroll := _content.get_node_or_null("DetailRerollButton") as Button
	if reroll != null:
		reroll.visible = _random

func _reset() -> Control:
	if _content != null:
		remove_child(_content)
		_content.queue_free()
	_content = Control.new()
	_content.name = "DetailContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_paper = _Paper.new()
	_paper.name = "DetailPaper"
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(_paper)
	_message_scroll = null
	_body = null
	_into = _content
	_page = 1
	return _content

## 何も選んでいない時（くわしい画面は閉じている。前の版の呼び方を残す）。
func show_empty(_with_hint: bool) -> void:
	_summary = {}
	_draft = null
	_reset()

## 詳細を取得している間。一覧の行に入っている分（名前・作者・数）だけを先に出す。
func show_loading(summary: Dictionary) -> void:
	_summary = summary
	_draft = null
	_reset()
	_build_left(summary)
	_build_header(summary)
	var loading := _label("DetailLoading", tr("読み込み中..."), Rect2(292, 150, 316, 20), RBMDesktop.font_regular(), RBMDesktop.SIZE, MUTED)
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func show_error(summary: Dictionary, message: String) -> void:
	_summary = summary
	_draft = null
	_reset()
	_build_left(summary)
	_build_header(summary)
	# 折り返しを有効にしてから文を入れる（先に文を入れると幅が1行の長さまで広がる）
	var error := _label("DetailError", "", Rect2(292, 140, 316, 80), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.RED)
	error.clip_text = false
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error.text = RBMDesktop.break_sentences(message, error.size.x)

func show_boss(summary: Dictionary, draft: RBMCreatorDraft) -> void:
	_summary = summary
	_draft = draft
	_reset()
	_build_left(summary, draft)
	_build_header(summary)
	_build_body()
	var button := Button.new()
	button.name = "DetailChallengeButton"
	button.text = tr("このカセットで挑戦する")
	button.icon = RBMDesktop.icon_texture("R", Color.WHITE)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	RBMDesktop.style_button(button, "red")
	RBMDesktop.icon_beside_text(button)
	button.position = Vector2(292, 300) * K
	button.size = Vector2(316, 30) * K
	button.pressed.connect(func(): challenge_pressed.emit())
	_content.add_child(button)
	_build_social(summary)

## 紙の下の段のページ（1 か 2）。ボスを開いていない時は何もしない。
func current_page() -> int:
	return _page

func show_page(page: int) -> void:
	var next := clampi(page, 1, 3)
	if _draft == null or next == _page:
		return
	_page = next
	_build_body()
	_show_tabs()

func _build_body() -> void:
	if _body != null:
		_content.remove_child(_body)
		_body.queue_free()
	_message_scroll = null
	_body = Control.new()
	_body.name = "DetailBody"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(_body)
	_into = _body
	_paper.icons = []
	_paper.faces = []
	_paper.stats = _page == 2
	if _page == 2:
		_build_page_more(_draft)
	elif _page == 3:
		_build_page_records()
	else:
		_build_page_basic(_draft)
	_into = _content
	_paper.queue_redraw()

func _build_page_basic(draft: RBMCreatorDraft) -> void:
	_paper.rules = [124, 186, 290]
	# 勝ちかた・ボスHP・弱点・耐性・行動・作者クリア（試作の FS1。2026-12-23 ユーザー: 「クリア 済み」は「クリア率 0.0%」と並ぶと食い違って見えるので「作者クリア」に）
	var facts := [
		[tr("勝ちかた"), _win_text(draft) if draft.is_challenge_info_visible("win_condition") else tr("ひみつ"), "", "DetailWinConditionValue"],
		[tr("ボスHP"), HudStyle.commas(draft.hp) if draft.is_challenge_info_visible("hp") else tr("ひみつ"), "", "DetailBossHpValue"],
		_element_fact(tr("弱点", "box_back"), draft, "weak_attributes", draft.weak_attributes, "DetailWeakValue"),
		_element_fact(tr("耐性", "box_back"), draft, "resist_attributes", draft.resist_attributes, "DetailResistValue"),
		[tr("行動"), _actions_text(draft), "", "DetailActionsValue"],
		[tr("作者クリア"), tr("済み") if draft.is_clear_check_currently_valid() else tr("まだ"), "", "DetailClearCheck"],
	]
	var icons: Array = []
	for i in range(facts.size()):
		var f: Array = facts[i]
		var x := 292 + (i % 2) * 160
		var y := 130 + (i / 2) * 18
		_label(str(f[3]) + "Caption", f[0], Rect2(x, y, 60, 16), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
		var vx := x + 62
		if str(f[2]) != "":
			icons.append([f[2], vx, y + 2])
			vx += 13
		var value := _label(f[3], f[1], Rect2(vx, y - 1, x + 156 - vx, 16), RBMDesktop.font_bold(), RBMDesktop.SIZE, OK_COLOR if f[1] == tr("済み") else RBMDesktop.INK)
		# 入らない時（英語の長い言い方など）は少し小さく、それでも入らなければ「…」
		if RBMDesktop.font_bold().get_string_size(value.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x > value.size.x:
			value.add_theme_font_override("font", RBMDesktop.font_small())
			value.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_paper.icons = icons

	# 作者メッセージ（長い時は欄の中を縦に送る）
	_label("DetailMessageCaption", tr("作者メッセージ"), Rect2(292, 190, 160, 16), RBMDesktop.font_bold(), RBMDesktop.SIZE, RBMDesktop.INK)
	_build_message(draft.author_notes)

	# 使う仲間
	_label("DetailPartyCaption", tr("使う仲間"), Rect2(292, 254, 60, 18), RBMDesktop.font_bold(), RBMDesktop.SIZE, RBMDesktop.INK)
	var party: Array = draft.party_character_ids
	var step := 64.0 if party.size() <= 4 else floorf(256.0 / party.size())
	# いつもは同じ間（試作 02）。長い名前（ハンマー使い）が入らない時だけ、名前の幅に合わせて並べる
	var names: Array = []
	var widths: Array = []
	var total := 0.0
	var fits := true
	for id in party:
		var short_name := str(PARTY_SHORT_NAMES.get(str(id), ""))
		names.append(tr(short_name) if not short_name.is_empty() else tr(str(draft.master_character_def(str(id)).get("display_name", id))))
		widths.append(ceilf(RBMDesktop.font_small().get_string_size(names[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x / K) + 1.0)
		total += widths[-1]
		fits = fits and widths[-1] <= step - 29.0
	var gap := minf(12.0, (PARTY_WIDTH - party.size() * 27.0 - total) / maxf(1.0, party.size() - 1.0))
	var packed := not fits and gap >= 4.0
	var faces: Array = []
	var next_x := 352.0
	for i in range(party.size()):
		var id := str(party[i])
		var x := next_x if packed else 352.0 + i * step
		var name_w: float = widths[i] if packed else step - 29.0
		next_x += 27.0 + widths[i] + floorf(gap)
		faces.append([id, x])
		var face := RBMBattleUiKit.build_portrait(id, 24 * K, "DetailPartyChip_%s" % id)
		face.position = Vector2(x * K, 254 * K)
		face.size = Vector2(24 * K, 28 * K)
		_into.add_child(face)
		var name_label := _label("DetailPartyName_%s" % id, names[i], Rect2(x + 27, 262, name_w, 14), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.INK)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_paper.faces = faces

## 2ページ目: HP・ATK・SPD と、ボスの技の一覧（多い時は欄の中を縦に送る）。非公開の項目は「ひみつ」。
func _build_page_more(draft: RBMCreatorDraft) -> void:
	_paper.rules = [124, 290]
	var stats := [["HP", "hp", draft.hp], ["ATK", "atk", draft.atk], ["SPD", "spd", draft.spd]]
	for i in range(stats.size()):
		var key := str(stats[i][1])
		var shown := draft.is_challenge_info_visible(key)
		var x := 292 + i * 107
		_label("DetailStatCaption_%s" % key, str(stats[i][0]), Rect2(x + 6, 131, 40, 20), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
		var value := _label("DetailStatValue_%s" % key, HudStyle.commas(int(stats[i][2])) if shown else tr("ひみつ"), Rect2(x + 34, 131, 62, 20),
			RBMDesktop.font_bold(), RBMDesktop.SIZE, RBMDesktop.INK if shown else MUTED)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label("DetailSkillsCaption", tr("ボスの技"), Rect2(292, 156, 160, 16), RBMDesktop.font_bold(), RBMDesktop.SIZE, RBMDesktop.INK)
	var scroll := ScrollContainer.new()
	scroll.name = "DetailSkillsScroll"
	scroll.position = (SKILLS_RECT.position + Vector2(8, 5)) * K
	scroll.size = (SKILLS_RECT.size - Vector2(10, 10)) * K
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_message_bar(scroll.get_v_scroll_bar())
	_into.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "DetailSkillsList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	if not draft.is_challenge_info_visible("boss_skills"):
		_skill_line(list, tr("ひみつ"), false)
	elif draft.listed_skills().is_empty():
		_skill_line(list, tr("（なし）"), false)
	else:
		for entry in draft.listed_skills():
			_skill_line(list, str(entry["name"]), true)
			_skill_line(list, _boss_skill_detail_text(entry["skill"], draft), false)

func _skill_line(list: VBoxContainer, text: String, title: bool) -> void:
	var line := Label.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("font", RBMDesktop.font_regular() if title else RBMDesktop.font_small())
	line.add_theme_font_size_override("font_size", RBMDesktop.SIZE if title else RBMDesktop.SIZE_SMALL)
	line.add_theme_color_override("font_color", RBMDesktop.INK if title else MUTED)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text = text
	list.add_child(line)

## ボスの技1つの説明（戦闘の前の確認画面 RBMChallengeConfirmView._skill_detail_text と同じ粒度・同じ文言）。
func _boss_skill_detail_text(skill: Dictionary, draft: RBMCreatorDraft) -> String:
	match str(skill.get("type", "")):
		"attack":
			var target_label := tr("単体") if str(skill.get("target", "single")) == "single" else tr("全体")
			var attribute_id := str(skill.get("attribute", "NEUTRAL"))
			return tr("攻撃 / %s / %s / ATK ×%.2f") % [target_label, tr(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute_id, attribute_id))), float(skill.get("atk_multiplier", 0.0))]
		"self_heal":
			if str(skill.get("heal_mode", "fixed")) == "percent":
				return tr("回復 / 最大HPの%.1f%%（HP %d回復相当）") % [float(skill.get("heal_percent", 0.0)), draft.resolved_heal_amount(skill)]
			return tr("回復 / HP %d回復") % int(skill.get("heal_fixed_amount", 0))
		"atk_self_buff":
			return RBMPlural.fix(tr("自己強化 / ATK ×%.2f / %dターン") % [float(skill.get("buff_multiplier", 1.0)), int(skill.get("duration_turns", 1))])
	return str(skill.get("type", ""))

## 勝ちかたの短い言い方（試作の「ボスを撃破」）。
static func _win_text(draft: RBMCreatorDraft) -> String:
	if draft.is_survival_victory():
		return RBMPlural.fix(TranslationServer.translate("%dターン生き残る") % draft.survive_turns())
	return TranslationServer.translate("ボスを撃破")

## 弱点・耐性の行（非公開なら「ひみつ」、無ければ「なし」）。1つなら属性の印を付ける。
func _element_fact(caption: String, draft: RBMCreatorDraft, key: String, attributes: Array, node_name: String) -> Array:
	if not draft.is_challenge_info_visible(key):
		return [caption, tr("ひみつ"), "", node_name]
	if attributes.is_empty():
		return [caption, tr("なし"), "", node_name]
	var labels: Array = []
	for attribute in attributes:
		labels.append(tr(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(str(attribute), str(attribute)))))
	var icon := str(ELEMENT_KEYS.get(str(attributes[0]), "")) if attributes.size() == 1 else ""
	return [caption, tr("・").join(labels), icon, node_name]

## 行動の行: SIMPLE は「通常の行動の数＋指定行動の数」、HARDCORE は技の数。技が非公開なら「ひみつ」。
func _actions_text(draft: RBMCreatorDraft) -> String:
	if not draft.is_challenge_info_visible("boss_skills"):
		return tr("ひみつ")
	if draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED:
		return RBMCreatorUiKit.BossProfilePanel.count_text(draft.listed_skills().size())
	var normal := draft.normal_action_percentages.size() if draft.normal_actions_enabled else 0
	if draft.scripted_actions.is_empty():
		return RBMCreatorUiKit.BossProfilePanel.count_text(normal)
	return RBMCreatorUiKit.BossProfilePanel.count_text(normal, draft.scripted_actions.size())

## 今出ている部品（紙・字・カセット・ボタン）。手に取る動きが、見た目の場所だけを動かすのに使う。
func parts() -> Array:
	return _content.get_children() if _content != null else []

# --- 札（はこのうら・技・記録）・いいね・通報（2027-01-02） --------------------------
## 一覧の行に likes がある時だけ出す（いいねに対応する前のサーバーの行には無い）。行に足しておく物: liked（いいねを付けている）・
## can_like（押せるか）・like_tip（押せない訳）・reported（通報した）。数・送信は一覧の画面（RBMOnlineBossListView）が受け持つ。
signal like_toggled(on: bool)
## 通報の紙で「知らせる」を押した。届いたら card.accept()、届かなければ card.refuse(理由)
signal reported(reason: String, card: Control)
## 「記録」の札を開いた。読めたら show_records()
signal records_requested()
const Sound := preload("res://src/bossmaker/rbm_audio.gd")
const Heart := preload("res://src/bossmaker/social/rbm_heart.gd")
const LikeSticker := preload("res://src/bossmaker/social/rbm_like_sticker.gd")
const RecordBoard := preload("res://src/bossmaker/social/rbm_record_board.gd")
const ReportCard := preload("res://src/bossmaker/social/rbm_report_card.gd")
var _tabs: Array[Button] = []
var _records: Dictionary = {}
## ボタンに出している、いいねの数（シールが飛んでいる間は、貼りつくまで増えない）
var _shown_likes := 0
var _like: Button
var _sticker: LikeSticker
## 帯の中の、つまみの右の端と、公開ID の右の端（試作のドット）
var _tabs_end := 0.0
var _id_right := 568.0
var _board: RecordBoard

func _build_tabs(mode: String) -> void:
	_tabs.clear()
	_records = {}
	_id_right = 568.0
	var x := 284.0
	for i in (3 if _has_social() else 2):
		var b := Button.new()
		b.name = ["DetailTabBack", "DetailTabMoves", "DetailTabRecords"][i]
		var words: String = [tr("はこのうら"), tr("技", "tab"), tr("記録")][i]
		b.set_meta("words", words)
		RBMMenuUi.accessible_name(b, words)
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", RBMDesktop.focus_box_inside(Color.WHITE))
		var pad := 10.0 if RBMDesktop.wide_script() else 7.0
		var w := RBMDesktop.text_width(words, true) + pad * 2.0
		b.position = Vector2(x, 32) * K
		b.size = Vector2(w, 22) * K
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var page := i + 1
		b.draw.connect(func():
			var on := _page == page
			if on:
				RBMDesktop.round_rect(b, 0, 1, w, 23, PAPER_FILL, 2)
				RBMDesktop.rect(b, 0, 12, w, 10, PAPER_FILL)
			elif b.is_hovered():
				RBMDesktop.round_rect(b, 1, 2, w - 2, 17, Color(1, 1, 1, 0.18), 2)
			RBMDesktop.draw_text(b, pad, 5, words, 12, (RBMDesktop.MODE_COLORS[mode] as Array)[0] if on else Color.WHITE, true))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		b.pressed.connect(func():
			if _page != page:
				Sound.for_owner(self).play_sound("desk_turn_page", -4.0)
			show_page(page))
		_content.add_child(b)
		_tabs.append(b)
		x += w + 1
	_tabs_end = x
	if not _has_social():
		return
	var flag := Button.new()
	flag.name = "DetailReportButton"
	RBMMenuUi.accessible_name(flag, tr("通報"))
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		flag.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	flag.add_theme_stylebox_override("focus", RBMDesktop.focus_box_inside(Color.WHITE))
	var flag_w := maxf(40.0, 15.0 + RBMDesktop.small_width(tr("通報")) + 4.0)
	flag.position = Vector2(614.0 - flag_w, 33) * K
	flag.size = Vector2(flag_w, 18) * K
	_id_right = 608.0 - flag_w
	flag.draw.connect(func():
		var done := bool(_summary.get("reported", false))
		var c := Color(1, 1, 1, 0.55) if done else (Color("ffe38a") if flag.is_hovered() else Color("e5eef5"))
		RBMDesktop.rect(flag, 4, 3, 1, 12, c)
		RBMDesktop.rect(flag, 5, 3, 7, 6, c)
		RBMDesktop.rect(flag, 10, 5, 2, 2, (RBMDesktop.MODE_COLORS[mode] as Array)[0])
		RBMDesktop.draw_text(flag, 15, 4, tr("通報"), 10, c))
	flag.mouse_entered.connect(flag.queue_redraw)
	flag.mouse_exited.connect(flag.queue_redraw)
	flag.pressed.connect(func():
		if bool(_summary.get("reported", false)):
			return
		var card := ReportCard.open(self, str(_summary.get("boss_name", "")), get_parent() as Control)
		card.sent.connect(func(r: String): reported.emit(r, card))
		card.closed.connect(flag.queue_redraw))
	_content.add_child(flag)

func _has_social() -> bool:
	return _summary.has("likes")

func _show_tabs() -> void:
	for b in _tabs:
		b.queue_redraw()

func _build_social(summary: Dictionary) -> void:
	_sticker = null
	_like = null
	if not _has_social():
		return
	_shown_likes = int(summary.get("likes", 0))
	_sticker = LikeSticker.new()
	_sticker.cart = _cart
	_content.add_child(_sticker)
	_sticker.show_state(bool(summary.get("liked", false)))
	_sticker.landed.connect(func():
		Sound.for_owner(self).play_sound("desk_stick", 0.0)
		_show_likes())
	_like = _button("DetailLikeButton", "", "", Rect2(154, 326, 110, 20), _toggle_like, false)
	_like.draw.connect(func():
		var liked := bool(_summary.get("liked", false))
		var words := tr("いいね")
		var n := HudStyle.commas(_shown_likes)
		var w := 16.0 + RBMDesktop.text_width(words) + 8.0 + RBMDesktop.text_width(n)
		var x := roundf((110.0 - w) / 2.0)
		var c := RBMDesktop.INK if not _like.disabled else Color(RBMDesktop.INK, 0.4)
		Heart.draw(_like, Vector2(x + 6, 10), 11, "plain" if liked else "line", Vector2.ONE, 0.0, Color(0.6, 0.55, 0.5, 0.6) if _like.disabled else Color.WHITE)
		RBMDesktop.draw_text(_like, x + 16, 4, words, 12, c)
		RBMDesktop.draw_text(_like, x + 24 + RBMDesktop.text_width(words), 4, n, 12, RBMDesktop.RED if liked else c, true))
	RBMMenuUi.accessible_name(_like, tr("いいね"))
	_like.disabled = not bool(summary.get("can_like", false))
	_like.tooltip_text = str(summary.get("like_tip", "")) if _like.disabled else ""

func _toggle_like() -> void:
	if _sticker.is_processing():
		return
	var on := not bool(_summary.get("liked", false))
	_summary["liked"] = on
	_summary["likes"] = maxi(0, int(_summary.get("likes", 0)) + (1 if on else -1))
	if on:
		Sound.for_owner(self).play_sound("desk_peel", -2.0)
		_sticker.play(Vector2(180, 336))
	else:
		Sound.for_owner(self).play_sound("desk_peel", -4.0)
		_sticker.remove()
		_shown_likes = int(_summary["likes"])
	_like.queue_redraw()
	like_toggled.emit(on)

func _show_likes() -> void:
	_shown_likes = int(_summary.get("likes", 0))
	_like.queue_redraw()

## サーバーから正しい数が届いた時・断られて取り消した時（_summary は一覧の行そのものなので、もう書き変わっている）。
func refresh_likes() -> void:
	if not is_instance_valid(_like):
		return
	var liked := bool(_summary.get("liked", false))
	if _sticker.liked != liked:
		_sticker.show_state(liked)
	if not _sticker.flying():
		_show_likes()

## 倒した人の記録が届いた（RBMSocialClient.boss_records() の形）。
func show_records(records: Dictionary) -> void:
	_records = records
	if _page == 3 and is_instance_valid(_board):
		_setup_board()

func _build_page_records() -> void:
	_paper.rules = [124]
	_board = RecordBoard.new()
	_board.name = "DetailRecordBoard"
	_board.position = Vector2(292, 130) * K
	_into.add_child(_board)
	_board.colors["accent"] = (RBMDesktop.MODE_COLORS[_mode_of(_summary)] as Array)[0]
	_setup_board()
	if _records.is_empty():
		records_requested.emit()

func _setup_board() -> void:
	_board.setup(_records if not _records.is_empty() else {"state": "loading"}, 316, 4, true)

## 左に出ているカセット。無ければ null。
func cassette() -> RBMCassette:
	return _cart if is_instance_valid(_cart) else null

## 左: 手に取ったカセット・前の/次の・棚にもどす（おまかせの時は「もう一度引く」）。
func _build_left(summary: Dictionary, draft: RBMCreatorDraft = null) -> void:
	var mode := _mode_of(summary)
	var appearance := str(summary.get("appearance_id", draft.appearance_id if draft != null else ""))
	_cart = RBMCassette.new().setup(RBMVisualAssets.boss_asset(appearance), str(summary.get("boss_name", "")), mode, 100)
	_cart.name = "DetailCassette"
	_cart.position = Vector2(34, 54) * K
	_content.add_child(_cart)
	_button("DetailPrevButton", tr("前の"), "L", Rect2(34, 284, 60, 18), func(): prev_pressed.emit(), true)
	_button("DetailNextButton", tr("次の"), "R", Rect2(204, 284, 60, 18), func(): next_pressed.emit(), false)
	var nav := _label("DetailNavLabel", _nav_text, Rect2(104, 284, 90, 18), RBMDesktop.font_regular(), RBMDesktop.SIZE, PALE)
	nav.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("DetailRerollButton", tr("もう一度引く"), "", Rect2(34, 284, 230, 18), func(): reroll_pressed.emit(), false)
	_button("DetailBackButton", tr("棚にもどす"), "L", Rect2(34, 326, 110, 20), func(): back_pressed.emit(), true)
	_apply_navigation()

func _button(node_name: String, text: String, icon: String, rect: Rect2, on_pressed: Callable, icon_left: bool) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	if icon != "":
		b.icon = RBMDesktop.icon_texture(icon, RBMDesktop.INK)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if icon_left else HORIZONTAL_ALIGNMENT_RIGHT
	RBMDesktop.style_button(b, "sub")
	if icon != "":
		RBMDesktop.icon_beside_text(b)
	b.pressed.connect(on_pressed)
	_content.add_child(b)
	b.position = rect.position * K
	b.size = Vector2(maxf(rect.size.x * K, RBMDesktop.text_size(b).x), rect.size.y * K)
	return b

## 紙の上の段: 帯（はこのうら・公開ID）、ボス名・モードの札・難関、作者・公開日、挑戦した人・クリア率。
func _build_header(summary: Dictionary) -> void:
	var mode := _mode_of(summary)
	_paper.mode = mode
	_build_tabs(mode)
	var public_id := RBMPublicBossId.from_boss_id(str(summary.get("id", "")))
	if not public_id.is_empty():
		var words := tr("公開ID %s") % public_id
		if _id_right - RBMDesktop.small_width(words) < _tabs_end + 4.0:
			words = "ID " + public_id  # 「Public ID」が「Records」のつまみに重なる時
		var id_label := _label("DetailPublicId", words, Rect2(_id_right - 118, 33, 118, 18), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, Color("e5eef5"))
		id_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# モードの札（右上）と、難関
	var tag := _label("DetailModeTag", mode, Rect2(544, 62, 66, 15), RBMDesktop.dot_font(), RBMDesktop.DOT_SIZE, Color.WHITE)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hard := _is_hard(summary)
	_paper.hard = hard
	var hard_w := RBMOnlineBossCard.hard_tag_width()
	if hard:
		var hard_label := _label("DetailHardTag", tr("難関"), Rect2(540 - hard_w, 62, hard_w, 15), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.INK)
		hard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var name_right := 536.0 - hard_w if hard else 540.0
	var title := _label("DetailBossName", str(summary.get("boss_name", "")), Rect2(292, 56, name_right - 292, 30), RBMDesktop.font_bold(), RBMDesktop.SIZE_BIG, RBMDesktop.INK)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 長い名前は少し小さく、それでも入らなければ2行（カセットのラベルと同じ分け方）
	var fits := false
	for px in [RBMDesktop.SIZE_BIG, RBMDesktop.SIZE_MID, RBMDesktop.SIZE]:
		title.add_theme_font_size_override("font_size", px)
		if RBMDesktop.font_bold().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= title.size.x:
			fits = true
			break
	if not fits:
		var two := RBMCassette.two_lines(title.text, title.size.x / K, 12)
		if two != "":
			title.add_theme_constant_override("line_spacing", 0)
			title.text = two
	# 作者（作者が選んだアカウントの画像）・公開日
	var author := str(summary.get("author_name", ""))
	_content.add_child(RBMAvatar.build_framed(str(summary.get("author_avatar", "")), Rect2(Vector2(292, 90) * K, Vector2(26, 26) * K), RBMDesktop.INK, "DetailAuthorAvatar"))
	var author_label := _label("DetailAuthor", tr("作 %s") % (author if not author.is_empty() else tr("無名")), Rect2(324, 90, 112, 14), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.INK)
	author_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var date := S.local_published_date_text(str(summary.get("published_at", "")))
	_label("DetailPublishedValue", tr("公開日 %s") % date if not date.is_empty() else "", Rect2(324, 104, 112, 12), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
	# 挑戦した人・クリア率（数値が無い応答・挑戦者0人は「—」）
	var has_counts := summary.has("unique_challengers")
	var challengers := int(summary.get("unique_challengers", 0))
	var rate := -1.0
	if has_counts and summary.has("unique_clearers") and challengers > 0:
		rate = float(summary["unique_clearers"]) / float(challengers)
	var cells := [[tr("挑戦した人"), HudStyle.commas(challengers) if has_counts else "--", RBMDesktop.INK, "DetailChallengers"],
		[tr("クリア率"), "%.1f%%" % (rate * 100.0) if rate >= 0.0 else "--", RBMDesktop.RED if rate >= 0.0 and rate < RBMOnlineBossCard.LOW_RATE else RBMDesktop.INK, "DetailClearRate"]]
	for i in range(cells.size()):
		var x := 440 + i * 88
		var c: Array = cells[i]
		_label(str(c[3]) + "Caption", c[0], Rect2(x + 5, 92, 74, 12), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
		var v := _label(str(c[3]) + "Value", c[1], Rect2(x + 5, 103, 72, 12), RBMDesktop.dot_font(), RBMDesktop.DOT_SIZE, c[2])
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_paper.rules = [124]

static func _is_hard(summary: Dictionary) -> bool:
	var challengers := int(summary.get("unique_challengers", 0))
	if not summary.has("unique_clearers") or challengers < RBMOnlineBossCard.HARD_CHALLENGERS:
		return false
	return float(summary["unique_clearers"]) / float(challengers) <= RBMOnlineBossCard.HARD_RATE

static func _mode_of(summary: Dictionary) -> String:
	return "HARDCORE" if str(summary.get("creator_mode", "")) == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE"

## 作者メッセージ（全文を折り返す）。欄に入らない時は欄の中を縦に送り、見出しの右に「スクロールで続きが読めます」。
func _build_message(notes: String) -> void:
	var has_notes := not notes.strip_edges().is_empty()
	_message_scroll = ScrollContainer.new()
	_message_scroll.name = "DetailScroll"
	_message_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 欄の中に2行ちょうど（3行目が半分見えないように）。右に細いスクロールバー（試作 03: 幅5・金色のつまみ）
	var line_h := RBMDesktop.font_regular().get_height(RBMDesktop.SIZE) + MESSAGE_LINE_SPACING
	_message_scroll.position = Vector2((MESSAGE_RECT.position.x + 8) * K, roundf(MESSAGE_RECT.position.y * K + (MESSAGE_RECT.size.y * K - line_h * 2) / 2.0))
	_message_scroll.size = Vector2((MESSAGE_RECT.size.x - 10) * K, line_h * 2)
	_style_message_bar(_message_scroll.get_v_scroll_bar())
	_into.add_child(_message_scroll)
	var message := Label.new()
	message.name = "DetailMessage"
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.add_theme_font_override("font", RBMDesktop.font_regular())
	message.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	message.add_theme_color_override("font_color", RBMDesktop.INK if has_notes else MUTED)
	message.add_theme_constant_override("line_spacing", MESSAGE_LINE_SPACING)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = _message_scroll.size.x - 12 * K  # 右のスクロールバーとの間を空けて折り返す
	message.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_message_scroll.add_child(message)
	message.text = notes if has_notes else tr("（なし）")
	var long := message.get_combined_minimum_size().y > _message_scroll.size.y + 1.0
	if long:
		var hint := _label("DetailMessageHint", tr("スクロールで続きが読めます"), Rect2(440, 193, 168, 12), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

static func _style_message_bar(bar: ScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("efe3b0")
	track.content_margin_left = 5 * K
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = Color("c9a64a")
	var thumb_hover := StyleBoxFlat.new()
	thumb_hover.bg_color = Color("b38f36")
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", thumb)
	bar.add_theme_stylebox_override("grabber_highlight", thumb_hover)
	bar.add_theme_stylebox_override("grabber_pressed", thumb_hover)
	var none := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for key in ["increment", "increment_highlight", "increment_pressed", "decrement", "decrement_highlight", "decrement_pressed"]:
		bar.add_theme_icon_override(key, none)

## 作者メッセージの欄を縦に送れるか（長い時）。
func needs_scroll() -> bool:
	if _message_scroll == null:
		return false
	var message := _message_scroll.get_node_or_null("DetailMessage") as Label
	return message != null and message.get_combined_minimum_size().y > _message_scroll.size.y + 1.0

func _label(node_name: String, text: String, rect_dots: Rect2, font: Font, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.position = rect_dots.position * K
	l.size = rect_dots.size * K
	l.text = text
	_into.add_child(l)
	l.size = rect_dots.size * K
	return l

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")

## 箱の裏の紙（影・紙・帯・区切りの線・数の欄・作者メッセージの欄・属性の印・仲間の顔の後ろ）。
class _Paper:
	extends Control
	var mode := "SIMPLE"
	var hard := false
	var rules: Array = []
	var icons: Array = []
	var faces: Array = []
	var stats := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var p := PAPER_RECT
		RBMDesktop.round_rect(self, p.position.x + 5, p.position.y + 5, p.size.x, p.size.y, Color(0, 0, 0, 0.35), 2)
		RBMDesktop.round_rect(self, p.position.x, p.position.y, p.size.x, p.size.y, PAPER_FILL, 2)
		var colors: Array = RBMDesktop.MODE_COLORS[mode]
		RBMDesktop.rect(self, p.position.x + 2, p.position.y + 2, p.size.x - 4, 24, colors[0])
		RBMDesktop.round_rect(self, 544, 62, 66, 15, colors[0], 1)
		if hard:
			var hw := RBMOnlineBossCard.hard_tag_width()
			RBMDesktop.round_rect(self, 540 - hw, 62, hw, 15, RBMDesktop.YELLOW, 1)
		for i in range(2):
			RBMDesktop.rect(self, 440 + i * 88, 90, 82, 28, CELL_FILL)
		for y in rules:
			RBMDesktop.rect(self, 292, float(y), 316, 1, RULE)
		if stats:
			for i in range(3):
				RBMDesktop.rect(self, 292 + i * 107, 131, 102, 20, CELL_FILL)
			RBMDesktop.round_rect(self, SKILLS_RECT.position.x, SKILLS_RECT.position.y, SKILLS_RECT.size.x, SKILLS_RECT.size.y, CELL_FILL, 1)
		elif rules.size() > 1:
			RBMDesktop.round_rect(self, MESSAGE_RECT.position.x, MESSAGE_RECT.position.y, MESSAGE_RECT.size.x, MESSAGE_RECT.size.y, MESSAGE_FILL, 1)
		for icon in icons:
			RBMDesktop.element_icon(self, str(icon[0]), float(icon[1]), float(icon[2]))
		for face in faces:
			var x: float = face[1]
			RBMDesktop.rect(self, x, 254, 24, 28, ALLY_FILLS.get(str(face[0]), Color("e8dcc0")))
			RBMDesktop.outline_rect(self, x, 254, 24, 28, RBMDesktop.INK)
