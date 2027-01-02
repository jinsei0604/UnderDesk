extends RefCounted
## ゲームと一緒に配るライセンスの表示（2026-12-05）。licenses/LICENSES.txt・licenses/GODOT_COPYRIGHT.txt の中身を作る。
## 書き出す: godot --headless --path . -s res://tools/make_license_notices.gd
## 配布物への同梱は tools/build_release_windows.sh（書き出し先へ写す）と、Steam のアップロード準備
## （tools/prepare_steam_release.ps1・tools/prepare_steam_demo_upload.ps1）が行う。
## 決まり（Godot の「Complying with licenses」）: 表示はゲームの画面の中でなくてもよく、PC に入るファイルでよい。
## ライセンスの文は原文（英語）のまま載せる。説明の部分だけ英語と日本語の両方で書く。
## 中身はエンジン（Engine.get_license_text など）・同梱の部品のライセンスのファイル・文字のファイルの著作権の欄から作るので、
## Godot や部品を入れ替えたら作り直す（tests/bossmaker/test_rbm_license_notices.gd が古いままなら失敗する）。

const OUT_DIR := "res://licenses"
const MAIN_FILE := "LICENSES.txt"
const GODOT_FILE := "GODOT_COPYRIGHT.txt"
## 配布物に入るフォルダ（tools/build_release_windows.sh が写す物と同じ。addons/gut は除く）
const SHIPPED_DIRS := ["res://src", "res://addons", "res://assets_bossmaker", "res://data_bossmaker", "res://localization", "res://ally_awakening"]
const NOT_SHIPPED := ["res://addons/gut", "res://src/bossmaker/creator_preview"]
const GAME_TITLE := "Makers & Challengers"
## exe の情報欄（export_presets.cfg の application/copyright）と同じ
const GAME_COPYRIGHT := "© 2026 HAMAL"
const GODOTSTEAM_LICENSE := "res://addons/godotsteam/license.md"
## godot-cpp（GodotSteam の GDExtension の中に入っている）。https://github.com/godotengine/godot-cpp の LICENSE.md の著作権の行
const GODOT_CPP_COPYRIGHT := "Copyright (c) 2017-present Godot Engine contributors."
const RULE := "--------------------------------------------------------------------------------"
const DOUBLE_RULE := "================================================================================"
## 他者の音・画像の素材（ライセンスの表示が要らない物も、礼として載せる）。
## url は素材の PROVENANCE.json の source_page と同じにする（テストが照らし合わせる）。
const ASSETS := [
	{
		"title": "\"Female Scream 1\" (sound)",
		"lines": [
			"\"Female Scream 1\" by AuraVoice (Nocturnal_Vanguard)",
			"https://opengameart.org/content/female-scream-1",
			"License: CC0 1.0 Universal (public domain dedication)",
			"https://creativecommons.org/publicdomain/zero/1.0/",
			"Edited for Makers & Challengers. Credit is not required by the license; it is given with thanks.",
			"The author of the recording does not endorse this game.",
		],
		"url": "https://opengameart.org/content/female-scream-1",
		"license": "CC0 1.0 Universal",
	},
	{
		"title": "Wolf howl (sound)",
		"lines": [
			"Recorded in Yellowstone National Park. Credit: National Park Service",
			"https://www.nps.gov/yell/learn/photosmultimedia/sounds-wolves.htm",
			"License: public domain (a work of the United States government)",
			"Edited for Makers & Challengers. Credit is not required; it is given with thanks.",
			"The National Park Service does not endorse this game.",
		],
		"url": "https://www.nps.gov/yell/learn/photosmultimedia/sounds-wolves.htm",
		"license": "Public domain",
	},
]

## OFL 以外の文字（ライセンスを手で確かめた物）。ファミリー名（name 表の 16 か 1）→ OTHER_FONT_NOTICES の鍵。
## PixelMplus（2026-12-16、戦闘画面の「ドット絵の窓」）: 配布物（PixelMplus-20130602.zip）の README.txt と
## mplus_bitmap_fonts/LICENSE_E で確認した。M+ FONT LICENSE＝商用・非商用とも使用・複製・配布・改変が自由、表示の義務なし（礼として載せる）。
## 文字のファイルの name 表にはライセンスの欄が無いので、ここで名前を決めて照らし合わせる。
const OTHER_FONTS := {
	"PixelMplus10": "PixelMplus",
	"PixelMplus12": "PixelMplus",
}
const OTHER_FONT_NOTICES := {
	"PixelMplus": {
		"title": "PixelMplus (font, M+ FONT LICENSE)",
		"lines": [
			"PixelMplus10 / PixelMplus12, based on the M+ bitmap fonts",
			"http://itouhiro.hatenablog.com/entry/20130602/font",
			"The letters N, W, m and w of PixelMplus12-Bold were redrawn for this game.",
			"",
			"M+ FONTS                                Copyright (C) 2002-2013 M+ FONTS PROJECT",
			"",
			"LICENSE_E",
			"",
			"These fonts are free software.",
			"Unlimited permission is granted to use, copy, and distribute them, with",
			"or without modification, either commercially or noncommercially.",
			"THESE FONTS ARE PROVIDED \"AS IS\" WITHOUT WARRANTY.",
			"",
			"http://mplus-fonts.sourceforge.jp/mplus-outline-fonts/",
		],
	},
}

