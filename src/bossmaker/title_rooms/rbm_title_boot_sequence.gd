extends Node
## タイトルで START を押した後の演出 A2（2026-12-21 ユーザー決定、約3.1秒）。
## モニターへ寄りながら正面から見た形に直る → 画面が消える → 光の線が開いて起動（カセットの印・ロゴ・ゲージ）
## → 画面いっぱいに広がる → 上から下へホームに書き換わる。
## 試作: C:\src\tools\claude-mc\title_boot_1221\rec_title2.gd の _step_a2・_wipe_home（時間割と音は動画で承認したまま）。
## 部屋（rbm_astronaut_boot_room.gd）のカメラを動かし、部屋を映す TextureRect（art）に補正と書き換えのシェーダーをかける。
## 書き換えはスクリーンショットを使わない: 下にあるホームはもう描かれているので、art の上側を捨てて見せる。
## 押す前は何もしない（シェーダーは単位行列で、押す前と同じ画素を読む）。押した時だけ部屋をウィンドウの画素の大きさで描く。

const BootScreen = preload("res://src/bossmaker/title_rooms/rbm_title_boot_screen.gd")
const START_FOCUS := Vector2(320, 180)
const MON := Vector2(428.5, 164.5)
const BOOT_AT := 0.55        # 起動の画面が点く時刻
const BOOT_LEN := 1.85       # 起動の画面の長さ（READY まで）
const LABEL_FADE := 0.3      # ロゴと START が消える時間
const WIPE_SECONDS := 0.36
const SHADER := """
shader_type canvas_item;
uniform vec3 r0 = vec3(1.0, 0.0, 0.0);
uniform vec3 r1 = vec3(0.0, 1.0, 0.0);
uniform vec3 r2 = vec3(0.0, 0.0, 1.0);
uniform float cut = -1.0;
void fragment() {
	vec3 p = vec3(UV, 1.0);
	vec3 s = vec3(dot(r0, p), dot(r1, p), dot(r2, p));
	vec4 c = texture(TEXTURE, clamp(s.xy / s.z, vec2(0.0), vec2(1.0)));
	float d = UV.y - cut;
	if (d < 0.0) discard;
	float band = 1.0 - smoothstep(0.0, 0.012, d);
	c.rgb = mix(c.rgb, vec3(0.80, 0.97, 1.0), band * 0.9);
	COLOR = c;
}
"""
## 音（試作と同じ時刻・音量。SE のバス）
const SOUNDS := {
	"crt_off": preload("res://assets_bossmaker/audio/encounter/crt_off.wav"),
	"tv_on": preload("res://assets_bossmaker/audio/encounter/tv_on.wav"),
	"core_boot": preload("res://assets_bossmaker/audio/title_boot/sfx_system_core_boot.wav"),
	"gauge_step": preload("res://assets_bossmaker/audio/title_boot/sfx_gauge_step.wav"),
	"gauge_complete": preload("res://assets_bossmaker/audio/title_boot/sfx_gauge_complete.wav"),
	"online_chime": preload("res://assets_bossmaker/audio/title_boot/sfx_online_chime.wav"),
	"screen": preload("res://assets_bossmaker/audio/ui_screen.wav"),
}

var running := false
var t := 0.0
var _shell: Control
var _room: Node2D
var _viewport: SubViewport
var _art: TextureRect
var _backdrop: CanvasItem
var _labels: Array = []
var _material: ShaderMaterial
var _screen_view: SubViewport
var _screen: Control
var _cues: Array = []
var _wiping := false

## 押す前の準備（シェーダーと起動の画面を先に作っておき、押した瞬間に作らない）
func prepare(shell: Control, room: Node2D, viewport: SubViewport, art: TextureRect, backdrop: CanvasItem, labels: Array) -> void:
	_shell = shell
	_room = room
	_viewport = viewport
	_art = art
	_backdrop = backdrop
	_labels = labels
	_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SHADER
	_material.shader = shader
	_art.material = _material
	_room.display_mat = _material
	_screen_view = SubViewport.new()
	_screen_view.name = "BootScreenViewport"
	_screen_view.size = Vector2i(BootScreen.SIZE)
	_screen_view.disable_3d = true
	_screen_view.gui_disable_input = true
	_screen_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_screen_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_screen = BootScreen.new()
	_screen_view.add_child(_screen)
	add_child(_screen_view)
	_room.screen_tex = _screen_view.get_texture()

