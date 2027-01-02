extends RBMDeskFx
## 表の挑戦状を15通全部倒した後で、「裏の箱」のボタンを初めて押した時（2027-01-02 ユーザーが動画で決めた。1回だけ。勝手には始めない）:
##   金の箱がすべってくる → 暗くなって錠前へ寄る → 鍵が来て、差し込まれ、回り、かんぬきが抜け、留め金がはね上がり、ふたのすき間から光があふれる
##   → 上から見た箱にもどってふたが開き、手紙が裏返って出る。
## 錠前と鍵の立体の場面は、先に1コマずつ描いておいた絵（KEY、60コマ/秒）。その場で描くと1コマに約50ミリ秒かかるため。
## 焼く道具は tools/key_scene/（場面の時刻 T・カメラは、ここと同じ物を使う）。
## 曲は流さない（ユーザーの決定。RBMAuthorChallengeEntry.unlocking を聞く RBMGameRoot が止めて、終わったら戻す）。
## ふたが上がり始めてからは、オーケストラの短い音楽（desk_key_open。光があふれる OPEN で一番大きく鳴り、手紙が置かれる時に結ぶ）が鳴り、
## 演出が終わった後も少し響く（ringing()。その間も曲は戻さない）。

const Stage := preload("res://src/bossmaker/author/fx/rbm_letter_stage.gd")
const Reel := preload("res://src/bossmaker/author/fx/rbm_frame_reel.gd")
const SHADER := preload("res://src/bossmaker/author/fx/rbm_frame_reel.gdshader")
const KEY := "res://assets_bossmaker/ui/author/unlock_key.res"
## 金の箱が止まる
const SLIDE := 30.0
## 立体の場面の始まり（T と焼いた絵は、ここから数えたコマ）
const CLOSE_UP := 50.0
## 上から見たふたが開く（はじめから少し開いている）
const LID := Vector2(364, 410)
const PAPER := Vector2(392, 416)
const DONE := 466.0
## 光があふれて、音楽が一番大きく鳴る所と、その音楽が鳴り終わる所（この後に曲が戻る）
const OPEN := 360.0
const HUSH := 590.0
## 立体の場面: 鍵が来る・印を見せる・鍵穴の前へ・半分入る・奥まで・手ごたえ・回りきる・留め金・ふた・光の中で終わる
const T := {
	"come": Vector2(22, 58), "show": 84.0, "go": Vector2(84, 122), "half": Vector2(136, 143), "deep": Vector2(153, 160),
	"try": Vector2(176, 185), "turn": Vector2(200, 217), "pop": 220.0, "lid": Vector2(250, 312), "end": 314.0,
}
const FAR := 282.0
const LENS := 3.0
const DARK := Color(0.016, 0.010, 0.012)
const IVORY := Color("fffbe2")
const PALE := Color("f8df82")
const DEEP := Color("bf8a28")

var _from: Control
var _to: Control
var _paper: Control
var _reel: Reel
var _under: RBMLetterStage
var _close: Screen
var _over: RBMLetterStage
var _cam := Vector3.ZERO
var _tar := Vector3.ZERO

## from = 表の箱、to = 裏の箱、paper = 右に出る手紙
static func play(host: Control, from: Control, to: Control, paper: Control) -> RBMDeskFx:
	var fx := new()
	fx._from = from
	fx._to = to
	fx._paper = paper
	fx.length = DONE
	fx.cues = [[1, "desk_paper_slide"], [SLIDE - 6.0, "desk_set_down"],
		[CLOSE_UP + T.come.x + 24.0, "desk_key_come"], [CLOSE_UP + T.half.y, "desk_key_in1"], [CLOSE_UP + T.deep.y, "desk_key_in2"],
		[CLOSE_UP + T["try"].x + 6.0, "desk_key_try"], [CLOSE_UP + T.turn.y, "desk_key_turn"], [CLOSE_UP + T.pop + 1.0, "desk_key_pop"],
		[CLOSE_UP + 262.0, "desk_lid_up"], [OPEN, "desk_key_open"], [PAPER.x, "desk_turn_page"], [LID.y - 2.0, "desk_lid_rest"]]
	fx.start(host)
	return fx

