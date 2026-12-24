class_name RBMCassetteTurn
extends Control
## 立体で回るカセット（押した時の短い演出で使う。表示だけ）。
## 本体・光・照り返しは、承認された動画と同じ立体の道具で1コマずつ焼いた絵（assets_bossmaker/ui/desk/turn_*.png、
## 道具は claude-mc/home_transition_1224/bake_turn.gd）。ラベルは RBMCassette の絵をその場で写すので、どのボス・どの名前でも出せる。
## コマごとの向きと大きさ（pose）は、絵を焼く道具も同じ関数を使う。値を変えたら絵も焼き直す。

const K := RBMDesktop.K
const SHADER := preload("res://src/bossmaker/desktop/fx/rbm_cassette_turn.gdshader")
const DIR := "res://assets_bossmaker/ui/desk/turn_%s_%s.png"
## コマの絵の並び: 1コマの大きさ（ドット）・横の数・コマの数
const ANIMS := {
	"pick": {"cell": Vector2i(240, 224), "cols": 4, "frames": 16},     # 棚のカセットを手に取る（50 → 100、1回転）
	"mode": {"cell": Vector2i(184, 172), "cols": 4, "frames": 16},     # モードを選ぶ（60 → 75、1回転）
	"shelve": {"cell": Vector2i(240, 224), "cols": 4, "frames": 16},   # 棚へしまう（100 → 36）
	"flip": {"cell": Vector2i(128, 116), "cols": 5, "frames": 10},     # 裏返る（50）。0〜4 = 表から横向きへ、5〜9 = 反対の横向きから表へ
}
const FLIP_YAWS := [0.30, 0.62, 0.95, 1.24, 1.46]
## 平らなカセットの絵（RBMCassette、大きさごと）の中で、立体のカセットの中心が来る所（ドット）
const CENTER := {100: Vector2(115, 103), 75: Vector2(86, 77), 60: Vector2(69, 62), 50: Vector2(58, 52), 36: Vector2(41, 37)}

static var _sheets: Dictionary = {}

var anim := "pick"
## ラベルの絵と、その中の四角（0〜1）。b は半分回った後（裏が見えている間）に替わる
var label_a: Texture2D
var label_b: Texture2D
var region_a := Rect2(0, 0, 1, 1)
var region_b := Rect2(0, 0, 1, 1)
var shadow_offset := Vector2(5, 7)
var shadow_alpha := 0.30
var _index := 0
var _center := Vector2.ZERO
var _material: ShaderMaterial

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material

## mode_name: "SIMPLE"（灰）か "HARDCORE"（黒）
func setup(p_anim: String, mode_name: String, a: Texture2D, b: Texture2D = null) -> RBMCassetteTurn:
	anim = p_anim
	label_a = a
	label_b = b if b != null else a
	_material.set_shader_parameter("light_tex", sheet(anim, "l"))
	_material.set_shader_parameter("spec_tex", sheet(anim, "s"))
	_material.set_shader_parameter("cell", Vector2(ANIMS[anim].cell))
	_material.set_shader_parameter("label_a", label_a)
	_material.set_shader_parameter("label_b", label_b)
	set_mode(mode_name)
	return self

func set_mode(mode_name: String) -> void:
	_material.set_shader_parameter("body_tex", sheet(anim, "k" if mode_name == "HARDCORE" else "g"))

## i 番目のコマを、カセットの中心が center（この部品の中のドット）に来るように出す。use_b: 2つ目のラベル
func show_frame(i: int, center: Vector2, use_b: bool) -> void:
	_index = clampi(i, 0, int(ANIMS[anim].frames) - 1)
	_center = center.round()
	var at := pose(anim, _index)
	var b: Basis = at.basis
	_material.set_shader_parameter("ax", b.x)
	_material.set_shader_parameter("ay", b.y)
	_material.set_shader_parameter("az", b.z)
	_material.set_shader_parameter("lens", float(at.size) * 50.0 / 180.0)
	_material.set_shader_parameter("origin", Vector2(_cell_rect(_index).position))
	_material.set_shader_parameter("use_b", 1.0 if use_b else 0.0)
	_material.set_shader_parameter("region_a", Vector4(region_a.position.x, region_a.position.y, region_a.size.x, region_a.size.y))
	_material.set_shader_parameter("region_b", Vector4(region_b.position.x, region_b.position.y, region_b.size.x, region_b.size.y))
	queue_redraw()

