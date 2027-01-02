extends SceneTree

## 書き出した pck の中身を確かめる（2026-10-18、P0）。書き出しの後に、エディター（同じ版）で pck を読んで動かす:
##   Godot_v4.7.2-stable_win64_console.exe --headless --main-pack <書き出し>/MakersAndChallengers.pck \
##       -s <リポジトリ>/tools/check_release_pack.gd -- --report=<出力.json>
## 確かめること: 配布用の公開設定が入っている（https・公開用の鍵だけ）、ローカルの設定・Steam の開発用 ID・
## テスト・検証の道具・資料が入っていない、ゲームの起動に要るものが入っている。値は出力しない。
## 2026-12-25: HAMALからの挑戦状が全部（2027-01-02 から表と裏の30体）読める・最初の起動の準備が描く効果が入っている
## （どちらも、無くてもエラーにならず、手紙が出ない・最初の戦闘で止まるだけなので、ここで見つける）。
## 2027-01-02: 見本のボス・中国語の訳と字体・鍵を開ける演出の絵も同じ（無いと、棚が空く・字が □ になる・鍵が出ない）。

const REQUIRED := ["supabase_public.env", "project.binary", "src/bossmaker/rbm_game_root.tscn", "localization/ui_strings.en.translation",
	"localization/ui_strings.zh.translation"]
## 無くても書き出しは通るが、画面から消える物（中国語の字体 = RBMDesktop.ZH_FONTS、鍵を開ける演出の絵）
const REQUIRED_RESOURCES := ["res://assets_bossmaker/fonts/MCPixel12zh-Regular.ttf", "res://assets_bossmaker/fonts/MCPixel12zh-Bold.ttf",
	"res://assets_bossmaker/fonts/MCPixel10zh-Regular.ttf", "res://assets_bossmaker/ui/author/unlock_key.res"]
const SAMPLES := "res://src/bossmaker/creator/samples/rbm_sample_bosses.gd"
const FORBIDDEN_FILES := ["supabase_poc.local.env", "supabase_poc.local.env.example", "steam_dev_appid.local.txt", "steam_appid.txt", "export_presets.cfg"]
const FORBIDDEN_DIRS := ["tests", "prototypes", "supabase", "docs", "addons/gut"]

var files: Array[String] = []

func _initialize() -> void:
	_walk("res://")
	var problems: Array[String] = []
	for r in REQUIRED:
		if not _has(r):
			problems.append("missing: " + r)
	for f in FORBIDDEN_FILES:
		if _has(f):
			problems.append("must not ship: " + f)
	for d in FORBIDDEN_DIRS:
		for f in files:
			if f.begins_with(d + "/"):
				problems.append("must not ship: " + d + "/ (" + f + ")")
				break
	var tools_in_pack := files.filter(func(f): return f.begins_with("tools/"))
	var values := RBMSupabaseConfig._read_file(RBMSupabaseConfig.DEFAULT_PUBLIC_CONFIG_PATH)
	var public_problem := RBMSupabaseConfig.public_values_problem(str(values.get("SUPABASE_URL", "")), str(values.get("SUPABASE_PUBLISHABLE_KEY", "")))
	if not public_problem.is_empty():
		problems.append("public config: " + public_problem)
	if values.keys().size() != 2:
		problems.append("public config must hold exactly 2 keys")
	var all_letters: Array[String] = []
	for b in RBMAuthorChallenges.BOXES:
		all_letters.append_array(b.ids)
	var letters := all_letters.filter(func(id): return not RBMAuthorChallenges.raw(id).is_empty() and RBMAuthorChallenges.draft(id) != null)
	if letters.size() != all_letters.size():
		problems.append("author challenges: %d of %d" % [letters.size(), all_letters.size()])
	var samples_script: GDScript = load(SAMPLES) if ResourceLoader.exists(SAMPLES) else null
	var samples: Array = [] if samples_script == null else samples_script.LIST.filter(func(s): return samples_script.draft(str(s["id"])) != null)
	if samples.is_empty() or samples.size() != samples_script.LIST.size():
		problems.append("sample bosses: %d" % samples.size())
	for path in REQUIRED_RESOURCES:
		if not ResourceLoader.exists(path) or load(path) == null:
			problems.append("missing: " + path.trim_prefix("res://"))
	var shaders := RBMShaderPrep.shader_paths().size()
	if shaders < 40:
		problems.append("shaders for the first launch: %d" % shaders)
	var report := {
		"author_challenges": letters.size(),
		"sample_bosses": samples.size(),
		"shaders": shaders,
		"files": files.size(),
		"tools_files": tools_in_pack,
		"public_config_ok": public_problem.is_empty() and values.keys().size() == 2,
		"problems": problems,
		"engine": Engine.get_version_info().string,
	}
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			out = a.substr(9)
	if not out.is_empty():
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()
	print("PACK_CHECK files=%d tools=%d letters=%d samples=%d shaders=%d public_config_ok=%s problems=%d" % [files.size(), tools_in_pack.size(), letters.size(), samples.size(), shaders, report.public_config_ok, problems.size()])
	for p in problems:
		printerr("PACK_PROBLEM ", p)
	quit(0 if problems.is_empty() else 1)

func _has(rel: String) -> bool:
	return files.has(rel) or files.has(rel + ".remap")

func _walk(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		if d == ".godot":
			continue
		_walk(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		files.append(dir.path_join(f).trim_prefix("res://"))
