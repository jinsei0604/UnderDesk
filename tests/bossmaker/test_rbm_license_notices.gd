extends GutTest

## ゲームと一緒に配るライセンスの表示（licenses/LICENSES.txt・licenses/GODOT_COPYRIGHT.txt、2026-12-05）。
## 中身は tools/license_notices.gd がエンジン・同梱の部品・文字のファイル・素材の記録から作る。
## Godot・GodotSteam・文字・他者の素材を入れ替えて作り直し忘れたら、ここで失敗する（作り直し: tools/make_license_notices.gd）。
## 配布物への同梱（書き出しの道具・Steam のアップロード準備）は、実際の書き出しで確かめる（TESTING.md）。

const Notices = preload("res://tools/license_notices.gd")

## 同梱する GDExtension（addons の中）→ LICENSES.txt に載せる名前
const GDEXTENSIONS := {"res://addons/godotsteam": "GodotSteam"}
## 配布物に入るフォルダの中の、ライセンス・由来の記録（確かめて LICENSES.txt に反映済みの物）。
## 新しい記録が増えたら、中身を読んで LICENSES.txt（tools/license_notices.gd の ASSETS）に載せるか判断してから、ここに足す。
const KNOWN_RECORDS := {
	"res://addons/godotsteam/license.md": "GodotSteam の MIT License（LICENSES.txt にそのまま載せる）",
	"res://addons/godotsteam/readme.md": "GodotSteam の説明（ライセンスは license.md）",
	"res://ally_awakening/audio/PROVENANCE.md": "味方の覚醒の音（ゲームの効果音から作った。外部の素材なし）",
	"res://ally_awakening/README.md": "味方の覚醒の説明",
	"res://assets_bossmaker/audio/bgm/README.md": "BGM の置き方の説明",
	"res://assets_bossmaker/audio/encounter/PROVENANCE.json": "狼の遠吠え（米国国立公園局の録音、パブリックドメイン。ASSETS に載せる）",
	"res://assets_bossmaker/battle/backgrounds/README.md": "戦闘背景の置き方の説明",
	"res://assets_bossmaker/video/boss_previews/README.md": "プレビュー動画（ゲームの画面を録画した物）",
	"res://assets_bossmaker/battle/plush/v8/audio/PROVENANCE.json": "合成した音（外部の素材なし）",
	"res://assets_bossmaker/battle/plush/v9/audio/PROVENANCE.json": "合成した音（外部の素材なし）",
	"res://assets_bossmaker/battle/plush/v10/audio/PROVENANCE.json": "合成した音（外部の素材なし）",
	"res://assets_bossmaker/battle/plush/v12/audio/PROVENANCE.json": "Female Scream 1（CC0、ASSETS に載せる）",
	"res://assets_bossmaker/battle/plush/v12/audio/LICENSE.md": "Female Scream 1（CC0、ASSETS に載せる）",
	"res://assets_bossmaker/battle/plush/v13/audio/PROVENANCE.json": "覚醒の驚かす場面の音（叫びは Female Scream 1 の加工＝ASSETS に載せる、弦は GeneralUser GS で鳴らした自作の和音＝表示の義務なし、他は合成）",
	"res://assets_bossmaker/battle/plush/v13/audio/LICENSE.md": "同上（v13 の驚かす場面の音）",
	"res://src/bossmaker/README.md": "コードの説明",
	"res://src/bossmaker/title_rooms/README.md": "タイトルの部屋の説明",
}

func _read(name: String) -> String:
	return Notices.normalize(FileAccess.get_file_as_bytes(Notices.OUT_DIR.path_join(name)))

func test_the_notice_files_are_up_to_date() -> void:
	var built: Dictionary = Notices.build()
	assert_eq(built.errors, [], "文書を作る時の問題")
	for name in [Notices.MAIN_FILE, Notices.GODOT_FILE]:
		var path: String = Notices.OUT_DIR.path_join(name)
		assert_true(FileAccess.file_exists(path), path + " がある")
		var bytes := FileAccess.get_file_as_bytes(path)
		assert_true(bytes.size() > 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF, name + " は UTF-8 の BOM 付き（メモ帳で文字化けしない）")
		assert_true(bytes.get_string_from_utf8().contains("\r\n"), name + " の改行は CRLF")
		assert_eq(_read(name), String(built[name]), name + " が最新（古ければ tools/make_license_notices.gd で作り直す）")

