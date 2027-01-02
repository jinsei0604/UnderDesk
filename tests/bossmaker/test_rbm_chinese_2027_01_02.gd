extends GutTest
## 中国語（簡体字、2027-01-01 のユーザーの決定）: 言葉が全部そろっていること・%d などの印が同じこと・字がある字体・言語の切り替え。
const CSV := "res://localization/ui_strings.csv"

func after_each() -> void:
	TranslationServer.set_locale("ja")

func _rows() -> Array:
	var out: Array = []
	var f := FileAccess.open(CSV, FileAccess.READ)
	var head := f.get_csv_line()
	assert_eq(Array(head).slice(0, 3), ["keys", "en", "zh"])
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() >= 3 and not line[0].is_empty():
			out.append(line)
	return out

func _marks(text: String) -> Array:
	var found: Array = []
	var re := RegEx.create_from_string("%[+\\-0-9.]*[dsfx]|%%")
	for m in re.search_all(text):
		found.append(m.get_string())
	return found

func test_every_word_has_chinese_with_the_same_marks() -> void:
	var rows := _rows()
	assert_gt(rows.size(), 1900)
	for r: PackedStringArray in rows:
		assert_ne(r[2], "", "中国語が無い: " + r[0])
		if _marks(r[0]) != _marks(r[2]):
			assert_eq(_marks(r[2]), _marks(r[0]), r[0])

## 中国語の文に使う字が、全部その字体（予備の PixelMplus をふくむ）にある。無い字は PC の字体で出てしまう。
## 「✓」だけはどのドットの字体にも無い（日本語の画面でも、前から PC の字体で出ている）。
func test_the_chinese_fonts_have_every_letter() -> void:
	TranslationServer.set_locale("zh")
	var used := {}
	for r: PackedStringArray in _rows():
		for c in r[2]:
			used[c] = true
	for font: Font in [RBMDesktop.font_regular(), RBMDesktop.font_bold(), RBMDesktop.font_small()]:
		var missing := ""
		for c: String in used:
			if c.unicode_at(0) > 32 and not font.has_char(c.unicode_at(0)) and c != "✓":
				missing += c
		assert_eq(missing, "", str(font.get_font_name()))

## 中国語の画面に出る日本語の名前も、ドットの字で出る。日本語・英語の字体には予備を付けない（付けると全部の行が高くなる）。
func test_japanese_names_use_the_pixel_letters_on_the_chinese_screen() -> void:
	TranslationServer.set_locale("zh")
	for font: Font in [RBMDesktop.font_regular(), RBMDesktop.font_bold(), RBMDesktop.font_small()]:
		for c: String in "里终焉黑龙这们时间はじまりのスライム竜戦闘":
			assert_true(font.has_char(c.unicode_at(0)), "%s %s" % [font.get_font_name(), c])
	for locale in ["ja", "en"]:
		TranslationServer.set_locale(locale)
		for font: Font in [RBMDesktop.font_regular(), RBMDesktop.font_bold(), RBMDesktop.font_small()]:
			assert_eq(font.fallbacks.size(), 0, locale)

func test_the_language_goes_round_the_three() -> void:
	assert_eq(RBMLocale.SUPPORTED_LOCALES, ["ja", "en", "zh"])
	var before := RBMLocale.current_locale()
	RBMLocale._locale = "ja"
	var seen: Array = []
	for i in 3:
		RBMLocale.toggle_locale()
		seen.append(RBMLocale.current_locale())
	assert_eq(seen, ["en", "zh", "ja"])
	RBMLocale._locale = before

## 字の入った絵（手紙・封筒・箱のふた・はんこ・ガイドの切り抜き）は、中国語の物もある。無いと、中国語の画面に英語の絵が混ざる
func test_pictures_with_words_exist_in_chinese() -> void:
	for dir in ["res://assets_bossmaker/ui/author/", "res://assets_bossmaker/ui/welcome/", "res://assets_bossmaker/ui/guide_book/", "res://assets_bossmaker/ui/desk/"]:
		var english: Array = []
		for f in ResourceLoader.list_directory(dir):
			if f.ends_with("_en.png"):
				english.append(f.trim_suffix("_en.png"))
		for n in english:
			assert_true(ResourceLoader.exists(dir + n + "_zh.png"), dir + n)
			assert_true(ResourceLoader.exists(dir + n + "_ja.png"), dir + n)