## 始まる時に止まらないよう、焼いた絵（約8MB）を先に裏で読む。鍵が届いている時だけ呼ぶ。
static func warm() -> void:
	Stage.warm([Stage.worded("lid"), "lock"])
	if ResourceLoader.load_threaded_get_status(KEY) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(KEY)

static func _reel_ready() -> bool:
	return ResourceLoader.load_threaded_get_status(KEY) == ResourceLoader.THREAD_LOAD_LOADED

static func _load_reel() -> Reel:
	if ResourceLoader.load_threaded_get_status(KEY) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(KEY)
	return ResourceLoader.load_threaded_get(KEY) # 読んだ物はこの演出だけが持ち、終わったら手放す

func sound(key: String, gain_db := 0.0) -> void:
	if key == "desk_key_open" and get_parent() != null: # 長いので、後の短い音に切られない鳴らし方
		AudioNode.for_owner(get_parent()).play_long(key, gain_db)
	else:
		super(key, gain_db)

## 演出が終わった時（途中で飛ばした時も）に、音楽がまだ響いている秒数。まだ鳴り始めていなければ 0
func ringing() -> float:
	return (HUSH - frame) / FPS if frame >= OPEN - float(LEAD["desk_key_open"]) else 0.0

# ---------------------------------------------------------------------------
# 立体の場面のカメラ（焼く道具も使う）

## s コマ目の [カメラの場所, 見ている所, 見ている所からカメラへの向き]
static func camera(s: float) -> Array[Vector3]:
	var drift := sm(p(s, 0, 170))
	var az := deg_to_rad(lerpf(-50.0, -38.0, drift) + 4.0 * sm(p(s, 222, 312)))
	var el := deg_to_rad(lerpf(30.0, 21.0, drift) - 4.0 * sm(p(s, 236, 312)))
	var to := Vector3(9, -39, 16).lerp(Vector3(4, -22, 6), sm(p(s, 222, 300)))
	var way := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
	return [to + way * FAR, to, way]

## 立体の点 → 画面のドット
static func project(point: Vector3, cam: Vector3, tar: Vector3) -> Vector2:
	var f := (tar - cam).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f)
	var d := point - cam
	var z := d.dot(f)
	return Vector2(320.0 + d.dot(r) / z * LENS * 360.0, 180.0 - d.dot(u) / z * LENS * 360.0)

func _spot(point: Vector3) -> Vector2:
	return project(point, _cam, _tar)

# ---------------------------------------------------------------------------

func _begin() -> void:
	warm() # 画面を開いてすぐ始まる時は、箱がすべってくる間に読み終わる（立体の場面が始まるまで使わない）
	_under = Stage.create(_draw_under)
	add_child(_under)
	_close = Screen.new()
	add_child(_close)
	_over = Stage.create(_draw_over)
	add_child(_over)

func _step(f: float) -> void:
	_from.visible = f < SLIDE - 1.0
	_to.visible = true
	shift(_from, Vector2(-380.0 * iq(p(f, 0, SLIDE - 8.0)), 0))
	shift(_to, Vector2(640.0 * (1.0 - ou(p(f, 4, SLIDE))), 0))
	# 手紙は、横に裏返って出る
	var q := io(p(f, PAPER.x, PAPER.y))
	var side := cos(PI * (1.0 - q))
	var m := lerpf(1.0, 0.72, sin(PI * q))
	tint(_paper, Color(m, m, m, 1.0 if side > 0.0 and f >= PAPER.x else 0.0))
	press_flat(_paper, Vector2(maxf(0.01, absf(side)), 1.0), RBMAuthorLetter.SIZE / 2.0, Vector2(0, -8.0 * sin(PI * q)))
	if _reel == null and (f >= CLOSE_UP or _reel_ready()):
		_reel = _load_reel()
		_close.take(_reel)
	_close.visible = f >= CLOSE_UP and f < CLOSE_UP + _reel.count()
	if _close.visible:
		var s := f - CLOSE_UP
		_close.show_frame(int(s))
		var eye := camera(s)
		_cam = eye[0]
		_tar = eye[1]
	_under.refresh()
	_over.refresh()

func _end() -> void:
	_from.visible = false
	_to.visible = true
	if _reel == null and _reel_ready(): # 使う前に飛ばした時も、読んだ物を手放す
		_load_reel()

