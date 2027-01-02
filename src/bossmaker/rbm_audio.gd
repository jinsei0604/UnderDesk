extends Node
## Presentation-only audio. No battle references, RNG, timers, or saved state.
const Catalog = preload("res://src/bossmaker/rbm_audio_catalog.gd")
const MAX_VOICES := 8
var muted := false
var history: Array[String] = []
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}
var _cursor_time := -1000

static func for_owner(node: Node) -> Node:
	var existing := node.get_node_or_null("RBMAudio")
	if existing != null:
		return existing
	var audio: Node = load("res://src/bossmaker/rbm_audio.gd").new()
	audio.name = "RBMAudio"
	node.add_child(audio)
	return audio

static func cue(node: Node, key: String) -> void:
	for_owner(node).play_sound(key)

func _ready() -> void:
	for i in MAX_VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	if get_parent() is CanvasItem:
		get_parent().visibility_changed.connect(func():
			# 画面の中身を作り直した時（アカウントのページなど）は、外された後・消える前にも呼ばれる
			var screen := get_parent() as CanvasItem
			if screen == null or not screen.is_visible_in_tree(): stop_all()
		)

func play_sound(key: String, gain_db: float = 0.0) -> void:
	if not Catalog.FILES.has(key):
		return
	history.append(key)
	if history.size() > 64: history.pop_front()
	if muted or not is_inside_tree() or _players.is_empty(): return
	if not _cache.has(key): _cache[key] = load(Catalog.FILES[key])
	var player := _players[_next]
	_next = (_next + 1) % MAX_VOICES
	if _fades.has(player):
		(_fades[player] as Tween).kill()
		_fades.erase(player)
	player.stop()
	player.stream = _cache[key]
	player.volume_db = -9.0 + gain_db
	player.play()

## 長い音（箱が開いた時の音楽など）: 後から短い音が続いても途中で切れないよう、MAX_VOICES とは別の再生役で鳴らす。stop_all() で一緒に止まる。
func play_long(key: String, gain_db: float = 0.0) -> void:
	if not Catalog.FILES.has(key):
		return
	history.append(key)
	if history.size() > 64: history.pop_front()
	if muted or not is_inside_tree(): return
	if not _cache.has(key): _cache[key] = load(Catalog.FILES[key])
	var player := AudioStreamPlayer.new()
	player.stream = _cache[key]
	player.volume_db = -9.0 + gain_db
	add_child(player)
	player.finished.connect(func():
		_jumped.erase(player)
		player.queue_free())
	_jumped.append(player)
	player.play()

func stop_all() -> void:
	for player in _players: player.stop()
	for player in _jumped:
		if is_instance_valid(player): player.queue_free()
	_jumped.clear()

## 通しの音（key）を、演出の時刻を飛ばした先（position 秒）から鳴らし直す（戦闘テンポ 2026-10-16、rbm_tempo_map.gd）。
## 今鳴っている声はそのまま fade 秒で消し、同じ音を飛ばした先から別の再生役で fade 秒かけて鳴らし始める。
## 鳴っていなければ何もしない。stop_all() で一緒に止まる。
## _jumped = MAX_VOICES とは別の再生役（play_long と、ここで鳴らし直した音）
var _jumped: Array[AudioStreamPlayer] = []
func jump(key: String, position: float, fade: float = 0.04) -> void:
	if not _cache.has(key):
		return
	for player in _players + _jumped:
		if not is_instance_valid(player) or not player.playing or player.stream != _cache[key]:
			continue
		var next := AudioStreamPlayer.new()
		next.stream = player.stream
		var volume := player.volume_db
		next.volume_db = -60.0
		add_child(next)
		next.play(clampf(position, 0.0, player.stream.get_length()))
		next.finished.connect(func():
			_jumped.erase(next)
			next.queue_free())
		_jumped.append(next)
		next.create_tween().tween_property(next, "volume_db", volume, fade)
		var out := player.create_tween()
		out.tween_property(player, "volume_db", -60.0, fade)
		if _jumped.has(player):
			out.tween_callback(func():
				_jumped.erase(player)
				player.queue_free())
		else:
			_fades[player] = out
			out.tween_callback(func():
				_fades.erase(player)
				player.stop())
		return
var _fades: Dictionary = {}

static func attribute_key(attribute: String, part: String) -> String:
	return attribute.to_lower() + "_" + part

