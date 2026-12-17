extends CanvasLayer
## 挑戦の戦闘への入り（表示専用。2026-12-16 ユーザーが動画で決めた案J 第3版）。「挑戦する」の直後だけに使う
## （クリアチェック・「もう一度挑戦」・「最初からやり直す」は rbm_screen_close.gd の閉じ方だけ）。
##   今の画面がモニターの電源を切るように閉じる（rbm_screen_close.gd と同じ絵と音）→ 暗い部屋 → 上からテレビが落ちてくる
##   → 電源が入り、題の画面が映る → テレビへ近づく → 看板「GAME START」が自動で押される → 画面の中へ入る → 看板が開いて、その中に戦闘が見える
##   （看板が押されるまではテレビの枠を必ず見せる。2026-12-17 ユーザー）
## - プレイヤーの操作は要らない（ユーザー「毎回押すのだるい」）。出ている間は入力を下の画面へ届けず、マウスの矢印も隠す。
## - 題の画面の絵は11枚からランダムに1枚（rbm_tv_entry_pictures.gd。小さく動く）。PC の時計で朝・夜が変わる（is_night()）。
##   絵は「挑戦する」を押した時に裏で読み始め、電源が入る直前に受け取る。
## - テレビへ近づき終わって止まった所で on_closed を呼び、その裏で戦闘を作る（読み込みの間はテレビが見えている）。画面の中へ入り終わるまで
##   登場を始めさせない（holds_intro()。RBMEncounterDirector が見る）。登場が始まると release() が呼ばれ、看板が開く。
## - 開く間は、登場の始まりの黒い幕を出さない（RBMEncounterDirector が登場へ渡す。黒い幕のままだと開いた中が真っ黒になる）。
## - 戦闘の状態・乱数・保存データには触れない（on_closed は呼び出し元の今までの処理そのもの）。
## 閉じる層の仲間（グループ rbm_screen_close）なので、ScreenClose.active_count()・release_all() がそのまま使える。

const ScreenClose := preload("res://src/bossmaker/visuals/encounter/rbm_screen_close.gd")
const SHADER := preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry.gdshader")
const Audio := preload("res://src/bossmaker/visuals/encounter/rbm_encounter_audio.gd")
const Pictures := preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry_pictures.gd")
const ROOM := preload("res://assets_bossmaker/ui/entry_tv/room.png")
const TV := preload("res://assets_bossmaker/ui/entry_tv/tv.png")
## この演出の音（すべて上の preload と同じく、スクリプトを読む時に読み終える）。値は RBMEncounterAudio の音量（-9dB + 値）。
## 押した音は、閉じる音と同じくらいの大きさにそろえた（2026-12-16 ユーザー「他の音に比べて大きく聞こえる」）。
const SOUNDS := {
	"enc:crt_off": -3.0, "enc:tv_fall": 6.0, "enc:tv_land": 10.0, "enc:tv_on": 6.0, "enc:tv_dive": 6.0, "enc:game_start": -2.5,
}
const SOUND_FILES := [
	preload("res://assets_bossmaker/audio/encounter/crt_off.wav"), preload("res://assets_bossmaker/audio/encounter/tv_fall.wav"),
	preload("res://assets_bossmaker/audio/encounter/tv_land.wav"), preload("res://assets_bossmaker/audio/encounter/tv_on.wav"),
	preload("res://assets_bossmaker/audio/encounter/tv_dive.wav"), preload("res://assets_bossmaker/audio/encounter/game_start.wav"),
]
## 時刻（始めてからの秒）。長さはユーザーが動画で承認した値。
const T_CLOSE := ScreenClose.DURATION          # 今の画面が閉じる
const T_FALL := T_CLOSE + 0.26                 # 部屋が見える 0.14 ＋ テレビの無い間 0.12
const T_LAND := T_FALL + 0.30
const T_ON := T_LAND + 0.30                    # 弾んでから電源が入る
const T_NEAR := T_ON + 0.36                    # 電源 0.22 ＋ 見せる 0.14。テレビへ近づき始める
const T_HOLD := T_NEAR + 0.28                  # 枠が画面に収まる近さで止まる。この裏で戦闘を作る
const T_PRESS := T_HOLD + 0.28                 # 看板が押される（まだテレビの中）
const T_DIVE := T_PRESS + 0.30                 # 押し終わり。画面の中へ入る
const T_READY := T_DIVE + 0.34                 # 題の画面が画面いっぱい。ここから登場を始めてよい
## 登場が始まってから看板が開き始めるまで・開く長さ。
const OPEN_WAIT := 0.12
const OPEN_TIME := 0.34
const HOLD_LIMIT := ScreenClose.HOLD_LIMIT
## 1フレームで進める上限（戦闘を作るフレームが長くかかっても、押す動きを飛ばさない）。
const MAX_STEP := 0.05
const SCREEN := Vector2(1280, 720)
## テレビの画面の場所（部屋の拡大が1の時の画面の px）。
const TV_SCREEN := Rect2(344, 226, 512, 288)
## 近づいて止まった時のテレビの画面の場所（題の1ドット=3px。まわりに枠が見える）。
const TV_NEAR := Rect2(96, 80, 960, 540)

