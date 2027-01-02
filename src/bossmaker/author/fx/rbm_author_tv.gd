extends "res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd"
## HAMALからの挑戦状の、戦闘への入り（表示専用。2026-12-25 ユーザーが動画で決めた「燃える挑戦状」。試作 author_fx_1225/scenes/vc2.gd と同じ時刻）。
##   手紙の画面が暗くなる → 金のカセットが飛んで、ゲーム機へ差し込まれる → テレビがつくと、羽根ペンが挑戦状を書いている → 封蝋が押される
##   → テレビへ近づき、挑戦状が画面いっぱいに → 封蝋の所から燃えて、その向こうに戦場が見える → ボスの登場が始まる
## - 部屋・カセット・コマ画像は挑戦の入り（rbm_tv_entry.gd）と同じ物。看板「GAME START」の代わりに、この手紙が映る。
## - 羽根ペンが去って手紙が止まっている間に戦闘を作る。登場の用意ができるまでは、書き上がった手紙のまま待つ（燃え始めない）。
## - 登場は始まりの1枚のまま待っていて（intro_wait()）、戦場が見えてから動き出す。
## - 戦闘の状態・乱数・保存データには触れない。

const Fx := preload("res://src/bossmaker/desktop/fx/rbm_desk_fx.gd")
const BURN := preload("res://src/bossmaker/author/fx/rbm_letter_burn.gdshader")
const PAPER := preload("res://assets_bossmaker/ui/author/tv_paper.png")
const WAX := preload("res://assets_bossmaker/ui/author/wax_tv.png")
const QUILL := preload("res://assets_bossmaker/ui/author/quill.png")
const LETTER_SOUNDS := [
	preload("res://assets_bossmaker/audio/desk/pickup.wav"), preload("res://assets_bossmaker/audio/encounter/letter_air0.wav"), preload("res://assets_bossmaker/audio/encounter/letter_air1.wav"),
	preload("res://assets_bossmaker/audio/encounter/letter_pen0.wav"), preload("res://assets_bossmaker/audio/encounter/letter_pen1.wav"), preload("res://assets_bossmaker/audio/encounter/letter_pen2.wav"),
	preload("res://assets_bossmaker/audio/encounter/letter_pen3.wav"), preload("res://assets_bossmaker/audio/encounter/letter_seal.wav"), preload("res://assets_bossmaker/audio/encounter/letter_burn.wav"),
]
## [鳴らし始める秒, 音, dB]。音のファイルの始まりのずれ（export_game.mjs の lead）は、時刻に入れてある
const CUES := [
	[0.053, "game:desk/pickup", 0.0], [0.25, "enc:letter_air0", 0.0], [T_DROP + 0.06, "enc:cassette_insert", 1.1], [Insert.T_SW + 0.01, "enc:power_switch", -4.0],
	[T_ON - 0.02, "enc:tv_on", 3.0], [1.60, "enc:letter_pen0", 0.0], [1.70, "enc:letter_air1", 0.0], [2.23, "enc:letter_pen1", 0.0], [2.63, "enc:letter_pen2", 0.0],
	[3.00, "enc:letter_pen3", 0.0], [3.28, "enc:letter_seal", 0.0], [3.53, "enc:tv_dive", 1.0], [3.77, "enc:letter_burn", 0.0],
]
## 時刻（始めてからの秒）
const T_STILL := 2.30        # テレビへ近づき終わる（挑戦の入りより、ゆっくり近づく）
const T_BATTLE := 3.33       # 羽根ペンが去った。ここで戦闘を作る
const T_ZOOM := 3.54         # 画面の中へ入り始める
const T_FULL := 3.96         # 手紙が画面いっぱい
const T_BURN := Vector2(3.70, 5.05)
const T_BOSS := 4.75         # ボスの登場が動き出す
const T_DONE := 5.20         # 燃え終わり
const SEAL_AT := Vector2(504, 278)
const DARK := Color(0.02, 0.015, 0.025)