func start() -> void:
	running = true
	t = 0.0
	_wiping = false
	# 部屋をウィンドウの画素の大きさで描く（寄っても細かく、補正しても粗くならない）
	var b := _pixel_scale()
	_viewport.size = Vector2i(640 * b, 360 * b)
	_room.base = float(b)
	_room.camera_active = true
	_room.apply_camera()
	_screen_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for label in _labels:
		if is_instance_valid(label):
			label.create_tween().tween_property(label, "self_modulate:a", 0.0, LABEL_FADE)
	_cues.clear()
	_cue(0.30, "crt_off", -17.0)
	_cue(BOOT_AT, "tv_on", -9.0)
	_cue(BOOT_AT + 0.02, "core_boot", -17.5)
	_cue(BOOT_AT + 0.46, "gauge_complete", -22.0)
	for i in range(10): _cue(BOOT_AT + 0.92 + i * 0.06, "gauge_step", -15.0)
	_cue(BOOT_AT + 1.54, "gauge_complete", -16.5)
	_cue(BOOT_AT + 1.78, "online_chime", -18.0)

## 部屋を描く倍率（640x360 の何倍か）。窓の画素の大きさに合わせる（1280x720 = 2、1920x1080 = 3、上限 4）
func _pixel_scale() -> int:
	var px := _shell.get_viewport().get_final_transform().get_scale().x
	var canvas_scale := 1.0
	var canvas := _art.get_parent() as Control
	if canvas != null: canvas_scale = canvas.scale.x
	return clampi(roundi(1280.0 * canvas_scale * px / 640.0), 2, 4)

## 1コマ進める。終わったら true
func step(delta: float) -> bool:
	if not running: return false
	t += delta
	_fire()
	var e := io(t / 1.45)
	_room.zoom = zlerp(1.0, 3.75, e)
	_room.focus = START_FOCUS.lerp(MON, e)
	_room.warp = io(ramp(t, 0.1, 1.3))
	_room.astro_out = io(ramp(t, 0.15, 0.85))
	_room.screen_dark = ramp(t, 0.3, 0.4)
	_room.screen_light = 1.0 - ramp(t, 0.3, 0.4)
	_room.screen_alpha = 1.0 if t >= BOOT_AT else 0.0
	_room.boot_light = ramp(t, BOOT_AT + 0.1, BOOT_AT + 0.45)
	_screen.t = t - BOOT_AT
	var x0 := BOOT_AT + BOOT_LEN
	_room.expand = 0.0
	if t >= x0:
		var k := io(ramp(t, x0, x0 + 0.32))
		_room.zoom = zlerp(3.75, 4.5, k)
		_room.expand = k
	_room.apply_camera()
	var at := x0 + 0.34
	if t < at: return false
	if not _wiping:
		_wiping = true
		# 上から下へホームに書き換わる（下にあるホームを見せる。窓の黒い余白も消す）
		_backdrop.hide()
		_play("screen", -9.0)
	var w := ramp(t, at, at + WIPE_SECONDS)
	_material.set_shader_parameter("cut", lerpf(-0.02, 1.03, w))
	return w >= 1.0

## 終わった後: 押す前の状態へ戻す（大きく描いた部屋の画面を小さく戻す）
func finish() -> void:
	running = false
	_screen_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_screen.t = -1.0
	_room.reset_camera()
	_viewport.size = Vector2i(640, 360)
	_material.set_shader_parameter("cut", -1.0)
	_room.apply_identity_warp()
	_backdrop.show()
	for label in _labels:
		if is_instance_valid(label): label.self_modulate.a = 1.0

func _cue(at: float, key: String, db: float) -> void:
	_cues.append([at, key, db])

func _fire() -> void:
	for c in _cues.duplicate():
		if t >= float(c[0]):
			_play(c[1], c[2])
			_cues.erase(c)

## 鳴り終わるまで消さない（タイトルが隠れた後も最後の音は鳴り続ける）
func _play(key: String, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SOUNDS[key]
	p.volume_db = db
	if AudioServer.get_bus_index(RBMGameSettings.SE_BUS) >= 0: p.bus = RBMGameSettings.SE_BUS
	_shell.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

static func io(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0

static func ramp(v: float, a: float, b: float) -> float:
	return clampf((v - a) / (b - a), 0.0, 1.0)

## 拡大は割合で（見た目に同じ速さで寄る）
static func zlerp(a: float, b: float, e: float) -> float:
	return exp(lerpf(log(a), log(b), e))