## 題の画面（320×180 の小さな画面に描き、テレビの中と画面いっぱいの両方で同じ絵を使う）。
class Title:
	extends Control
	## 絵（16コマの一覧）・看板（3段）・看板の板の場所。読み終わるまでは何も描かない。
	var sheet: Texture2D
	var plate: Texture2D
	var board := Rect2()
	## 題の画面が映ってからの秒（絵のコマを決める）。
	var shown := 0.0
	## 押してからの秒（-1=まだ）。
	var press := -1.0
	func _draw() -> void:
		if sheet == null or plate == null:
			return
		draw_texture_rect_region(sheet, Rect2(Vector2.ZERO, Pictures.SIZE), Pictures.frame_rect(shown))
		var v := press
		if v >= 0.0:
			# 押した後は、看板だけが目立つようにまわりを少し暗くする
			draw_rect(Rect2(0, 0, 320, 180), Color(0.02, 0.02, 0.08, 0.42 if v >= 0.04 else 0.22))
		# 深く沈む → 少し跳ね上がる → 戻る
		var dy := 0.0
		if v >= 0.0:
			dy = 5.0 if v < 0.09 else (-3.0 if v < 0.15 else (-1.0 if v < 0.19 else 0.0))
		var h := plate.get_height() / 3.0
		var at := Rect2(0, board.position.y - Pictures.PLATE_MARGIN + dy, 320, h)
		# 字は、押した後に白とオレンジで点滅する
		var lit := v >= 0.10 and fposmod(v - 0.10, 0.12) < 0.06
		draw_texture_rect_region(plate, at, Rect2(0, h if lit else 0.0, 320, h))
		if v >= 0.0 and v < 0.07:
			draw_texture_rect_region(plate, at, Rect2(0, h * 2.0, 320, h), Color(1, 1, 1, 1.0 if v < 0.035 else 0.55))
		if v >= 0.0 and v < 0.26:
			_sparks(Rect2(board.position + Vector2(0, dy), board.size), v)
	## 押した瞬間の火花（看板のまわりから外へ）。
	func _sparks(b: Rect2, v: float) -> void:
		var k := ceilf(v / 0.26 * 6.0) / 6.0
		for i in 16:
			var a := TAU * (i + 0.5) / 16.0
			var d := Vector2(cos(a), sin(a))
			var edge := b.get_center() + Vector2(d.x * (b.size.x * 0.5 + 10.0), d.y * (b.size.y * 0.5 + 5.0))
			var far := (10.0 + 12.0 * fposmod(sin(i * 2.7 * 12.9898) * 43758.5453, 1.0)) * k
			var n := int(7.0 * (1.0 - k)) + 1
			for j in n:
				var q := edge + d * (far + j * 2.0)
				draw_rect(Rect2(floorf(q.x - 1), floorf(q.y - 1), 2, 2), Color.WHITE if j < n / 2 else Color("ffd84a"))