## テレビの中の絵（640×360）: 燃えていく手紙と、穴の向こうの戦場。手紙そのものは中の小さな画面に描く。
class Sheet:
	extends "res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd".Title
	const INK := Color("2c1c12")
	const RED := Color("8e1f22")
	## 行ごとの [左上の y, 書き始め, 書いている秒]
	const LINES := [[60, 1.60, 0.56], [164, 2.24, 0.33], [222, 2.64, 0.30], [286, 2.98, 0.17]]
	const SIGN_X := 344.0
	const ROOM := 440.0
	var page := SubViewport.new()
	var field := TextureRect.new()
	var words: Array[Word] = []
	var over := Control.new()
	var glow := ColorRect.new()
	var fire := ShaderMaterial.new()
	var sparks := Control.new()
	var x := 0.0
	func _init() -> void:
		size = Vector2(640, 360)
		page.size = Vector2i(640, 360)
		page.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(page)
		var paper := TextureRect.new()
		paper.texture = PAPER
		page.add_child(paper)
		_plain(page, Rect2(132, 146, 376, 2), Color("b99a5a"))
		for i in LINES.size():
			var w := Word.new()
			words.append(w)
			page.add_child(w)
		over.size = size
		over.draw.connect(_draw_over)
		page.add_child(over)
		field.size = size
		field.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(field)
		glow.size = size
		add_child(glow)
		var burning := ColorRect.new()
		burning.size = size
		fire.shader = BURN
		fire.set_shader_parameter("from", SEAL_AT)
		burning.material = fire
		add_child(burning)
		sparks.size = size
		sparks.draw.connect(_draw_sparks)
		add_child(sparks)
	func _ready() -> void:
		fire.set_shader_parameter("paper", page.get_texture())
	func _draw() -> void:
		pass
	static func _plain(to: Node, r: Rect2, c: Color) -> void:
		var b := ColorRect.new()
		b.position = r.position
		b.size = r.size
		b.color = c
		to.add_child(b)
	## 字を決める。名前の長さで、2行目の大きさが変わる。
	func write(boss_name: String, boss_id: String) -> void:
		field.texture = RBMCassette._load(RBMCassette.BG_DIR + boss_id + "/background.png")
		words[0].put(tr("挑戦状", "tv"), 72, RED)
		words[1].put(tr("%sを、") % boss_name, 48, INK)
		for px: int in [36, 24]:
			if words[1].body > ROOM:
				words[1].put(words[1].text, px, INK)
		words[2].put(tr("倒してみせてください。"), 48, INK)
		words[3].put("HAMAL", 36, INK)
		for i in LINES.size():
			var w := words[i]
			w.position = Vector2(roundf(320.0 - w.body / 2.0) if i < 3 else SIGN_X, LINES[i][0] + ((48 - w.px) / 2 if i == 1 else 0))
	func show_at(now: float) -> void:
		x = now
		for i in LINES.size():
			var w := words[i]
			w.size = Vector2(roundf(w.full * Fx.p(x, LINES[i][1], LINES[i][1] + LINES[i][2])), w.px * 1.3)
		if x > 3.4 and page.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			page.render_target_update_mode = SubViewport.UPDATE_ONCE # 書き上がった手紙は、もう変わらない
		over.queue_redraw()
		glow.color = Color(0.10, 0.02, 0.0, 0.45 * (1.0 - Fx.p(x, 4.2, 5.0)))
		glow.visible = x > T_BURN.x
		fire.set_shader_parameter("r", radius(x) if x > T_BURN.x else -400.0)
		fire.set_shader_parameter("time", x)
		if x > T_BURN.x:
			sparks.queue_redraw()
	static func radius(at: float) -> float:
		return lerpf(-150.0, 700.0, pow(Fx.p(at, T_BURN.x, T_BURN.y), 1.35))
	func _tip(i: int, k: float) -> Vector2:
		var w := words[i]
		var up := 0.36 * sin(x * 46.0) if k > 0.0 and k < 1.0 else 0.0
		return w.position + Vector2(w.full * k, w.px * (0.55 + up))
	func _draw_over() -> void:
		if x >= 3.22:
			var k := Fx.p(x, 3.22, 3.28)
			var z := 1.0 + 0.9 * (1.0 - Fx.ou(k))
			if k >= 1.0:
				for j in range(-38, 39):
					var half := floorf(sqrt(38.0 * 38.0 - j * j))
					over.draw_rect(Rect2(507 - half, 282 + j, half * 2.0, 1), Color(0.25, 0.13, 0.05, 0.35))
			over.draw_set_transform(SEAL_AT, -0.14, Vector2(z, z))
			over.draw_texture(WAX, -WAX.get_size() / 2.0, Color(1, 1, 1, minf(1.0, k * 1.6)))
			over.draw_set_transform(Vector2.ZERO)
		# 羽根ペン: 行を書き、次の行へ渡り、最後は右へ去る
		var at := Vector2(700, 60)
		for i in LINES.size():
			var from := Vector2(660, 40) if i == 0 else _tip(i - 1, 1.0)
			var go := 0.16 if i == 0 else maxf(0.02, LINES[i][1] - LINES[i - 1][1] - LINES[i - 1][2])
			if x >= LINES[i][1] - go:
				at = from.lerp(_tip(i, Fx.p(x, LINES[i][1], LINES[i][1] + LINES[i][2])), Fx.sm(Fx.p(x, LINES[i][1] - go, LINES[i][1])))
		if x > 3.15:
			at = at.lerp(Vector2(720, 200), Fx.iq(Fx.p(x, 3.13, 3.30)))
		if at.x < 690.0 and x > 1.44:
			over.draw_texture(QUILL, (at + Vector2(3, -112)).round(), Color(0, 0, 0, 0.25))
			over.draw_texture(QUILL, (at + Vector2(-3, -120)).round())
	func _draw_sparks() -> void:
		for i in 70:
			var born := 3.75 + 1.15 * Fx.rnd(i, 1)
			var a := x - born
			if a < 0.0 or a > 0.9:
				continue
			var g := TAU * Fx.rnd(i, 2)
			var q := SEAL_AT + Vector2(cos(g), sin(g)) * maxf(0.0, radius(born)) * 0.9 + Vector2(26.0 * sin(a * 6.0 + i), -170.0 * a - 40.0 * a * a)
			var z := 1.0 + floorf(Fx.rnd(i, 4) * 2.4)
			sparks.draw_rect(Rect2(q.round(), Vector2(z, z)), Color("fff0a0") if a < 0.25 else (Color("ff9a30") if a < 0.6 else Color("a03010")))

