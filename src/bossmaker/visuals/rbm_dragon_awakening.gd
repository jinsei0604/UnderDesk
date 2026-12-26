extends Node2D
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）
## Dragon-only awakening overlay. It reads presentation time; no battle/RNG access.
## The owner supplies animated mouth/eye anchors from the same body renderer.
const Body = preload("res://src/bossmaker/visuals/rbm_dragon_body.gd")
const DURATION := 5.45
const REVEAL_TIME := 3.04
const DARK_START := 2.32
## 叫び声（2026-10-28）: 登場演出と同じ素材・同じ音量（enc:dragon_roar を +2dB）。解放（REVEAL_TIME）の瞬間、覚醒の音の爆発
## （dragon_awakening.wav の 3.04 秒）と同時に鳴らし始める（ユーザーの指定）。登場演出と同じく最後まで鳴らす。
## 途中で読み込むと止まるので、ここで先に読んでおく（RBMAudio は同じ物を load で受け取る）。
const ROAR_STREAM := preload("res://assets_bossmaker/audio/encounter/dragon_roar.wav")
const ROAR_TIME := REVEAL_TIME
const ROAR_GAIN_DB := 2.0
var age := -1.0
var home := Vector2.ZERO
var mouth := Vector2.ZERO
var eye := Vector2.ZERO
var body_height := 180.0
var active := false
var _stage: Control
var _body: Node2D
var _boss_visible := true
var _revealed := false
var _released := false
var _thundered := false
var _erupted := false
var _roared := false
var _shake := Vector2.ZERO
## 2026-11-26 ユーザー承認: 今の流れのまま、画面全体に黒い雷を重ねる（dragon/rbm_dragon_awaken_bolts.gd）
const Bolts = preload("res://src/bossmaker/visuals/dragon/rbm_dragon_awaken_bolts.gd")
var _bolts: Node2D
## 2026-12-26: 炎・煙・暗転・解放の絵（dragon/rbm_dragon_awaken_fx.gd）
const AwakenFx = preload("res://src/bossmaker/visuals/dragon/rbm_dragon_awaken_fx.gd")
var _fx: RBMDragonFxBase
var _fx_back: Node2D
var _fx_front: Node2D

## 事前読み込み（rbm_presentation_warmup.gd）: 黒い雷が使う画面全体の処理のシェーダー（中身の準備まで済ませる）・焼いた爆発の本・
## 姿を現した後の体のコマ（_body_state の pose）
static func warm_paths(_asset_id: String, _kind: String) -> Array[String]:
	var out: Array[String] = ["res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader"]
	RBMFxBook.add_warm(out, "dragon:awakening")
	for pose in [0, 4, 8, 9, 10]:
		out.append(RBMVisualAssets.frame_path("dragon_awakened", pose))
	return out

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func play(stage: Control) -> Tween:
	_stage = stage
	active = true
	stage._playing = true
	stage._phase = "awakening"
	stage._awakened_appearance_applied = false
	home = stage._foot("boss")
	body_height = stage.Assets.display_height(str(stage._asset_ids["boss"]))
	var boss: Control = stage._visuals["boss"]
	_boss_visible = boss.visible
	_body = Body.new()
	# Stage z=3 for the body, z=90 for black fire/darkness above the party.
	z_index = 90
	_body.z_index = -87
	add_child(_body)
	_body.configure(stage)
	_fx_back = Node2D.new()
	_fx_back.scale = Vector2(2, 2)
	_fx_back.z_index = -89
	add_child(_fx_back)
	_fx_front = Node2D.new()
	_fx_front.scale = Vector2(2, 2)
	add_child(_fx_front)
	_fx = AwakenFx.new()
	_fx.awakened = true
	_fx.home = home * 0.5
	_fx.mid = _fx_front
	_fx_back.add_child(_fx)
	_fx.setup(_fx_back, _fx_front, [])
	_bolts = Bolts.new()
	add_child(_bolts)
	_bolts.setup(stage)
	boss.visible = false
	_play_sound("dragon_awakening", 0.0)
	advance(0.0)
	var tween := create_tween()
	tween.tween_method(advance, 0.0, DURATION, DURATION)
	tween.tween_callback(stage._finish_awakening_entry)
	return tween