## テレビ（1ドット=2px。座標は部屋の 640×360 ドット）。落ちる・傾く・アンテナが揺れる・ほこり。
class Television:
	extends Control
	const BOX := Rect2(152, 88, 330, 200)
	## 高さ（ドット。0=台の上）・傾き（ドット。＋=左が上がる）・落ちている速さの線 0〜1・着地からの秒・電源。
	var height := -300.0
	var tilt := 0
	var fall := 0.0
	var landed := -1.0
	var powered := false
	## アンテナの先（根元からの横・縦）。
	var antenna := Vector2(62, 62)
	## 落ちた時の揺れと傾きを、着地からの秒で決める。
	func pose(since_land: float, fall_k: float) -> float:
		landed = since_land
		tilt = 0
		var shake := 0.0
		if since_land < 0.0:
			height = lerpf(-300.0, 0.0, fall_k * fall_k)
			fall = fall_k
			antenna = Vector2(34, 80)
			return shake
		fall = 0.0
		height = 0.0
		# 2回弾む（左が上がる → 右が少し上がる → 落ち着く）
		if since_land >= 0.04 and since_land < 0.20:
			var u := (since_land - 0.04) / 0.16
			height = -12.0 * 4.0 * u * (1.0 - u)
			tilt = int(roundf(4.0 * sin(PI * u)))
		elif since_land >= 0.20 and since_land < 0.30:
			var u := (since_land - 0.20) / 0.10
			height = -3.0 * 4.0 * u * (1.0 - u)
			tilt = -int(roundf(2.0 * sin(PI * u)))
		var wobble := exp(-since_land / 0.16) * cos(since_land * TAU * 7.0)
		antenna = Vector2(62.0 + 24.0 * wobble, 62.0 - 34.0 * wobble)
		for q in [[0.03, 12.0], [0.06, -8.0], [0.09, 6.0], [0.12, -4.0], [0.15, 2.0]]:
			if since_land < float(q[0]):
				shake = float(q[1])
				break
		return shake
	func _dot(x: float, y: float, w: float, h: float, c: Color) -> void:
		draw_rect(Rect2(roundf(x) * 2.0, roundf(y) * 2.0, roundf(w) * 2.0, roundf(h) * 2.0), c)
	func _draw() -> void:
		var y := roundf(height)
		# 台に落ちる影（近づくほど広く濃い）
		var near := clampf(1.0 + height / 190.0, 0.0, 1.0)
		if near > 0.0:
			var w := roundf(lerpf(80.0, 322.0, near) / 4.0) * 4.0
			_dot(316 - w * 0.5, 284, w, 4, Color(0.04, 0.02, 0.05, ceilf(near * 4.0) / 4.0 * 0.75))
		if fall > 0.0:
			for l in [[170, 60, 0], [206, 90, 14], [262, 50, 6], [352, 70, 10], [410, 96, 2], [462, 56, 12]]:
				var length := float(l[1]) * fall
				_dot(l[0], 90 + y - 8 - l[2] - length, 2, length, Color(0.55, 0.6, 0.85, 0.35 * fall))
		# アンテナ（根元は本体と一緒に動く）
		var root := y - roundf(tilt * 0.55)
		for side: int in [-1, 1]:
			var base := Vector2(297 if side < 0 else 314, 92 + root)
			var n := int(maxf(absf(antenna.x), absf(antenna.y)))
			for i in range(n + 1):
				var f := float(i) / n
				_dot(base.x + side * antenna.x * f, base.y - antenna.y * f, 2, 2, Color("8a90a8"))
			_dot(base.x + side * antenna.x - 2, base.y - antenna.y - 2, 5, 5, Color("c8cede"))
		# 本体: 傾きは縦の帯ごとに1ドットずつずらす（回さない。ドットの格子を保つ）
		var steps := absi(tilt) + 1
		var row := BOX.size.y if powered else 0.0
		for i in range(steps):
			var x0 := floorf(BOX.size.x * i / steps)
			var x1 := floorf(BOX.size.x * (i + 1) / steps)
			var up := 0 if tilt == 0 else ((absi(tilt) - i) if tilt > 0 else i)
			draw_texture_rect_region(TV, Rect2((BOX.position.x + x0) * 2.0, (BOX.position.y + y - up) * 2.0, (x1 - x0) * 2.0, BOX.size.y * 2.0),
				Rect2(x0, row, x1 - x0, BOX.size.y))
		if landed >= 0.0 and landed < 0.6:
			_dust()
	## 着地のほこりと、角の衝撃の線。
	func _dust() -> void:
		for side: int in [-1, 1]:
			var bx := 154.0 if side < 0 else 478.0
			if landed < 0.07:
				for l in [[6, 0, 14, 2], [5, -8, 10, 2], [4, 7, 8, 2]]:
					_dot(bx + side * l[0] - (l[2] if side < 0 else 0), 280 + l[1], l[2], l[3], Color("e8ecff"))
			for i in range(14):
				var h := fposmod(sin((i + 1) * 12.9898 + side * 4.1) * 43758.5453, 1.0)
				var u := landed / (0.30 + 0.26 * h)
				if u >= 1.0:
					continue
				var e := 1.0 - pow(1.0 - u, 2.5)
				var px := bx + side * (4.0 + e * (12.0 + 74.0 * fposmod(h * 7.3, 1.0)))
				var py := 283.0 - e * (4.0 + 30.0 * fposmod(h * 3.7, 1.0)) + u * u * 6.0
				var r := roundf(lerpf(15.0, 4.0, u) * (0.7 + 0.5 * h))
				var c := Color("8c88a4") if i % 3 == 0 else Color("5c5874")
				c.a = 1.0 if u < 0.6 else 0.5
				_dot(px - r * 0.5, py - r * 0.5 + 1, r, r - 2, c)
				_dot(px - r * 0.5 + 1, py - r * 0.5, r - 2, r, c)

