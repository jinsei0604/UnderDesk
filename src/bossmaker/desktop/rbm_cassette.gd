class_name RBMCassette
extends Control
## ユーザーが作ったボス戦のカセット（2026-12-21 ユーザー決定「案1: 今の形のまま本物の質感」）。
##
## 本体の絵は立体の道具で描いた assets_bossmaker/ui/cassette/cart_f_<g|k>_<大きさ>.png（灰 = SIMPLE、黒 = HARDCORE）。
## その上にラベル（モードの帯・ボスの戦闘背景の一部・ボスの絵・名前の帯）を描く。試作 cassette_world_1221/pages の
## cass()・lab()・labm()・labs()・labName() と同じ寸法（試作の 1 ドット = 2px）。
## 名前は長さで字を小さくする: 24 → 18 → 12 → 12 の2行 → 10 の2行（ユーザー決定、ボス名は最大20字）。
## HAMALからの挑戦状（2026-12-24）だけのカセット = mode "AUTHOR": 金の本体（cart_f_a_*.png）に、黒いラベルと金のふち（_label_author）。
## 表示だけの部品。

const SIZES := [26, 36, 50, 60, 75, 100]
## ラベルの位置と大きさ [左, 上, 幅, 高さ]（試作の LO）
const LABEL_RECTS := {100: [32, 29, 164, 140], 75: [24, 22, 123, 105], 60: [19, 17, 98, 84], 50: [16, 15, 82, 70], 36: [12, 10, 59, 50], 26: [8, 8, 43, 36]}
## ラベルの絵のボスの大きさ（試作の FS）
const BOSS_SCALES := {"slime": 1.5, "dragon": 1.5, "golem": 1.0, "musha": 1.0, "lion": 1.0, "wolf": 1.5, "ghost": 1.0, "astronaut": 1.0, "knight": 1.0,
	"gentleman": 1.0, "plush": 0.5, "hero_boss": 1.0, "flower": 1.0, "lava": 1.0, "clock": 1.0}
## 75 の大きさだけ、ラベルからはみ出さないよう 1 倍にするボス（試作の sc）
const SCALE_75 := {"slime": 1.0, "dragon": 1.0, "wolf": 1.0}
## ボスの頭の範囲（boss_<id>.png の中のドット [左, 上, 右, 下]。帽子・角・耳も入れる）。ラベルの窓の中で頭が切れないよう、真ん中に来るよう置く（2027-01-02）
const HEADS := {"slime": [0, 0, 71, 50], "wolf": [0, 0, 34, 31], "ghost": [20, 0, 48, 30], "knight": [33, 0, 49, 18], "golem": [21, 0, 40, 17], "plush": [12, 0, 98, 74],
	"astronaut": [3, 0, 26, 20], "flower": [9, 0, 45, 22], "lava": [28, 13, 50, 31], "gentleman": [19, 1, 38, 22], "lion": [2, 0, 40, 38], "clock": [0, 0, 17, 24],
	"hero_boss": [15, 0, 32, 16], "musha": [0, 0, 60, 34], "dragon": [0, 0, 36, 30], "plush_aw": [39, 0, 126, 74], "astronaut_aw": [12, 0, 33, 20], "flower_aw": [8, 0, 58, 30],
	"lava_aw": [33, 20, 55, 38], "gentleman_aw": [14, 2, 32, 22], "lion_aw": [4, 8, 46, 48], "clock_aw": [0, 0, 18, 27], "hero_boss_aw": [14, 0, 30, 16],
	"musha_aw": [20, 0, 82, 32], "dragon_aw": [0, 0, 36, 30]}
