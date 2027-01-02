extends Node2D

## 無属性・ハンマー使い(tank)「渾身の一撃」が地面に当たった所。
## 2027-01-02 まではここで画面全体を白くしていた（白地に黒い影の止め絵、8コマ）。ユーザー「一瞬光るのが目に悪そう」で、
## 光を使わずに重さを出す作りにした（画面の明るさは変えない。ACCESSIBILITY §5）:
## - 床: 今の背景の床が、当たった所から放射状に割れて持ち上がる（rbm_tank_ground_break.gdshader。キャラの後ろ）。
##   余韻の終わりに、割れ目と一緒に元の床へ戻る。
## - 土ぼこり: 地面にそって左右へ低く広がる（キャラの手前、HUD の後ろ）。
## 割れ目は rbm_tank_hammer_finish.gd が描く。座標と時刻は外から渡されるだけで、自分では進まない（他の決め技と同じ作り）。

const GRID := 4.0
const DOT := 2.0
## 床の部品の半分の大きさ（背景のドット）
const HALF := Vector2(104, 52)
const GROUND_SHADER := preload("res://src/bossmaker/visuals/rbm_tank_ground_break.gdshader")
const BACKGROUND := "FullScreenBattleBackground"
const DUST := Color("cdbb95")
const EARTH := Color("a08860")
const SHADE := Color("6f5f47")
const DUST_LIFE := 0.62
const PUFFS := 20
## 床が元へ戻り始める時と、戻りきる時（当たってからの秒。割れ目の消え方に合わせる）
const HEAL_FROM := 1.16
const LIFE := 1.66

var age := -1.0
var contact_point := Vector2.ZERO
var _ground: ColorRect

func _init() -> void:
	_ground = ColorRect.new()
	_ground.name = "TankGroundBreak"
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.size = HALF * 2.0 * DOT
	var look := ShaderMaterial.new()
	look.shader = GROUND_SHADER
	look.set_shader_parameter("half_size", HALF)
	_ground.material = look
	_ground.visible = false

## 当たる所を決めて、床の部品を背景のすぐ上（キャラの影・背景の上の演出より下）に置く。背景の絵が無い画面では土ぼこりだけ
func begin(stage: Control, at: Vector2) -> void:
	contact_point = at
	var back := stage.get_node_or_null(BACKGROUND) as TextureRect
	if _ground.get_parent() != null:
		_ground.get_parent().remove_child(_ground)
	_ground.visible = false
	if back == null or back.texture == null:
		return
	stage.add_child(_ground)
	stage.move_child(_ground, back.get_index() + 1)
	var dot := (at / DOT).floor()
	_ground.position = (dot - HALF) * DOT
	var look: ShaderMaterial = _ground.material
	look.set_shader_parameter("ground_picture", back.texture)
	look.set_shader_parameter("contact", dot * back.texture.get_size() / (back.size / DOT))
	look.set_shader_parameter("tint", back.modulate)

func stop() -> void:
	age = -1.0
	visible = false
	_ground.visible = false
	if _ground.get_parent() != null:
		_ground.get_parent().remove_child(_ground)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_ground) and _ground.get_parent() == null:
		_ground.free()

## 当たってから t 秒。kick: 揺り返しで板がもう一度はねる分（0〜）
func show_at(t: float, kick: float = 0.0) -> void:
	age = t
	visible = t >= 0.0 and t < LIFE
	queue_redraw()
	_ground.visible = visible and _ground.get_parent() != null
	if not _ground.visible:
		return
	var heal := 1.0 - smoothstep(HEAL_FROM, LIFE, t)
	# 2コマで行きすぎまで上がり、少し戻って止まる
	var up := minf(t / 0.034, 1.0) * (1.0 + 0.22 * exp(-t * 22.0))
	var look: ShaderMaterial = _ground.material
	look.set_shader_parameter("rise", (up + kick) * heal)
	look.set_shader_parameter("depth", minf(t / 0.02, 1.0) * heal)

func _draw() -> void:
	if age < 0.0 or age >= DUST_LIFE:
		return
	for i in PUFFS:
		var a := _pick(i, 1)
		var side := 1.0 if i % 2 == 0 else -1.0
		var late := 0.03 * _pick(i, 2)
		var life := DUST_LIFE * (0.6 + 0.4 * _pick(i, 3))
		var t := age - late
		if t < 0.0 or t >= life:
			continue
		var out := (1.0 - exp(-7.5 * t)) * (70.0 + 120.0 * _pick(i, 4))
		var at := contact_point + Vector2(side * (34.0 + out), -4.0 + 30.0 * (a - 0.35) - 16.0 * t * (0.4 + a))
		var k := t / life
		var r := (7.0 + 13.0 * _pick(i, 5)) * (0.55 + 0.45 * minf(t / 0.06, 1.0)) * (1.0 - 0.65 * k * k)
		var alpha := 0.82 * (1.0 - smoothstep(0.35, 1.0, k))
		_oval(at + Vector2(0, 3), Vector2(r * 1.25, r * 0.8), Color(SHADE, alpha * 0.8))
		_oval(at, Vector2(r * 1.2, r * 0.75), Color(EARTH, alpha))
		_oval(at + Vector2(-side * 2.0, -3), Vector2(r * 0.8, r * 0.45), Color(DUST, alpha))

static func _pick(i: int, n: int) -> float:
	return fposmod(sin(i * 12.9898 + n * 78.233) * 43758.5453, 1.0)

func _oval(at: Vector2, r: Vector2, color: Color) -> void:
	for y in range(floori((at.y - r.y) / GRID) * int(GRID), int(at.y + r.y) + 1, int(GRID)):
		var k := (y + GRID * 0.5 - at.y) / r.y
		if absf(k) < 1.0:
			var half := r.x * sqrt(1.0 - k * k)
			var from := roundf((at.x - half) / GRID) * GRID
			var wide := maxf(GRID, roundf(half * 2.0 / GRID) * GRID)
			draw_rect(Rect2(from, y, wide, GRID), color)