## 中国語の文字（MC Pixel zh、2027-01-01）のもと: Fusion Pixel Font（OFL 1.1）と、その中に入っている文字。
## 配布物（fusion-pixel-font 2026.11.10）の OFL.txt と LICENSES フォルダの著作権表示をそのまま写した（ライセンスの全文は最後の OFL 1.1 と同じ）。
const CHINESE_FONT := {
	"title": "Fusion Pixel Font and the fonts inside it (Chinese letters, SIL Open Font License 1.1)",
	"lines": [
		"\"MC Pixel zh\", the Chinese letters of this game, is made from Fusion Pixel Font, with the Latin letters of PixelMplus.",
		"Fusion Pixel Font contains glyphs of the other fonts below. \"MC Pixel zh\" itself is also under the SIL Open Font License, Version 1.1.",
		"The license text is at the end of this file (\"SIL Open Font License 1.1\").",
		"",
		"----",
		"",
		"Fusion Pixel Font 2026.11.10 (10px and 12px, proportional, zh_hans)",
		"https://github.com/TakWolf/fusion-pixel-font",
		"Copyright (c) 2022, TakWolf (https://takwolf.com).",
		"This Font Software is licensed under the SIL Open Font License, Version 1.1.",
		"",
		"----",
		"",
		"Ark Pixel Font",
		"https://github.com/TakWolf/ark-pixel-font",
		"Copyright (c) 2021, TakWolf (https://takwolf.com).",
		"This Font Software is licensed under the SIL Open Font License, Version 1.1.",
		"",
		"----",
		"",
		"Galmuri",
		"https://github.com/quiple/galmuri",
		"Copyright (c) 2019–2025 Lee Minseo (quiple@quiple.dev)",
		"This Font Software is licensed under the SIL Open Font License, Version 1.1.",
		"",
		"----",
		"",
		"[Cubic 11]",
		"These fonts are free software.",
		"Unlimited permission is granted to use, copy, and distribute them, with or without modification, either commercially or noncommercially.",
		"THESE FONTS ARE PROVIDED \"AS IS\" WITHOUT WARRANTY.",
		"此字型是免費的。",
		"無論您是否進行對本字型進行商業或非商業性修改，均可無限制地使用，複製和分發它們。",
		"本字型的衍生品之授權必須與此字型相同，且不作任何擔保。",
		"[JF Dot M+H 12]",
		"Copyright(c) 2005 M+ FONTS PROJECT",
		"[M+ BITMAP FONTS]",
		"Copyright (C) 2002-2004 COZ",
		"These fonts are free software.",
		"Unlimited permission is granted to use, copy, and distribute it, with or without modification, either commercially and noncommercially.",
		"THESE FONTS ARE PROVIDED \"AS IS\" WITHOUT WARRANTY.",
		"これらのフォントはフリー（自由な）ソフトウエアです。",
		"あらゆる改変の有無に関わらず、また商業的な利用であっても、自由にご利用、複製、再配布することができますが、全て無保証とさせていただきます。",
		"",
		"This Font Software is licensed under the SIL Open Font License, Version 1.1.",
		"",
		"----",
		"",
		"[BoutiqueBitmap9x9]",
		"Copyright © 2026 字言字型 版權所有。",
		"Copyright © 2026 fancy type foundry. All rights reserved.",
		"2020-2026《字言字語》Cen-cyun, Liu. Luke Liu.",
		"https://fontspeech.blogspot.com/",
		"These fonts are free software.",
		"Unlimited permission is granted to use, copy, and distribute them, with or without modification, either commercially or noncommercially.",
		"THESE FONTS ARE PROVIDED \"AS IS\" WITHOUT WARRANTY.",
		"此字型是免費的。",
		"無論您是否進行對本字型進行商業或非商業性修改，均可無限制地使用，複製和分發它們。",
		"本字型的衍生品之授權必須與此字型相同，且不作任何擔保。",
		"此字体是免费的。",
		"无论您是否进行对本字型进行商业或非商业性修改，均可无限制地使用，复制和分发它们。",
		"本字型的衍生品之授权必须与此字型相同，且不作任何担保。",
		"[M+ BITMAP FONTS]",
		"Copyright (C) 2002-2004 COZ",
		"These fonts are free software.",
		"Unlimited permission is granted to use, copy, and distribute it, with or without modification, either commercially and noncommercially.",
		"THESE FONTS ARE PROVIDED \"AS IS\" WITHOUT WARRANTY.",
		"これらのフォントはフリー（自由な）ソフトウエアです。",
		"あらゆる改変の有無に関わらず、また商業的な利用であっても、自由にご利用、複製、再配布することができますが、全て無保証とさせていただきます。",
		"[ベストテン（BestTen-DOT）]",
		"フリーフォントのベストテンは無料でダウンロードできるドットフォント。商用・非商用問わず使用可能なので、安心してダウンロードしてください。",
		"作成した印刷物およびデジタル・コンテンツにつき、その商用・非商用にかかわらず印刷、放送、通信、各種記録メディアなどの媒体の形式も問わず、使用をすることができます。プログラムへの埋め込みが可能です。",
		"このフォントのライセンスは、",
		"M+のライセンスに準じます。",
		"M+ FONT LICENSEについては、配布物に含まれる",
		"mplus_bitmap_fonts をご覧ください。",
		"",
		"This Font Software is licensed under the SIL Open Font License, Version 1.1.",
	],
}