## 絵の左右に透明な余白があるボスの、体の範囲 [左, 右]
const BODIES := {"gentleman": [12, 54], "gentleman_aw": [3, 48]}
## 一番小さいカセット（26・36）で、頭が窓に入り切らないボスは半分の大きさの絵にする（1ドット = ゲームの 1px）
const HALF_26 := ["slime", "musha", "lion", "plush"]
const HALF_36 := ["slime"]
const LABEL_PAPER := Color("f1e8d2")
const LABEL_EDGE := Color("c9bc9c")
const NAME_BAND := Color("221d1a")
const NAME_TEXT := Color("fff3d0")
const MODE_TEXT := Color("fff6e0")
## 2つに分ける時に、この字の後ろで切ると読みやすい
const BREAK_AFTER := "のでしらをにがはと・ 　、"
## HAMALからの挑戦状のラベル（黒・金・暗い金）
const AUTHOR_BLACK := Color("1b1613")
const AUTHOR_GOLD := Color("e9bd4a")
const AUTHOR_LINE := Color("8d6420")
## 表の挑戦状（銀）のふちと線
const FRONT_SILVER := Color("d3dbe6")
const FRONT_LINE := Color("5f6a7f")
## 下の線より下に出る英字
const DESCENDERS := ["g", "j", "p", "q", "y", "Q", ",", ";"]
const CART_DIR := "res://assets_bossmaker/ui/cassette/"
const BG_DIR := "res://assets_bossmaker/battle/backgrounds/"

static var _tex: Dictionary = {}

## ボスの絵（"dragon" など、RBMVisualAssets のボスの ID）。空なら何も貼っていない白いラベル。
var boss_id := "":
	set(v):
		boss_id = v
		queue_redraw()
var boss_name := "":
	set(v):
		boss_name = v
		queue_redraw()
## "SIMPLE" か "HARDCORE"、HAMALからの挑戦状は "AUTHOR"
var mode := "SIMPLE":
	set(v):
		mode = v if v in ["HARDCORE", "AUTHOR", "FRONT"] else "SIMPLE"
		queue_redraw()
var cart_size := 75:
	set(v):
		cart_size = v if SIZES.has(v) else 75
		_update_size()
var awakened := false:
	set(v):
		awakened = v
		queue_redraw()
## 暗くする（選べないカセットなど）0〜1
var dim := 0.0:
	set(v):
		dim = v
		queue_redraw()
var show_shadow := true:
	set(v):
		show_shadow = v
		queue_redraw()
## ラベルの背景の切り出しの位置（戦闘背景 640×360 の中、試作の bg）
var background_offset := Vector2(200, 70):
	set(v):
		background_offset = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_update_size()

func setup(p_boss_id: String, p_name: String, p_mode: String, p_size: int = 75) -> RBMCassette:
	boss_id = p_boss_id
	boss_name = p_name
	mode = p_mode
	cart_size = p_size
	return self

## 作成中のボス（RBMCreatorDraft など、appearance_id と boss_name と creation_mode を持つもの）から。
func set_from_draft(draft) -> void:
	boss_id = RBMVisualAssets.boss_asset(str(draft.appearance_id))
	boss_name = str(draft.boss_name)
	mode = "HARDCORE" if draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE"

func cart_texture() -> Texture2D:
	return _load(CART_DIR + "cart_f_%s_%d.png" % [{"HARDCORE": "k", "AUTHOR": "a", "FRONT": "s"}.get(mode, "g"), cart_size])

func _update_size() -> void:
	var t := cart_texture()
	if t != null:
		custom_minimum_size = t.get_size() * RBMDesktop.K
		size = custom_minimum_size
	queue_redraw()

## 木に入る前に小さい大きさへ変えると、前の（大きい）最小の大きさが残って size が大きいままになる。入った時に合わせ直す。
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not (get_parent() is Container):
		update_minimum_size()
		size = custom_minimum_size

static func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[path]