## 上から見た箱: すべってきて暗くなる・（立体の場面の後）ふたが開いて中から光が出る
func _draw_under() -> void:
	if not is_playing():
		return
	var c := _under.canvas
	var f := frame
	var closed := f < LID.x
	var dx := roundf(640.0 * (1.0 - ou(p(f, 4, SLIDE))))
	# はじめから3割開いた所から、上まで開く
	var open := 0.0 if closed else lerpf(0.34, 1.0, sm(p(f, LID.x + 4.0, LID.y + 4.0)))
	var dark := sm(p(f, 24, CLOSE_UP - 2.0)) if closed else 0.45 * (1.0 - sm(p(f, LID.x, LID.y)))
	if open < 1.0:
		for i in 40:
			Stage.box(c, 21 + dx, 66 + i * 7, 334, 7, Color(0.02, 0.01, 0.02, clampf(1.05 - open * 1.9 + (1.0 - i / 39.0) * 0.75, 0.0, 0.86)))
	var light := 0.0 if closed else sin(PI * 0.5 * (1.0 - p(f, LID.x + 6.0, DONE - 6.0)))
	if light > 0.0:
		for i in 24:
			Stage.box(c, 14, 30 + i * 13, 348, 13, Color(1.0, 0.80, 0.34, light * 0.40 * (0.35 + 0.65 * i / 23.0)))
		for i in 9:
			var w := 10.0 + 9.0 * rnd(i, 5)
			var x := 34.0 + i * 37.0 + 8.0 * sin(f * 0.03 + i)
			for j in 30:
				Stage.box(c, x - w * 0.5 + (x - 188.0) * 0.012 * j, 344 - j * 11, w + j * 0.5, 11, Color(1.0, 0.90, 0.55, light * 0.16 * (1.0 - j / 30.0)))
	if open < 1.0:
		Stage.lid(c, Stage.art(Stage.worded("lid")), 12 + dx, 26, open)
		if closed:
			c.draw_texture(Stage.art("lock"), Vector2(166 + dx, 314))
		else: # 留め金は上がっている
			var th := open * PI * 0.5
			var tall := 46.0 * cos(th) * 0.7
			if tall > 1.0:
				c.draw_texture_rect(Stage.art("lock"), Rect2(166, roundf(26 + 322.0 * cos(th) - 34.0 * cos(th)), 44, roundf(tall)), false, Color(0.8, 0.8, 0.8))
	if dark > 0.0 and closed: # 錠前のまわりだけ、最後まで明るい
		var hole := lerpf(420.0, 46.0, sm(p(f, 24, CLOSE_UP - 8.0))) * (1.0 - sm(p(f, CLOSE_UP - 4.0, CLOSE_UP + 5.0)))
		for j in 45:
			var d := absf(j * 8 + 4 - 337.0)
			var half := sqrt(maxf(0.0, hole * hole - d * d))
			Stage.box(c, 0, j * 8, maxf(0.0, 188.0 - half), 8, Color(DARK, dark))
			Stage.box(c, 188.0 + half, j * 8, 640, 8, Color(DARK, dark))
	elif dark > 0.0:
		Stage.box(c, 0, 0, 640, 360, Color(0.02, 0.012, 0.02, dark))
	if f > LID.x: # 舞い上がる金の粉
		for i in 60:
			var born := LID.x - 4.0 + 36.0 * rnd(i, 1)
			var a := (f - born) / (44.0 + 26.0 * rnd(i, 2))
			if a <= 0.0 or a >= 1.0:
				continue
			var at := Vector2(20.0 + 336.0 * rnd(i, 3) + 10.0 * sin(a * 6.0 + i), 340.0 - (120.0 + 200.0 * rnd(i, 4)) * ou(a))
			var s := 2.0 if i % 3 == 0 else 1.0
			Stage.box(c, at.x, at.y, s, s, Color(1.0, 0.93, 0.62, 1.0 - a * a))
	Stage.glint(c, p(f, LID.y - 6.0, LID.y + 36.0), 0.7)

