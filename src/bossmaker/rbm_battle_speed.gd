class_name RBMBattleSpeed
extends Node

## 戦闘の速さ（1倍／2倍、2026-12-03 ユーザーの依頼。表示専用。戦闘の状態・乱数・行動の順番・記録には触れない）。
## TEST BATTLE・クリアチェック・挑戦の戦闘画面に1つずつ置く（RBMFullscreenBattleUi が作る）。行動順の枠の右上のボタンで
## 1倍と2倍を切り替え、選んだ速さは次の戦闘でも覚えておく（RBMGameSettings の battle_speed）。
##
## 速めるのは「行動の演出を再生している間」だけ（presenter が再生中）。コマンドを選んでいる間・戦闘の前の登場・
## 決着の後の勝利の演出（ボスの撃破・耐久勝利の退場を含む）は、いつも1倍（決着の命中で勝利の演出が始まった瞬間から1倍に戻す）。
## 覚醒の演出（ボスの覚醒・味方の覚醒）も、戦闘の行動ではないので2倍を選んでいても1倍で流す（2026-12-07 ユーザーの依頼。
## keeps_normal_speed()。その出来事が始まった時点ですぐ1倍に戻し、次の行動の演出が始まったらまた速める）。
## - 映像: その間だけ Engine.time_scale を速さにする（演出の Tween・粒・数字・HUD のバーの動きが同じ割合で速くなる）。
## - 音: 演出の音（戦場の中で鳴る AudioStreamPlayer）を、速さの分だけ速く再生し、音の高さは変えない（SE より先に
##   「SEFast」バスを通す。バスの PitchShift が、速く再生して上がった高さを元へ戻す）。命中と音がずれない。
##   BGM・画面の操作の音は変えない。鳴っている途中の音は、鳴り終わってから元へ戻す（途中で遅くならない）。
## 1倍の時は何もしない（今までと同じ）。

const SPEEDS := [1.0, 2.0]
const FAST_BUS := "SEFast"
const META_BASE := "rbm_speed_base_pitch"
const META_BUS := "rbm_speed_base_bus"
const META_STREAM := "rbm_speed_stream"

var view: Control
var button: Button
var _applied := 1.0
var _tracked: Array[AudioStreamPlayer] = []
## presenter が今再生している出来事（entry_started で受け取る）。
var _current_entry: Dictionary = {}
var _presenter: Node

func setup(battle_view: Control, speed_button: Button) -> void:
	view = battle_view
	button = speed_button
	if is_instance_valid(button):
		button.pressed.connect(toggle)
	_refresh_button()
	_connect_presenter()

func _ready() -> void:
	name = "BattleSpeed"
	get_tree().node_added.connect(_on_node_added)

func _exit_tree() -> void:
	_apply(1.0)
	_release_all()

## 選んでいる速さ（1.0 か 2.0）。
static func chosen() -> float:
	return clampf(RBMGameSettings.battle_speed, 1.0, 2.0)

func toggle() -> void:
	RBMGameSettings.set_battle_speed(2.0 if chosen() < 1.5 else 1.0)
	_refresh_button()

func _refresh_button() -> void:
	if not is_instance_valid(button):
		return
	var fast := chosen() > 1.5
	button.text = "▶▶ 2x" if fast else "▶ 1x"
	button.tooltip_text = tr("戦闘の速さ（演出を2倍の速さで見る）")
	button.set_meta("speed_fast", fast)
	# ドット絵の窓の戦闘画面（rbm_battle_hud_pixel.gd）は字を自分で描くので、色は meta で渡す（Button の字の色は透明のまま）
	if button.has_meta("px_text"):
		button.set_meta("px_text_color", Color("ffe25a") if fast else Color("f4f6ff"))
		button.queue_redraw()
	else:
		button.add_theme_color_override("font_color", Color("ffd27a") if fast else Color("c3ccd3"))

## 2倍を選んでいても1倍で流す出来事か（戦闘の行動ではない演出）。ボスの覚醒と味方の覚醒。
## 味方の覚醒は、覚醒のスキルの結果（awakening_multiplier）を持つ出来事（RBMBattleStage が専用の演出を選ぶ条件と同じ）。
static func keeps_normal_speed(entry: Dictionary) -> bool:
	var action := str(entry.get("action", ""))
	if action == "awakening":
		return true
	return action == "skill" and entry.has("awakening_multiplier")

## 今、速めてよいか（行動の演出の再生中で、覚醒・登場・勝利の演出ではない）。
func wants_fast() -> bool:
	if not is_instance_valid(view) or not view.is_visible_in_tree():
		return false
	var presenter = view.get("_presenter")
	if not is_instance_valid(presenter) or not presenter.is_playing():
		return false
	if keeps_normal_speed(_current_entry):
		return false
	var encounter = view.get("_encounter")
	if is_instance_valid(encounter) and encounter.is_playing():
		return false
	return true

