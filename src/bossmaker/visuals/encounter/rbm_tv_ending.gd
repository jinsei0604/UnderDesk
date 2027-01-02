extends Control
## 挑戦の戦闘の終わり「テレビのエンディング」（表示専用。2026-12-17 ユーザーが動画で決めた案B、字は候補3番）。
## 勝ち: 戦場に VICTORY!（rbm_victory_banner.gd が draw_victory() で描く）→ 戦闘の画面がテレビの中へ引いていく → 夜明けの丘に立つ味方の絵
##   → CLEAR → 青い窓に「○○を たおした！」・撃破ターン・クリアタイム → メニュー。
## 負け: 倒れた味方（rbm_fallen_allies.gd）→ 画面が赤黒く沈む → テレビの中へ → 赤い月とボスの影 → GAME OVER → 窓 → メニュー。
## - 挑戦への入り（rbm_tv_entry.gd）と同じ部屋・同じ木のテレビ（2026-12-23 ユーザー「新しい木のテレビに合わせる」）。ゲームの中から、作る場所へ
##   戻ってくる（クリアチェックとテストバトルには出さない）。部屋は立体を先に描いておいたコマ画像（rbm_insert_plates.gd の plates_end_*.res）。
##   作る道具: prototypes/cassette_world_2026-12-21/tools/bake_ending_plates.gd（引く動き pull_scale() と終わりの絵を変えたら作り直す）。
## - 結果の画面（rbm_battle_result_panel.gd の STYLE_TV）の子。start() で始まり、stop() で元の画面へ戻す。押さなくても最後まで進む。
## - 絵は 640×360 の小さな画面に描く（終わりの絵の1ドット = その2px）。木のテレビの画面は縦が長いので、背景だけ上下に36pxずつ足してある（FULL）。
##   ボタンは本物（呼び出し元の物）を窓の行の上に透明で置き、
##   字と「▶」だけをテレビの絵の中に描く。
## - 素材は戦闘中に裏で読む（request()・advance_warm()）。戦闘の状態・乱数・保存データは読むだけ。

const Entry := preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd")
const Letters := preload("res://src/bossmaker/visuals/encounter/rbm_ending_letters.gd")
const Fallen := preload("res://src/bossmaker/visuals/encounter/rbm_fallen_allies.gd")
const Audio := preload("res://src/bossmaker/visuals/encounter/rbm_encounter_audio.gd")
const Px := preload("res://src/bossmaker/rbm_battle_hud_pixel.gd")
const SHADER := preload("res://src/bossmaker/visuals/encounter/rbm_tv_ending.gdshader")
const SHADE_SHADER := preload("res://src/bossmaker/visuals/encounter/rbm_tv_ending_shade.gdshader")
const Heart := preload("res://src/bossmaker/social/rbm_heart.gd")
const UiSound := preload("res://src/bossmaker/rbm_audio.gd")
const FOLDER := "res://assets_bossmaker/ui/ending_tv/"
## いいねの窓（2027-01-01）: ほかの人の公開ボスに挑戦した後だけ、メニューの窓のすぐ上に出る。押すとハートが赤くなる。もう一度押すと取り消し。
const LIKE_HEIGHT := 42.0
const LIKE_GAP := 6.0
## 音（スクリプトを読む時に読み終える）。値は RBMEncounterAudio の音量（-9dB + 値）。ユーザーが動画で承認した大きさ。
const SOUNDS := {
	"enc:end_win": 3.0, "enc:end_lose": -4.7, "enc:end_fall": 0.0, "enc:end_pull": -2.0, "enc:end_window": -6.0, "enc:end_type": -8.0,
	"enc:end_count": -10.0, "enc:end_set": -8.0, "enc:end_clear0": -4.0, "enc:end_clear1": -4.0, "enc:end_clear2": -4.0,
	"enc:end_clear3": -4.0, "enc:end_clear4": -4.0,
}
const SOUND_FILES := [
	preload("res://assets_bossmaker/audio/encounter/end_win.wav"), preload("res://assets_bossmaker/audio/encounter/end_lose.wav"),
	preload("res://assets_bossmaker/audio/encounter/end_fall.wav"), preload("res://assets_bossmaker/audio/encounter/end_pull.wav"),
	preload("res://assets_bossmaker/audio/encounter/end_window.wav"), preload("res://assets_bossmaker/audio/encounter/end_type.wav"),
	preload("res://assets_bossmaker/audio/encounter/end_count.wav"), preload("res://assets_bossmaker/audio/encounter/end_set.wav"),
	preload("res://assets_bossmaker/audio/encounter/end_clear0.wav"), preload("res://assets_bossmaker/audio/encounter/end_clear1.wav"),
	preload("res://assets_bossmaker/audio/encounter/end_clear2.wav"), preload("res://assets_bossmaker/audio/encounter/end_clear3.wav"),
	preload("res://assets_bossmaker/audio/encounter/end_clear4.wav"),
]

# ---------------------------------------------------------------------------
# 時刻（秒）。長さはユーザーが動画で承認した値。勝ちは VICTORY! の1文字目から、負けは最後の攻撃の演出が終わった時から数える。

