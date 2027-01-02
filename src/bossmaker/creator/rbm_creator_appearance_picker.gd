class_name RBMCreatorAppearancePicker
extends Control

## ボスの外見を「動きを見て選ぶ」画面（STEP1 の「動きを見て選ぶ」から開く）。
## 2026-12-23: 見た目を「パソコンとカセットの世界」の試作 04 に作り直した: 左の紙にボスのシール（3列）、真ん中の木の枠の画面に
## ゲームのプレビュー動画（単体攻撃／全体攻撃・通常の姿／覚醒後の姿・止める）、右の紙に名前・特徴・覚醒後の姿・「このボスにする」。
## シールを押すと選ぶだけで、決定は「このボスにする」（2026-10-28 から同じ）。一覧は RBMCreatorAppearanceCatalog.all() から作る。
## 上の帯（ガイド・作成を終了）は RBMCreatorMain の物をそのまま出す。位置は試作の数字（1280×720、帯の 36 を引く）。

signal confirmed(appearance_id: String)
signal cancelled

const PreviewVideo := preload("res://src/bossmaker/creator/rbm_boss_preview_video.gd")
const Seal := RBMCreatorStep1Basic.AppearanceSeal
const K := RBMDesktop.K
## 上の帯の高さ（この画面は帯の下に置かれる）。
const BAR := 36.0
const LIST_RECT := Rect2(28, 108 - BAR, 336, 528)
const SCREEN_RECT := Rect2(380, 108 - BAR, 536, 524)
const VIDEO_RECT := Rect2(404, 132 - BAR, 488, 274)
const INFO_RECT := Rect2(936, 108 - BAR, 316, 528)
const PURPLE := Color("79569a")
const SEAL_COLUMNS := 3
const KINDS := [["single", "単体攻撃", "SingleAttackButton"], ["all", "全体攻撃", "AllAttackButton"]]
const FORMS := [["normal", "通常の姿", "NormalPreviewToggle"], ["awakened", "覚醒後の姿", "AwakenedPreviewToggle"]]
## 右の紙に出す言葉（ボスごと。翻訳する）。normal: 1つ目＝どんなボスか、2つ目から＝特徴。awakened: 1つ目＝覚醒した姿、2つ目＝覚醒後の特徴。
const FEATURES := {
	"appearance_slime": {"normal": ["ぷるぷると弾む赤いスライム", "体を伸ばして殴りかかる", "体をちぎって飛ばす"]},
	"appearance_wolf": {"normal": ["青い毛並みの素早い狼", "鋭い牙で飛びかかる", "目に見えない速さで走る"]},
	"appearance_knight": {"normal": ["黒い鎧に身を包んだ騎士", "大剣で重い一撃を放つ", "紫の斬撃を飛ばす"]},
	"appearance_dragon": {"normal": ["大きな翼を持つ緑の竜", "炎の息で焼き払う", "空から急降下する"], "awakened": ["黒い雷をまとう姿", "黒い炎の息と隕石を放つ"]},
	"appearance_ghost": {"normal": ["炎のような衣をまとう幽霊", "漂いながら襲いかかる", "小さな骸骨の霊を放つ"]},
	"appearance_golem": {"normal": ["岩でできた巨大なゴーレム", "拳で地面を叩きつける", "地面から岩を突き上げる"]},
	"appearance_musha": {"normal": ["墨をまとう朽ちた機械の武者", "刀の一閃で斬りかかる", "居合で全員を斬る"], "awakened": ["墨に染まり力を増した姿", "墨の刃が戦場をおおう"]},
	"appearance_astronaut": {"normal": ["宇宙から来た謎の飛行士", "重力をあやつって戦う", "空から爆撃を落とす"], "awakened": ["宇宙の力を解き放った姿", "惑星や黒い穴を呼び出す"]},
	"appearance_gentleman": {"normal": ["礼儀正しい異形の紳士", "優雅な動きから攻撃する", "跳ね返る弾で星を描く"], "awakened": ["本性を現した異形の姿", "紳士の面影はもうない"]},
	"appearance_plush": {"normal": ["つぎはぎだらけのぬいぐるみ", "かわいい姿で油断を誘う", "綿の玉を投げつける"], "awakened": ["恐ろしい姿のぬいぐるみ", "かわいさの奥にひそむ恐怖"]},
	"appearance_lion": {"normal": ["金環をいただく聖なる獅子", "金の爪で切り裂く", "咆哮で敵を討つ"], "awakened": ["日蝕を呼ぶ王獣", "黒い太陽で世界を沈める"]},
	"appearance_flower": {"normal": ["白磁の花をいただく貴婦人", "蔦で敵をとらえる", "花びらで敵を討つ"], "awakened": ["喪に染まった花の女王", "枯れる大輪で世界を弔う"]},
	"appearance_lava": {"normal": ["溶岩の炉を抱く番人", "溶岩の柱を噴き上げる", "溶岩の塊を投げつける"], "awakened": ["大地を噴き上げる巨神", "火砕流で世界を焼く"]},
	"appearance_clock": {"normal": ["懐中時計の顔を持つ給仕長", "時を止める", "時計の針を打ち込む"], "awakened": ["終わりの時を告げる給仕長", "過去と未来を断ち切る"]},
	"appearance_hero_boss": {"normal": ["青い光をまとう正義のヒーロー", "光の刃で敵を斬る", "光のビームを放つ"], "awakened": ["闇に呑まれた三つ目の姿", "黒い炎の刃で世界を断つ"]},
}