## { "LICENSES.txt": 文, "GODOT_COPYRIGHT.txt": 文, "errors": [...] }（改行は \n。書く時に CRLF にする）
## 元のファイルが CRLF でも改行は \n にそろえる（git archive の写しでは core.autocrlf で部品のライセンスのファイルが
## CRLF になり、--check が古いと判断して書き出しが止まった。2026-12-07）。godotsteam_license はテストで差し替えるため。
static func build(godotsteam_license: String = GODOTSTEAM_LICENSE) -> Dictionary:
	var errors: Array = []
	var fonts := shipped_fonts(errors)
	var mit_body := mit_permission_text()
	if mit_body.is_empty():
		errors.append("Godot のライセンスの文から MIT の本文を取り出せない")
	var steam_license := lf(FileAccess.get_file_as_string(godotsteam_license)).strip_edges()
	if steam_license.is_empty():
		errors.append("GodotSteam のライセンスのファイルが読めない: " + godotsteam_license)
	var ofl_fonts := fonts.filter(func(f): return str(f.license) == "OFL")
	var ofl := String(Engine.get_license_info().get("OFL-1.1", "")).strip_edges()
	if ofl.is_empty() and not ofl_fonts.is_empty():
		errors.append("エンジンから OFL-1.1 の文を取り出せない")

	var sections: Array = []  # [見出し, 本文]
	sections.append(["Godot Engine (MIT License)", "\n".join([
		"https://godotengine.org",
		"This game is built with Godot Engine " + version_string() + ".",
		"",
		Engine.get_license_text().strip_edges(),
	])])
	sections.append(["Godot Engine third-party components (various licenses)", "\n".join([
		"Godot Engine contains software written by third parties (for example FreeType,",
		"HarfBuzz, libpng, Ogg Vorbis, Mbed TLS and zlib). Their copyright notices and",
		"license texts are in GODOT_COPYRIGHT.txt, in the same folder as this file.",
		"",
		"Godot Engine の中に入っている他者のソフトウェア（FreeType など）の著作権表示と",
		"ライセンスの文は、このファイルと同じフォルダの GODOT_COPYRIGHT.txt に載せています。",
	])])
	sections.append(["godot-cpp (MIT License, used inside GodotSteam)", "\n".join([
		"https://github.com/godotengine/godot-cpp",
		"",
		"MIT License",
		"",
		GODOT_CPP_COPYRIGHT,
		"",
		mit_body,
	])])
	sections.append(["GodotSteam (MIT License)", "\n".join([
		"https://codeberg.org/godotsteam/godotsteam",
		"",
		steam_license,
	])])
	for f in ofl_fonts:
		sections.append([str(f.family) + " (font, SIL Open Font License 1.1)", "\n".join([
			str(f.copyright),
			"",
			"This Font Software is licensed under the SIL Open Font License, Version 1.1.",
			"The license text is at the end of this file (\"SIL Open Font License 1.1\").",
		])])
	# OFL 以外の文字は、ライセンスごとに1つ（ファイルの著作権の欄を先に、次にライセンスの原文）
	var other_done := {}
	for f in fonts:
		var key := str(f.license)
		if key == "OFL" or other_done.has(key):
			continue
		other_done[key] = true
		var copyrights: Array = []
		for g in fonts:
			if str(g.license) == key and not copyrights.has(str(g.copyright)):
				copyrights.append(str(g.copyright))
		var notice: Dictionary = OTHER_FONT_NOTICES[key]
		sections.append([str(notice.title), "\n".join(copyrights + [""] + Array(notice.lines))])
	if fonts.any(func(f): return str(f.family).begins_with("MC Pixel zh")):
		sections.append([str(CHINESE_FONT.title), "\n".join(CHINESE_FONT.lines)])
	for a in ASSETS:
		sections.append([str(a.title), "\n".join(a.lines)])
	if not ofl_fonts.is_empty():
		# エンジンの文は PREAMBLE から始まるので、公式の文の題を前に付ける
		sections.append(["SIL Open Font License 1.1", "SIL OPEN FONT LICENSE\nVersion 1.1 - 26 February 2007\n\n" + ofl])

	var out: PackedStringArray = []
	out.append(GAME_TITLE)
	out.append(GAME_COPYRIGHT)
	out.append("")
	out.append(DOUBLE_RULE)
	out.append("Third-party software and assets / 使用している他者のソフトウェアと素材")
	out.append(DOUBLE_RULE)
	out.append("")
	out.append("This game includes the following software and assets made by others.")
	out.append("Their copyright notices and license texts are reproduced below.")
	out.append("The license texts are the original English texts.")
	out.append("")
	out.append("このゲームには、以下の他者のソフトウェアと素材が含まれています。")
	out.append("それぞれの著作権表示とライセンスの文を以下に載せます（ライセンスの文は原文の英語です）。")
	out.append("")
	out.append("Contents / 目次")
	for i in sections.size():
		out.append("  %d. %s" % [i + 1, sections[i][0]])
	for i in sections.size():
		out.append("")
		out.append("")
		out.append(RULE)
		out.append("%d. %s" % [i + 1, sections[i][0]])
		out.append(RULE)
		out.append("")
		out.append(String(sections[i][1]).strip_edges())
	out.append("")
	return {MAIN_FILE: lf("\n".join(out)), GODOT_FILE: lf(godot_copyright_text()), "errors": errors}

