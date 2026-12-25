class_name RBMSavedBossCard
extends Button

## 保存したボス戦の一覧（ボス戦作成 → 保存したボス戦を編集）の札1枚（2026-12-21「パソコンとカセットの世界」の試作 18）。
## 木の棚に立てたカセットと、下の紙の札（名前・最終更新の日付・クリアチェックの状態）。選んでいる札は黄色の枠。
## 押すと pressed が出るだけ（詳細の表示・編集・削除は RBMCreatorEntry が行う）。
##
## entry: RBMCreatorEntry._saved_entries() の1件（RBMLocalStageRepository.list() の行に awakening を足したもの）。

## 状態の表示名（状態は文字で示し、色だけに頼らない、ACCESSIBILITY §3）。
const STATUS_LABELS := {
	"draft": "下書き",
	"playable": "未確認",
	"clear_checked": "",
}
const SIZE := Vector2(170, 216)
const LABEL_TOP := 152.0
## 札の下の棚板（札の外へ描く。並べる側はこの分だけ下を空ける）。
const BOARD_BELOW := 14.0
const OK_COLOR := Color("3c7a34")

var stage_id := ""
var _status := ""
var _selected := false
var _cart: RBMCassette

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta("desktop_styles", true)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", RBMDesktop.focus_box(Color("fffaf0")))  # 棚は暗い木なので、枠は明るい色
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func setup_saved(entry: Dictionary) -> void:
	stage_id = str(entry.get("stage_id", ""))
	name = "StageRow_%s" % stage_id
	var boss_name := str(entry.get("boss_name", ""))
	if boss_name.is_empty():
		boss_name = tr("（名前未設定）")
	RBMMenuUi.accessible_name(self, boss_name)
	_cart = RBMCassette.new().setup(RBMVisualAssets.boss_asset(str(entry.get("appearance_id", ""))), boss_name,
		"HARDCORE" if str(entry.get("creator_mode", "")) == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE", 36)
	_cart.awakened = false
	_cart.position = Vector2(3, 2)
	add_child(_cart)
	var name_label := _label("BossNameLabel", boss_name, Rect2(6, LABEL_TOP + 2, SIZE.x - 12, 30), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.INK)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	if RBMDesktop.font_regular().get_string_size(boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x > name_label.size.x:
		name_label.add_theme_font_override("font", RBMDesktop.font_small())
		name_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	# 日付は、右の状態の字（済みは ✓）に届かない長さで出す
	var status := str(entry.get("status", "draft"))
	_status = status
	var status_w := maxf(26.0, RBMDesktop.font_small().get_string_size(status_text(status), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x)
	var date_w := SIZE.x - 20.0 - status_w - 8.0
	var date := _label("UpdatedLabel", date_text_within(int(entry.get("updated_unix_time", 0)), date_w), Rect2(10, LABEL_TOP + 32, date_w, 26), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.GRAY)
	date.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var status_label := _label("StatusLabel", status_text(status), Rect2(SIZE.x - 108, LABEL_TOP + 32, 98, 26), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, status_color(status))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# オンラインに公開しているボス（PX-05）と覚醒するボスは、カセットの上の角に小さな札
	var published_tag: Label = null
	var awakening_tag: Label = null
	if bool(entry.get("online_published", false)):
		published_tag = _tag("PublishedTag", tr("公開中"), Color("3c7a34"), Vector2(SIZE.x - 6, 6), true)
	if bool(entry.get("awakening", false)):
		awakening_tag = _tag("AwakeningTag", tr("覚醒"), Color("43246a"), Vector2(6, 6), false)
	# 両方付くと横に並びきらない言葉（英語の Awakening と Published）は、短い言い方にする
	if published_tag != null and awakening_tag != null and awakening_tag.position.x + awakening_tag.size.x + 4.0 > published_tag.position.x:
		_set_tag_text(published_tag, tr("オンライン"), Vector2(SIZE.x - 6, 6), true)
		_set_tag_text(awakening_tag, tr("覚醒あり"), Vector2(6, 6), false)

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
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = rect.size
	l.text = text
	add_child(l)
	return l

## カセットの角の小さな札（at は right_aligned なら右上の角、そうでなければ左上の角）。
func _tag(node_name: String, text: String, fill: Color, at: Vector2, right_aligned: bool) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", RBMDesktop.font_small())
	l.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	l.add_theme_color_override("font_color", Color.WHITE)
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = RBMDesktop.INK
	box.set_border_width_all(2)
	box.content_margin_left = 5
	box.content_margin_right = 5
	l.add_theme_stylebox_override("normal", box)
	add_child(l)
	_set_tag_text(l, text, at, right_aligned)
	return l

func _set_tag_text(l: Label, text: String, at: Vector2, right_aligned: bool) -> void:
	l.text = text
	l.size = RBMDesktop.text_size(l)
	l.position = Vector2(at.x - l.size.x, at.y) if right_aligned else at

func set_selected(selected: bool) -> void:
	_selected = selected
	queue_redraw()

func is_selected() -> bool:
	return _selected

static func status_color(status: String) -> Color:
	match status:
		"clear_checked":
			return OK_COLOR
		"playable":
			return RBMDesktop.RED
	return RBMDesktop.GRAY

static func status_text(status: String) -> String:
	return TranslationServer.translate(str(STATUS_LABELS.get(status, status)))

## 最終更新の短い表示（端末の時刻帯）: 今年か、年をまたいだだけの近い日付（300日以内）は MM/DD、それより前は YYYY/MM/DD。
## 2026-12-25: 「今年だけ MM/DD」だと、年が明けた時に先月の物まで全部 YYYY/MM/DD になり、札の幅で日付が切れていた。
static func short_date_text(unix_time: int) -> String:
	if unix_time <= 0:
		return "—"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var date := Time.get_datetime_dict_from_unix_time(unix_time + bias)
	var now := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + bias)
	if int(date["year"]) == int(now["year"]) or absi(int(Time.get_unix_time_from_system()) - unix_time) <= 300 * 86400:
		return "%02d/%02d" % [date["month"], date["day"]]
	return "%04d/%02d/%02d" % [date["year"], date["month"], date["day"]]

## 札の幅に入る日付。入らない時は、日・月の順に省く（全部の日付と時刻は、選ぶと右の紙に出る）。
static func date_text_within(unix_time: int, width: float) -> String:
	var text := short_date_text(unix_time)
	while text.rfind("/") > 3 and RBMDesktop.font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x > width:
		text = text.left(text.rfind("/"))
	return text

## 最終更新の詳しい表示: YYYY/MM/DD HH:MM（端末の時刻帯）。
static func full_date_text(unix_time: int) -> String:
	if unix_time <= 0:
		return "—"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var date := Time.get_datetime_dict_from_unix_time(unix_time + bias)
	return "%04d/%02d/%02d %02d:%02d" % [date["year"], date["month"], date["day"], date["hour"], date["minute"]]

func _draw() -> void:
	var K := RBMDesktop.K
	var w := SIZE.x / K
	var top := LABEL_TOP / K
	var h := SIZE.y / K
	# 札の下の棚板（札より少し広く、段の間の隙間で途切れる）
	RBMDesktop.rect(self, -2, h + 2, w + 4, 5, Color("4b301e"))
	RBMDesktop.rect(self, -2, h + 2, w + 4, 1, Color("5e3d27"))
	# 下の紙の札
	if _selected:
		RBMDesktop.rect(self, -2, -1, w + 4, h + 3, RBMDesktop.YELLOW)
	RBMDesktop.rect(self, 1, top, w - 2, h - top - 1, Color("fffaf0") if is_hovered() else Color("f1e8d2"))
	RBMDesktop.rect(self, 1, h - 2, w - 2, 1, RBMDesktop.PAPER_LINE)
	# クリアチェック済みは緑の印（形で分かる。まだの時は「未確認」の字）
	if _status == "clear_checked":
		RBMDesktop.draw_icon(self, "ok", w - 15, h - 13, OK_COLOR)