func _draw() -> void:
	var cart := cart_texture()
	if cart == null:
		return
	var cw := cart.get_width()
	var ch := cart.get_height()
	if show_shadow:
		RBMDesktop.rect(self, 4, 6, cw - 2, ch - 4, Color(0, 0, 0, 0.3))
	draw_texture_rect(cart, Rect2(Vector2.ZERO, cart.get_size() * RBMDesktop.K), false)
	var lr: Array = LABEL_RECTS[cart_size]
	var lx: int = lr[0]
	var ly: int = lr[1]
	var lw: int = lr[2]
	var lh: int = lr[3]
	if boss_id == "" or not RBMVisualAssets.BOSS_IDS.has(boss_id):
		RBMDesktop.round_rect(self, lx, ly, lw, lh, Color("f6efdd"), 2)
		RBMDesktop.outline_rect(self, lx + 3, ly + 3, lw - 6, lh - 6, Color("d9cdb0"))
	elif mode == "AUTHOR" or mode == "FRONT":
		_label_author(lx, ly, lw, lh)
	elif cart_size >= 75:
		_label_large(lx, ly, lw, lh)
	elif cart_size == 60:
		_label_mid(lx, ly, lw, lh)
	else:
		_label_small(lx, ly, lw, lh)
	if dim > 0.0:
		RBMDesktop.rect(self, 0, 0, cw, ch, Color(20 / 255.0, 16 / 255.0, 12 / 255.0, dim))

func _colors() -> Array:
	return RBMDesktop.MODE_COLORS[mode]

func _boss_texture() -> Texture2D:
	var t := _load(CART_DIR + "boss/boss_%s%s.png" % [boss_id, "_aw" if awakened else ""])
	if t == null and awakened:
		t = _load(CART_DIR + "boss/boss_%s.png" % boss_id)
	return t

func _background_texture() -> Texture2D:
	return _load(BG_DIR + boss_id + "/background.png")

## 背景の一部を (x, y) に w×h で（試作の BG(b,x,y,w,h,sx,sy,1)）。
func _bg(x: float, y: float, w: float, h: float, sx: float, sy: float) -> void:
	var t := _background_texture()
	if t == null:
		RBMDesktop.rect(self, x, y, w, h, Color("3a3f6a"))
		return
	var scale := t.get_width() / 640.0
	draw_texture_rect_region(t, Rect2(x * RBMDesktop.K, y * RBMDesktop.K, w * RBMDesktop.K, h * RBMDesktop.K), Rect2(sx * scale, sy * scale, w * scale, h * scale))

## 60 以下のカセットの絵の倍率（ぬいぐるみの絵は 2 倍の細かさ）
func _small_scale() -> float:
	var half: bool = (cart_size <= 26 and HALF_26.has(boss_id)) or (cart_size == 36 and HALF_36.has(boss_id))
	return (0.5 if boss_id == "plush" else 1.0) * (0.5 if half else 1.0)

## 絵を k 倍で (x, y) に、clip の中だけ（試作の S(…,{s,clip})）。
func _blit(t: Texture2D, x: float, y: float, k: float, clip: Rect2) -> void:
	if t == null:
		return
	var dest := Rect2(x, y, t.get_width() * k, t.get_height() * k)
	var inter := dest.intersection(clip)
	if inter.size.x <= 0.0 or inter.size.y <= 0.0:
		return
	var src := Rect2((inter.position - dest.position) / k, inter.size / k)
	draw_texture_rect_region(t, Rect2(inter.position * RBMDesktop.K, inter.size * RBMDesktop.K), src)

