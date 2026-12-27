extends "res://tools/verify_encounter_gpu.gd"
## Production dispatch and result integration. Real challenge/clear-check UI, offline fixtures.
const Victory = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
var subject := "dragon"
var awakened_case := false
var selected_checked := false
## 決着より前に鳴った同じ音の数（機械武者の登場 rbm_intro_musha.gd も musha_break を1回鳴らす。2026-12-25）
var sounds_before := 0
const SOUNDS := {"dragon":"dragon_detonation","musha":"musha_break","astronaut":"astro_collapse","gentleman":"gentleman_burst"}
## 2026-12-27 の作り直しで、覚醒前の撃破でもその音を1回鳴らすボス
const NORMAL_TOO := ["dragon"]

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	tree.root.size = Vector2i(1280,720)
	tree.root.content_scale_size = Vector2i(1280,720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(out)
	TranslationServer.set_locale("ja")
	var forms: Array = [false,true]
	if _arg("forms","") == "awakened": forms = [true]
	if _arg("forms","") == "normal": forms = [false]
	for boss_id in _arg("bosses","dragon,musha,astronaut,gentleman").split(","):
		subject = boss_id
		for route in _arg("routes","challenge,clear_check").split(","):
			for awakened in forms:
				awakened_case = awakened
				selected_checked = false
				sounds_before = 0
				await _run(subject,route,false,false)
	var failed := checks.filter(func(c): return not c.ok).size()
	FileAccess.open(out.path_join("encounter-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failed":failed,"perf":perf_results},"\t"))
	print("AWAKENED_INTEGRATION_DONE checks=",checks.size()," failed=",failed)
	_gpu_verification_completed = true
	return 0 if failed == 0 else 1

func _draft(boss: String, hp: int) -> RBMCreatorDraft:
	var d := super._draft(boss,hp)
	if awakened_case:
		d.set_awakening({"conditions":[{"type":"turn_at_least","turn":2}],"condition_logic":"AND","buff":{},"heal":{}})
		d.record_clear_check_success()
		d.publish()
	return d

func _pace(seconds: float) -> void:
	if is_equal_approx(seconds,0.8) and awakened_case:
		# Real defend commands reach turn two without killing the boss in turn one.
		for i in range(8):
			if view.session.battle.is_awakened: break
			view.act_defend(view.session.pending_ally_id())
			var start := Time.get_ticks_msec()
			while bool(view.call("_is_busy")) and Time.get_ticks_msec()-start < 15000:
				await tree.process_frame
		await _frames(2)
		_check("Awakening reached through a resolved action",view.session.battle.is_awakened and director.boss_asset()==subject+"_awakened")
	await super._pace(seconds)

func _perf_sample() -> void:
	super._perf_sample()
	if not selected_checked and is_instance_valid(director) and is_instance_valid(director.get("_victory")):
		selected_checked = true
		sounds_before = _detonations()
		var p = director.get("_victory")
		var asset: String = subject+"_awakened" if awakened_case else subject
		var missing: Array = Victory.final_blow_paths(asset).filter(func(path): return not ResourceLoader.has_cached(path))
		_check("Defeat materials are ready at the final impact "+str(missing),missing.is_empty())
		_check("Production defeat dispatch: "+("awakened" if awakened_case else "normal"),p.defeat.get_script()==Victory.defeat_script(asset))

func _detonations() -> int:
	return director.audio.history.filter(func(e): return e[1]=="enc:"+SOUNDS[subject]).size()

func _shutdown() -> void:
	if is_instance_valid(director) and is_instance_valid(director.get("_victory")):
		if awakened_case:
			var vp = director.get("_victory")
			var st := _stage()
			_check("Awakened body stays invisible at result",not st._visuals.boss.visible and vp.defeat.gone)
			_check("Awakened aura stays invisible at result",not st.get("_"+subject+"_aura").visible and not st.get("_"+subject+"_aura").is_processing())
			if subject == "musha":
				_check("Musha separate ink stays invisible at result",not st._musha_ink.back.disp.visible and not st._musha_ink.mid.disp.visible and not st._musha_ink.top.disp.visible and not st._musha_idle.visible)
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png(out.path_join("result_"+str(checks.size())+".png"))
		_check("The big sound of the defeat is played once",_detonations()-sounds_before==(1 if awakened_case or subject in NORMAL_TOO else 0))
		var host: Node = director.get("_victory").defeat.host
		var host_ref: WeakRef = weakref(host)
		var drawing: Array = host.find_children("*","SubViewport",true,false).filter(func(v): return v.render_target_update_mode == SubViewport.UPDATE_ALWAYS and not v.get_parent() is RBMFxPixelLayer)
		_check("No hidden picture keeps rendering behind the result",drawing.is_empty())
		var s := _stage()
		director.cancel()
		await _frames(2)
		_check("Defeat layers freed on cancellation",host_ref.get_ref() == null)
		_check("Defeat cancellation restores aura and removes layers",s.get("_"+subject+"_aura").is_processing() and _leftovers().is_empty())
	await super._shutdown()