## git archive の写しでは core.autocrlf で部品のライセンスのファイルが CRLF になる。改行が違っても同じ文になる
## （2026-12-07、書き出しの道具の --check が古いと判断して止まった）
func test_the_notices_do_not_depend_on_the_line_endings_of_the_source_files() -> void:
	var original := Notices.lf(FileAccess.get_file_as_string(Notices.GODOTSTEAM_LICENSE))
	assert_gt(original.count("\n"), 5, "GodotSteam のライセンスは複数行")
	var built := {}
	for eol in ["\n", "\r\n"]:
		var path := "user://test_rbm_license_notices_%s.md" % ("crlf" if eol == "\r\n" else "lf")
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(original.replace("\n", eol))
		f.close()
		assert_eq(FileAccess.get_file_as_string(path).contains("\r\n"), eol == "\r\n", "写しの改行: " + path)
		built[eol] = Notices.build(path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		assert_eq(built[eol].errors, [], "文書を作る時の問題: " + path)
	for name in [Notices.MAIN_FILE, Notices.GODOT_FILE]:
		var from_crlf := String(built["\r\n"][name])
		assert_false(from_crlf.contains("\r"), name + " の文に CR が混ざらない")
		assert_eq(from_crlf, String(built["\n"][name]), name + " は元のファイルの改行で変わらない")
		assert_eq(from_crlf, _read(name), name + " は CRLF の元のファイルからでも最新と判断される")
		assert_eq(Notices.file_bytes(from_crlf), FileAccess.get_file_as_bytes(Notices.OUT_DIR.path_join(name)), name + " の書くバイト列は同じ")

func test_the_notices_name_the_game_and_every_bundled_part() -> void:
	var text := _read(Notices.MAIN_FILE)
	assert_true(text.begins_with(Notices.GAME_TITLE + "\n" + Notices.GAME_COPYRIGHT + "\n"), "最初にゲームの名前と著作権表示")
	for part in ["Godot Engine", "GODOT_COPYRIGHT.txt", "godot-cpp", Notices.GODOT_CPP_COPYRIGHT, "GodotSteam", "GP Garcia, Chris Ridenour, and Contributors", "SIL OPEN FONT LICENSE\nVersion 1.1 - 26 February 2007"]:
		assert_true(text.contains(part), "LICENSES.txt に " + part)
	# Godot のライセンスの文（著作権の行と、表示を求める一文）
	assert_true(text.contains(Engine.get_license_text().strip_edges()), "Godot のライセンスの全文")
	assert_true(text.count("The above copyright notice and this permission notice shall be included") == 3, "MIT の全文が3つ（Godot・godot-cpp・GodotSteam）")
	# 同梱する文字は全部、ファミリー名と著作権の行が載る
	var errors: Array = []
	var fonts: Array = Notices.shipped_fonts(errors)
	assert_eq(errors, [])
	assert_eq(fonts.map(func(f): return f.family), ["MC Pixel zh 12", "MC Pixel zh small", "Oxanium", "PixelMplus10", "PixelMplus12", "Rajdhani"], "今の同梱の文字")
	for f in fonts:
		if str(f.license) == "OFL":
			assert_true(text.contains(str(f.family) + " (font, SIL Open Font License 1.1)"), "文字の見出し: " + str(f.family))
		else:
			assert_true(text.contains(str(Notices.OTHER_FONT_NOTICES[f.license].title)), "文字の見出し: " + str(f.family))
		assert_true(text.contains(str(f.copyright)), "文字の著作権の行: " + str(f.copyright))
	# PixelMplus（2026-12-16）は M+ FONT LICENSE の原文（配布物の LICENSE_E）をそのまま載せる
	assert_true(text.contains("PixelMplus (font, M+ FONT LICENSE)"))
	assert_true(text.contains("Copyright (C) 2002-2013 M+ FONTS PROJECT"))
	assert_true(text.contains("Unlimited permission is granted to use, copy, and distribute them, with\nor without modification, either commercially or noncommercially."), "M+ FONT LICENSE の本文")
	# 中国語の文字（2027-01-01）のもとの文字の著作権表示
	for part in ["Fusion Pixel Font 2026.11.10", "Ark Pixel Font", "Lee Minseo", "[Cubic 11]", "[BoutiqueBitmap9x9]", "[JF Dot M+H 12]"]:
		assert_true(text.contains(part), "中国語の文字: " + part)
	for a in Notices.ASSETS:
		assert_true(text.contains(str(a.url)), "素材: " + str(a.title))

func test_the_godot_notice_lists_every_engine_component_and_license() -> void:
	var text := _read(Notices.GODOT_FILE)
	assert_true(text.begins_with("Godot Engine " + Notices.version_string() + ":"), "今のエンジンの版")
	var comps: Array = Engine.get_copyright_info()
	assert_gt(comps.size(), 50, "エンジンの部品の一覧が取れる")
	for c in comps:
		assert_true(text.contains("Comment: " + str(c.name) + "\n"), "部品: " + str(c.name))
	for n in Engine.get_license_info().keys():
		assert_true(text.contains("License: " + str(n) + "\n"), "ライセンスの全文: " + str(n))

func test_the_copyright_matches_the_exe_information() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var windows := 0
	for section in cfg.get_sections():
		if not section.ends_with(".options") or not cfg.has_section_key(section, "application/copyright"):
			continue
		windows += 1
		assert_eq(cfg.get_value(section, "application/copyright"), Notices.GAME_COPYRIGHT, section + " の exe の著作権の欄")
		assert_eq(cfg.get_value(section, "application/company_name"), "HAMAL", section + " の exe の会社名の欄")
	assert_eq(windows, 3, "Windows の書き出しの設定（製品版・確認用・体験版）")

func test_every_gdextension_in_the_build_is_named() -> void:
	var text := _read(Notices.MAIN_FILE)
	var found := 0
	for path in Notices.shipped_files(["gdextension"]):
		var dir := path.get_base_dir()
		assert_true(GDEXTENSIONS.has(dir), "新しい GDExtension（ライセンスを確かめて LICENSES.txt に載せる）: " + path)
		if GDEXTENSIONS.has(dir):
			found += 1
			assert_true(text.contains(GDEXTENSIONS[dir]), "LICENSES.txt に " + GDEXTENSIONS[dir])
	assert_eq(found, 1)

func test_every_license_or_source_record_in_the_build_has_been_reviewed() -> void:
	var urls: Array = Notices.ASSETS.map(func(a): return a.url)
	for path in Notices.shipped_files(["md", "json", "txt"]):
		var name := path.get_file().to_lower()
		if not (name.begins_with("license") or name.begins_with("provenance") or name.begins_with("readme") or name.begins_with("credit") or name.begins_with("copying")):
			continue
		assert_true(KNOWN_RECORDS.has(path), "新しいライセンス・由来の記録（読んで LICENSES.txt に載せるか判断し、KNOWN_RECORDS に足す）: " + path)
		if name.ends_with(".json"):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				if data.has("source_page"):
					assert_true(urls.has(data.source_page), "外部の素材が LICENSES.txt に載っている: " + path)
				assert_false(bool(data.get("third_party_audio", false)) and not data.has("source_page"), "外部の音の記録: " + path)
				assert_eq((data.get("external_audio_sources", []) as Array).size(), 0, "外部の音の記録: " + path)

func test_the_notices_stay_out_of_the_game_pack_and_ship_beside_the_exe() -> void:
	assert_true(FileAccess.file_exists(Notices.OUT_DIR.path_join(".gdignore")), "licenses/ はエディターが読まない（pck に入れない）")
	var build := FileAccess.get_file_as_string("res://tools/build_release_windows.sh")
	assert_true(build.contains("make_license_notices.gd -- --check"), "書き出しの道具が、表示が最新か確かめる")
	assert_true(build.contains("cp \"$STAGE/licenses/LICENSES.txt\" \"$STAGE/licenses/GODOT_COPYRIGHT.txt\" \"$OUT/\""), "書き出しの道具が exe の横へ写す")
	for script in ["res://tools/prepare_steam_release.ps1", "res://tools/prepare_steam_demo_upload.ps1", "res://tools/verify_steam_upload.ps1"]:
		var s := FileAccess.get_file_as_string(script)
		assert_true(s.contains("'LICENSES.txt'") and s.contains("'GODOT_COPYRIGHT.txt'"), script + " が表示も上げる・確かめる")