## ラベルの窓 view の中に、ボスの絵を k 倍で置く時の左上（ドット）。
## 横: 体が窓に入るなら体の真ん中（細い体は頭に寄せる。しっぽや翼は窓の外へ出さない）、入らないなら頭を真ん中より少し前に。頭は窓の外へ出さない。
## 縦: 全身が入るなら地面に立たせ、入らないなら頭を上にそろえる（小さい窓は頭を真ん中に）。足もとに隙間は作らない。
func _place(view: Rect2, t: Texture2D, k: float) -> Vector2:
	var key := boss_id + "_aw" if awakened and HEADS.has(boss_id + "_aw") else boss_id
	var art := t.get_size() * k
	var head: Array = HEADS.get(key, [0, 0, t.get_width(), t.get_height()])
	var body: Array = BODIES.get(key, [0, t.get_width()])
	var left := float(head[0]) * k
	var right := float(head[2]) * k
	var top := float(head[1]) * k
	var tall := float(head[3]) * k - top
	var face := (left + right) / 2.0
	var middle := (float(body[0]) + float(body[1])) * k / 2.0
	var wide := (float(body[1]) - float(body[0])) * k
	# 横: 窓の真ん中に来る絵の位置
	var anchor := middle
	if wide > view.size.x - 4.0:
		# 横向きの獣（頭が体の端）は、向いている側に少し空きを作る
		var ahead := 0.13 if left <= body[0] * k + 5.0 * k else 0.05
		anchor = clampf(middle, face - view.size.x * 0.03, face + view.size.x * ahead)
	elif wide < view.size.x * 0.85:
		anchor = (face * 2.0 + middle) / 3.0
	var gap := minf(8.0, maxf(0.0, (view.size.x - (right - left)) / 2.0))
	anchor = clampf(anchor, right + gap - view.size.x / 2.0, left - gap + view.size.x / 2.0) if right - left <= view.size.x else face
	# 体が窓に入る時は、頭に寄せても反対側のしっぽ・翼が切れないよう、窓の端から少し離す
	var room := view.size.x - wide
	if room >= 4.0:
		var side := clampf(room * 0.25, 2.0, 6.0)
		anchor = clampf(anchor, float(body[1]) * k + side - view.size.x / 2.0, float(body[0]) * k - side + view.size.x / 2.0)
	# 縦
	var y := view.end.y - 2.0 - art.y
	if art.y > view.size.y - 3.0:
		y = view.position.y + clampf((view.size.y - tall) * 0.35, 0.0, 4.0 if view.size.y < 45.0 else 3.0) - (top if view.size.y < 45.0 else 0.0)
		y = maxf(y, view.end.y - art.y)
	return Vector2(roundf(view.get_center().x - anchor), roundf(y))

## 窓の中にボスを描く。half = 半分の大きさ
func _boss_in(view: Rect2, k: float) -> void:
	var t := _boss_texture()
	if t == null:
		return
	var at := _place(view, t, k)
	if k < 0.5:
		# 1px より細かくなる絵（ぬいぐるみ）は、前もって半分にした絵で描く（点を間引くと顔がくずれる）
		var half := _load(CART_DIR + "boss/boss_%s%s_half.png" % [boss_id, "_aw" if awakened else ""])
		if half != null:
			_blit(half, at.x, at.y, k * 2.0, view)
			return
	_blit(t, at.x, at.y, k, view)

## 75・100 の大きさのラベル（試作の lab）。
func _label_large(x: int, y: int, w: int, h: int) -> void:
	var c := _colors()
	RBMDesktop.round_rect(self, x, y, w, h, LABEL_PAPER, 2)
	RBMDesktop.rect(self, x + 2, y + h - 1, w - 4, 1, LABEL_EDGE)
	var bh := h - 44
	_bg(x + 4, y + 16, w - 8, bh, background_offset.x, background_offset.y)
	RBMDesktop.rect(self, x + 4, y + 16 + bh - 10, w - 8, 10, Color(0, 0, 0, 0.18))
	RBMDesktop.ellipse(self, x + w / 2.0, y + 16 + bh - 6, roundf(w * 0.3), 5, Color(0, 0, 0, 0.35))
	_boss_in(Rect2(x + 4, y + 16, w - 8, bh), SCALE_75[boss_id] if cart_size == 75 and SCALE_75.has(boss_id) else float(BOSS_SCALES.get(boss_id, 1.0)))
	RBMDesktop.rect(self, x + 4, y + 4, w - 8, 12, c[0])
	RBMDesktop.rect(self, x + 4, y + 4, w - 8, 1, c[1])
	RBMDesktop.draw_text(self, x + 8, y + 4, mode, 12, MODE_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Color(0, 0, 0, 0), 1, Color(0, 0, 0, 0), -1.0, 1)
	RBMDesktop.draw_text(self, x + w - 27, y + 5, "M&C", 10, MODE_TEXT)
	RBMDesktop.rect(self, x + 4, y + h - 28, w - 8, 24, NAME_BAND)
	RBMDesktop.rect(self, x + 4, y + h - 28, w - 8, 1, c[1])
	RBMDesktop.rect(self, x + 4, y + h - 5, w - 8, 1, c[0])
	_label_name(x, y, w, h, c)