var _selected_id: String = ""
var _opened_with_id: String = ""
var _entry_buttons: Dictionary = {}  # id(String) -> Button（シール）
var _entries: Dictionary = {}  # id(String) -> カタログの1件
## 覚醒後のプレビュー（ボスごとに独立。開き直すと全部通常へ戻る）。
var _preview_awakened: Dictionary = {}  # id(String) -> bool
## 今見ている攻撃（"single"／"all"）。ボスを変えてもそのまま。
var _kind := "all"
var _grid: GridContainer
var _video: AspectRatioContainer
var _kind_buttons: Dictionary = {}  # "single"／"all" -> Button
var _form_row: HBoxContainer
var _form_buttons: Dictionary = {}  # "normal"／"awakened" -> Button
var _preview_caption: Label
var _pending: Label
var _progress: _Progress
var _time_label: Label
var _preview_pause: Button
var _previews_paused := false
var _name_label: Label
var _star: TextureRect
var _description: Label
var _features: Label
var _awakened_caption: Label
var _awakened_art: RBMCreatorStep4ActionPatterns.AwakenedArt
var _awakened_note: Label
var _confirm_button: Button

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)  # 自分で見た目を持つ（RBMDesktopCreator.walk の置き換えを受けない）
	set_meta("desktop_styles", true)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = RBMDesktop.build_paper_theme()
	clip_contents = true
	_build_ui()

func _draw() -> void:
	RBMDesktop.draw_text(self, 20, 24 - BAR / K, tr("動きを見て選ぶ"), 24, Color.WHITE, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0, RBMDesktop.ON_GROUND_SHADOW, 2)
	var w := RBMDesktop.font_bold().get_string_size(tr("動きを見て選ぶ"), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_BIG).x
	RBMDesktop.draw_text(self, 20 + ceilf(w / K) + 12, 36 - BAR / K, tr("外見と攻撃の雰囲気を見て決めます"), 12, Color("d5ecdf"))
	# 真ん中の画面: 木の枠と黒い画面
	var s := Rect2(SCREEN_RECT.position / K, SCREEN_RECT.size / K)
	RBMDesktop.round_rect(self, s.position.x + 5, s.position.y + 5, s.size.x, s.size.y, Color(0, 0, 0, 0.35), 3)
	RBMDesktop.round_rect(self, s.position.x, s.position.y, s.size.x, s.size.y, Color("5b3a24"), 3)
	RBMDesktop.round_rect(self, s.position.x + 2, s.position.y + 2, s.size.x - 4, s.size.y - 4, Color("8a5a36"), 2)
	RBMDesktop.rect(self, s.position.x + 6, s.position.y + 6, s.size.x - 12, s.size.y - 12, Color("24222a"))
	draw_rect(VIDEO_RECT.grow(4), Color("0b0b12"))