static func version_string() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d-%s" % [v.major, v.minor, v.patch, v.status]

## Godot のライセンスの文から、著作権の行を除いた MIT の本文（"Permission is hereby granted" から）
static func mit_permission_text() -> String:
	var text := Engine.get_license_text()
	var at := text.find("Permission is hereby granted")
	return "" if at < 0 else text.substr(at).strip_edges()

## エンジンの中の部品の一覧（Godot のソースの COPYRIGHT.txt と同じ情報。エンジンから取り出す）
static func godot_copyright_text() -> String:
	var out: PackedStringArray = []
	out.append("Godot Engine " + version_string() + ": copyright notices and licenses")
	out.append("Godot Engine " + version_string() + " とその中の他者のソフトウェアの著作権表示とライセンス")
	out.append("")
	out.append("This game (" + GAME_TITLE + ") is built with Godot Engine " + version_string() + ".")
	out.append("This file lists the copyright notices of Godot Engine and of the third-party")
	out.append("software it contains, followed by the full license texts. It is generated from")
	out.append("the engine itself and contains the same information as the COPYRIGHT.txt file")
	out.append("of the Godot Engine source code. \"Expat\" is the MIT License.")
	out.append("")
	out.append("このファイルは、このゲームに使っている Godot Engine とその中の他者のソフトウェアの")
	out.append("著作権表示と、ライセンスの全文です（エンジンから取り出した、Godot のソースの COPYRIGHT.txt と同じ情報）。")
	out.append("「Expat」は MIT License のことです。")
	for c in Engine.get_copyright_info():
		for p in c.parts:
			out.append("")
			out.append("Comment: " + str(c.name))
			out.append("Files: " + "\n ".join(p.files))
			out.append("Copyright: " + "\n ".join(p.copyright))
			out.append("License: " + str(p.license))
	var info := Engine.get_license_info()
	var names: Array = info.keys()
	names.sort()
	for n in names:
		out.append("")
		out.append("")
		out.append(DOUBLE_RULE)
		out.append("License: " + str(n))
		out.append(DOUBLE_RULE)
		out.append("")
		out.append(String(info[n]).strip_edges())
	out.append("")
	return "\n".join(out)