func _cell_rect(i: int) -> Rect2i:
	var a: Dictionary = ANIMS[anim]
	var c: Vector2i = a.cell
	return Rect2i(Vector2i(i % int(a.cols), i / int(a.cols)) * c, c)

func _draw() -> void:
	if label_a == null:
		return
	var t := sheet(anim, "l")
	var r := _cell_rect(_index)
	var at := _center - Vector2(r.size) / 2.0
	if shadow_alpha > 0.0:
		draw_texture_rect_region(t, Rect2((at + shadow_offset).round() * K, Vector2(r.size) * K), Rect2(r), Color(0, 0, 0, shadow_alpha))
	draw_texture_rect_region(t, Rect2(at * K, Vector2(r.size) * K), Rect2(r))

# --- 動き（絵を焼く道具と共通） -----------------------------------------------------
## i コマ目の大きさ（1単位のドット数）と向き
static func pose(p_anim: String, i: int) -> Dictionary:
	var yaw := 0.0
	var pitch := 0.0
	var size := 50.0
	if p_anim == "flip":
		yaw = FLIP_YAWS[i % 5] * (1.0 if i < 5 else -1.0)
	else:
		var k := i / 15.0
		var e := turn_ease(k)
		var v: Array = {"pick": [50.0, 100.0, 1.0, 0.16], "mode": [60.0, 75.0, 1.0, 0.14], "shelve": [100.0, 36.0, 0.0, -0.45]}[p_anim]
		size = lerpf(v[0], v[1], e)
		yaw = TAU * v[2] * e
		pitch = v[3] * sin(PI * k)
	return {"size": size, "rot": Vector3(pitch, yaw, 0.0), "basis": Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, yaw)}

static func turn_ease(k: float) -> float:
	return 1.0 - pow(1.0 - k, 2.2)

# --- 絵 ---------------------------------------------------------------------------
static func sheet(p_anim: String, part: String) -> Texture2D:
	var key := p_anim + part
	if not _sheets.has(key):
		_sheets[key] = load(DIR % [p_anim, part])
	return _sheets[key]

## 使う画面を開いた時に、裏で読んでおく（押した時に止まらないように）。
static func warm(anims: Array) -> void:
	if not RBMDeskFx.enabled():
		return
	for a in anims:
		for part in ["g", "k", "l", "s"]:
			var path: String = DIR % [a, part]
			if not _sheets.has(a + part) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_request(path)

## 裏で読んだ絵を受け取る（読み終わっていれば true）。
static func ready_sheets(anims: Array) -> bool:
	var all := true
	for a in anims:
		for part in ["g", "k", "l", "s"]:
			var key: String = a + part
			if _sheets.has(key):
				continue
			var path: String = DIR % [a, part]
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
				_sheets[key] = ResourceLoader.load_threaded_get(path)
			else:
				all = false
	return all

# --- ラベル ------------------------------------------------------------------------
## カセットのラベルだけを写した絵。list = [[ボスの絵の ID, 名前, モード, カセットの大きさ, 覚醒], …]（大きさはどれも同じ）。
## 1つの絵に cols 個ずつ並べる。region(i) でその中の四角。写すのは1回だけ。
class Labels:
	extends SubViewport
	var count := 0
	var cols := 5
	var _cell := Vector2i.ZERO
	func build(list: Array, p_cols := 5) -> Labels:
		count = list.size()
		cols = mini(p_cols, maxi(1, count))
		var r: Array = RBMCassette.LABEL_RECTS[list[0][3]]
		_cell = Vector2i(r[2], r[3]) * int(K)
		size = Vector2i(_cell.x * cols, _cell.y * ceili(count / float(cols)))
		transparent_bg = false
		canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		render_target_update_mode = SubViewport.UPDATE_ONCE
		for i in count:
			var clip := Control.new()
			clip.clip_contents = true
			clip.position = Vector2(_cell * Vector2i(i % cols, i / cols))
			clip.size = Vector2(_cell)
			var cart := RBMCassette.new().setup(list[i][0], list[i][1], list[i][2], list[i][3])
			cart.awakened = list[i].size() > 4 and bool(list[i][4])
			cart.show_shadow = false
			cart.position = -Vector2(r[0], r[1]) * K
			clip.add_child(cart)
			add_child(clip)
		return self
	func region(i: int) -> Rect2:
		var s := Vector2(_cell) / Vector2(size)
		return Rect2(Vector2(i % cols, i / cols) * s, s)
