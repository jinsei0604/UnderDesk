class_name RBMAccountPage
extends Control

## アカウントページ（2026-12-03 ユーザーが案C「カード」を採用。実績は作らない）。ホーム右上の「アカウント」で開く。表示専用で、
## 戦闘・乱数・保存データの中身には触れない（読むだけ）。見た目は挑戦の画面と同じ部品（RBMMenuUi・RBMChallengeListStyle）。
## - カード: Steam のアイコンと名前・記録を始めた日・討伐記録（SIMPLE／HARDCORE／難関ボス討伐）・挑戦と勝利の回数・作ったボスと公開中のボスの数。
## - 入口: 「倒したボス」（討伐記録の一覧）・「お気に入り」（発売後に追加するので今は準備中で押せない）・「作ったボス」（手元に保存したボスの一覧）。
## 値は open() のたびに読み直す（data_source が返す物）。言語を切り替えたら作り直す。
## 試作: prototypes/account_page_2026-12-03（案A・B・C の画像）。

signal closed

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const CARD := Rect2(190, 104, 900, 300)
const NAV_TOP := 428.0
const NAV_SIZE := Vector2(288, 112)
const NAV_GAP := 18.0
const ROW_HEIGHT := 58.0

## 値を返す Callable（RBMGameRoot が渡す）: {name, since_unix, counts{simple,hardcore,hard}, challenges, wins, defeated[], made[]}
## defeated: [{boss_id, name, appearance, author, mode, hard, at}]、made: RBMLocalStageRepository.list() の行
var data_source: Callable
var values: Dictionary = {}
var page := "main"
var _avatar_texture: Texture2D
var _avatar_rect: TextureRect
var _content: Control

