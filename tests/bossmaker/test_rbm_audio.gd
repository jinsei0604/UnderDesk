extends GutTest
const Sound = preload("res://src/bossmaker/rbm_audio.gd")
const Motions = preload("res://src/bossmaker/visuals/rbm_motion_catalog.gd")
const Catalog = preload("res://src/bossmaker/rbm_audio_catalog.gd")

func test_approved_variants_load_as_wav() -> void:
	for key in Catalog.FILES:
		assert_true(load(Catalog.FILES[key]) is AudioStreamWAV, key)

func test_normal_attack_ignores_character_affinity() -> void:
	for asset in ["hero", "butler", "healer", "samurai", "tank"]:
		var entry := {"actor": 0, "action":"attack"}
		var result := Sound.event_key(entry, Motions.profile(entry), asset, "impact")
		assert_true(result.begins_with("neutral_"), asset)

func test_boss_attributes_and_aoe_share_one_principal_hit() -> void:
	for attr in ["FIRE", "ICE", "LIGHTNING", "WIND", "NEUTRAL"]:
		for target in ["single", "all"]:
			var entry := {"actor":"boss", "action":"skill", "skill_id":"custom"}
			var skill := {"type":"attack", "attribute":attr, "target":target}
			var result := Sound.event_key(entry, Motions.profile(entry, skill), "dragon", "impact")
			assert_eq(result, "boss_impact_mass" if attr == "NEUTRAL" else attr.to_lower()+"_impact_heavy")

func test_support_and_counter_stance_do_not_attack() -> void:
	var expected := {"healer_heal_single":"heal_hp", "healer_heal_all":"heal_hp", "butler_sp_gift":"heal_sp", "healer_sp_all":"heal_sp", "samurai_counter":"guard_set", "tank_guard_swap":"guard_set"}
	for id in expected:
		var entry := {"actor":0, "action":"skill", "skill_id":id}
		assert_eq(Sound.event_key(entry, Motions.profile(entry), "samurai", "impact"),expected[id])
	assert_eq(Sound.event_key({"failed":true}, {"kind":"failed"}, "hero", "impact"), "")

func test_real_stage_counter_and_cancel_are_presentation_only() -> void:
	var stage := preload("res://src/bossmaker/visuals/rbm_battle_stage.gd").new()
	add_child_autofree(stage)
	var audio: Node = stage.get_node("RBMAudio")
	audio.muted = true
	stage._entry = {"actor":"boss", "action":"attack", "target":1, "counter":true}
	stage._profile = Motions.profile(stage._entry)
	stage._actor = "boss"
	stage._counters.assign(["1"])
	var before: Dictionary = stage._entry.duplicate(true)
	stage._strike()
	assert_eq(audio.history.count("wind_impact_heavy"),0)
	stage._counter_impact()
	assert_eq(audio.history.count("wind_impact_heavy"),1)
	assert_eq(stage._entry,before)
	stage.cancel()
	assert_false(stage.is_playing())
	for player in audio._players: assert_false(player.playing)

## 2026-12-25: 中身を作り直す画面（アカウントのページなど）は、音の部品も外してから、自分を見せ直す。
## 外された後・消える前の部品が、もう無い親を見に行ってエラーになっていた。
func test_a_removed_audio_part_does_not_ask_its_missing_screen() -> void:
	var screen := Control.new()
	add_child_autofree(screen)
	var audio: Node = load("res://src/bossmaker/rbm_audio.gd").for_owner(screen)
	assert_eq(audio.get_parent(), screen)
	screen.remove_child(audio)
	audio.queue_free()
	screen.visible = false
	screen.visible = true
	assert_push_error_count(0)
	assert_engine_error_count(0)
	assert_ne(load("res://src/bossmaker/rbm_audio.gd").for_owner(screen), audio, "次に鳴らす時は新しい部品")

## 長い音（箱が開いた時の音楽）は、後から短い音がいくつ鳴っても途中で切れず、画面を離れたら一緒に止まる（2027-01-02）
func test_a_long_sound_is_not_cut_by_the_short_ones_after_it() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var audio := Sound.for_owner(host)
	audio.play_long("desk_key_open")
	assert_eq(audio._jumped.size(), 1)
	var long: AudioStreamPlayer = audio._jumped[0]
	assert_true(long.playing)
	for i in Sound.MAX_VOICES * 2:
		audio.play_sound("ui_cursor")
	assert_true(long.playing, "短い音は、8つの声の中だけで入れ替わる")
	assert_false(audio._players.has(long))
	host.visible = false
	assert_eq(audio._jumped.size(), 0, "画面を離れたら止まる")
	await get_tree().process_frame
	assert_false(is_instance_valid(long))
	audio.play_long("no_such_sound")
	assert_eq(audio._jumped.size(), 0)