# --- 文字（フォント）----------------------------------------------------------
## 配布物に入る .ttf/.otf の、名前・著作権の欄。ファミリーごとに1つ。OFL 以外は errors に入れる（手で確かめて足す）。
static func shipped_fonts(errors: Array) -> Array:
	var by_family := {}
	for path in shipped_files(["ttf", "otf"]):
		var names := font_names(path)
		# 太さ違い（Oxanium SemiBold など）は同じファミリーにまとめる（16 = 太さを含まないファミリー名。無ければ 1 から太さの語を外す）
		var family := str(names.get(16, ""))
		if family.is_empty():
			var re := RegEx.create_from_string("\\s+(Thin|ExtraLight|Light|Regular|Medium|SemiBold|Bold|ExtraBold|Black)$")
			family = re.sub(str(names.get(1, "")), "")
		var copyright := str(names.get(0, ""))
		var license := str(names.get(13, "")) + " " + str(names.get(14, ""))
		if family.is_empty() or copyright.is_empty():
			errors.append("文字のファイルに名前か著作権の欄が無い: " + path)
			continue
		var kind := "OFL"
		if not ("OFL" in license or "Open Font License" in license):
			if not OTHER_FONTS.has(family):
				errors.append("文字のライセンスが OFL ではない（手で確かめて OTHER_FONTS に足す）: " + path)
				continue
			kind = str(OTHER_FONTS[family])
		if not by_family.has(family):
			by_family[family] = {"family": family, "copyright": copyright, "license": kind, "files": []}
		by_family[family].files.append(path.get_file())
	var keys: Array = by_family.keys()
	keys.sort()
	var out: Array = []
	for k in keys:
		out.append(by_family[k])
	return out

## 配布物に入るフォルダの中の、拡張子が exts のファイル（res:// のパス、並べた順）
static func shipped_files(exts: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for d in SHIPPED_DIRS:
		_walk(d, exts, out)
	out.sort()
	return out

static func _walk(dir: String, exts: Array, out: PackedStringArray) -> void:
	if dir in NOT_SHIPPED:
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() in exts:
			out.append(dir.path_join(f))
	for sub in da.get_directories():
		if not sub.begins_with("."):
			_walk(dir.path_join(sub), exts, out)

## TrueType/OpenType の name 表（Windows・英語の欄）。{ 番号: 文字 }
static func font_names(path: String) -> Dictionary:
	var d := FileAccess.get_file_as_bytes(path)
	var out := {}
	if d.size() < 12:
		return out
	var tables := _be16(d, 4)
	var name_at := -1
	for i in tables:
		var r := 12 + i * 16
		if d.slice(r, r + 4).get_string_from_ascii() == "name":
			name_at = _be32(d, r + 8)
	if name_at < 0:
		return out
	var count := _be16(d, name_at + 2)
	var strings := name_at + _be16(d, name_at + 4)
	for i in count:
		var r := name_at + 6 + i * 12
		var platform := _be16(d, r)
		var lang := _be16(d, r + 4)
		var id := _be16(d, r + 6)
		if platform != 3 or lang != 0x409 or out.has(id):
			continue
		var length := _be16(d, r + 8)
		var at := strings + _be16(d, r + 10)
		var s := ""
		for j in range(0, length - 1, 2):
			s += String.chr((d[at + j] << 8) | d[at + j + 1])
		out[id] = s
	return out

static func _be16(d: PackedByteArray, at: int) -> int:
	return (d[at] << 8) | d[at + 1]

static func _be32(d: PackedByteArray, at: int) -> int:
	return (d[at] << 24) | (d[at + 1] << 16) | (d[at + 2] << 8) | d[at + 3]

## 書く形（Windows のメモ帳でも崩れない: UTF-8 の BOM ＋ CRLF）
static func file_bytes(text: String) -> PackedByteArray:
	var bom := PackedByteArray([0xEF, 0xBB, 0xBF])
	return bom + lf(text).replace("\n", "\r\n").to_utf8_buffer()

## 読んだファイルを比べる形へ（BOM を外し、改行を \n に）
static func normalize(bytes: PackedByteArray) -> String:
	if bytes.size() >= 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF:
		bytes = bytes.slice(3)
	return lf(bytes.get_string_from_utf8())

## 改行を \n にそろえる
static func lf(text: String) -> String:
	return text.replace("\r\n", "\n")