## 60 の大きさのラベル（試作の labm）。
func _label_mid(x: int, y: int, w: int, h: int) -> void:
	var c := _colors()
	RBMDesktop.round_rect(self, x, y, w, h, LABEL_PAPER, 2)
	RBMDesktop.rect(self, x + 3, y + 3, w - 6, 8, c[0])
	RBMDesktop.rect(self, x + 3, y + 3, w - 6, 1, c[1])
	var bh := h - 28
	_bg(x + 3, y + 11, w - 6, bh, background_offset.x, background_offset.y)
	_boss_in(Rect2(x + 3, y + 11, w - 6, bh), 0.5 if boss_id == "plush" else 1.0)
	RBMDesktop.rect(self, x + 3, y + h - 17, w - 6, 14, NAME_BAND)
	RBMDesktop.rect(self, x + 3, y + h - 17, w - 6, 1, c[1])
	var small := RBMDesktop.text_width(boss_name, true) > w - 8
	var shown := RBMDesktop.fit_text(boss_name, w - 8, 10) if small else boss_name
	RBMDesktop.draw_text(self, x, y + h - (15 if small else 16), shown, 10 if small else 12, NAME_TEXT, not small, HORIZONTAL_ALIGNMENT_CENTER, w)

## 50 以下の小さなラベル（試作の labs、名前なし）。
func _label_small(x: int, y: int, w: int, h: int) -> void:
	var c := _colors()
	RBMDesktop.round_rect(self, x, y, w, h, LABEL_PAPER, 1)
	var band := 7 if h > 45 else 5
	RBMDesktop.rect(self, x + 2, y + 2, w - 4, band, c[0])
	RBMDesktop.rect(self, x + 2, y + 2, w - 4, 1, c[1])
	var fw := w - 4
	var fh := h - band - 5
	_bg(x + 2, y + 2 + band, fw, fh, 200, 90)
	_boss_in(Rect2(x + 2, y + 2 + band, fw, fh), _small_scale())
	RBMDesktop.rect(self, x + 2, y + h - 3, w - 4, 1, c[0])