func _process(_delta: float) -> void:
	_connect_presenter()
	if is_instance_valid(button) and bool(button.get_meta("speed_fast", false)) != (chosen() > 1.5):
		_refresh_button()
	var target := chosen() if wants_fast() else 1.0
	if not is_equal_approx(target, _applied):
		_apply(target)
	_keep_players()

func _connect_presenter() -> void:
	if not is_instance_valid(view):
		return
	var presenter = view.get("_presenter")
	if not presenter is Node or presenter == _presenter:
		return
	_presenter = presenter
	_current_entry = {}
	if _presenter.has_signal("entry_started") and not _presenter.is_connected("entry_started", _on_entry_started):
		_presenter.connect("entry_started", _on_entry_started)

func _on_entry_started(entry: Dictionary) -> void:
	_current_entry = entry
	# 覚醒の演出の最初のフレームから1倍で進める（次の _process を待たない）
	if keeps_normal_speed(entry) and _applied > 1.0:
		_apply(1.0)

func _apply(speed: float) -> void:
	_applied = speed
	Engine.time_scale = speed
	if speed > 1.0:
		_ensure_fast_bus(speed)
		for p in _stage_players():
			_track(p)

## 戦場（ステージ）の中の再生役。
func _stage_players() -> Array:
	var stage := _stage()
	if not is_instance_valid(stage):
		return []
	return stage.find_children("*", "AudioStreamPlayer", true, false)

func _stage() -> Node:
	if not is_instance_valid(view):
		return null
	var row = view.get("_battlefield_ally_row")
	if row is Node and (row as Node).has_meta("visual_stage"):
		return (row as Node).get_meta("visual_stage") as Node
	return null

func _on_node_added(node: Node) -> void:
	if _applied <= 1.0 or not node is AudioStreamPlayer:
		return
	var stage := _stage()
	if is_instance_valid(stage) and stage.is_ancestor_of(node):
		_track(node as AudioStreamPlayer)

func _track(p: AudioStreamPlayer) -> void:
	if _tracked.has(p):
		return
	_tracked.append(p)
	p.set_meta(META_BASE, p.pitch_scale)
	p.set_meta(META_BUS, p.bus)

## 速めている間は、演出の音を速く（高さは FAST_BUS で戻す）。1倍に戻ったら、鳴り終わった物から元へ戻す。
func _keep_players() -> void:
	for i in range(_tracked.size() - 1, -1, -1):
		var p := _tracked[i]
		if not is_instance_valid(p):
			_tracked.remove_at(i)
			continue
		var base := float(p.get_meta(META_BASE, 1.0))
		if _applied > 1.0:
			p.set_meta(META_STREAM, p.stream)
			var want := base * _applied
			if not is_equal_approx(p.pitch_scale, want):
				# 演出が自分で高さを決め直した（鳴らす前に pitch_scale を入れた）。それを新しい元にする
				base = p.pitch_scale
				p.set_meta(META_BASE, base)
				want = base * _applied
			p.pitch_scale = want
			if str(p.bus) != FAST_BUS:
				p.set_meta(META_BUS, p.bus)
				p.bus = FAST_BUS
		elif not p.playing or p.stream != p.get_meta(META_STREAM, p.stream):
			# 鳴り終わった・1倍に戻った後で別の音を鳴らし始めた（覚醒の演出の音など）物は、すぐ元の速さへ
			_restore(p)
			_tracked.remove_at(i)

func _restore(p: AudioStreamPlayer) -> void:
	p.pitch_scale = float(p.get_meta(META_BASE, 1.0))
	p.bus = StringName(p.get_meta(META_BUS, RBMGameSettings.SE_BUS))
	p.remove_meta(META_BASE)
	p.remove_meta(META_BUS)
	p.remove_meta(META_STREAM)

func _release_all() -> void:
	for p in _tracked:
		if is_instance_valid(p):
			_restore(p)
	_tracked.clear()

## 速く再生して上がった音の高さを戻すバス（SE へ送る。SE の音量の設定がそのまま効く）。
static func _ensure_fast_bus(speed: float) -> void:
	RBMGameSettings.ensure_se_bus()
	var index := AudioServer.get_bus_index(FAST_BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, FAST_BUS)
		AudioServer.set_bus_send(index, RBMGameSettings.SE_BUS)
		var shift := AudioEffectPitchShift.new()
		shift.oversampling = 4
		shift.fft_size = AudioEffectPitchShift.FFT_SIZE_1024
		AudioServer.add_bus_effect(index, shift)
	var effect := AudioServer.get_bus_effect(index, 0) as AudioEffectPitchShift
	if effect != null:
		effect.pitch_scale = 1.0 / speed