## VICTORY! の1字ずつが出る時刻（end_win.wav の8つの音と同じ）。SURVIVED! は9字なので、終わりの2音の間に1字はさむ。
const HITS := [0.0, 0.11, 0.22, 0.33, 0.50, 0.67, 0.84, 1.06]
const HITS_SURVIVED := [0.0, 0.11, 0.22, 0.33, 0.50, 0.67, 0.84, 0.95, 1.06]
const VICTORY_SHINE := 1.14
const VICTORY_TWINKLE := 1.5
## テレビの中へ引き始める・引く長さ・絵に替わる（引き終わって 0.10 秒後から6段）。
const PULL_WON := 2.30
const PULL_LOST := 1.10
const PULL_TIME := 0.46
const SWAP_WAIT := 0.10
const SWAP_STEP := 0.06
const SWAP_END := PULL_TIME + SWAP_WAIT + SWAP_STEP * 6.0
## 引く間の部屋のコマの数（60コマ/秒で PULL_TIME を過ぎるまで）。
const PULL_FRAMES := 29
const CLEAR_AT := 3.62
const CLEAR_STEP := 0.12
const WINDOW_WON := CLEAR_AT + 0.95
const OVER_AT := PULL_LOST + PULL_TIME + 0.95
const OVER_STEP := 0.12
const LOSE_JINGLE_AT := PULL_LOST + 0.75
const WINDOW_LOST := OVER_AT + 1.35
const WINDOW_OPEN := 0.15
const TYPE_AT := 0.18
const TYPE_WON := 0.045
const TYPE_LOST := 0.07
## 戦闘の情報（HUD）が消える長さ。
const HUD_FADE := 0.25
const MAX_STEP := 0.05

# ---------------------------------------------------------------------------
# 場所

const SCREEN := Vector2(1280, 720)
## 終わりの絵を描く小さな画面と、テレビに映った時の倍率・場所。
const VIEW := Vector2(640, 360)
const VIEW_SCALE := 1.5
const PICTURE := Rect2(160, 90, 960, 540)
## 上下に足した背景も入れた大きさと、上に足した分。
const FULL := Vector2(640, 432)
const ABOVE := 36.0
## 部屋の1単位（約10cm）のドット数: テレビの画面が横いっぱいの時と、離れて止まった時（差し込む場面の近づいた所と同じ）。
const SCALE_FULL := 1280.0 / (4.0 * 2.62)
const SCALE_NEAR := 960.0 / (4.0 * 2.62)
const PLATE_PATH := "res://assets_bossmaker/ui/entry_cassette/plates_end_%s.res"
## 戦場の VICTORY!（1ドット=6px）の中央と上端。
const VICTORY_U := 6.0
const VICTORY_AT := Vector2(640, 60)
## 絵の中の字（1ドット=2px、320×180 のドット）の上端。
## CLEAR / GAME OVER の置き方（640×360 の座標）: 1ドットの px・字の上の端。横は絵の真ん中。
const CLEAR_U := 4.0
const CLEAR_TOP := 34.0
const OVER_U := 3.0
const OVER_TOP := 18.0
const MESSAGE_LEFT := 12.0
const MENU_RIGHT := 628.0
const MENU_WIDTH := 212.0
const WINDOW_GAP := 8.0
const TOP_WON := 262.0
const HEIGHT_WON := 92.0
const PITCH_WON := 40.0
const TOP_LOST := 274.0
const HEIGHT_LOST := 80.0
const PITCH_LOST := 35.0
const PADDING := 18.0
const ROW_TEXT_X := 48.0
## 文が1行に収まらない時（小さな字で2行＋数字の行）の、最初の行と行の間。
const SMALL_TOP := 22.0
const SMALL_PITCH := 20.0

## 勝ちの絵の味方の場所（人数ごと）と、負けの絵の倒れた味方の場所（320×180 のドット）。
const STAND_X := [[160], [146, 176], [132, 160, 188], [116, 144, 172, 200]]
const FALLEN_X := [[160], [104, 216], [74, 160, 246], [56, 108, 212, 264]]
const GROUND_TOP := 118.0

static var _victory_letters := {}

var t := 0.0
var won := true
var survival := false
## 出している情報（start() の ctx。rbm_battle_result_panel.gd の context_for()）。
var info := {}
var _on := false
var _with_victory := false
var _built := false
var _menu_ready := false
var _like: Button
var _like_rect := Rect2()
var _liked := false
var _like_t := -1.0
var _menu_count := 0
signal like_toggled(on: bool)
var _buttons: Array[Button] = []
var _message := PackedStringArray()
var _message_small := false
var _message_text := ""
var _delay := 0.0             # 長い文で、打ち終わるまで後の行を遅らせる秒
var _menu_rect := Rect2()
var _box := Rect2()
var _tex := {}
var _loading: Array[String] = []
var _wanted: Array[String] = []
var _fired := {}
var _hud: Control
var _clear: Array = []
var word_u := 0.0
var word_top := 0.0
var _over: Array = []
var _shade: ColorRect
var _shade_copy: BackBufferCopy
var _victory: Control
var _copy: BackBufferCopy
var _rect: ColorRect
## 部屋のコマ画像（朝・夜はこの戦闘に入った時の物）と、止まった所の部屋（[赤い月の光, 朝日の光]）。
var _plate_path := ""
var _stream := Entry.PlateStream.new()
var _lit: Array[ImageTexture] = []
var _viewport: SubViewport
var _picture: Control
var _se: Node
var _jingle: Node
var _gpu_warm: SubViewport
var _gpu_frames := 0

func _init() -> void:
	name = "TvEnding"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)

# ---------------------------------------------------------------------------
# VICTORY!（戦場の上。始まりは rbm_victory_banner.gd、テレビの中へ引く間はこの部品が描く）