## 中国語の字は縦に大きいので、カセットの名前は帯（24）からはみ出さない大きさまで。日本語・英語は今までどおり
func test_a_short_name_stays_inside_the_cassette_band_in_chinese() -> void:
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("zh")
	assert_eq(RBMCassette.name_plan("红莲", 110)["size"], 18)
	TranslationServer.set_locale("ja")
	assert_eq(RBMCassette.name_plan("竜王", 110)["size"], 24)
	TranslationServer.set_locale(was)

## 2027-01-02 に見つけた不具合: 中国語の画面では、19〜20字の名前が1行のままカセットの両端で切れていた
func test_a_long_name_is_written_in_two_lines_on_the_cassette() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for text in ["永恒黑暗的统治者深红破坏神瓦尔加斯王陛下", "永遠の闇を統べる深紅の破壊神ヴァルガス王", "永恒黑暗的统治者深红破坏神瓦尔加斯"]:
			for width in [110, 124, 156]:
				var plan := RBMCassette.name_plan(text, width)
				if locale != "zh" and width == 110 and text.length() > 19:
					continue  # 実物の一番せまいラベルは 124
				assert_eq(plan["lines"], 2, "%s %s %d" % [locale, text, width])
				for line: String in str(plan["text"]).split("\n"):
					var w := RBMDesktop.text_width(line, true) if int(plan["size"]) >= 12 else ceili(RBMDesktop.small_width(line))
					assert_lte(w, width - 12, "%s %s %d" % [locale, line, width])
	TranslationServer.set_locale("zh")
	assert_string_ends_with(str(RBMCassette.name_plan("永恒黑暗的统治者深红破坏神瓦尔加斯王陛下", 124)["text"]), "…")
	TranslationServer.set_locale("ja")
	assert_string_ends_with(str(RBMCassette.name_plan("永遠の闇を統べる深紅の破壊神ヴァルガス王", 124)["text"]), "王")

func _font_file(f: Font) -> String:
	while f is FontVariation:
		f = (f as FontVariation).base_font
	return "" if f == null else f.resource_path.get_file()

## ゲームの中で言語を変えた時、もう作ってある部品（ホーム・設定・会員証・ガイド）と使い回すテーマの字体も替わる。
## 替わらないと、中国語の画面に PC の字体が混ざり、日本語の画面に中国語の形の漢字が出る
func test_changing_the_language_changes_every_font() -> void:
	var before := RBMLocale.current_locale()
	RBMLocale.set_locale("ja")
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await wait_process_frames(2)
	for locale in ["zh", "en", "zh", "ja"]:
		RBMLocale.set_locale(locale)
		await wait_process_frames(2)
		var stale: Array = []
		var looked := 0
		for c: Control in root.find_children("*", "Control", true, false):
			if c.is_queued_for_deletion() or c.has_meta("own_font"):
				continue
			for item in ["font", "normal_font"]:
				if not ((c is Label or c is BaseButton or c is LineEdit or c is TextEdit) and item == "font" or c is RichTextLabel and item == "normal_font"):
					continue
				looked += 1
				var file := _font_file(c.get_theme_font(item))
				if file.begins_with("PixelMplus") if locale == "zh" else file.begins_with("MCPixel"):
					stale.append("%s %s" % [root.get_path_to(c), file])
		assert_gt(looked, 300, "画面の部品を見ている")
		assert_eq(stale.slice(0, 8), [], locale)
		for theme: Theme in [RBMDesktop.build_paper_theme(), RBMBattleHudPixel.theme()]:
			assert_eq(_font_file(theme.default_font).begins_with("MCPixel"), locale == "zh", locale)
	RBMLocale.set_locale(before)