func _build_ui() -> void:
	_build_list()
	_build_screen()
	_build_info()
	var back := Button.new()
	back.name = "BackButton"
	back.text = tr("戻る")
	RBMDesktop.style_button(back)
	back.icon = RBMDesktop.icon_texture("L", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(back)
	back.position = Vector2(32, 656 - BAR)
	back.size = Vector2(148, 44)
	back.pressed.connect(_on_back_pressed)
	add_child(back)
	var first := ""
	for entry in RBMCreatorAppearanceCatalog.all():
		# 体験版は竜・スライム・幽霊・機械武者だけ（RBMEdition）。製品版は全員。
		if not RBMEdition.allows_appearance(str(entry["id"])):
			continue
		_build_card(_grid, entry)
		if first.is_empty():
			first = str(entry["id"])
	if not first.is_empty():
		select(first)

func _paper(node_name: String, rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.position = rect.position
	panel.size = rect.size
	panel.set_meta("desktop_styles", true)
	panel.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	add_child(panel)
	return panel

func _label(parent: Control, node_name: String, rect: Rect2, color: Color, bold: bool = false, small: bool = false, font_px: int = -1) -> Label:
	var l := Label.new()
	l.name = node_name
	RBMDesktop.style_label(l, color, bold, small, font_px)
	l.position = rect.position
	l.size = rect.size
	parent.add_child(l)
	return l

# ---------------------------------------------------------------------------
# 左: ボスのシール

func _build_list() -> void:
	var panel := _paper("BossListPanel", LIST_RECT)
	var scroll := ScrollContainer.new()
	scroll.name = "GridScroll"
	scroll.position = Vector2(8, 6)
	scroll.size = LIST_RECT.size - Vector2(16, 12)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [["left", 8], ["top", 8], ["right", 8], ["bottom", 5]]:
		margin.add_theme_constant_override("margin_" + str(side[0]), int(side[1]))
	scroll.add_child(margin)
	_grid = GridContainer.new()
	_grid.name = "AppearanceGrid"
	_grid.columns = SEAL_COLUMNS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 7)
	margin.add_child(_grid)

## 一覧のシール1枚（押すと選ぶ。決定は「このボスにする」）。`entry` は RBMCreatorAppearanceCatalog.all() の1件と同じ形
## （{"id","name","supports_awakening"}）。テストがその場の fixture を渡して確かめられるよう、独立したメソッドにしてある。
func _build_card(grid: GridContainer, entry: Dictionary) -> void:
	var id := str(entry["id"])
	_entries[id] = entry
	_preview_awakened[id] = false
	var seal := Seal.new()
	seal.name = "Appearance_%s" % id
	seal.compact = true
	seal.appearance_id = id
	seal.awakens = bool(entry.get("supports_awakening", false))
	seal.toggle_mode = true
	seal.tooltip_text = tr(str(entry["name"]))
	seal.pressed.connect(_on_card_pressed.bind(id))
	grid.add_child(seal)
	_entry_buttons[id] = seal

# ---------------------------------------------------------------------------
# 真ん中: ゲームのプレビュー動画

func _build_screen() -> void:
	_pending = _label(self, "PreviewPending", VIDEO_RECT, Color("b9b3c2"))
	_pending.text = tr("プレビュー準備中")
	_pending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pending.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_video = PreviewVideo.new()
	_video.name = "PreviewVideo"
	add_child(_video)
	_video.position = VIDEO_RECT.position
	_video.size = VIDEO_RECT.size
	var plate := ColorRect.new()
	plate.name = "PreviewCaptionPlate"
	plate.color = Color(20 / 255.0, 18 / 255.0, 16 / 255.0, 0.7)
	plate.position = VIDEO_RECT.position
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	_preview_caption = _label(plate, "PreviewCaption", Rect2(12, 0, 10, 32), Color("ffd76a"))
	_preview_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress = _Progress.new()
	_progress.name = "PreviewProgress"
	_progress.position = Vector2(408, 424 - BAR)
	_progress.size = Vector2(480, 14)
	add_child(_progress)
	var note := _label(self, "PreviewNote", Rect2(408, 442 - BAR, 330, 24), Color("b9b3c2"), false, true)
	note.text = tr("ゲームのプレビュー動画")
	_time_label = _label(self, "PreviewTime", Rect2(738, 442 - BAR, 150, 24), Color("b9b3c2"), false, true)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var kinds := _segments("PreviewKind", KINDS, _kind_buttons, RBMDesktop.RED, func(id): show_attack(id))
	kinds.position = Vector2(408, 484 - BAR)
	_form_row = _segments("PreviewForm", FORMS, _form_buttons, PURPLE, func(id): _set_form(_selected_id, id == "awakened"))
	_form_row.position = Vector2(408, 544 - BAR)
	_preview_pause = Button.new()
	_preview_pause.name = "PreviewPauseButton"
	RBMDesktop.style_button(_preview_pause, "dark", RBMDesktop.SIZE, 8)
	_preview_pause.position = Vector2(748, 482 - BAR)
	_preview_pause.size = Vector2(140, 40)
	_preview_pause.pressed.connect(_toggle_preview_pause)
	add_child(_preview_pause)

func _segments(node_name: String, items: Array, into: Dictionary, color: Color, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name + "Segments"
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	var group := ButtonGroup.new()
	for item in items:
		var id := str(item[0])
		var b := Button.new()
		b.name = str(item[2])
		b.text = tr(str(item[1]))
		b.toggle_mode = true
		b.button_group = group
		b.set_meta("desktop_styles", true)
		RBMDesktop.style_seg(b, color, RBMDesktop.SIZE, 8.0)
		b.custom_minimum_size = Vector2(160, 40)
		b.pressed.connect(func(): on_pick.call(id))
		row.add_child(b)
		into[id] = b
	return row

## 動画の進み具合（見るだけ。飛ばす操作はしない）。
class _Progress:
	extends Control
	var ratio := 0.0:
		set(v):
			if absf(v - ratio) * size.x >= 1.0 or (v == 0.0 and ratio != 0.0):
				ratio = v
				queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		draw_rect(Rect2(0, 4, size.x, 6), Color("4a4450"))
		var x := roundf(clampf(ratio, 0.0, 1.0) * size.x / 2.0) * 2.0
		draw_rect(Rect2(0, 4, x, 6), RBMDesktop.YELLOW)
		RBMDesktop.disc(self, clampf(x / 2.0, 4, size.x / 2.0 - 4), 3.5, 4, Color.WHITE)

func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var player: VideoStreamPlayer = _video.player
	var length := player.get_stream_length() if player != null and player.stream != null else 0.0
	var at := player.stream_position if length > 0.0 else 0.0
	_progress.ratio = at / length if length > 0.0 else 0.0
	var words := "%s / %s" % [_clock(at), _clock(length)] if length > 0.0 else ""
	if _time_label.text != words:
		_time_label.text = words

static func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]

# ---------------------------------------------------------------------------
# 右: 名前・特徴・覚醒後の姿・決定

func _build_info() -> void:
	var panel := _paper("AppearanceProfile", INFO_RECT)
	_name_label = _label(panel, "ProfileBossName", Rect2(20, 12, 236, 56), RBMDesktop.INK, true, false, RBMDesktop.SIZE_BIG)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_star = TextureRect.new()
	_star.name = "ProfileStateTag"
	_star.texture = Seal.star_texture()
	_star.position = Vector2(262, 27)
	_star.tooltip_text = tr("覚醒の姿がある")
	panel.add_child(_star)
	_description = _label(panel, "ProfileDescription", Rect2(20, 78, 280, 24), RBMDesktop.INK, false, true)
	var rule := ColorRect.new()
	rule.color = RBMDesktop.PAPER_LINE
	rule.position = Vector2(20, 112)
	rule.size = Vector2(276, 2)
	panel.add_child(rule)
	var head := _label(panel, "ProfileFeaturesCaption", Rect2(20, 122, 276, 32), RBMDesktop.RED, true)
	head.text = tr("特徴")
	_features = _label(panel, "ProfileFeatures", Rect2(20, 160, 284, 24), RBMDesktop.INK, false, true)
	_features.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_features.add_theme_constant_override("line_spacing", 8)
	var aw := _label(panel, "ProfileAwakenedHead", Rect2(20, 230, 276, 32), PURPLE, true)
	aw.text = tr("覚醒後")
	_awakened_art = RBMCreatorStep4ActionPatterns.AwakenedArt.new()
	_awakened_art.name = "ProfileAwakenedArt"
	_awakened_art.position = Vector2(20, 268)
	_awakened_art.size = Vector2(276, 140)
	panel.add_child(_awakened_art)
	_awakened_caption = _label(panel, "ProfileAwakenedCaption", Rect2(20, 412, 284, 24), RBMDesktop.GRAY, false, true)
	_awakened_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_awakened_caption.add_theme_constant_override("line_spacing", 0)
	_awakened_note = _label(panel, "ProfileNoAwakening", Rect2(20, 268, 276, 24), RBMDesktop.GRAY, false, true)
	_awakened_note.text = tr("覚醒の姿はありません")
	_awakened_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_button = Button.new()
	_confirm_button.name = "ConfirmAppearanceButton"
	_confirm_button.text = tr("このボスにする")
	RBMDesktop.style_button(_confirm_button, "main", RBMDesktop.SIZE, 8)
	_confirm_button.position = Vector2(14, 460)
	_confirm_button.size = Vector2(288, 54)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	panel.add_child(_confirm_button)

# ---------------------------------------------------------------------------
# 状態

## 画面を開き直すたびに、覚醒後のプレビューを全部通常へ戻し、今のボスを選んだ状態にする。
func open(current_appearance_id: String) -> void:
	_opened_with_id = current_appearance_id
	for id in _preview_awakened.keys():
		_preview_awakened[id] = false
	select(current_appearance_id if _entries.has(current_appearance_id) else _selected_id)

func select(appearance_id: String) -> void:
	_selected_id = appearance_id
	for id in _entry_buttons.keys():
		var seal := _entry_buttons[id] as Seal
		seal.set_pressed_no_signal(id == appearance_id)
		seal.selected = id == appearance_id
	_refresh_profile()

func selected_appearance_id() -> String:
	return _selected_id

## 一覧のシールを押した時: 選んでプレビューを出すだけ（決定は「このボスにする」）。
func _on_card_pressed(id: String) -> void:
	select(id)

func _on_confirm_pressed() -> void:
	if _entries.has(_selected_id):
		confirmed.emit(_selected_id)

## 単体攻撃／全体攻撃の動画を切り替える（見るだけ）。
func show_attack(kind: String) -> void:
	_kind = kind if kind in ["single", "all"] else "all"
	_refresh_profile()

func shown_attack() -> String:
	return _kind

## 通常の姿／覚醒後の姿の切り替え（表示だけ。選んでいるボス・決定には触れない）。
func _set_form(id: String, awakened: bool) -> void:
	if not _entries.has(id):
		return
	_preview_awakened[id] = awakened
	if id == _selected_id:
		_refresh_profile()

func _on_preview_toggle_pressed(id: String) -> void:
	_set_form(id, not is_showing_awakened(id))

func is_showing_awakened(id: String) -> bool:
	return bool(_preview_awakened.get(id, false))

func _refresh_profile() -> void:
	if not _entries.has(_selected_id):
		return
	var entry: Dictionary = _entries[_selected_id]
	var asset := RBMVisualAssets.boss_asset(_selected_id)
	var supports := bool(entry.get("supports_awakening", false))
	var has_awakened := supports and RBMVisualAssets.has_awakened_design(asset)
	var awakened := has_awakened and is_showing_awakened(_selected_id)
	_name_label.text = tr(str(entry["name"]))
	_fit_name()
	_star.visible = supports
	var lines: Dictionary = FEATURES.get(_selected_id, {})
	var normal: Array = lines.get("normal", [])
	var after: Array = lines.get("awakened", [])
	_description.text = tr(str(normal[0])) if normal.size() > 0 else ""
	_fit_small(_description, 280)
	var shown_lines: Array = after.slice(1) if awakened and after.size() > 1 else normal.slice(1)
	_features.text = "\n".join(shown_lines.map(func(line): return "・" + tr(str(line))))
	_awakened_art.visible = has_awakened
	_awakened_caption.visible = has_awakened
	_awakened_note.visible = not has_awakened
	if has_awakened:
		_awakened_art.boss = asset
		_awakened_caption.text = tr(str(after[0])) if after.size() > 0 else ""
	# 覚醒できるボスだけ出す。覚醒後の絵がまだ無い物（作りかけの外見）は押せないままにする。
	_form_row.visible = supports
	for id in _form_buttons:
		(_form_buttons[id] as Button).visible = supports
		(_form_buttons[id] as Button).disabled = not has_awakened
	for id in _kind_buttons:
		(_kind_buttons[id] as Button).set_pressed_no_signal(id == _kind)
		RBMDesktop.seg_font(_kind_buttons[id])
	for id in _form_buttons:
		(_form_buttons[id] as Button).set_pressed_no_signal((id == "awakened") == awakened)
		RBMDesktop.seg_font(_form_buttons[id])
	var available: bool = _video.configure(_selected_id, awakened, _kind)
	_pending.visible = not available
	_preview_pause.visible = available
	_preview_pause.text = tr("再生する") if _previews_paused else tr("止める")
	var words := {"single": "覚醒後の単体攻撃", "all": "覚醒後の全体攻撃"} if awakened else {"single": "単体攻撃", "all": "全体攻撃"}
	_preview_caption.text = tr(words[_kind])
	var plate := _preview_caption.get_parent() as Control
	plate.size = Vector2(RBMDesktop.font_regular().get_string_size(_preview_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x + 26, 32)

## 名前は大きい字。入らない長い名前（英語など）は1段小さい字、それでも入らなければ2行にする。
func _fit_name() -> void:
	var px := RBMDesktop.SIZE_BIG
	var font := RBMDesktop.font_bold()
	for size_px in [RBMDesktop.SIZE_BIG, RBMDesktop.SIZE_MID, RBMDesktop.SIZE]:
		px = size_px
		if font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= 236:
			break
	_name_label.add_theme_font_size_override("font_size", px)
	_name_label.position = Vector2(20, 12)
	_name_label.size = Vector2(236, 60)

## 小さい字の1行。入らない長さの文は2行にする（下の線の手前まで）。
func _fit_small(l: Label, width: float) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", RBMDesktop.tight(-2))
	var one := RBMDesktop.font_small().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x <= width
	l.position.y = 78 if one else 66
	l.size = Vector2(width, 24)

## 「戻る」は選択内容を変えない——開いた時のボスへ選び直してから閉じる。
## 開いた時のボスが一覧に無い時（外見をまだ決めていない新しいボスは空）は、直前に見ていたボスを選んだままにする
## （2026-12-09。以前は空を選び直していたので、開き直すと一覧はどれも光らず、プロフィールだけ前のボスのまま残り、
## 「このボスにする」を押しても何も起きなかった）。
func _on_back_pressed() -> void:
	if _entries.has(_opened_with_id):
		select(_opened_with_id)
	cancelled.emit()

func _toggle_preview_pause() -> void:
	_previews_paused = not _previews_paused
	_video.set_paused(_previews_paused)
	_preview_pause.text = tr("再生する") if _previews_paused else tr("止める")
