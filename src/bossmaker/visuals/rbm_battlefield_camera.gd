extends RefCounted
## 戦場のカメラ（共通部品・表示専用）。戦場（ステージ = 背景・キャラ・演出）を1つのまとまりとして動かし、HUD は動かさない
## （COMBAT_PRESENTATION §4.2・§4.5）。戦闘の状態・乱数には触れない。
## - 寄りは整数倍（1倍・2倍）のカットだけ。途中の倍率は通らない（ドット絵の画素の幅が不ぞろいにならないように）。
## - 揺れは2px単位。強さはステージの "presentation_shake_strength"（0〜1、既存の演出と同じ設定の入口）を掛ける。
## - 揺らした時に画面の端が空かないよう、戦場の後ろに背景の絵の続き（rbm_battlefield_bleed.gd）を敷き、戦場と一緒に動かす。それだけ
##   だと、戦場の演出（暗転・閃光・色）が届かない細い帯が端に見えるので、ずれている間だけ、その帯をすぐ内側の出来上がった絵の
##   折り返しで埋める（2026-12-14 修正。それまでは、後ろに暗くした背景を1枚敷いていた）。
## - reset() で必ず元の位置・大きさへ戻す（中断・画面が隠れた時も呼ぶ）。
## 時間は advance(dt) で外から進める（演出の時刻 age と同じ時間）。

const SCREEN := Vector2(1280, 720)
const Bleed := preload("res://src/bossmaker/visuals/rbm_battlefield_bleed.gd")
const EdgeFill := preload("res://src/bossmaker/visuals/rbm_battlefield_edge_fill.gdshader")
## 画面全体の仕上げ（色ずれ・波紋など）。戦場の枠の外を読まないよう、揺れている間だけ読む範囲を今の枠に合わせる。
const POST_SHADER := "res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader"
## 帯を埋める部品の重なり: 戦場の演出（〜19）の上、HUD（rbm_fullscreen_battle_ui.gd の 20）の下。
const EDGE_Z := 19
const PATTERN := [Vector2(1, 0), Vector2(-1, 0.5), Vector2(0.5, -1), Vector2(-0.5, 1), Vector2(1, 0.5), Vector2(-1, -0.5)]

var stage: Control
var zoom := 1
var focus := SCREEN * 0.5
var _shakes: Array = []
var _offset := Vector2.ZERO
var _home_pos := Vector2.ZERO
var _home_scale := Vector2.ONE
var _background: TextureRect
var _backing: Control
var _edge_copy: BackBufferCopy
var _edge: ColorRect
var _posts: Array[ShaderMaterial] = []
var _tick := 0.0

func attach(st: Control) -> void:
	stage = st
	_home_pos = stage.position
	_home_scale = stage.scale
	_background = stage.get_node_or_null("FullScreenBattleBackground") as TextureRect
	if _background != null and stage.get_parent() != null:
		var parent := stage.get_parent()
		_backing = Bleed.create(_background)
		_backing.name = "BattlefieldCameraBacking"
		parent.add_child(_backing)
		parent.move_child(_backing, stage.get_index())
		_backing.size = SCREEN
		_build_edge(parent)
		_follow()

## のぞいた帯を埋める部品（いつもは隠しておき、戦場が画面からずれたコマだけ出す）。
func _build_edge(parent: Node) -> void:
	_edge_copy = BackBufferCopy.new()
	_edge_copy.name = "BattlefieldCameraEdgeCopy"
	_edge_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_edge_copy.z_index = EDGE_Z
	_edge_copy.visible = false
	_edge = ColorRect.new()
	_edge.name = "BattlefieldCameraEdge"
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.position = Vector2.ZERO
	_edge.size = SCREEN
	var fill := ShaderMaterial.new()
	fill.shader = EdgeFill
	_edge.material = fill
	_edge_copy.add_child(_edge)
	parent.add_child(_edge_copy)
	parent.move_child(_edge_copy, stage.get_index() + 1)

