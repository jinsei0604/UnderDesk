extends Control
## 倒した人の名簿（2027-01-01）。はこのうらの「記録」と、HAMALからの挑戦状の「名簿」で使う同じ部品。表示だけ。
## data（サーバーの応答の形、RBMSocialClient）: {"state": "ok"・"loading"・"failed", "total": 人数, "first": [倒した順], "fast": [ターンが少ない順],
## "mine": 自分の行か null}。行 = {"rank", "name"（空 = 無名）, "avatar", "turns"（わからない時は null）, "at"(ISO), "me"}。
## mine は rank（倒した順）と rank_turns（ターンが少ない順）を持つ。名前をのせない人の mine は {"hidden": true}（自分だけに見える）。
signal sort_changed(by_turns: bool)

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const K := RBMDesktop.K
const ROW := 19
## 最短ターンの数字の赤（欄の上で 4.5:1 に届く濃さ）
const FAST_RED := Color("a52f24")
const MEDALS := [Color("f0c23c"), Color("c9ced6"), Color("d08a4a")]

var by_turns := false
var colors := {"ink": RBMDesktop.INK, "muted": Color("655a4c"), "rule": Color("e0d4b8"), "mine": Color("fff0b8"), "mine_edge": Color("d9a92c"), "accent": RBMDesktop.BLUE, "cell": Color("ece1c8")}
var data: Dictionary = {}
## 自分の行が無い時に、下に出す文（空なら「倒すと ここに…」）
var no_mine_text := ""
## 一覧の高さ（行の数）と、上の2つの欄（最初に倒した人・最短ターン）を出すか
var visible_rows := 4
var with_cards := true
var _scroll: ScrollContainer
var _list: Control
## 「○ターン」の欄の幅（一番長い物に合わせる）
var _turn_w := 0.0

func setup(p_data: Dictionary, width: float, p_rows_shown: int, cards: bool) -> void:
	data = p_data
	visible_rows = p_rows_shown
	with_cards = cards
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(width, cards_height() + 22 + ROW * visible_rows + 4 + 22) * K
	_rebuild()

func cards_height() -> float:
	return 46.0 if with_cards else 0.0

func sorted() -> Array:
	return _list_of("fast" if by_turns else "first")

func _list_of(key: String) -> Array:
	return data.get(key, []) if data.get(key, null) is Array else []

func mine() -> Dictionary:
	return data.get("mine", {}) if data.get("mine", null) is Dictionary else {}

func set_sort(turns: bool) -> void:
	by_turns = turns
	sort_changed.emit(turns)
	_rebuild()