## 立体の場面に重ねる、金の粉・きらめき・火花・すき間からこぼれる光の粉
func _draw_over() -> void:
	if not is_playing():
		return
	var c := _over.canvas
	var s := frame - CLOSE_UP
	if s > T.come.x and s < T.half.x: # 鍵が来た道に残る粉
		for i in 26:
			var born: float = T.come.x + 2.0 + i * 2.1
			var a := (s - born) / (30.0 + 16.0 * rnd(i, 2))
			if a <= 0.0 or a >= 1.0:
				continue
			var at := Vector2(640, 20).lerp(Vector2(448, 150), ou(p(born, T.come.x, T.come.y))) + Vector2(60.0 * (rnd(i, 7) - 0.4), 60.0 * (rnd(i, 8) - 0.5))
			Stage.box(c, at.x, at.y + 26.0 * a * a, 1 + i % 2, 1 + i % 2, Color(1.0, 0.92, 0.6, 0.9 * (1.0 - a)))
	var g := p(s, 78, 96) # 印が正面を向いた時
	if g > 0.0 and g < 1.0:
		_star(c, _reel.marks[int(s)] + Vector2(30, -32), 13.0 * sin(PI * g), sin(PI * g))
	# 奥まで入った・回りきった・留め金がはねた: [コマ, 所, 数, 飛ぶ長さ]
	for hit in [[T.deep.y, Vector3(0, -49, 6), 7, 15.0], [T.turn.y, Vector3(0, -49, 8), 12, 26.0], [T.pop + 1.0, Vector3(0, -30, 10), 18, 44.0]]:
		var k: float = (s - hit[0]) / 22.0
		if k <= 0.0 or k >= 1.0:
			continue
		var from := _spot(hit[1])
		for i in int(hit[2]):
			var dir := Vector2.from_angle(-PI * (0.02 + 0.96 * rnd(i, int(hit[0]))))
			var at := from + dir * float(hit[3]) * (0.5 + 0.8 * rnd(i, 3)) * ou(k) + Vector2(0, 30.0 * k * k)
			var big := 2 if i % 3 == 0 else 1
			Stage.box(c, at.x, at.y, big, big, (IVORY if k < 0.35 else (PALE if k < 0.7 else DEEP)) * Color(1, 1, 1, 1.0 - k * k))
	if s > T.pop and frame < LID.x + 10.0:
		for i in 70:
			var born: float = T.pop + 4.0 + 92.0 * rnd(i, 21)
			var a := (s - born) / (34.0 + 26.0 * rnd(i, 22))
			if a <= 0.0 or a >= 1.0:
				continue
			var at := _spot(Vector3(-70.0 + 190.0 * rnd(i, 23), -15, 3)) + Vector2(14.0 * sin(a * 5.0 + i), -(30.0 + 70.0 * rnd(i, 24)) * ou(a))
			var big := 1 + int(i % 4 == 0)
			Stage.box(c, at.x, at.y, big, big, Color(1.0, 0.94, 0.66, sin(PI * a)))

func _star(c: CanvasItem, at: Vector2, r: float, a: float) -> void:
	for i in int(r):
		for d in [Vector2(i, 0), Vector2(-i, 0), Vector2(0, i), Vector2(0, -i)]:
			Stage.box(c, at.x + d.x, at.y + d.y, 1, 1, Color(1.0, 0.98, 0.88, a * (1.0 - 0.6 * i / r)))
	Stage.box(c, at.x - 1, at.y - 1, 3, 3, Color(1, 1, 0.94, a))

## 焼いた絵を1コマずつ、画面いっぱいに出す
class Screen:
	extends TextureRect
	var at := -1
	var _reel: Reel
	var _image := Image.new()
	var _dots: ImageTexture

	func _init() -> void:
		name = "UnlockScreen"
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		material = paint
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	## 読み終わった絵を受け取る
	func take(reel: Reel) -> void:
		_reel = reel
		(material as ShaderMaterial).set_shader_parameter("colors", reel.colors)
		size = Vector2(reel.size) * RBMDesktop.K
		show_frame(0)

	func show_frame(i: int) -> void:
		i = clampi(i, 0, _reel.count() - 1)
		if i == at:
			return
		at = i
		_image.set_data(_reel.size.x, _reel.size.y, false, Image.FORMAT_R8, _reel.pixels(i))
		if _dots == null:
			_dots = ImageTexture.create_from_image(_image)
			texture = _dots
		else:
			_dots.update(_image)