func _ready() -> void:
	name = "AccountPage"
	set_meta("world_skip", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open() -> void:
	values = data_source.call() if data_source.is_valid() else {}
	_request_steam_avatar()
	show_page("main")
	visible = true

func close() -> void:
	visible = false
	closed.emit()

## 言語を切り替えた時（開いていれば今のページを作り直す）。
func refresh_locale() -> void:
	if visible:
		show_page(page)

func show_page(which: String) -> void:
	page = which
	for c in get_children():
		c.queue_free()
	_content = Control.new()
	_content.name = "Content"
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	M.add_backdrop(_content, "AccountBackdrop")
	match which:
		"defeated":
			_build_list(tr("倒したボス"), _defeated_rows(), tr("まだ倒したボスはいません。挑戦で勝つと、ここに並びます。"))
		"made":
			_build_list(tr("作ったボス"), _made_rows(), tr("まだボスを作っていません。"))
		_:
			_build_main()

# --- カード ------------------------------------------------------------------
func _build_main() -> void:
	var back := Button.new()
	back.name = "AccountBackButton"
	back.pressed.connect(close)
	M.header(_content, back, tr("戻る"), tr("アカウント"), tr("あなたの記録"), "AccountTitleLabel", "AccountSubtitleLabel")
	var card := _panel(_content, CARD, Color("0d151b", 0.96), Color(S.ACCENT_SOFT, 0.9), "ProfileCard")
	S.corner_marks(card, Rect2(Vector2.ZERO, CARD.size), S.ACCENT_SOFT)
	S.gradient_rect(card, Rect2(0, 0, CARD.size.x, 110), Color(S.ACCENT_SOFT, 0.18), Color(S.ACCENT_SOFT, 0.0))
	var frame := _panel(card, Rect2(32, 28, 112, 112), Color("101c24"), Color(S.ACCENT_SOFT, 0.9), "AvatarFrame")
	_avatar_rect = TextureRect.new()
	_avatar_rect.name = "Avatar"
	_avatar_rect.position = Vector2(4, 4)
	_avatar_rect.size = Vector2(104, 104)
	_avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_avatar_rect)
	_show_avatar()
	var player_name := str(values.get("name", ""))
	var name_label := S.label(card, player_name if not player_name.is_empty() else tr("プレイヤー"), Rect2(170, 42, 680, 40), 26, S.TEXT, "PlayerNameLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var since := int(values.get("since_unix", 0))
	S.label(card, tr("記録の開始 %s") % date_text(since) if since > 0 else "", Rect2(170, 86, 680, 22), 13, S.MUTED, "SinceLabel")
	var counts: Dictionary = values.get("counts", {})
	var demo := RBMEdition.is_demo()
	# 体験版は HARDCORE の討伐が起きないので、HARDCORE の数は出さず2つで横いっぱいにする（挑戦トップと同じ）
	var boxes := 2 if demo else 3
	var w := (CARD.size.x - 64.0 - 14.0 * (boxes - 1)) / boxes
	_stat(card, Rect2(32, 160, w, 60), "SIMPLE", str(int(counts.get("simple", 0))), S.SILVER, S.CARD_EDGE, true, false, "StatSimple")
	if not demo:
		_stat(card, Rect2(32 + w + 14, 160, w, 60), "HARDCORE", str(int(counts.get("hardcore", 0))), S.HARD, S.HARD_EDGE, true, false, "StatHardcore")
	_stat(card, Rect2(32 + (w + 14) * (boxes - 1), 160, w, 60), tr("難関ボス討伐"), str(int(counts.get("hard", 0))), S.GOLD, S.GOLD_EDGE, false, true, "StatHard")
	var made: Array = values.get("made", [])
	var published := made.filter(func(r): return bool(r.get("online_published", false))).size()
	var lines := [[tr("挑戦した回数"), int(values.get("challenges", 0)), "Challenges"], [tr("勝った回数"), int(values.get("wins", 0)), "Wins"],
		[tr("作ったボス"), made.size(), "Made"], [tr("公開中のボス"), published, "Published"]]
	var x := 32.0
	for l in lines:
		var cap := S.label(card, str(l[0]), Rect2(x, 238, 220, 22), 13, S.MUTED, "Line%sCaption" % l[2])
		var n := _num(card, str(l[1]), Rect2(x, 258, 160, 32), 24, S.TEXT, "Line%sValue" % l[2])
		x += maxf(cap.get_combined_minimum_size().x, n.get_combined_minimum_size().x) + 48.0
	var navs := [["defeated", tr("倒したボス"), tr("%d 体") % (values.get("defeated", []) as Array).size(), true, "DefeatedBossesButton"],
		["favorites", tr("お気に入り"), tr("準備中"), false, "FavoritesButton"],
		["made", tr("作ったボス"), tr("%d 体") % made.size(), true, "MadeBossesButton"]]
	var left := CARD.position.x + (CARD.size.x - (NAV_SIZE.x * 3 + NAV_GAP * 2)) * 0.5
	for i in range(navs.size()):
		_nav(Rect2(left + i * (NAV_SIZE.x + NAV_GAP), NAV_TOP, NAV_SIZE.x, NAV_SIZE.y), navs[i])

func _nav(r: Rect2, n: Array) -> void:
	var b := Button.new()
	b.name = str(n[4])
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	M.card_styles(b, false, Vector4(20, 20, 44, r.size.y - 60))
	M.card_title(b, str(n[1]), 20, S.TEXT if bool(n[3]) else S.DIM)
	_content.add_child(b)
	S.rect(b, Rect2(20, 0, 36, 2), S.ACCENT_SOFT if bool(n[3]) else S.DIM)
	_num(b, str(n[2]), Rect2(20, 62, r.size.x - 60, 34), 22, S.EMPHASIS if bool(n[3]) else S.DIM, "ValueLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if bool(n[3]):
		var arrow := M.arrow(b, Vector2(r.size.x - 34, 30), Color(S.SILVER, 0.6))
		M.on_highlight(b, func(on: bool) -> void: arrow.set_color(S.ACCENT if on else Color(S.SILVER, 0.6)))
		var which := str(n[0])
		b.pressed.connect(func(): show_page(which))
	else:
		b.disabled = true
		b.tooltip_text = tr("お気に入りは今後のアップデートで追加します")

# --- 一覧（倒したボス・作ったボス） ---------------------------------------------
func _build_list(title: String, rows: Array, empty_text: String) -> void:
	var back := Button.new()
	back.name = "AccountListBackButton"
	back.pressed.connect(func(): show_page("main"))
	M.header(_content, back, tr("アカウント"), title, tr("%d 体") % rows.size(), "AccountListTitleLabel", "AccountListCountLabel")
	var scroll := ScrollContainer.new()
	scroll.name = "AccountListScroll"
	scroll.position = Vector2(40, 96)
	scroll.size = Vector2(1200, 600)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	S.style_scrollbar(scroll.get_v_scroll_bar())
	var box := VBoxContainer.new()
	box.name = "AccountListRows"
	box.custom_minimum_size = Vector2(1184, 0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	if rows.is_empty():
		var e := S.label(_content, empty_text, Rect2(40, 140, 1200, 30), 16, S.MUTED, "AccountListEmpty")
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	for r in rows:
		box.add_child(_row(r))

## 1行: 左に立ち絵・名前・作者、右に札と日付。
func _row(r: Dictionary) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(1184, ROW_HEIGHT)
	row.add_theme_stylebox_override("panel", S.box(Color(S.CARD, 0.93), Color(S.CARD_EDGE, 0.8)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb := _panel(row, Rect2(8, 5, ROW_HEIGHT - 10, ROW_HEIGHT - 10), S.INSET, Color(S.CARD_EDGE, 0.8), "Thumb")
	var asset := RBMVisualAssets.boss_asset(str(r.get("appearance", "")))
	if not asset.is_empty():
		var tex := TextureRect.new()
		tex.texture = S.fitted_sprite(asset, thumb.size - Vector2(6, 6))
		tex.position = Vector2(3, 3)
		tex.size = thumb.size - Vector2(6, 6)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		thumb.add_child(tex)
	var nm := str(r.get("name", ""))
	var author := str(r.get("author", ""))
	var name_y := 6.0 if not author.is_empty() else roundf((ROW_HEIGHT - 24.0) * 0.5)
	var name_label := S.label(row, nm if not nm.is_empty() else tr("（名前の記録なし）"), Rect2(ROW_HEIGHT + 6, name_y, 640, 24), 16, S.TEXT if not nm.is_empty() else S.DIM, "NameLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not author.is_empty():
		var a := S.label(row, "by " + author, Rect2(ROW_HEIGHT + 6, 30, 640, 20), 12, S.MUTED, "AuthorLabel")
		a.clip_text = true
	var x := 1184.0 - 120.0
	var date := _num(row, date_text(int(r.get("at", 0))) if int(r.get("at", 0)) > 0 else "", Rect2(x, 0, 104, ROW_HEIGHT), 14, S.MUTED, "DateLabel")
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for t in (r.get("tags", []) as Array):
		var tag := M.tag(row, str(t[0]), Vector2.ZERO, t[1], t[2], Color(S.INSET, 0.9), bool(t[3]))
		tag.size = tag.get_combined_minimum_size()
		x -= tag.size.x + 12.0
		tag.position = Vector2(x, roundf((ROW_HEIGHT - tag.size.y) * 0.5))
	return row

func _defeated_rows() -> Array:
	var out: Array = []
	var list: Array = (values.get("defeated", []) as Array).duplicate()
	list.sort_custom(func(a, b): return int(a.get("at", 0)) > int(b.get("at", 0)))
	for d in list:
		var tags: Array = [_mode_tag(str(d.get("mode", "")))]
		if bool(d.get("hard", false)):
			tags.append([tr("難関"), S.GOLD, S.GOLD_EDGE, false])
		out.append({"name": d.get("name", ""), "appearance": d.get("appearance", ""), "author": d.get("author", ""), "at": d.get("at", 0), "tags": tags})
	return out

func _made_rows() -> Array:
	var out: Array = []
	var list: Array = (values.get("made", []) as Array).duplicate()
	list.sort_custom(func(a, b): return int(a.get("updated_unix_time", 0)) > int(b.get("updated_unix_time", 0)))
	for m in list:
		var tags: Array = [_mode_tag(str(m.get("creator_mode", "")))]
		if bool(m.get("online_published", false)):
			tags.append([tr("公開中"), S.ACCENT, S.ACCENT_SOFT, false])
		elif str(m.get("status", "")) == "clear_checked":
			tags.append([tr("クリアチェック済み"), S.SILVER, Color("3a4a53"), false])
		else:
			tags.append([tr("作成中"), S.DIM, Color(S.CARD_EDGE, 0.8), false])
		out.append({"name": m.get("boss_name", ""), "appearance": m.get("appearance_id", ""), "author": "", "at": m.get("updated_unix_time", 0), "tags": tags})
	return out

func _mode_tag(mode: String) -> Array:
	if mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED:
		return ["HARDCORE", S.HARD, S.HARD_EDGE, true]
	return ["SIMPLE", S.SILVER, Color("3a4a53"), true]

# --- 部品 ------------------------------------------------------------------
func _panel(p: Control, r: Rect2, fill: Color, edge: Color, node_name: String) -> Panel:
	var c := Panel.new()
	c.name = node_name
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", S.box(fill, edge))
	p.add_child(c)
	return c

func _num(p: Control, text: String, r: Rect2, size: int, col: Color, node_name: String) -> Label:
	var l := S.label(p, text, r, size, col, node_name)
	l.add_theme_font_override("font", S.number_font())
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _stat(p: Control, r: Rect2, caption: String, value: String, col: Color, edge: Color, latin: bool, gold: bool, node_name: String) -> void:
	var c := _panel(p, r, Color("15130d", 0.94) if gold else Color(S.CARD, 0.93), edge, node_name)
	M.accent_bar(c, col, r.size.y)
	var cap := S.label(c, caption, Rect2(18, 0, r.size.x * 0.62, r.size.y), 15 if latin else 14, col, "CaptionLabel")
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if latin:
		cap.add_theme_font_override("font", S.number_font())
	var v := _num(c, value, Rect2(r.size.x * 0.4, 0, r.size.x * 0.6 - 18, r.size.y), 34, S.GOLD if gold else S.TEXT, "ValueLabel")
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

## 日付（その PC の時刻で 2026/12/10）。
static func date_text(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%04d/%02d/%02d" % [int(d.year), int(d.month), int(d.day)]

# --- Steam のアイコン ---------------------------------------------------------
## Steam のアイコンを頼む（届くまで、届かない時は人の形の絵）。Steam にログインできていない（開発・テスト）時は何もしない
## （初期化していない Steam の関数を呼ぶとエラーになる）。
func _request_steam_avatar() -> void:
	if _avatar_texture != null or not bool(values.get("steam_ready", false)) or not Engine.has_singleton("Steam"):
		return
	var steam: Object = Engine.get_singleton("Steam")
	if not steam.has_signal("avatar_loaded") or not steam.has_method("getPlayerAvatar"):
		return
	if not steam.is_connected("avatar_loaded", _on_avatar_loaded):
		steam.connect("avatar_loaded", _on_avatar_loaded)
	steam.call("getPlayerAvatar", 2)

func _on_avatar_loaded(_avatar_id: int, size: int, data: PackedByteArray) -> void:
	if size <= 0 or data.size() < size * size * 4:
		return
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	_avatar_texture = ImageTexture.create_from_image(img)
	_show_avatar()

func _show_avatar() -> void:
	if not is_instance_valid(_avatar_rect):
		return
	if _avatar_texture != null:
		_avatar_rect.texture = _avatar_texture
		_avatar_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		return
	# 人の形（頭と肩）の控えめな絵
	var img := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color("5d7d88")
	img.fill_rect(Rect2i(9, 4, 8, 8), col)
	img.fill_rect(Rect2i(5, 14, 16, 9), col)
	_avatar_rect.texture = ImageTexture.create_from_image(img)
	_avatar_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