static func victory_letters(for_survival: bool) -> Array:
	var word := "SURVIVED!" if for_survival else "VICTORY!"
	if not _victory_letters.has(word):
		_victory_letters[word] = Letters.row(word, Letters.BLUE, 0, 0)
	return _victory_letters[word]

static func draw_victory(c: CanvasItem, age: float, for_survival: bool) -> void:
	if age < 0.0:
		return
	var list := victory_letters(for_survival)
	var hits: Array = HITS_SURVIVED if for_survival else HITS
	c.draw_set_transform(VICTORY_AT)
	for i in list.size():
		Letters.coin(c, list[i], age - hits[i], VICTORY_U)
	Letters.shine(c, list, age - VICTORY_SHINE, 0.55, VICTORY_U)
	Letters.twinkle(c, list, age - VICTORY_TWINKLE, VICTORY_U)
	c.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------------------
# 素材の用意（戦闘中に裏で少しずつ）

static func picture_paths(boss_asset: String, party: Array, for_won: bool) -> Array[String]:
	var out: Array[String] = []
	if for_won:
		out.append(FOLDER + "win.png")
	else:
		out.append_array([FOLDER + "lose.png", FOLDER + "ground.png"])
		if not boss_asset.is_empty():
			out.append(FOLDER + "boss_%s.png" % boss_asset)
	for id in party:
		out.append(FOLDER + ("stand_%s.png" if for_won else "fallen_%s.png") % str(id))
	return out