## Return at most one principal cue per phase, including AoE.
static func event_key(entry: Dictionary, profile: Dictionary, actor_asset: String, phase: String) -> String:
	var kind := str(profile.get("kind", "failed"))
	if kind == "failed" or bool(entry.get("failed", false)): return ""
	var attr := str(profile.get("attribute", "NEUTRAL"))
	var supports := {"heal_single":"heal_hp", "heal_all":"heal_hp", "sp_single":"heal_sp", "sp_all":"heal_sp", "fire_buff":"buff_atk", "boss_buff":"buff_atk", "iai":"guard_set", "counter_stance":"guard_set", "protect":"guard_set", "guard_boost":"guard_set", "iron_wall":"guard_set", "defend":"guard_set"}
	if supports.has(kind):
		if phase == "impact": return supports[kind]
		if phase == "cast" and kind in ["fire_buff", "iai", "counter_stance"]: return attribute_key(attr, "cast")
		if phase == "release" and kind == "protect": return "cover_move"
		return ""
	if kind in ["normal", "hammer"] or attr == "NEUTRAL":
		if phase == "release":
			if str(entry.get("actor", "")) == "boss": return "boss_move_heavy"
			if actor_asset == "healer": return "neutral_staff_tap"
			return "neutral_blunt_swing" if actor_asset in ["tank", "butler"] else "neutral_sword_swing"
		if phase == "impact":
			if str(entry.get("actor", "")) == "boss": return "boss_impact_mass"
			return "neutral_impact_heavy" if actor_asset == "tank" else "neutral_impact_light"
		return ""
	if phase == "cast": return attribute_key(attr, "cast")
	if phase == "release": return attribute_key(attr, "swing" if kind in ["fire_slash", "fire_sweep", "fire_burst", "wind_slash", "wind_sweep"] else "move")
	if phase == "impact":
		var heavy := kind in ["fire_burst", "ice_grand", "boss_single", "boss_all", "fire_sweep", "ice_storm", "wind_sweep"]
		return attribute_key(attr, "impact_heavy" if heavy else "impact_light")
	return ""

func bind_ui(root: Node) -> void:
	if not is_in_group(UI_GROUP): add_to_group(UI_GROUP)
	for child in root.get_children(): bind_ui(child)
	if not root.has_meta("rbm_audio_bound") and root is BaseButton:
		root.set_meta("rbm_audio_bound", true)
		root.mouse_entered.connect(_hover.bind(root))
		root.focus_entered.connect(_hover.bind(root))
		root.button_down.connect(_button.bind(root))
		if root is OptionButton:
			root.item_selected.connect(func(_i): play_sound("ui_tab"))

func _hover(button: BaseButton) -> void:
	if not button.is_visible_in_tree() or button.disabled: return
	var now := Time.get_ticks_msec()
	if now - _cursor_time < 80: return
	_cursor_time = now
	_cursor_frame = Engine.get_process_frames()
	play_sound("ui_cursor")

## 押した時の短い演出（RBMDeskFx）が始まる時に呼ぶ: 画面が替わって選択が移っただけの「ピッ」を、演出の音に重ねない
## （このコマで鳴り始めた分を止め、続く 80ms も鳴らさない）。
const UI_GROUP := "rbm_ui_audio"
var _cursor_frame := -1
func hush_cursor() -> void:
	if _cursor_frame == Engine.get_process_frames() and _cache.has("ui_cursor"):
		for player in _players:
			if player.playing and player.stream == _cache["ui_cursor"]: player.stop()
	_cursor_time = Time.get_ticks_msec()

## ボタンの表示文字列から「戻る/キャンセル/終了」系かどうかを判定し、
## SEを出し分ける（純粋に演出用の推定であり、ゲームロジックには一切
## 関与しない）。言語切替でtext自体が英語表記("Back"/"Cancel"/"Exit"等)
## になっても同じ判定になるよう、日本語・英語どちらのキーワードも見る。
const _CANCEL_KEYWORDS_JA := ["戻", "キャンセル", "終了", "やめる"]
const _CANCEL_KEYWORDS_EN := ["back", "cancel", "exit", "quit"]

func _button(button: BaseButton) -> void:
	if button.disabled or not button.is_visible_in_tree(): return
	# 押した時の音を自分で決めるボタン（"" = ここでは鳴らさない。押した後の動きの方で鳴らす）
	if button.has_meta("rbm_press_sound"):
		if str(button.get_meta("rbm_press_sound")) != "": play_sound(str(button.get_meta("rbm_press_sound")))
		return
	var label: String = button.text if button is Button else str(button.name)
	var label_lower := label.to_lower()
	var is_cancel := false
	for keyword in _CANCEL_KEYWORDS_JA:
		if label.contains(keyword):
			is_cancel = true
			break
	if not is_cancel:
		for keyword in _CANCEL_KEYWORDS_EN:
			if label_lower.contains(keyword):
				is_cancel = true
				break
	play_sound("ui_cancel" if is_cancel else "ui_confirm")