## HAMALからの挑戦状のラベル（試作 p17.js の acart）: 黒い地に金のふち。60 以上は上に「HAMALからの挑戦状」・下に名前、50 は上に HAMAL、
## 36 は金の帯だけ、26 は絵だけ（頭が切れないよう窓を広くする）。
func _label_author(x: int, y: int, w: int, h: int) -> void:
	var edge := FRONT_SILVER if mode == "FRONT" else AUTHOR_GOLD
	var line := FRONT_LINE if mode == "FRONT" else AUTHOR_LINE
	var big := cart_size >= 60
	var top := 17 if big else (12 if cart_size >= 50 else (8 if cart_size >= 36 else 3))
	var bottom := 17 if big else (4 if cart_size >= 50 else 3)
	var view := Rect2(x + 3, y + top, w - 6, h - top - bottom)
	RBMDesktop.round_rect(self, x, y, w, h, AUTHOR_BLACK, 2 if big else 1)
	RBMDesktop.outline_rect(self, x + 1, y + 1, w - 2, h - 2, edge)
	_bg(view.position.x, view.position.y, view.size.x, view.size.y, background_offset.x, background_offset.y)
	_boss_in(view, float(BOSS_SCALES.get(boss_id, 1.0)) if cart_size == 100 else _small_scale())
	if cart_size >= 36:
		RBMDesktop.rect(self, x + 3, y + top - 1, w - 6, 1, line)
	if big:
		var head := tr("HAMALからの挑戦状")
		var head_small := RBMDesktop.text_width(head, true) > w - 10
		RBMDesktop.draw_text(self, x, y + (4 if head_small else 3), RBMDesktop.fit_text(head, w - 8, 10) if head_small else head, 10 if head_small else 12,
			edge, true, HORIZONTAL_ALIGNMENT_CENTER, w)
		RBMDesktop.rect(self, x + 3, y + h - bottom, w - 6, 1, line)
		var small := RBMDesktop.text_width(boss_name, true) > w - 8
		var shown := RBMDesktop.fit_text(boss_name, w - 6, 10) if small else boss_name
		RBMDesktop.draw_text(self, x, y + h - (14 if small else 15), shown, 10 if small else 12, NAME_TEXT, not small, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif cart_size >= 50:
		RBMDesktop.draw_dots(self, x + roundf((w - RBMDesktop.dots_width("HAMAL")) / 2.0), y + 3, "HAMAL", edge)
	elif cart_size >= 36:
		RBMDesktop.rect(self, x + 4, y + 3, w - 8, 3, edge)

## ラベルの名前（試作の labName）: 24 → 18 → 12 → 12 の2行 → 10 の2行。
func _label_name(x: int, y: int, w: int, h: int, c: Array) -> void:
	var plan := name_plan(boss_name, w)
	var size_mock: int = plan.size
	var shadow: Color = c[2]
	var text: String = plan.text
	match size_mock:
		24:
			# 字の高さ（12 ドット）は、帯の上の線から下の線までちょうど（1px でも下げると、白いふちにはみ出す）。
			# 英字の g・y など下へ出る字がある時は、その1ドット分（4px）上げる
			var up := 2.0 if DESCENDERS.any(func(ch: String) -> bool: return text.contains(ch)) else 0.0
			RBMDesktop.draw_text(self, x, y + h - 27.5 - up, text, 24, NAME_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, w, shadow, 2)
		18:
			RBMDesktop.draw_text(self, x, y + h - 25, text, 18, NAME_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, w, shadow, 2)
		_:
			var lines: int = plan.lines
			var top := y + h - 22
			var tall := size_mock == 12 or RBMDesktop.small_lift() > 0  # 中国語は小さい字も12ドットの高さ
			if lines == 2:
				top = y + h - (28 if tall else 27)
			RBMDesktop.draw_text(self, x, top, text, size_mock, NAME_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, w, shadow, 1,
				Color(0, 0, 0, 0), 12.0 if tall and lines == 2 else (11.0 if size_mock == 10 else -1.0))

## 名前の字の大きさと行（テストでも使う）。{size: 24|18|12|10, lines: 1|2, text: 改行を含む字}
static func name_plan(text: String, label_width: int) -> Dictionary:
	var avail := label_width - 12
	var tw := RBMDesktop.text_width(text, true)
	# 中国語の字は日本語より縦に大きく、24 では名前の帯の上下からはみ出すので、18 までにする
	if tw * 2 <= avail and not TranslationServer.get_locale().begins_with("zh"):
		return {"size": 24, "lines": 1, "text": text}
	if tw * 1.5 <= avail:
		return {"size": 18, "lines": 1, "text": text}
	if tw <= avail:
		return {"size": 12, "lines": 1, "text": text}
	for size_mock in [12, 10]:
		var two := two_lines(text, avail, size_mock)
		if two != "":
			return {"size": size_mock, "lines": 2, "text": two}
	# 中国語の19〜20字の名前は、一番小さい字の2行にも入らない（1行に書くと両端が切れる）ので、終わりを「…」にする
	for n in range(text.length() - 1, 3, -1):
		var short := two_lines(text.left(n).rstrip(" 　") + "…", avail, 10)
		if short != "":
			return {"size": 10, "lines": 2, "text": short}
	return {"size": 10, "lines": 1, "text": text}

## 名前を2行に分けた文（真ん中に近い所で、「の」などの後を優先して切る）。どう切っても幅（試作のドット）に入らなければ ""。
static func two_lines(text: String, avail: float, size_mock: int) -> String:
	var wide := func(s: String) -> float: return float(RBMDesktop.text_width(s, true)) if size_mock >= 12 else RBMDesktop.small_width(s)
	var n := text.length()
	var cut := -1
	var best := 99.0
	for i in range(2, n - 1):
		if wide.call(text.left(i)) > avail or wide.call(text.substr(i)) > avail:
			continue
		var d := absf(i - n / 2.0) - (3.0 if BREAK_AFTER.contains(text[i - 1]) else 0.0)
		if d <= best:
			best = d
			cut = i
	# 切った所の空白は残さない（真ん中にそろえた時、空白の分だけ字が横へずれる）
	return text.left(cut).rstrip(" 　") + "\n" + text.substr(cut).lstrip(" 　") if cut > 0 else ""
