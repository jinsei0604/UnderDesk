class_name RBMLetterBurnFx
extends RBMDeskFx
## 初めて倒して挑戦状の画面へ戻った時（2026-12-25 ユーザー決定）: 「撃破」の判子が押される → 手紙が封蝋の所から燃える（テレビの挑戦状と
## 同じ燃え方）→ 燃えきると、下の紙に物語の続き・金のリボン・挑んだ回数・倒した日が書いてある →「クリックで次へ ▼」。
## - 燃えるのは、燃える直前の画面の写し。本物の手紙は、写しの下でもう新しい中身に替わっている（reveal）。カセットと判子は燃えない。
## - 燃えきる前のクリックは、燃えきった所まで進む。その後のクリックで次へ。

const Letter := preload("res://src/bossmaker/author/rbm_author_letter.gd")
const BURN := preload("res://src/bossmaker/author/fx/rbm_letter_burn.gdshader")
const STAMP := 26.0
const SHOT := 50.0
## 燃え始めと燃え終わり（1.35秒。テレビの挑戦状と同じ長さ）
const FIRE := Vector2(56, 137)
const READY := 146.0

var _view: RBMAuthorChallengeView
var _id := ""
var _reveal: Callable
var _shot: RBMScreenShot
var _paper: ColorRect
var _fire: ShaderMaterial
var _stamped := false
var _hold := 0.0

## view = 倒す前の中身を出してある画面、id = 倒した挑戦状、reveal = 本物の手紙を倒した後の中身に替える関数
static func play(host: Control, view: RBMAuthorChallengeView, id: String, reveal: Callable) -> RBMLetterBurnFx:
	var fx := RBMLetterBurnFx.new()
	fx._view = view
	fx._id = id
	fx._reveal = reveal
	fx.start(host)
	return fx

static func shaders() -> Array:
	return [BURN]

func is_waiting() -> bool:
	return is_playing() and frame >= READY

func _init() -> void:
	length = INF
	cues = [[STAMP, "desk_stamp_seal"], [FIRE.x, "desk_letter_fire"]]

func _begin() -> void:
	# カセットと判子は、燃える紙より手前
	for c in [_view.letter.cart, _view.letter.stamp]:
		c.z_index = 1

func _end() -> void:
	if is_instance_valid(_view):
		for c in [_view.letter.cart, _view.letter.stamp]:
			c.z_index = 0

func skip() -> void:
	if frame < _hold:
		return
	if frame < READY:
		jump(READY)
		_hold = READY + SKIP_FROM
	else:
		stop()

func _step(f: float) -> void:
	if f >= STAMP and not _stamped:
		_stamped = true
		_view.celebrate(_id)
	if f >= SHOT and _reveal.is_valid():
		if f < FIRE.y:
			_lay_copy()
		_reveal.call()
		_reveal = Callable()
	if f >= SHOT:
		# 押す所は、この演出が終わってから出す
		fade(_view.letter.wear, 0.0)
		fade(_view.letter.challenge, 0.0)
	if _paper != null:
		_paper.visible = f < FIRE.y
		_fire.set_shader_parameter("r", radius(f) if f > FIRE.x else -400.0)
		_fire.set_shader_parameter("time", f / FPS)
	if f >= READY:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## 今の画面を写して、手紙の紙の所だけを上に重ねる。
func _lay_copy() -> void:
	_shot = RBMScreenShot.take(self)
	_fire = ShaderMaterial.new()
	_fire.shader = BURN
	_fire.set_shader_parameter("paper", _shot.get_texture())
	var at := RBMAuthorChallengeView.LETTER_AT
	_fire.set_shader_parameter("part", Vector4(at.x / 640.0, at.y / 360.0, Letter.SIZE.x / 640.0, Letter.SIZE.y / 360.0))
	_fire.set_shader_parameter("dots", Letter.SIZE)
	_fire.set_shader_parameter("from", Letter.SEAL_CENTER)
	_paper = ColorRect.new()
	_paper.position = at * K
	_paper.size = Letter.SIZE * K
	_paper.material = _fire
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paper)

static func radius(f: float) -> float:
	return lerpf(-90.0, 430.0, pow(p(f, FIRE.x, FIRE.y), 1.35))

func _paint(f: float) -> void:
	if f > FIRE.x and f < FIRE.y + 50.0 and _paper != null:
		_draw_sparks(f)
	if f >= READY:
		var a := p(f, READY, READY + 14.0) * (0.78 + 0.22 * cos((f - READY - 14.0) * TAU / 80.0))
		RBMDesktop.draw_text(self, 392, 317, tr("クリックで次へ ▼"), 12, Color(Color("7a4a1c"), a), true, HORIZONTAL_ALIGNMENT_CENTER, 220)

## 燃えている端から上がる火の粉
func _draw_sparks(f: float) -> void:
	var from := RBMAuthorChallengeView.LETTER_AT + Letter.SEAL_CENTER
	for i in 46:
		var born := lerpf(FIRE.x + 3.0, FIRE.y - 8.0, rnd(i, 1))
		var a := (f - born) / FPS
		if a < 0.0 or a > 0.8:
			continue
		var g := lerpf(PI * 0.9, PI * 1.7, rnd(i, 2))
		var q := from + Vector2(cos(g), sin(g)) * maxf(0.0, radius(born)) * 0.9
		if not Rect2(RBMAuthorChallengeView.LETTER_AT, Letter.SIZE).has_point(q):
			continue
		q += Vector2(20.0 * sin(a * 6.0 + i), -130.0 * a - 40.0 * a * a)
		var z := 1.0 + floorf(rnd(i, 4) * 2.2)
		box(self, q.x, q.y, z, z, Color("fff0a0") if a < 0.22 else (Color("ff9a30") if a < 0.52 else Color("a03010")))