var _on_closed: Callable
var _age := 0.0
var _called := false
var _released := false
var _open := -1.0          # 登場が始まってからの秒（-1=まだ）
var _hold := 0.0
## 選んだ絵の名前・看板の板の場所・枠の色・読んでいる途中のファイル。
var picture_id := ""
var _board := Rect2()
var _edge: Array
var _loading: Array[String] = []
var _loaded: Array[Texture2D] = []
var _close_rect: ColorRect
var _close_material: ShaderMaterial
var _rect: ColorRect
var _material: ShaderMaterial
var _viewport: SubViewport
var _title: Title
var _tv: Television
var _frame: Control
var _window := Rect2()
var _audio: Node
var _played := {}
var _mouse_mode := -1

## host の下に作って始める。前の画面がまだ出ているフレームで呼ぶ。on_closed はテレビの前で止まった所で1回だけ呼ぶ。
static func start(host: Node, on_closed: Callable) -> CanvasLayer:
	var layer: CanvasLayer = load("res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd").new()
	layer._on_closed = on_closed
	host.add_child(layer)
	return layer

## 夜の絵を出す時刻か（PC の時計の時。18時〜翌4時台が夜）。
static func is_night(hour: int) -> bool:
	return hour >= 18 or hour < 5

func _init() -> void:
	layer = 41
	add_to_group(ScreenClose.GROUP)
	var night := is_night(int(Time.get_datetime_dict_from_system().hour)) if Pictures.forced_time.is_empty() else Pictures.forced_time == "night"
	picture_id = Pictures.draw_next()
	_board = Pictures.board(picture_id)
	_edge = Pictures.edge(picture_id, night)
	_request_picture(Pictures.paths(picture_id, night))
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(320, 180)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_title = Title.new()
	_title.board = _board
	_title.size = Vector2(320, 180)
	_viewport.add_child(_title)
	add_child(_viewport)
	# 部屋と題の画面。閉じている間は 2×2 px だけ描いておく（初めて描く時の準備を、部屋が見える前に済ませる）
	_rect = ColorRect.new()
	_rect.name = "TvEntryRect"
	_rect.size = Vector2(2, 2)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect.material = _material
	add_child(_rect)
	_tv = Television.new()
	_tv.visible = false
	_frame = Control.new()
	_frame.draw.connect(_draw_frame)
	for c in [_tv, _frame]:
		c.size = SCREEN
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(c)
	# 今の画面が閉じる所（rbm_screen_close.gd と同じ絵）。入力を止める板も兼ねる
	_close_rect = ScreenClose.Blocker.new()
	_close_rect.name = "ScreenCloseRect"
	_close_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_rect.focus_mode = Control.FOCUS_ALL
	_close_rect.size = SCREEN
	_close_material = ShaderMaterial.new()
	_close_material.shader = ScreenClose.SHADER
	_close_rect.material = _close_material
	add_child(_close_rect)
	_audio = Audio.new()
	add_child(_audio)

