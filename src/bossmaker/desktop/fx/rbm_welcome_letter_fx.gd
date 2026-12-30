class_name RBMWelcomeLetterFx
extends RBMDeskFx
## HAMALからの手紙（2026-12-30 ユーザーが動画で決めた。試作は claude-mc/welcome_1230）: おしらせの窓の封筒が飛んできて宛名が見える
## → 裏返って封が割れる → 手紙が開く → クリックで閉じて、挑戦の窓が光る。封筒・手紙の動きは HAMALからの挑戦状と同じ部品（RBMLetterStage）。
## 絵は assets_bossmaker/ui/welcome/（紺色の封筒・手紙。言葉の入った絵は _ja と _en）。

## 手紙を読み終えて、閉じ始めた
signal closing

const Stage := preload("res://src/bossmaker/author/fx/rbm_letter_stage.gd")
const ART := "res://assets_bossmaker/ui/welcome/"
## おしらせの窓の中の封筒の真ん中
const FROM := Vector2(40, 332)
const FRONT_AT := Vector2(36, 14)
const FLY := 1.0
const LAND := 27.0
const TURN := 65.0   # 宛名を見せてから裏返り始める
const D := 55.0      # ここから先は、挑戦状の「封が割れて手紙が開く」と同じ時刻
const READY := D + 108.0
const LEAVE := 26.0
var _stage: RBMLetterStage
var _front: Texture2D
var _next := INF

## 手紙の間だけ持っておく絵
var _pics := {}
func _art(name_of: String) -> Texture2D:
	if not _pics.has(name_of):
		_pics[name_of] = load(ART + name_of + ".png")
	return _pics[name_of]

## 開いた時に止まらないよう、手紙が届く前に絵を裏で読んでおく。
static func warm() -> void:
	for n: String in ["env_back", "env_inner", "wax", "wax_left", "wax_right", Stage.worded("env_addr"), Stage.worded("letter")]:
		ResourceLoader.load_threaded_request(ART + n + ".png")
	Stage.warm(["env_front", "env_flap", "letter_back"])

func _init() -> void:
	super()
	length = INF
	z_index = RBMDesktop.Z_GUIDE
	cues = [[LAND, "desk_env_stop"], [TURN + 2, "desk_turn_page"], [D + 33, "desk_wax_crack"], [D + 36, "desk_wax_fall"], [D + 40, "desk_flap"],
		[D + 50, "desk_slide_letter"], [D + 66, "desk_unfold0"], [D + 74, "desk_unfold1"]]

func _begin() -> void:
	_front = _art(Stage.worded("letter"))
	_stage = Stage.create(_draw_stage)
	add_child(_stage)

## 開ききる前に押したら手紙まで進み、開いた後に押したら閉じる。
func skip() -> void:
	if _next < INF:
		return
	if frame < READY:
		jump(READY)
		return
	_next = frame
	length = _next + 96.0
	sound("ui_confirm")
	add_cue(_next + 3.0, "desk_card_move")
	add_cue(_next + 40.0, "desk_shine", -4.0)
	closing.emit()

func _step(_f: float) -> void:
	_stage.refresh()

func _paint(f: float) -> void:
	var j := f - _next
	box(self, 0, 0, 640, 360, Color(0.03, 0.03, 0.07, 0.66 * sm(p(f, FLY, LAND)) * (1.0 - sm(p(j, 6, 26)))))
	# 閉じた後: 次に押す所（挑戦の窓）が光る
	if j > 34.0:
		var c := RBMDesktopHome.CHALLENGE_WINDOW
		shine(self, c, p(j, 38, 66), 1.3)
		if fmod(j - 34.0, 20.0) < 12.0:
			RBMDesktop.outline_rect(self, c.position.x - 2, c.position.y - 2, c.size.x + 4, c.size.y + 4, RBMHomeNotice.YELLOW, 2)

# --- 封筒と手紙（640×360 の小さな画面） -----------------------------------------------
func _draw_stage() -> void:
	if not is_playing():
		return
	var c := _stage.canvas
	if frame < D + 24.0:
		_draw_flight(c, frame)
	elif frame < D + 88.0:
		_draw_opening(c, frame - D)
	else:
		_draw_letter(c)