## 後ろの絵の続きと、のぞいた帯を埋める部品を、今の戦場の位置・大きさに合わせる。
func _follow() -> void:
	if is_instance_valid(_backing):
		_backing.position = stage.position
		_backing.scale = stage.scale
		if is_instance_valid(_background):
			_backing.modulate = _background.modulate
	if not is_instance_valid(_edge_copy):
		return
	var area := Rect2(stage.position, stage.size * stage.scale)
	var off := not area.encloses(Rect2(Vector2.ZERO, SCREEN))
	if off and not _edge_copy.visible:
		_find_posts()
	if off:
		(_edge.material as ShaderMaterial).set_shader_parameter("stage_rect", Vector4(area.position.x, area.position.y, area.end.x, area.end.y))
	if off or _edge_copy.visible:
		var seen := Rect2(Vector2.ZERO, Vector2.ONE)
		if off and stage.is_inside_tree():
			var screen := stage.get_viewport_rect().size
			seen = (stage.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, stage.size)).intersection(Rect2(Vector2.ZERO, screen))
			seen = Rect2(seen.position / screen, seen.size / screen)
		for post in _posts:
			post.set_shader_parameter("area", Vector4(seen.position.x, seen.position.y, seen.end.x, seen.end.y))
	_edge_copy.visible = off

## 今の演出が使っている仕上げの部品を集める（揺れ始めに1回。ボス・味方・登場のどの演出でも同じように効く）。
func _find_posts() -> void:
	_posts.clear()
	for node in stage.find_children("*", "ColorRect", true, false):
		var material := (node as ColorRect).material as ShaderMaterial
		if material != null and material.shader != null and material.shader.resource_path == POST_SHADER:
			_posts.append(material)

func shake_strength() -> float:
	if not is_instance_valid(stage):
		return 1.0
	return clampf(float(stage.get_meta("presentation_shake_strength", 1.0)), 0.0, 1.0)

## 寄りのカット（new_zoom: 1 か 2、new_focus: 寄りの中心のステージ座標）。
func cut(new_zoom: int, new_focus: Vector2) -> void:
	zoom = maxi(1, new_zoom)
	focus = new_focus
	apply()

func shake(amplitude: float, duration: float) -> void:
	if duration <= 0.0:
		return
	_shakes.append({"amp": amplitude, "dur": duration, "age": 0.0})

func advance(dt: float) -> void:
	_tick += dt
	var total := 0.0
	for s in _shakes:
		s.age += dt
		var k: float = 1.0 - clampf(s.age / s.dur, 0.0, 1.0)
		total = maxf(total, s.amp * k * k)
	_shakes = _shakes.filter(func(s): return s.age < s.dur)
	var pattern: Vector2 = PATTERN[int(_tick * 30.0) % PATTERN.size()]
	_offset = (pattern * total * shake_strength()).snapped(Vector2(2, 2))
	apply()

func apply() -> void:
	if not is_instance_valid(stage):
		return
	var z := float(zoom)
	stage.scale = _home_scale * z
	var pos := _home_pos
	if zoom > 1:
		var margin := 8.0
		pos = SCREEN * 0.5 - focus * z
		pos.x = clampf(pos.x, SCREEN.x - SCREEN.x * z + margin, -margin)
		pos.y = clampf(pos.y, SCREEN.y - SCREEN.y * z + margin, -margin)
	stage.position = (pos + _offset).round()
	_follow()

## 寄りと揺れだけ戻す（後ろの絵と帯を埋める部品は残す。続けて使う時）。
func reset_keep() -> void:
	_shakes.clear()
	_offset = Vector2.ZERO
	zoom = 1
	if is_instance_valid(stage):
		stage.scale = _home_scale
		stage.position = _home_pos
		_follow()

## すべて元へ戻す（後ろの絵と帯を埋める部品も外す）。
func reset() -> void:
	reset_keep()
	if is_instance_valid(_backing):
		_backing.queue_free()
	_backing = null
	_background = null
	if is_instance_valid(_edge_copy):
		_edge_copy.queue_free()
	_edge_copy = null
	_edge = null
	_posts.clear()
