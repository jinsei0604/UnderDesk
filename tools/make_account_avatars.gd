extends SceneTree
## アカウントの画像（RBMAvatar）を前もって画像にする道具。全部をその場で作ると約0.2秒止まるため、
## 選べる画像（初期のアイコンを除く）を assets_bossmaker/ui/avatars/<id>.png に書く。体験版で選べない物も作る。
##   godot --headless --path . -s res://tools/make_account_avatars.gd
## その後、取り込み（godot --headless --path . --editor --import --quit）をする。
## 切り出し（RBMAvatar.REGIONS）・オーラ（RBMAvatar.AURAS）・しるしの絵（rbm_avatar_sigils.gd）・元の絵を変えたら作り直す
## （tests/bossmaker/test_rbm_account_page.gd が、置いた画像と作り直した物が同じかを確かめる）。

func _initialize() -> void:
	var dir := ProjectSettings.globalize_path(RBMAvatar.IMAGE_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var failed := 0
	var made := 0
	for id in all_ids():
		var img := RBMAvatar.image(id)
		if img == null:
			push_error("絵を作れない: " + id)
			failed += 1
			continue
		var err := img.save_png(ProjectSettings.globalize_path(RBMAvatar.image_path(id)))
		if err != OK:
			push_error("書けない: %s (%d)" % [id, err])
			failed += 1
			continue
		made += 1
	print("MAKE_ACCOUNT_AVATARS made=%d failed=%d" % [made, failed])
	quit(1 if failed > 0 else 0)

## 製品版で選べる全部（初期のアイコンを除く）。
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	out.append_array(RBMAvatar.ally_choices())
	out.append_array(RBMAvatar.ally_awakened_choices())
	for id in RBMVisualAssets.BOSS_IDS:
		out.append(str(id))
	for id in RBMVisualAssets.BOSS_IDS:
		var aw := str(id) + RBMAvatar.AWAKENED_SUFFIX
		if RBMAvatar.is_known(aw) and RBMVisualAssets.has_awakened_design(str(id)):
			out.append(aw)
	for id in RBMVisualAssets.BOSS_IDS:
		if RBMAvatar.is_known(RBMAvatar.SIGIL_PREFIX + str(id)):
			out.append(RBMAvatar.SIGIL_PREFIX + str(id))
	out.append_array(RBMAvatar.ally_sigil_choices())
	return out
