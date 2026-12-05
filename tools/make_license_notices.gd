extends SceneTree
## licenses/LICENSES.txt・licenses/GODOT_COPYRIGHT.txt を作り直す（中身は tools/license_notices.gd）。
## 起動: godot --headless --path . -s res://tools/make_license_notices.gd [-- --check]
## Godot・GodotSteam・文字・他者の素材を入れ替えた時に実行し、できた文書を読んで確かめてから commit する。
## --check: 書かずに、今のファイルが最新か確かめるだけ（古ければ 1 で終わる。tools/build_release_windows.sh が使う）。
const Notices = preload("res://tools/license_notices.gd")

func _init() -> void:
	var check := "--check" in OS.get_cmdline_user_args()
	var built: Dictionary = Notices.build()
	if not (built.errors as Array).is_empty():
		for e in built.errors:
			printerr("LICENSE_NOTICES_ERROR ", e)
		quit(1)
		return
	var stale := 0
	for name in [Notices.MAIN_FILE, Notices.GODOT_FILE]:
		var path: String = Notices.OUT_DIR.path_join(name)
		if check:
			var now := Notices.normalize(FileAccess.get_file_as_bytes(path)) if FileAccess.file_exists(path) else ""
			if now != String(built[name]):
				printerr("LICENSE_NOTICES_STALE ", path, "（tools/make_license_notices.gd で作り直して、読んで確かめる）")
				stale += 1
			continue
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Notices.OUT_DIR))
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(Notices.file_bytes(built[name]))
		f.close()
		print("LICENSE_NOTICES_WRITTEN ", path, " lines=", String(built[name]).count("\n"))
	if check and stale == 0:
		print("LICENSE_NOTICES_OK")
	quit(1 if stale > 0 else 0)
