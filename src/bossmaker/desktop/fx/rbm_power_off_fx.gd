class_name RBMPowerOffFx
extends RBMDeskFx
## ゲームを終了する時（承認済みの 10）: 昔のテレビの電源を切るように、画面が横の線になり、点になって消える（0.6秒）。
## 今の画面は GPU の中の写し（hint_screen_texture）を読むだけで、CPU へ読み出さない。消えた後は黒のまま（呼び出し側がゲームを閉じる）。

const SHADER := preload("res://src/bossmaker/desktop/fx/rbm_power_off_fx.gdshader")
const BLACK := Color("050507")
## 線になるまで・点になるまで・光が消え始める・消えるコマ
const TO_LINE := 8.0
const TO_DOT := 15.0
const GLOW := 17.0
const GONE := 32.0
var _screen: ColorRect
var _front: Control

func _init() -> void:
	super()
	stay_after = true
	cues = [[0, "desk_crt_off", -7.0]]

func _begin() -> void:
	length = GONE + 2.0
	_screen = ColorRect.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_screen.material = m
	add_child(_screen)
	_front = Control.new()
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_light)
	add_child(_front)

func _step(f: float) -> void:
	var lit := f < TO_LINE
	_screen.visible = lit
	if lit:
		var k := p(f, 0.0, TO_LINE)
		var h := maxf(2.0, 360.0 * pow(1.0 - k, 2.4))
		var w := 640.0 * (1.0 + 0.02 * k)
		var m := _screen.material as ShaderMaterial
		m.set_shader_parameter("area", Vector4(roundf(320.0 - w / 2.0), roundf(180.0 - h / 2.0), roundf(w), roundf(h)))
		m.set_shader_parameter("k", k)
		m.set_shader_parameter("screen_scale", get_viewport().get_final_transform().get_scale())
	_front.queue_redraw()

## 途中で飛ばした時も、最後は真っ黒
func _end() -> void:
	frame = GONE
	_screen.visible = false
	_front.queue_redraw()

func _draw_light() -> void:
	if frame < TO_LINE:
		return
	box(_front, 0, 0, 640, 360, BLACK)
	var w := maxf(3.0, 640.0 * pow(1.0 - p(frame, TO_LINE, TO_DOT), 2.0))
	var fade_out := 1.0 - p(frame, GLOW, GONE)
	var x := roundf(320.0 - w / 2.0)
	for e: Array in [[14.0, 0.05], [8.0, 0.10], [4.0, 0.22]]:
		box(_front, x - e[0], 180.0 - e[0], w + e[0] * 2.0, e[0] * 2.0, Color(0.7, 0.85, 1.0, e[1] * fade_out))
	var h := 3.0 if frame < GLOW else 2.0
	box(_front, x, 180.0 - h / 2.0, w, h, Color(1, 1, 1, fade_out))