func advance(time: float) -> void:
	_clear_shake()
	age = time
	if active and is_instance_valid(_stage):
		if age >= 0.55 and not _erupted:
			_erupted = true
		if age >= ROAR_TIME and not _roared:
			_roared = true
			_play_sound("dragon_roar", ROAR_GAIN_DB)
		if age >= DARK_START and not _revealed:
			_revealed = true
			_stage._awakened_appearance_applied = true
			_stage._apply_awakened_appearance()
			_body.refresh_asset()
		if age >= 1.30 and not _thundered:
			_thundered = true
		if age >= REVEAL_TIME and not _released:
			_released = true
		var state := _body_state(age)
		_body.advance(state)
		# 殻の中の体は炎に包まれて黒い影になり、弾けた瞬間に色が戻る
		var ink := smoothstep(0.75, 1.35, age) * (1.0 - smoothstep(REVEAL_TIME, REVEAL_TIME + 0.10, age))
		_body.modulate = Color(1.0 - 0.93 * ink, 1.0 - 0.95 * ink, 1.0 - 0.94 * ink, 1.0)
		# Fallback anchors are replaced by Body's exact pose anchors when available.
		mouth = home + Vector2(-body_height * 0.43, -body_height * 0.88)
		eye = home + Vector2(-body_height * 0.39, -body_height * 0.83)
		if _body.has_method("mouth_point"):
			mouth = _body.call("mouth_point")
		if _body.has_method("eye_point"):
			eye = _body.call("eye_point")
		if is_instance_valid(_fx):
			_fx.mouth = mouth * 0.5
			_fx.eye = eye * 0.5
			_fx.advance(age, "", home * 0.5)
		if is_instance_valid(_bolts):
			_bolts.advance(age, home, eye)
		var force := 0.0
		if age>=.55 and age<2.16: force=2+smoothstep(.55,2.16,age)*4
		if age>=1.30 and age<1.95: force+=12*(1-(age-1.30)/.65)
		if age>=3.04 and age<4.14: force=46*(1-(age-3.04)/1.10)
		if age>=2.16 and age<2.87: force=0.0
		_shake=Vector2(sin(age*107)*force,cos(age*89)*force*.75).round()
		for visual in _stage._visuals.values():
			visual.position += _shake
		position = _shake

func _body_state(time: float) -> Dictionary:
	var crouch := smoothstep(0.0, 0.50, time) * (1.0 - smoothstep(0.83, 1.20, time))
	var roar := smoothstep(1.02, 1.32, time) * (1.0 - smoothstep(2.66, 3.48, time))
	var pose := 10 if time < 0.95 else (9 if time < 3.12 else 0)
	if time < 0.12:
		pose = 0
	var state={"pose":pose,"foot":home,"scale":Vector2(1.0+crouch*.08+roar*.045,1.0-crouch*.16+roar*.10),"neck":0.0}
	if time>=2.16 and time<2.68: state.pose=10
	elif time>=2.68 and time<2.86: state.pose=4
	elif time>=2.86 and time<3.04: state.pose=8
	elif time>=3.04 and time<3.85:
		state.pose=9
		state.scale=Vector2(1.06,1.06)
	elif time>=3.85 and time<4.2: state.pose=4
	elif time>=4.2: state={"pose":0,"foot":home,"scale":Vector2.ONE,"neck":0.0}
	return state

func _play_sound(key: String, gain: float) -> void:
	if is_instance_valid(_stage) and is_instance_valid(_stage._sound):
		_stage._sound.play_sound(key, gain)

func _clear_shake() -> void:
	if _shake != Vector2.ZERO and is_instance_valid(_stage):
		for visual in _stage._visuals.values():
			if is_instance_valid(visual):
				visual.position -= _shake
	_shake = Vector2.ZERO
	position = Vector2.ZERO

func stop() -> void:
	_clear_shake()
	if is_instance_valid(_stage):
		var boss: Control = _stage._visuals.get("boss")
		if is_instance_valid(boss):
			boss.visible = _boss_visible
	active = false
	visible = false
	age = -1.0
	_stage = null