func _ready() -> void:
	_material.set_shader_parameter("title_tex", _viewport.get_texture())
	_material.set_shader_parameter("room_tex", ROOM)
	_material.set_shader_parameter("cover_top", _rgb(_edge[2]))
	_material.set_shader_parameter("cover_bottom", _rgb(_edge[3]))
	_close_material.set_shader_parameter("screen_scale", get_viewport().get_final_transform().get_scale())
	_close_rect.grab_focus()
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_apply()

func _exit_tree() -> void:
	_take_picture()
	if _mouse_mode >= 0:
		Input.mouse_mode = _mouse_mode as Input.MouseMode
		_mouse_mode = -1

## 選んだ1枚だけを裏で読む（題の画面が映るまで1秒以上ある）。画面の無い実行（テスト）ではその場で読む。
func _request_picture(files: Array[String]) -> void:
	for path in files:
		if DisplayServer.get_name() != "headless" and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_loading.append(path)
		else:
			_loaded.append(load(path) as Texture2D)

## 読み終わった絵を受け取る（まだなら待つ）。途中で外れた時も、読みかけを残さないために呼ぶ。
func _take_picture() -> void:
	for path in _loading:
		_loaded.append(ResourceLoader.load_threaded_get(path) as Texture2D)
	_loading.clear()
	if _loaded.size() == 2 and _title.sheet == null:
		_title.sheet = _loaded[0]
		_title.plate = _loaded[1]
		_title.queue_redraw()

## 登場をまだ始めないでほしいか（看板が押され、画面の中へ入り終わるまで）。
func holds_intro() -> bool:
	return _called and _age < T_READY

## 登場が始まった（または登場を出さないと決まった）時に呼ばれる。看板が開いて戦闘が見え、開き終わったら自分で外れる。
## 戦闘を始める前に呼ばれた時は、すぐ外れる。
func release() -> void:
	if not _called:
		queue_free()
	_released = true

func _process(delta: float) -> void:
	_audio.advance(delta)
	var dt := minf(delta, MAX_STEP)
	_age += dt
	if _released and _age >= T_READY:
		_open = maxf(_open, 0.0) + dt
		if _open >= OPEN_WAIT + OPEN_TIME:
			queue_free()
			return
	_apply()
	if _age >= T_HOLD and not _called:
		_called = true
		if _on_closed.is_valid():
			_on_closed.call()
		# 戦闘の画面が出て、フォーカスが動いていたら戻す
		if _close_rect.is_inside_tree() and not _released:
			_close_rect.grab_focus()
	if _age >= T_READY and not _released:
		_hold += delta
		if _hold >= HOLD_LIMIT:
			release()

func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _params(values: Dictionary) -> void:
	for key in values:
		_material.set_shader_parameter(key, values[key])

func _cue(at: float, key: String) -> void:
	if _age >= at and not _played.has(key):
		_played[key] = true
		_audio.play(key, float(SOUNDS[key]))

func _apply() -> void:
	for cue in [[0.0, "enc:crt_off"], [T_FALL - 0.02, "enc:tv_fall"], [T_LAND, "enc:tv_land"], [T_ON - 0.02, "enc:tv_on"], [T_DIVE, "enc:tv_dive"],
			[T_PRESS, "enc:game_start"]]:
		_cue(cue[0], cue[1])
	_params({"time": _age})
	if _age < T_CLOSE:
		_close_material.set_shader_parameter("closing", clampf(_age / T_CLOSE, 0.0, 1.0))
		return
	if _rect.size != SCREEN:
		_rect.size = SCREEN
		# 閉じ終わった後は、入力を止める板としてだけ残す
		_close_rect.material = null
		_close_rect.color = Color(0, 0, 0, 0)
	_title.shown = _age - T_ON
	_title.press = _age - T_PRESS if _age >= T_PRESS else -1.0
	_title.queue_redraw()
	if _age < T_READY:
		_apply_room()
	else:
		_apply_title()

