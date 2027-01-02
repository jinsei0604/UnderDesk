extends Node
## 裏の箱の錠前を鍵で開ける、立体の場面（640×360 のドット）。pose(s) = 場面が始まってから s コマ目（1/60秒）の形。
## 時刻（T）とカメラは、ゲームの演出と同じ物を使う。1コマに約50ミリ秒かかるので、ゲームでは bake.gd が焼いた絵を出す。
const Fx := preload("res://src/bossmaker/author/fx/rbm_box_unlock_fx.gd")
const DIR := "res://tools/key_scene/"
const T := Fx.T
var view := SubViewport.new()
var mat := ShaderMaterial.new()
## 鍵のまん中（持ち手）が画面のどこにあるか（ドット）。きらめきを重ねる用
var bow := Vector2.ZERO

func _init() -> void:
	view.size = Vector2i(640, 360)
	view.disable_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sh := Shader.new()
	sh.code = FileAccess.get_file_as_string(DIR + "key.gdshader")
	mat.shader = sh
	mat.set_shader_parameter("mark_tex", ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(DIR + "mark_sdf.png"))))
	var r := ColorRect.new()
	r.size = Vector2(640, 360)
	r.material = mat
	view.add_child(r)
	add_child(view)

## 鍵の回った角度（0〜90度）。はじめに少し回って止まり（手ごたえ）、次に一気に回りきる
static func turned(f: float) -> float:
	var t: Vector2 = T["try"]
	var a := 12.0 * Fx.sm(Fx.p(f, t.x, t.x + 6.0)) * (1.0 - 0.75 * Fx.sm(Fx.p(f, t.y, t.y + 8.0)))
	var u: Vector2 = T["turn"]
	return lerpf(a, 90.0, Fx.iq(Fx.p(f, u.x, u.y)) * 0.8 + 0.2 * Fx.sm(Fx.p(f, u.x, u.y)))

func pose(f: float) -> void:
	var eye := Fx.camera(f)
	var cam := eye[0]
	var tar := eye[1]
	var c := eye[2]
	mat.set_shader_parameter("cam", cam)
	mat.set_shader_parameter("tar", tar)
	mat.set_shader_parameter("lens", Fx.LENS)
	mat.set_shader_parameter("fade", Fx.p(f, 0, 14) * 1.02)
	var out: bool = f >= T.end
	mat.set_shader_parameter("back", 1.0 if out else 0.0)
	mat.set_shader_parameter("flood", 1.0 - Fx.ou(Fx.p(f, T.end + 2.0, T.end + 34.0)) if out else Fx.iq(Fx.p(f, 284, T.end - 1.0)))
	mat.set_shader_parameter("flood_at", Fx.project(Vector3(20, -14, -40), cam, tar))
	mat.set_shader_parameter("day", Fx.sm(Fx.p(f, 2, 24)))
	mat.set_shader_parameter("sweep", Fx.p(f, 8, 62) if f < 62.0 else 0.0)
	# 鍵: 右上から来て、印を正面に向けて見せ、向きを変えて鍵穴の前へ
	var fw := -c
	var rt := fw.cross(Vector3.UP).normalized()
	var up := rt.cross(fw)
	var tilt := deg_to_rad(-9.0 + 3.0 * sin(f * 0.06))
	var face := Basis(fw, up, rt) * Basis(Vector3(1, 0, 0), tilt)
	var come: Vector2 = T.come
	var go: Vector2 = T.go
	var a := Fx.ou(Fx.p(f, come.x, come.y))
	var g := Fx.sm(Fx.p(f, go.x, go.y))
	var h: Vector2 = T.half
	var d: Vector2 = T.deep
	var tip := 22.0 + 4.0 * Fx.sm(Fx.p(f, h.x - 11.0, h.x - 2.0)) # 少し引いてから
	tip = lerpf(tip, -2.5, Fx.iq(Fx.p(f, h.x, h.y)))
	tip = lerpf(tip, -10.0, Fx.iq(Fx.p(f, d.x, d.y)))
	# 見せる時のまん中（持ち手）の場所
	var spot := tar + c * 66.0 + rt * 30.0 + up * (7.0 + 1.4 * sin(f * 0.08))
	var off := spot + rt * 96.0 + up * 92.0 + c * 40.0
	var roll := Basis(Vector3(0, 0, 1), -TAU * (1.0 - a))
	var b0 := face * roll
	var bow0 := off.lerp(spot, a)
	var b := Basis(b0.get_rotation_quaternion().slerp(Basis(Vector3(0, 0, 1), -deg_to_rad(turned(f))).get_rotation_quaternion(), g))
	var bow1 := Vector3(0, -49, tip + 49.0)
	var bw := bow0.lerp(bow1, g) + Vector3(0, 16.0 * sin(PI * g), 10.0 * sin(PI * g))
	if g > 0.0 and f < h.x - 10.0:
		bw.y += 1.0 * sin(f * 0.085) * (1.0 - Fx.p(f, h.x - 20.0, h.x - 10.0))
	mat.set_shader_parameter("key_on", 1.0 if f >= come.x else 0.0)
	mat.set_shader_parameter("key_at", bw - b.z * 49.0)
	mat.set_shader_parameter("key_m", b)
	bow = Fx.project(bw, cam, tar)
	mat.set_shader_parameter("shine", Fx.p(f, 60, 84) if f > 60.0 and f < 84.0 else -1.0)
	# 当たった時のゆれ
	var s := 0.0
	for hit in [[h.y, 1.5], [d.y, 3.0], [T["try"].x + 6.0, 1.2], [T["turn"].y, 3.0]]:
		var k: float = f - hit[0]
		if k >= 0.0 and k < 10.0:
			s += hit[1] * cos(k * 1.9) * (1.0 - k / 10.0)
	mat.set_shader_parameter("shake", roundf(s))
	mat.set_shader_parameter("bolt", clampf((turned(f) - 16.0) / 72.0, 0.0, 1.0))
	# 留め金: はね上がって、行きすぎて戻る
	var pop: float = T.pop
	var o := maxf(0.0, f - pop) / 60.0
	mat.set_shader_parameter("hasp", deg_to_rad(150.0) * (1.0 - exp(-5.2 * o) * cos(o * 13.0)) if o > 0.0 else 0.0)
	var l: Vector2 = T.lid
	mat.set_shader_parameter("lid", deg_to_rad(0.4 * Fx.sm(Fx.p(f, pop, pop + 8.0)) + 5.0 * Fx.iq(Fx.p(f, l.x, l.y))))
	mat.set_shader_parameter("glow", 0.5 * Fx.sm(Fx.p(f, pop, pop + 22.0)) + 1.0 * Fx.sm(Fx.p(f, l.x, l.y)))
