class_name RBMPlural
extends RefCounted
## 英語の文で、数が 1 の時の複数形を直す（"1 turns left" → "1 turn left"、"You have 1 cartridges." → "You have 1 cartridge."）。
## 「%d turns」のような訳に数を入れた後の文を渡す。日本語の文・1 以外の数の文は、そのまま返る。

static var _regex: RegEx

static func fix(text: String) -> String:
	if not text.contains("1 "):
		return text
	if _regex == null:
		_regex = RegEx.create_from_string("(?i)(?<![0-9.,])1 ((?:more |new |saved boss )*(?:turn|challenger|cartridge|party member|track|battle|boss(?=es)))(?:es|s)\\b")
	return _regex.sub(text, "1 $1", true)