func _apply_room() -> void:
	var light := ceilf(clampf((_age - T_CLOSE) / 0.14, 0.05, 1.0) * 4.0) / 4.0 * 0.80
	var shake := _tv.pose(_age - T_LAND, clampf((_age - T_FALL) / (T_LAND - T_FALL), 0.0, 1.0))
	var on := clampf((_age - T_ON) / 0.22, 0.0, 1.0)
	var noise := 0.0
	if _title.sheet == null and _age >= T_ON - 0.15:
		_take_picture()
	if on > 0.0:
		light = 0.80 + 0.20 * ceilf(on * 3.0) / 3.0
		noise = 1.0 - smoothstep(T_ON + 0.06, T_ON + 0.26, _age)
	# 枠が収まる近さまで寄って止まり、看板が押された後で画面の中へ入る（動きは 2px の格子）
	var near := smoothstep(T_NEAR, T_HOLD, _age)
	var z := pow(clampf((_age - T_DIVE) / (T_READY - T_DIVE), 0.0, 1.0), 2.0)
	var from := Rect2(TV_SCREEN.position.lerp(TV_NEAR.position, near), TV_SCREEN.size.lerp(TV_NEAR.size, near))
	var w := Rect2(from.position.lerp(Vector2.ZERO, z), from.size.lerp(SCREEN, z))
	w = Rect2((w.position / 2.0).round() * 2.0, (w.size / 2.0).round() * 2.0)
	var zoom := w.size.x / TV_SCREEN.size.x
	var at := w.position - TV_SCREEN.position * zoom + Vector2(0, shake)
	_tv.visible = true
	_tv.position = at
	_tv.scale = Vector2(zoom, zoom)
	_tv.powered = on > 0.0
	_tv.modulate = Color(light, light, light) if light < 1.0 else Color.WHITE
	_tv.queue_redraw()
	_params({"mode": 0, "room_at": at, "zoom": zoom, "light": light, "hole": Vector4(w.position.x, w.position.y + shake, w.size.x, w.size.y),
		"on": on, "noise": maxf(noise, 0.02 * (1.0 - near)), "glass": 1.0 - z})

func _apply_title() -> void:
	if _tv.visible:
		_tv.visible = false
	# 看板の板が、そのまま開いて戦闘になる（7段階。枠は 4px の格子）
	var k := clampf((_open - OPEN_WAIT) / OPEN_TIME, 0.0, 1.0) if _open >= 0.0 else 0.0
	var s := pow(ceilf(k * 7.0) / 7.0, 1.4)
	var from := Rect2(_board.position * 4.0, _board.size * 4.0)
	var p0 := (from.position.lerp(Vector2(-12, -12), s) / 4.0).round() * 4.0
	var p1 := (from.end.lerp(SCREEN + Vector2(12, 12), s) / 4.0).round() * 4.0
	_window = Rect2(p0, p1 - p0) if k > 0.0 else Rect2()
	_params({"mode": 1, "show_battle": k > 0.0, "win": Vector4(p0.x, p0.y, p1.x - p0.x, p1.y - p0.y),
		"cover": 1.0 - ceilf(clampf((k - 0.02) / 0.5, 0.0, 1.0) * 4.0) / 4.0, "back": 1.0 - 0.75 * ceilf(k * 4.0) / 4.0})
	_frame.queue_redraw()

## 開いていく看板の枠。
func _draw_frame() -> void:
	if _window.size.x <= 0.0 or _window.size.x >= SCREEN.x + 20.0:
		return
	var e: Array = _edge
	for ring in [[4.0, e[0]], [2.0, e[0]], [0.0, e[1]], [-2.0, e[1]], [-4.0, e[2]], [-6.0, e[2]], [-8.0, e[3]], [-10.0, e[0]]]:
		var r := _window.grow(ring[0])
		var c: Color = ring[1]
		_frame.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), c)
		_frame.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), c)
		_frame.draw_rect(Rect2(r.position, Vector2(2, r.size.y)), c)
		_frame.draw_rect(Rect2(r.end.x - 2, r.position.y, 2, r.size.y), c)
