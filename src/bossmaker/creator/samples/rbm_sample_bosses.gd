extends RefCounted
## 見本のボス（2027-01-01「見本から作る」）。できあがったボス戦を写して、数字や名前を変えるだけで自分のボスにできる。
## 中身は本物のボス戦と同じ RBMCreatorDraft。公開するにはふつうのボスと同じくクリアチェックが要る（見本のままでは公開できない）。
## 体験版は、体験版で使える4体（スライム・機械武者・幽霊・竜）の見本だけを出す。

const LIST := [
	{"id": "first", "boss": "slime", "title": "はじめの一体", "name": "ぷるぷるの門番", "notes": ["技は2つだけです", "使用率を決めれば動きます", "名前と体力から変えられます"]},
	{"id": "charge", "boss": "musha", "title": "ためて大技", "name": "居合の老剣士", "notes": ["3ターン目に力をためます", "4ターン目に大技を出します", "決めたターンに技を出せます"]},
	{"id": "heal", "boss": "ghost", "title": "回復するボス", "name": "消えない灯", "notes": ["5回に1回 自分を回復します", "弱点の炎で攻めると有利です", "回復の量で長さが変わります"]},
	{"id": "weak", "boss": "wolf", "title": "弱点をつく", "name": "吹雪の番犬", "notes": ["氷に強く炎に弱いボスです", "炎を使う仲間が入っています", "弱点は自由に変えられます"]},
	{"id": "awaken", "boss": "dragon", "title": "覚醒するボス", "name": "眠れる古竜", "notes": ["体力が半分で覚醒します", "覚醒後だけの行動があります", "攻撃力も1.5倍に上がります"]},
	{"id": "survive", "boss": "clock", "title": "耐えて勝つ", "name": "終わらない八時", "hardcore": true, "notes": ["8ターン生き残ると勝ちです", "倒す必要のないボスです", "後半ほど攻撃が重くなります"]},
]

static func shown() -> Array:
	if not RBMEdition.is_demo():
		return LIST
	return LIST.filter(func(s): return s["boss"] in ["slime", "musha", "ghost", "dragon"])

static func _attack(name: String, target: String, attribute: String, power: float) -> Dictionary:
	return {"name": name, "type": "attack", "target": target, "attribute": attribute, "atk_multiplier": power}

static func draft(id: String) -> RBMCreatorDraft:
	var info: Dictionary = LIST.filter(func(s): return s["id"] == id)[0]
	var d := RBMCreatorDraft.new()
	d.set_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED if info.get("hardcore", false) else RBMCreatorDraft.CREATOR_MODE_SIMPLE)
	d.boss_name = TranslationServer.translate(info["name"])
	d.appearance_id = "appearance_" + str(info["boss"])
	for c in ["hero", "butler", "healer", "samurai"]:
		d.add_party_character(c)
	var t := func(text: String) -> String: return TranslationServer.translate(text)
	match id:
		"first":
			_stats(d, 3000, 150, 60)
			_normal(d, {_attack(t.call("のびて体当たり"), "single", "NEUTRAL", 1.0): 60.0, _attack(t.call("はじけとぶ"), "all", "NEUTRAL", 0.6): 40.0})
		"charge":
			_stats(d, 4200, 160, 95)
			_normal(d, {_attack(t.call("一の太刀"), "single", "NEUTRAL", 1.0): 100.0})
			var charge := d.add_skill({"name": t.call("静かに構える"), "type": "atk_self_buff", "buff_multiplier": 2.0, "duration_turns": 2})
			var slash := d.add_skill(_attack(t.call("居合一閃"), "all", "NEUTRAL", 1.4))
			for turn in [3, 7, 11]:
				d.add_scripted_action(turn, charge, "replace")
				d.add_scripted_action(turn + 1, slash, "replace")
		"heal":
			_stats(d, 3600, 140, 80)
			d.toggle_weak_attribute("FIRE")
			_normal(d, {_attack(t.call("冷たい手"), "single", "NEUTRAL", 1.0): 50.0, _attack(t.call("さまようどくろ"), "all", "ICE", 0.7): 30.0,
				{"name": t.call("灯をともす"), "type": "self_heal", "heal_mode": "fixed", "heal_percent": 0.0, "heal_fixed_amount": 300}: 20.0})
		"weak":
			_stats(d, 4800, 160, 110)
			d.toggle_weak_attribute("FIRE")
			d.toggle_resist_attribute("ICE")
			_normal(d, {_attack(t.call("かみつき"), "single", "NEUTRAL", 1.2): 60.0, _attack(t.call("つめたい疾走"), "all", "ICE", 0.8): 40.0})
		"awaken":
			_stats(d, 5200, 160, 90)
			d.toggle_weak_attribute("ICE")
			_normal(d, {_attack(t.call("急降下"), "single", "NEUTRAL", 1.1): 70.0, _attack(t.call("ほのおのいき"), "all", "FIRE", 0.7): 30.0})
			d.set_awakening({"conditions": [{"type": "hp_at_most", "percent": 50.0}], "condition_logic": "and", "effects": {"buff": {"multiplier": 1.5, "duration_turns": 3}}})
			d.awakened_normal_action_percentages[d.add_skill(_attack(t.call("大隕石"), "all", "FIRE", 1.1))] = 50.0
			d.awakened_normal_action_percentages[d.add_skill(_attack(t.call("黒い雷の息"), "single", "NEUTRAL", 1.6))] = 50.0
		"survive":
			_stats(d, 9000, 130, 90)
			var tick := d.add_skill(_attack(t.call("止まった一秒"), "single", "NEUTRAL", 1.0))
			var wave := d.add_skill(_attack(t.call("鐘の音"), "all", "NEUTRAL", 0.8))
			var end := d.add_skill(_attack(t.call("八時の鐘"), "all", "NEUTRAL", 1.6))
			for skill in [tick, tick, wave, tick, wave, tick, wave, end]:
				d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": skill}]})
			d.set_victory_survive_turns(8)
	return d

static func _stats(d: RBMCreatorDraft, hp: int, atk: int, spd: int) -> void:
	d.hp = hp
	d.atk = atk
	d.spd = spd

static func _normal(d: RBMCreatorDraft, skills: Dictionary) -> void:
	for s: Dictionary in skills:
		d.normal_action_percentages[d.add_skill(s)] = skills[s]
	d.normal_actions_enabled = true