## 左から書かれていく1行（枠の幅だけが見える）
class Word:
	extends Control
	var text := ""
	var px := 48
	var color := Color.BLACK
	## 全部の幅と、まん中にそろえる時の幅（終わりの「、」は数えない）
	var full := 0.0
	var body := 0.0
	func _init() -> void:
		clip_contents = true
	func put(p_text: String, p_px: int, p_color: Color) -> void:
		text = p_text
		px = p_px
		color = p_color
		var font := RBMDesktop.font_bold()
		full = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		body = font.get_string_size(text.trim_suffix("、"), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		queue_redraw()
	func _draw() -> void:
		draw_string(RBMDesktop.font_bold(), Vector2(0, px / 12 * 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

var _sheet: Sheet
var _screen: TextureRect

static func open(host: Node, on_closed: Callable, p_cassette: Dictionary) -> CanvasLayer:
	var layer: CanvasLayer = load("res://src/bossmaker/author/fx/rbm_author_tv.gd").new()
	layer._on_closed = on_closed
	layer.cassette = p_cassette
	host.add_child(layer)
	return layer

## 使うシェーダー（画面を開いた時に、小さく1回描いておく）
static func shaders() -> Array:
	return [BURN]

## 部屋の時刻（始めてからの秒 → コマ画像の秒）。書いている間は、近づき終わった所で止まっている。
static func room_time(x: float) -> float:
	if x < T_NEAR:
		return x
	if x < T_STILL:
		return lerpf(T_NEAR, T_HOLD, (x - T_NEAR) / (T_STILL - T_NEAR))
	if x < T_ZOOM:
		return T_HOLD + 0.06
	return minf(lerpf(T_DIVE, T_READY, (x - T_ZOOM) / (T_FULL - T_ZOOM)), T_READY)

func _make_title() -> Title:
	_edge = [Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK]
	_viewport.transparent_bg = true
	_sheet = Sheet.new()
	return _sheet

func _ready() -> void:
	_sheet.write(str(cassette.get("name", "")), str(cassette.get("boss", "")))
	_close_rect.material = null
	_close_rect.color = Color(DARK, 0.0)
	_rect.visible = false
	# 画面いっぱいの手紙。それまでは 2×2 px だけ描いておく（初めて描く時の準備を、部屋が見える前に済ませる）
	_screen = TextureRect.new()
	_screen.name = "AuthorLetterScreen"
	_screen.texture = _viewport.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.size = Vector2(2, 2)
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clear := CanvasItemMaterial.new()
	clear.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_screen.material = clear
	add_child(_screen)
	move_child(_screen, _rect.get_index())
	super()

func holds_intro() -> bool:
	return _called and _age < T_BATTLE + 0.03

func intro_wait() -> float:
	return maxf(0.0, T_BOSS - _age)

func _process(delta: float) -> void:
	_audio.advance(delta)
	var next := _age + minf(delta, MAX_STEP)
	if next >= T_ZOOM and not _released:
		# 登場の用意ができるまで、書き上がった手紙のまま待つ
		next = minf(next, T_ZOOM - 0.001)
		_hold += delta
		if _hold >= HOLD_LIMIT:
			release()
	_age = next
	if _age >= T_DONE:
		queue_free()
		return
	_apply()
	if _age >= T_BATTLE and not _called:
		_called = true
		if _on_closed.is_valid():
			_on_closed.call()
		# 戦闘の画面が出て、フォーカスが動いていたら戻す
		if _close_rect.is_inside_tree() and not _released:
			_close_rect.grab_focus()

func _cue_letter() -> void:
	for cue: Array in CUES:
		if _age >= cue[0] and not _played.has(cue[1]):
			_played[cue[1]] = true
			_audio.play(cue[1], cue[2])

func _apply() -> void:
	_cue_letter()
	_sheet.show_at(_age)
	if _age < T_CLOSE:
		_close_rect.color = Color(DARK, ceilf(Fx.sm(Fx.p(_age, 0.03, 0.27)) * 12.0) / 12.0)
		if _age > 0.05:
			_prepare_plates(Insert.FIRST_FRAME)
		_apply_room()
	elif _age < T_FULL:
		_close_rect.color = Color(0, 0, 0, 0)
		_room_material.set_shader_parameter("glass_k", lerpf(1.0, 0.12, Fx.sm(Fx.p(_age, T_ON - 0.04, T_ON + 0.30))))
		_apply_room(room_time(_age))
	elif _room_rect.visible:
		# 手紙が画面いっぱい。ここからは、燃えた穴の向こうに本物の戦場が見える
		_sheet.field.visible = false
		_screen.size = SCREEN
		_room_rect.visible = false
		_cart_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_stream.finish()

func _draw_frame() -> void:
	pass