func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	queue_redraw()
	var w := size.x / K
	var first := _list_of("first")
	var fast := _list_of("fast")
	var own := mine()
	var total := int(data.get("total", 0))
	match str(data.get("state", "ok")):
		"loading":
			_note(tr("読み込み中..."), "")
			return
		"failed":
			_note(tr("記録を読めませんでした"), tr("インターネットにつながっている時に見られます"))
			return
	if total <= 0:
		_note(tr("まだだれも倒していません"), tr("最初に倒した人の名前がここに残ります"))
		return
	_turn_w = 0.0
	for r: Dictionary in first + fast + ([own] if not own.is_empty() else []):
		_turn_w = maxf(_turn_w, RBMDesktop.text_width(_turns_text(r), by_turns) + 1.0)
	if with_cards:
		var half := (w - 6) / 2.0
		for i in 2:
			var x := i * (half + 6)
			_text([tr("最初に倒した人"), tr("最短ターン")][i], Rect2(x + 6, 1, half - 10, 12), colors["muted"], true)
			var best := [first, fast][i] as Array
			if best.is_empty():
				_text("--", Rect2(x + 33, 12, half - 38, 15), colors["muted"])
				continue
			var r: Dictionary = best[0]
			add_child(RBMAvatar.build_framed(str(r["avatar"]), Rect2(Vector2(x + 6, 14) * K, Vector2(22, 22) * K), RBMDesktop.INK, "RecordFace%d" % i, K))
			_text(_name_of(r), Rect2(x + 33, 12, half - 38, 15), colors["ink"], false, HORIZONTAL_ALIGNMENT_LEFT, true)
			_text(S.local_published_date_text(str(r["at"])) if i == 0 else _turns_text(r), Rect2(x + 33, 26, half - 38, 12), colors["muted"] if i == 0 else FAST_RED, i == 0, HORIZONTAL_ALIGNMENT_LEFT, i == 1)
	var y := cards_height()
	var x := 0.0
	for i in 2:
		var b := Button.new()
		b.name = "SortFirst" if i == 0 else "SortTurns"
		b.toggle_mode = true
		b.text = [tr("倒した順"), tr("ターンが少ない順")][i]
		b.set_pressed_no_signal(by_turns == (i == 1))
		RBMDesktop.style_seg(b, colors["accent"], RBMDesktop.SIZE_SMALL, 10.0)
		b.position = Vector2(x, y) * K
		add_child(b)
		b.size = Vector2(ceilf(RBMDesktop.text_size(b).x / K) + 2, 17) * K
		x += b.size.x / K - 1
		b.pressed.connect(set_sort.bind(i == 1))
	_text(tr("倒した人 %s人") % str(total), Rect2(x + 4, y + 1, w - x - 4, 15), colors["muted"], true, HORIZONTAL_ALIGNMENT_RIGHT)
	_scroll = ScrollContainer.new()
	_scroll.name = "RecordScroll"
	_scroll.position = Vector2(0, y + 21) * K
	_scroll.size = Vector2(w, ROW * visible_rows) * K
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://src/bossmaker/challenge/rbm_online_boss_detail_panel.gd")._style_message_bar(_scroll.get_v_scroll_bar())
	add_child(_scroll)
	_list = Control.new()
	var order := sorted()
	_list.custom_minimum_size = Vector2(w - 8, ROW * order.size()) * K
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)
	for i in order.size():
		_list.add_child(_row(order[i], i + 1, w - 8, false))
	if order.is_empty():
		_text(tr("名前をのせている人はいません"), Rect2(0, y + 21 + ROW * visible_rows / 2.0 - 10, w, 16), colors["muted"], true, HORIZONTAL_ALIGNMENT_CENTER)
	var own_y := y + 21 + ROW * visible_rows + 3
	if own.is_empty():
		_text(no_mine_text if not no_mine_text.is_empty() else tr("倒すと ここにあなたの記録がのります"), Rect2(0, own_y, w, ROW), colors["muted"], true, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var own_row := _row(own, 0 if bool(own.get("hidden", false)) else int(own.get("rank_turns" if by_turns else "rank", 0)), w, true)
	own_row.position = Vector2(0, own_y) * K
	add_child(own_row)

func _note(line: String, small: String) -> void:
	var w := size.x / K
	var y := size.y / K / 2.0
	_text(line, Rect2(0, y - 20, w, 16), colors["muted"], false, HORIZONTAL_ALIGNMENT_CENTER)
	_text(small, Rect2(0, y - 2, w, 14), colors["muted"], true, HORIZONTAL_ALIGNMENT_CENTER)

func _name_of(r: Dictionary) -> String:
	var written := str(r.get("name", ""))
	return written if not written.is_empty() else tr("無名")

## rank 0 = 順位なし（名前をのせない人の、自分だけに見える行。錠の印を付ける）
func _row(r: Dictionary, rank: int, w: float, fixed: bool) -> Control:
	var c := Control.new()
	c.name = "RecordRow%s%d" % ["Mine" if fixed else "", rank]
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.position = Vector2(0, (rank - 1) * ROW) * K
	c.size = Vector2(w, ROW) * K
	var mine := bool(r.get("me", false))
	c.draw.connect(func():
		if mine:
			RBMDesktop.round_rect(c, 0, 0, w, ROW - 1, colors["mine_edge"], 1)
			RBMDesktop.round_rect(c, 1, 1, w - 2, ROW - 3, colors["mine"], 1)
		else:
			RBMDesktop.rect(c, 2, ROW - 1, w - 4, 1, colors["rule"])
		if rank <= 0:
			RBMDesktop.draw_icon(c, "lock", 10, 5, colors["muted"])
			return
		if rank <= 3:
			RBMDesktop.disc(c, 14, 9, 8, RBMDesktop.INK)
			RBMDesktop.disc(c, 14, 9, 7, MEDALS[rank - 1])
		RBMDesktop.draw_dots(c, 14 - RBMDesktop.dots_width(str(rank)) / 2.0, 5, str(rank), RBMDesktop.INK if rank <= 3 else colors["muted"]))
	c.add_child(RBMAvatar.build_framed(str(r["avatar"]), Rect2(Vector2(29, 1) * K, Vector2(16, 16) * K), RBMDesktop.INK, "Face", K))
	# 幅のせまい名簿は、名前が入るように日付を月と日だけにする
	var date := S.local_published_date_text(str(r["at"]))
	var narrow := w < 260.0
	if narrow and date.length() == 10:
		date = "%d/%d" % [int(date.substr(5, 2)), int(date.substr(8, 2))]
	var date_w := RBMDesktop.small_width("00/00" if narrow else "0000/00/00") + 2.0
	var turn_x := w - date_w - _turn_w - 10.0
	var name_w := turn_x - 6.0 - 50.0
	_text(_name_of(r), Rect2(50, 1, name_w, 16), colors["ink"], false, HORIZONTAL_ALIGNMENT_LEFT, mine, c)
	if rank <= 0:
		c.tooltip_text = tr("名前をのせていないので 自分だけに見えます")
	elif RBMDesktop.text_width(_name_of(r), mine) > name_w:
		c.tooltip_text = _name_of(r)
	_text(_turns_text(r), Rect2(turn_x, 1, _turn_w, 16), colors["ink"], false, HORIZONTAL_ALIGNMENT_RIGHT, by_turns, c)
	_text(date, Rect2(w - date_w - 2, 2, date_w, 14), colors["muted"], true, HORIZONTAL_ALIGNMENT_RIGHT, false, c)
	return c

func _turns_text(r: Dictionary) -> String:
	return RBMPlural.fix(tr("%dターン") % int(r.turns)) if r.get("turns", null) is float or r.get("turns", null) is int else "--"

func _text(value: String, r: Rect2, color: Color, small := false, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false, into: Control = self) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(l, color, bold, small)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position * K
	l.size = r.size * K
	l.text = value
	into.add_child(l)
	l.size = r.size * K
	return l

func _draw() -> void:
	if not with_cards or str(data.get("state", "ok")) != "ok" or int(data.get("total", 0)) <= 0:
		return
	var half := (size.x / K - 6) / 2.0
	for i in 2:
		RBMDesktop.round_rect(self, i * (half + 6), 0, half, 40, colors["cell"], 1)