## この戦闘で使う絵を、裏で読み始める（勝ち負けの両方・覚醒するボスは覚醒後も）。画面の無い実行（テスト）では start() で読む。
func request(boss_assets: Array, party: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _plate_path.is_empty():
		_plate_path = plate_path()
		ResourceLoader.load_threaded_request(_plate_path)
	_wanted.append_array(picture_paths("", party, true))
	for b in boss_assets:
		_wanted.append_array(picture_paths(str(b), party, false))

## 用意を1つ進める（毎フレーム呼ぶ。1フレームに1つだけ）。残りがあれば true。
func advance_warm() -> bool:
	while not _wanted.is_empty():
		var path: String = _wanted.pop_back()
		if _tex.has(path) or _loading.has(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_loading.append(path)
		return true
	if not _built:
		_build()
		return true
	for word in [false, true]:
		if not _victory_letters.has("SURVIVED!" if word else "VICTORY!"):
			victory_letters(word)
			return true
	if _clear.is_empty():
		_clear = Letters.row("CLEAR", Letters.BLUE, 0, 0)
		return true
	if _over.is_empty():
		_over = Letters.row("GAME OVER", Letters.RED, 0, 0, true)
		return true
	for path in _loading:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_tex[path] = ResourceLoader.load_threaded_get(path) as Texture2D
			_loading.erase(path)
			return true
	if not _plate_path.is_empty() and _lit.size() < 2:
		if _stream.plates != null:
			_light_room()
		elif ResourceLoader.load_threaded_get_status(_plate_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_take_plates()
		return true
	if is_instance_valid(_gpu_warm):
		# 2つのシェーダーを小さな画面で先に描いておく（テレビへ引き始めるコマで作らせない）
		_gpu_frames += 1
		if _gpu_frames >= 4:
			_gpu_warm.queue_free()
			_gpu_warm = null
		return true
	return not _loading.is_empty()

func _texture(path: String) -> Texture2D:
	if not _tex.has(path):
		if _loading.has(path):
			_tex[path] = ResourceLoader.load_threaded_get(path) as Texture2D
			_loading.erase(path)
		else:
			_tex[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[path]

func _exit_tree() -> void:
	for path in _loading:
		ResourceLoader.load_threaded_get(path)
	_loading.clear()
	if not _plate_path.is_empty() and _stream.plates == null:
		ResourceLoader.load_threaded_get(_plate_path)
		_plate_path = ""
	_stream.finish()

static func plate_path() -> String:
	return PLATE_PATH % ("night" if Entry._night_now() else "day")

## 部屋のコマ画像を受け取る（まだなら待つ）。最初の数コマは、引き始める前に開いておく。
func _take_plates() -> void:
	if _stream.plates != null:
		return
	if _plate_path.is_empty():
		_plate_path = plate_path()
		_stream.plates = load(_plate_path)
	else:
		_stream.plates = ResourceLoader.load_threaded_get(_plate_path)
	_stream.show(0, DisplayServer.get_name() != "headless")

## 止まった所の部屋を1枚開く（勝ち・負けの2枚で終わり）。
func _light_room() -> void:
	var image: Image = _stream.plates.decode(PULL_FRAMES + (1 if _lit.is_empty() else 0))
	image.convert(Image.FORMAT_RGBA8)
	_lit.append(ImageTexture.create_from_image(image))

func _build() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade_copy = _back_copy()
	_shade = _screen_rect(SHADE_SHADER)
	_victory = _layer(_draw_victory_layer)
	_copy = _back_copy()
	_rect = _screen_rect(SHADER)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(FULL)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_viewport)
	_picture = Control.new()
	_picture.position = Vector2(0, ABOVE)
	_picture.size = VIEW
	_picture.draw.connect(_draw_picture)
	_viewport.add_child(_picture)
	(_rect.material as ShaderMaterial).set_shader_parameter("picture_tex", _viewport.get_texture())
	_se = Audio.new()
	_jingle = Audio.new()
	add_child(_se)
	add_child(_jingle)
	_se.hold(SOUNDS.keys())
	_jingle.hold(["enc:end_win", "enc:end_lose"])
	if DisplayServer.get_name() != "headless":
		_gpu_warm = SubViewport.new()
		_gpu_warm.size = Vector2i(16, 16)
		_gpu_warm.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for shader in [SHADE_SHADER, SHADER]:
			var r := ColorRect.new()
			r.size = Vector2(16, 16)
			r.material = ShaderMaterial.new()
			(r.material as ShaderMaterial).shader = shader
			_gpu_warm.add_child(r)
		add_child(_gpu_warm)

## この下のシェーダーが、ここまでに描いた画面を読めるようにする。
func _back_copy() -> BackBufferCopy:
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.visible = false
	add_child(copy)
	return copy

func _screen_rect(shader: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.size = SCREEN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	var m := ShaderMaterial.new()
	m.shader = shader
	r.material = m
	add_child(r)
	return r

func _layer(draw_fn: Callable) -> Control:
	var c := Control.new()
	c.size = SCREEN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw.connect(draw_fn)
	add_child(c)
	return c

# ---------------------------------------------------------------------------
# 始める・終える

## ctx: context_for() の形。victory_age（VICTORY! が出てからの秒。戦場の VICTORY! を出していない時は -1）・boss_at（ボスの体の真ん中）・hud。
func start(ctx: Dictionary, buttons: Array[Button]) -> void:
	_build()
	info = ctx
	won = bool(ctx.get("won", false))
	survival = won and bool(ctx.get("survival", false))
	_with_victory = won and float(ctx.get("victory_age", -1.0)) >= 0.0
	t = (float(ctx.victory_age) if _with_victory else PULL_WON) if won else 0.0
	_fired.clear()
	_menu_ready = false
	_on = true
	if won and _clear.is_empty():
		_clear = Letters.row("CLEAR", Letters.BLUE, 0, 0)
	if not won and _over.is_empty():
		_over = Letters.row("GAME OVER", Letters.RED, 0, 0, true)
	for path in picture_paths(str(ctx.get("boss_asset", "")), ctx.get("party", []), won):
		_texture(path)
	_take_plates()
	while _lit.size() < 2:
		_light_room()
	(_rect.material as ShaderMaterial).set_shader_parameter("lit_tex", _lit[1 if won else 0])
	_hud = ctx.get("hud", null)
	word_u = CLEAR_U if won else OVER_U
	word_top = CLEAR_TOP if won else OVER_TOP
	_lay_out(buttons)
	(_shade.material as ShaderMaterial).set_shader_parameter("spot", Vector2(ctx.get("boss_at", Vector2(800, 400))))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true
	set_process(true)
	if won and not _with_victory:
		_jingle.play("enc:end_win", float(SOUNDS["enc:end_win"]))
	_apply()

func stop() -> void:
	if not _on:
		return
	_on = false
	set_process(false)
	visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# 次の終わりのために、部屋のコマを最初へ戻しておく
	_stream.finish()
	_stream.shown = -1
	_stream.show(0, DisplayServer.get_name() != "headless")
	_se.stop_all()
	_jingle.stop_all()
	_fade_hud(1.0)
	_hud = null
	_enable_buttons(false)
	_buttons.clear()

## 画面が隠れた時（挑戦一覧へ戻った時など）: 音を止め、途中の動きは終わった所まで進めておく。
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _on and not is_visible_in_tree():
		_se.stop_all()
		_jingle.stop_all()
		t = maxf(t, _pull_at() + SWAP_END)

func is_on() -> bool:
	return _on

## メニューが出て、押せるようになったか。
func is_menu_ready() -> bool:
	return _menu_ready

func _pull_at() -> float:
	return PULL_WON if won else PULL_LOST

func _window_at() -> float:
	return WINDOW_WON if won else WINDOW_LOST

func _menu_at() -> float:
	return _window_at() + (2.2 if won else 2.0) + _delay

func _process(delta: float) -> void:
	if not _on or not is_visible_in_tree():
		return
	_se.advance(delta)
	_jingle.advance(delta)
	t += minf(delta, MAX_STEP)
	_apply()

## 今の時刻 t の見た目と音。
func _apply() -> void:
	_play_sounds()
	var pull := _pull_at()
	_fade_hud(1.0 - clampf((t - (pull if won else 0.0)) / HUD_FADE, 0.0, 1.0))
	var shown := not won and t < pull + SWAP_END
	_shade.visible = shown
	_shade_copy.visible = shown
	if shown:
		(_shade.material as ShaderMaterial).set_shader_parameter("k", clampf(floorf(t / 0.17 + 1.0) / 5.0, 0.0, 1.0))
	_victory.visible = _with_victory and t < pull + SWAP_END
	if _victory.visible:
		_victory.queue_redraw()
	var a := t - pull
	for c in [_copy, _rect]:
		c.visible = a >= 0.0
	if a < 0.0:
		return
	_place_tv(a)
	_picture.queue_redraw()
	if not _menu_ready and t >= _menu_at() + WINDOW_OPEN:
		_menu_ready = true
		_enable_buttons(true)

## 引き始めてから a 秒の、部屋の1単位のドット数。戦闘の画面が速く離れ、テレビの枠が収まる所でゆっくり止まる（入りで飛び込んだ時の逆）。
static func pull_scale(a: float) -> float:
	return lerpf(SCALE_FULL, SCALE_NEAR, 1.0 - pow(1.0 - clampf(a / PULL_TIME, 0.0, 1.0), 2.2))

func _place_tv(a: float) -> void:
	var m := _rect.material as ShaderMaterial
	m.set_shader_parameter("swap", clampf(floorf((a - PULL_TIME - SWAP_WAIT) / SWAP_STEP + 0.001) / 6.0, 0.0, 1.0))
	if _copy.visible and a > SWAP_END:
		_copy.visible = false   # 絵に替わった後は、下の戦闘の画面を読まない
	_stream.show(clampi(int(a * 60.0 + 0.001), 0, PULL_FRAMES - 1), DisplayServer.get_name() != "headless")
	# 画面の絵は、今出ている部屋のコマの大きさに合わせる（開くのが遅れても、テレビの枠とずれない）
	var scale_now := pull_scale(maxi(_stream.shown, 0) / 60.0)
	m.set_shader_parameter("plate_tex", _stream.texture)
	m.set_shader_parameter("scale", scale_now)
	m.set_shader_parameter("glass", inverse_lerp(SCALE_FULL, SCALE_NEAR, scale_now))

func _fade_hud(alpha: float) -> void:
	if not is_instance_valid(_hud):
		return
	for c in _hud.get_children():
		if c is Control and not str(c.name) in ["OutcomeDialog", "RestartDialog", "QuitDialog"]:
			(c as Control).modulate.a = alpha if not _on else minf((c as Control).modulate.a, alpha)

# ---------------------------------------------------------------------------
# 音

func _cue(at: float, key: String, node: Node = null) -> void:
	var id := "%s@%.3f" % [key, at]
	if t >= at and not _fired.has(id):
		_fired[id] = true
		(node if node != null else _se).play(key, float(SOUNDS[key]))

func _play_sounds() -> void:
	var pull := _pull_at()
	_cue(pull, "enc:end_pull")
	if won:
		for i in 5:
			_cue(CLEAR_AT + i * CLEAR_STEP, "enc:end_clear%d" % i)
	else:
		_cue(0.0, "enc:end_fall")
		_cue(LOSE_JINGLE_AT, "enc:end_lose", _jingle)
	var s := _window_at()
	if t < s:
		return
	_cue(s, "enc:end_window")
	var per := TYPE_WON if won else TYPE_LOST
	for i in range(0, _message_text.length(), 2):
		if not _message_text[i] in [" ", "　"]:
			_cue(s + TYPE_AT + i * per, "enc:end_type")
	for e in _stats():
		for i in 6:
			_cue(e.at + 0.08 + i * 0.05, "enc:end_count")
		_cue(e.at + 0.40, "enc:end_set")
	_cue(_menu_at(), "enc:end_window")

# ---------------------------------------------------------------------------
# 文・数字・窓の大きさ

## 窓の1行目の文。
func message() -> String:
	if not won:
		return tr("パーティは ぜんめつした……")
	return (tr("%sの もうこうを たえぬいた！") if survival else tr("%sを たおした！")) % str(info.get("boss_name", ""))

## 数字の行: [{label, value（動いている途中の数字から文字を作る関数）, number, at}]
func _stats() -> Array:
	var s := _window_at() + _delay
	var out: Array = []
	var label := tr("倒れたターン")
	if won:
		label = tr("クリアターン") if survival else tr("撃破ターン")
	out.append({"label": label, "number": int(info.get("turns", 0)), "format": func(v: int) -> String: return str(v), "at": s + (1.0 if won else 1.35)})
	if won and float(info.get("clear_seconds", -1.0)) >= 0.0:
		out.append({"label": tr("クリアタイム"), "number": int(round(float(info.clear_seconds))),
			"format": func(v: int) -> String: return "%d:%02d" % [v / 60, v % 60], "at": s + 1.5})
	return out

## 数字の行を「見出し 値」の文字で（テスト・読み上げ用）。
func stat_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for e in _stats():
		out.append("%s %s" % [e.label, e.format.call(e.number)])
	return out

## 幅に収まるように2行までに折る（英語は単語で、日本語は字で。行の頭に「！」などを置かない）。
## 英語の文に日本語の長い名前が入る時など、単語で折ると2行に収まらない文は、名前の途中で折る。
static func wrap_text(text: String, font: Font, font_size: int, width: float) -> PackedStringArray:
	var lines := _wrap(text, font, font_size, width, true)
	return lines if lines.size() <= 2 else _wrap(text, font, font_size, width, false)

static func _wrap(text: String, font: Font, font_size: int, width: float, by_words: bool) -> PackedStringArray:
	var lines := PackedStringArray()
	var rest := text
	while not rest.is_empty():
		var n := rest.length()
		while n > 1 and Px.text_width(font, rest.substr(0, n), font_size) > width:
			n -= 1
		if n < rest.length():
			var space := rest.rfind(" ", n)
			if by_words and space > 0:
				n = space
			else:
				while n > 1 and rest[n] in ["！", "。", "、", "…", "」", "ー", "!", "."]:
					n -= 1
		lines.append(rest.substr(0, n).strip_edges())
		rest = rest.substr(n).strip_edges(true, false)
	return lines

func _lay_out(buttons: Array[Button]) -> void:
	_buttons = buttons
	var menu_w := MENU_WIDTH
	for b in _buttons:
		menu_w = maxf(menu_w, ceilf((ROW_TEXT_X + Px.text_width(Px.jp_regular(), b.tr(b.text), Px.JP_SIZE) + 16.0) / 2.0) * 2.0)
	var top := TOP_WON if won else TOP_LOST
	var height := HEIGHT_WON if won else HEIGHT_LOST
	_menu_rect = Rect2(MENU_RIGHT - menu_w, top, menu_w, height)
	_box = Rect2(MESSAGE_LEFT, top, _menu_rect.position.x - WINDOW_GAP - MESSAGE_LEFT, height)
	_message_text = message()
	var inner := _box.size.x - PADDING * 2.0
	_message = PackedStringArray([_message_text])
	_message_small = Px.text_width(Px.jp_regular(), _message_text, Px.JP_SIZE) > inner
	if _message_small:
		_message = wrap_text(_message_text, Px.small(), Px.SMALL_SIZE, inner)
	var typed_end := TYPE_AT + _message_text.length() * (TYPE_WON if won else TYPE_LOST) + 0.15
	_delay = maxf(0.0, typed_end - (1.0 if won else 1.35))
	var pitch := PITCH_WON if won else PITCH_LOST
	_menu_count = _buttons.size()
	for i in _buttons.size():
		var b := _buttons[i]
		_hide_button_look(b)
		var row := _row_rect(i, pitch)
		b.position = PICTURE.position + row.position * VIEW_SCALE
		b.size = row.size * VIEW_SCALE
	_build_like()
	_enable_buttons(false)

func _build_like() -> void:
	if is_instance_valid(_like):
		_like.queue_free()
	_like = null
	if not bool(info.get("can_like", false)):
		return
	_liked = bool(info.get("liked", false))
	_like_t = -1.0
	_like_rect = Rect2(MENU_RIGHT - MENU_WIDTH, _menu_rect.position.y - LIKE_GAP - LIKE_HEIGHT, MENU_WIDTH, LIKE_HEIGHT)
	_like = Button.new()
	_like.name = "LikeButton"
	_like.text = tr("いいね")
	_like.set_meta("rbm_press_sound", "")
	add_child(_like)
	_hide_button_look(_like)
	_like.position = PICTURE.position + _like_rect.position * VIEW_SCALE
	_like.size = _like_rect.size * VIEW_SCALE
	_like.pressed.connect(toggle_like)
	_buttons.push_front(_like)

func toggle_like() -> void:
	_liked = not _liked
	_like_t = t if _liked else -1.0
	UiSound.for_owner(self).play_sound("desk_stick" if _liked else "desk_peel", -2.0)
	like_toggled.emit(_liked)

func _draw_like() -> void:
	if not is_instance_valid(_like) or not _window(_like_rect, _menu_at()):
		return
	var on := _like.has_focus()
	var row := _like_rect.grow_individual(-12, -6, -12, -6)
	if on:
		_picture.draw_style_box(Px.row_box(Vector4.ZERO), row)
		if fposmod(t - _menu_at(), 0.8) < 0.55:
			_picture.draw_string(Px.digits(), Vector2(_like_rect.position.x + 24.0, _like_rect.get_center().y + 7.0), "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, Px.DIGIT_SIZE, Px.YELLOW)
	var x := _like_rect.position.x + ROW_TEXT_X
	var c := Vector2(x + 11.0, _like_rect.get_center().y)
	var age := t - _like_t if _like_t >= 0.0 else 9.0
	var k := 1.0 + 0.55 * maxf(0.0, 1.0 - age / 0.22) if _liked else 1.0
	Heart.draw(_picture, c / RBMDesktop.K, 11, "plain" if _liked else "line", Vector2(k, k))
	if _liked and age < 0.55:
		for i in 7:
			var a := TAU * i / 7.0 - 0.6
			var far := 34.0 * (1.0 - pow(1.0 - minf(age / 0.5, 1.0), 2.0))
			Heart.draw(_picture, (c + Vector2(cos(a), sin(a) * 0.8) * far) / RBMDesktop.K, 5, "plain", Vector2.ONE, 0.0, Color(1, 1, 1, 1.0 - smoothstep(0.3, 0.55, age)))
	Px.draw_text(_picture, Px.jp_regular(), Vector2(x + 30.0, _like_rect.get_center().y + 9.0), tr("いいね"), Px.JP_SIZE, Px.YELLOW if _liked else (Px.WHITE if on else Px.LIGHT))

## メニューの i 番目の行（640×360 の座標）。
func _row_rect(i: int, pitch: float) -> Rect2:
	var y := roundf((_menu_rect.get_center().y - pitch * _menu_count * 0.5 + pitch * i) / 2.0) * 2.0
	return Rect2(_menu_rect.position.x + 12.0, y + (pitch - 34.0) * 0.5, _menu_rect.size.x - 24.0, 34.0)

## ボタンは押す所だけにする（字はテレビの絵の中に描く。text は読み上げ・テストのためにそのまま残す）。
func _hide_button_look(b: Button) -> void:
	if b.get_meta("tv_ending", false):
		return
	b.set_meta("tv_ending", true)
	var none := StyleBoxEmpty.new()
	b.begin_bulk_theme_override()
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(key, none)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color"]:
		b.add_theme_color_override(key, Color(0, 0, 0, 0))
	b.add_theme_font_size_override("font_size", 16)
	b.end_bulk_theme_override()
	b.clip_text = true
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# マウスを重ねた行に「▶」が移る（クリアチェックのメニューと同じ）
	b.mouse_entered.connect(func():
		if _menu_ready and b.is_visible_in_tree():
			b.grab_focus())

func _enable_buttons(on: bool) -> void:
	for i in _buttons.size():
		var b := _buttons[i]
		if not is_instance_valid(b):
			continue
		b.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
		# 矢印・Tab で、消えている戦闘のボタンへ行かないように、メニューの中だけで回す
		var before := _buttons[posmod(i - 1, _buttons.size())].get_path() if b.is_inside_tree() else NodePath()
		var after := _buttons[(i + 1) % _buttons.size()].get_path() if b.is_inside_tree() else NodePath()
		b.focus_neighbor_top = before
		b.focus_neighbor_left = before
		b.focus_previous = before
		b.focus_neighbor_bottom = after
		b.focus_neighbor_right = after
		b.focus_next = after
	var first := 1 if is_instance_valid(_like) and _buttons.size() > 1 else 0  # 最初に選ぶのは、いつもどおりメニューの1行目
	if on and not _buttons.is_empty() and _buttons[first].is_visible_in_tree():
		_buttons[first].grab_focus()

func selected_row() -> int:
	for i in _buttons.size():
		if is_instance_valid(_buttons[i]) and _buttons[i].has_focus():
			return i
	return 0

# ---------------------------------------------------------------------------
# 描く

func _draw_victory_layer() -> void:
	draw_victory(_victory, t, survival)

## 0〜15（8コマ/秒、2秒で1周）。
func _frame() -> int:
	return int(t * 8.0) % 16

static func _noise(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 4.137) * 43758.5453, 1.0)

## 320×180 のドットの四角。
func _dots(x: float, y: float, w: float, h: float, color: Color) -> void:
	_picture.draw_rect(Rect2(floorf(x) * 2.0, floorf(y) * 2.0, w * 2.0, h * 2.0), color)

func _sprite(path: String, x: float, y: float, flip := false) -> void:
	var tex := _texture(path)
	if tex != null:
		var size := tex.get_size() * 2.0
		_picture.draw_texture_rect(tex, Rect2(floorf(x) * 2.0 , floorf(y) * 2.0, -size.x if flip else size.x, size.y), false)

func _draw_picture() -> void:
	if not _on:
		return
	var frame := _frame()
	var sheet := _texture(FOLDER + ("win.png" if won else "lose.png"))
	if sheet != null:
		_picture.draw_texture_rect_region(sheet, Rect2(Vector2(0, -ABOVE), FULL), Rect2(Vector2(frame % 4, frame / 4) * FULL * 0.5, FULL * 0.5))
	if won:
		_draw_party(frame / 16.0)
		_picture.draw_set_transform(Vector2(VIEW.x * 0.5, word_top))
		for i in _clear.size():
			Letters.coin(_picture, _clear[i], t - CLEAR_AT - i * CLEAR_STEP, word_u)
		Letters.shine(_picture, _clear, t - CLEAR_AT - 0.75, 0.5, word_u)
		Letters.shine(_picture, _clear, t - CLEAR_AT - 4.2, 0.5, word_u)
		Letters.twinkle(_picture, _clear, t - CLEAR_AT - 1.0, word_u)
	else:
		_draw_lost(frame / 16.0)
		var step := int(floorf((t - OVER_AT) / OVER_STEP))
		_picture.draw_set_transform(Vector2(VIEW.x * 0.5, word_top))
		if step >= 0:
			for e in _over:
				Letters.put(_picture, e.steps[step] if step < Letters.DISSOLVE_STEPS else e.tex, e.x, e.y, word_u)
	_picture.draw_set_transform(Vector2.ZERO)
	_draw_message()
	_draw_menu()

## 手前の丘の高さ（win.png の丘と同じ式）。
static func hill(x: float) -> float:
	return 134.0 - 12.0 * exp(-pow((x - 158.0) / 92.0, 2.0)) + 1.2 * sin(x * 0.11)

## 朝日へ向いて立つ味方と、のぼっていく光の粒。
func _draw_party(v: float) -> void:
	var party: Array = info.get("party", [])
	if not party.is_empty():
		var xs: Array = STAND_X[mini(party.size(), 4) - 1]
		for i in mini(party.size(), 4):
			var ground := hill(xs[i])
			for j in 16:
				_dots(xs[i] - 6.0 - j * 2.2, ground + 2.0 + j * 0.8, 10, 1, Color(0.06, 0.03, 0.1, 0.55))
			var path := FOLDER + "stand_%s.png" % str(party[i])
			var tex := _texture(path)
			if tex != null:
				var bob := 1.0 if fposmod(v + i * 0.27, 1.0) < 0.5 else 0.0
				_sprite(path, xs[i] - tex.get_width() / 2.0, int(ground) + 1 - tex.get_height() + bob)
	for i in 22:
		var u := fposmod(_noise(i * 1.9) + v, 1.0)
		_dots(_noise(i * 3.1) * 320.0 + 3.0 * sin(TAU * u + i), 150.0 - u * 70.0, 1, 1, Color(1.0, 0.95, 0.72, 0.9 * sin(PI * u)))

## 月の前に立つボスの影・手前の地面・倒れた味方・火の粉。
func _draw_lost(v: float) -> void:
	var boss_path := FOLDER + "boss_%s.png" % str(info.get("boss_asset", ""))
	var boss := _texture(boss_path)
	if boss != null:
		_sprite(boss_path, 160.0 - boss.get_width() / 2.0, 121.0 - boss.get_height() + (1.0 if 0.5 + 0.5 * sin(TAU * v) > 0.5 else 0.0))
	_sprite(FOLDER + "ground.png", 0, GROUND_TOP)
	var party: Array = info.get("party", [])
	if not party.is_empty():
		var xs: Array = FALLEN_X[mini(party.size(), 4) - 1]
		for i in mini(party.size(), 4):
			var path := FOLDER + "fallen_%s.png" % str(party[i])
			var tex := _texture(path)
			if tex == null:
				continue
			var y := (i % 2) * 3.0
			_dots(xs[i] - tex.get_width() / 2.0 - 1.0, 131.0 + y, tex.get_width() + 2, 2, Color("050208"))
			_sprite(path, xs[i] - tex.get_width() / 2.0, 132.0 + y - tex.get_height(), i >= 2)
	for i in 30:
		var u := fposmod(_noise(i * 1.9) + v, 1.0)
		_dots(_noise(i * 3.1) * 320.0 + 4.0 * sin(TAU * u + i), 150.0 - u * 130.0, 1, 1, Color(Color("ff8a4a") if i % 3 else Color("ffd08a"), 0.9 * (1.0 - u)))

## 青い窓が上下に開く。開き切ったら true。
func _window(rect: Rect2, at: float) -> bool:
	if t < at:
		return false
	var k := ceilf(clampf((t - at) / WINDOW_OPEN, 0.01, 1.0) * 5.0) / 5.0
	var h := maxf(12.0, roundf(rect.size.y * k / 4.0) * 4.0)
	Px.draw_window(_picture.get_canvas_item(), Rect2(rect.position.x, roundf((rect.get_center().y - h * 0.5) / 2.0) * 2.0, rect.size.x, h))
	return k >= 1.0

func _draw_message() -> void:
	var s := _window_at()
	if not _window(_box, s):
		return
	var x := _box.position.x + PADDING
	var left := clampi(int((t - s - TYPE_AT) / (TYPE_WON if won else TYPE_LOST)) + 1, 0, _message_text.length()) if t >= s + TYPE_AT else 0
	var y := _box.position.y + (29.0 if won else 33.0)
	if _message_small:
		y = _box.position.y + SMALL_TOP
	for line in _message:
		Px.draw_text(_picture, Px.small() if _message_small else Px.jp_regular(), Vector2(x, y), line.substr(0, left), Px.SMALL_SIZE if _message_small else Px.JP_SIZE, Px.WHITE)
		left = maxi(0, left - line.length())
		y += SMALL_PITCH
	var stats := _stats()
	for i in stats.size():
		var e: Dictionary = stats[i]
		if t >= e.at:
			# 1行の文の時は元の間（26px）、2行に折った時は残りに詰める
			var base := _box.position.y + (56.0 + 26.0 * i if won else 63.0)
			if _message.size() > 1:
				base = _box.position.y + SMALL_TOP + SMALL_PITCH * (_message.size() + i)
			_draw_stat(e, x, _box.end.x - PADDING, base, _message.size() > 1)

## 「撃破ターン ……… 12」。値は 0.08 秒後から6段で増えて止まる。
func _draw_stat(e: Dictionary, x: float, right: float, y: float, small: bool) -> void:
	var font := Px.small() if small else Px.jp_regular()
	var size := Px.SMALL_SIZE if small else Px.JP_SIZE
	Px.draw_text(_picture, font, Vector2(x, y), e.label, size, Px.SP_CAPTION)
	var age: float = t - float(e.at) - 0.08
	if age < 0.0:
		return
	var value: String = e.format.call(int(e.number * clampf(ceilf(age / 0.05) / 6.0, 0.0, 1.0)))
	var value_font := Px.small() if small else Px.jp()
	var w := Px.text_width(value_font, value, size)
	var q := ceilf((x + Px.text_width(font, e.label, size) + 10.0) / 8.0) * 8.0
	while q < right - w - 10.0:
		_picture.draw_rect(Rect2(q, y - 8.0, 2, 2), Px.DIM)
		q += 8.0
	Px.draw_text(_picture, value_font, Vector2(right - w, y), value, size, Px.YELLOW)

func _draw_menu() -> void:
	var at := _menu_at()
	_draw_like()
	if _buttons.is_empty() or not _window(_menu_rect, at):
		return
	var pitch := PITCH_WON if won else PITCH_LOST
	var selected := selected_row()
	var skip := 1 if is_instance_valid(_like) else 0
	for i in range(skip, _buttons.size()):
		if not is_instance_valid(_buttons[i]):
			continue
		var row := _row_rect(i - skip, pitch)
		var base := row.get_center().y + 9.0
		if i == selected:
			_picture.draw_style_box(Px.row_box(Vector4.ZERO), row)
			if fposmod(t - at, 0.8) < 0.55:
				_picture.draw_string(Px.digits(), Vector2(_menu_rect.position.x + 24.0, roundf((base - 1.0) / 2.0) * 2.0), "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, Px.DIGIT_SIZE, Px.YELLOW)
		Px.draw_text(_picture, Px.jp_regular(), Vector2(_menu_rect.position.x + ROW_TEXT_X, base), _buttons[i].tr(_buttons[i].text), Px.JP_SIZE, Px.WHITE if i == selected else Px.LIGHT)