func _draw_flight(c: CanvasItem, k: float) -> void:
	var q := ou(p(k, FLY, LAND))
	var at := Vector2(lerpf(FROM.x, 320.0, q), lerpf(FROM.y, 200.0, q) - 40.0 * sin(PI * q))
	var a := PI * sm(p(k, FLY, LAND - 2)) + PI * io(p(k, TURN, TURN + 14))
	var z := lerpf(28.0 / 248.0, 1.0, q)
	var side := cos(a)
	if k > LAND:
		at.y += 1.5 * sin((k - LAND) * 0.07)
	c.draw_set_transform(at.round(), 0.10 * sin(a), Vector2(z * maxf(absf(side), 0.02), z))
	if side < 0.0:
		c.draw_texture(_art(Stage.worded("env_addr")), Vector2(-124, -78))
	else:
		_envelope(c, -124, -78, 0.0, Callable(), false)
		c.draw_texture(_art("wax"), Vector2(-34, -26))
	c.draw_set_transform(Vector2.ZERO)

func _envelope(c: CanvasItem, x: float, y: float, th: float, inside := Callable(), shadow := true) -> void:
	Stage.envelope(c, x, y, th, inside, shadow, _art("env_back"), _art("env_inner"))

func _draw_opening(c: CanvasItem, k: float) -> void:
	var bob := -2.0 * exp(-(k - 24.0) / 4.0) * cos((k - 24.0) * 0.9)
	var y := 122.0 + bob + 330.0 * iq(p(k, 64, 84))
	var up := 124.0 * ou(p(k, 49, 64))
	var folded := Stage.art("letter_back")
	if k < 80.0:
		_envelope(c, 196.0, y, PI * sm(p(k, 40, 53)), func():
			if k >= 46.0 and k < 64.0:
				Stage.part(c, folded, Rect2(0, 0, 216, 122), 212, y + 18.0 - up))
	if k >= 64.0:
		var area := lr(Rect2(-4, -106, 432, 243), Rect2(FRONT_AT, _front.get_size()), io(p(k, 66, 86)))
		Stage.unfold(c, area, sm(p(k, 64, 74)), sm(p(k, 73, 85)), folded, _front)
	_draw_wax(c, k, bob)

func _draw_wax(c: CanvasItem, k: float, bob: float) -> void:
	if k < 33.0:
		Stage.put(c, _art("wax"), 286, 174 + bob)
		return
	if k < 36.0:
		Stage.put(c, _art("wax_left"), 285, 174 + bob)
		Stage.put(c, _art("wax_right"), 287, 174 + bob)
		return
	var e := k - 36.0
	for i in 2:
		var to := -1.0 if i == 0 else 1.0
		Stage.spin(c, _art("wax_left" if i == 0 else "wax_right"), Vector2(320.0 + to * (2.0 + e * 1.5), 208.0 - e * 1.2 + 0.17 * e * e), to * e * 0.045)
	for i in 9:
		Stage.box(c, 320.0 + (rnd(i, 3) - 0.5) * 5.0 * e, 206.0 - (1.0 + 2.2 * rnd(i, 4)) * e + 0.17 * e * e, 2 + i % 2, 2, Color("3f66cf") if i % 3 else Color("1c2f73"))

func _draw_letter(c: CanvasItem) -> void:
	var j := frame - _next
	var down := roundf(380.0 * ii(p(j, 0, LEAVE)))
	Stage.box(c, FRONT_AT.x + 8, 24 + down, _front.get_width(), _front.get_height(), Color(0, 0, 0, 0.42))
	Stage.put(c, _front, FRONT_AT.x, FRONT_AT.y + down)
	if j < 0.0:
		var a := p(frame, READY, READY + 14.0) * (0.78 + 0.22 * cos((frame - READY - 14.0) * TAU / 80.0))
		Stage.words(c, tr("クリックで次へ ▼"), 320, 341, Color(Stage.GOLD_TEXT, a), false, true)
