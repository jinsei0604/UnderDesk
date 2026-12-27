class_name RBMFxBook
extends RefCounted
## 立体の流体計算で焼いた爆発・煙・噴火・しぶき・割れる床・岩の「本」（コマを並べた1枚の絵）の一覧（2026-12-26）。
## 焼く道具と焼き方は tools/fx_books/README.md。絵は R=熱 G=煙に当たる光 B=濃さ で、色は描く時にボスごとに付ける。

const DIR := "res://assets_bossmaker/battle/fx_books/"
## cell: 1コマの大きさ / cols: 横に並ぶ数 / count: コマ数 / len: 計算した秒 / pow: 時刻の偏り / base: 床の中心がコマの上から何割か / x: 出どころが左から何割か
const BOOKS := {
	"burst_a": {"cell": Vector2(208, 176), "cols": 8, "count": 48, "len": 1.7, "pow": 1.35, "base": 0.84, "x": 0.5},
	"burst_b": {"cell": Vector2(208, 176), "cols": 8, "count": 48, "len": 1.7, "pow": 1.35, "base": 0.84, "x": 0.5},
	"air_a": {"cell": Vector2(192, 192), "cols": 8, "count": 48, "len": 1.5, "pow": 1.35, "base": 0.5, "x": 0.5},
	"air_b": {"cell": Vector2(192, 192), "cols": 8, "count": 48, "len": 1.5, "pow": 1.35, "base": 0.5, "x": 0.5},
	"column": {"cell": Vector2(176, 224), "cols": 12, "count": 60, "len": 2.1, "pow": 1.0, "base": 0.925, "x": 0.5},
	"column_back": {"cell": Vector2(176, 224), "cols": 12, "count": 60, "len": 2.1, "pow": 1.0, "base": 0.925, "x": 0.5},
	"column_front": {"cell": Vector2(176, 224), "cols": 12, "count": 60, "len": 2.1, "pow": 1.0, "base": 0.925, "x": 0.5},
	"surge": {"cell": Vector2(336, 168), "cols": 5, "count": 40, "len": 1.6, "pow": 1.0, "base": 0.85, "x": 0.92},
	"splash_a": {"cell": Vector2(224, 192), "cols": 8, "count": 40, "len": 1.35, "pow": 1.15, "base": 0.86, "x": 0.5},
	"splash_a_back": {"cell": Vector2(224, 192), "cols": 8, "count": 40, "len": 1.35, "pow": 1.15, "base": 0.86, "x": 0.5},
	"splash_a_front": {"cell": Vector2(224, 192), "cols": 8, "count": 40, "len": 1.35, "pow": 1.15, "base": 0.86, "x": 0.5},
	"splash_b": {"cell": Vector2(224, 192), "cols": 8, "count": 40, "len": 1.25, "pow": 1.15, "base": 0.86, "x": 0.5},
	"splash_b_back": {"cell": Vector2(224, 192), "cols": 8, "count": 40, "len": 1.25, "pow": 1.15, "base": 0.86, "x": 0.5},
	"splash_b_front": {"cell": Vector2(224, 192), "cols": 8, "count": 40, "len": 1.25, "pow": 1.15, "base": 0.86, "x": 0.5},
	"flame": {"cell": Vector2(128, 224), "cols": 12, "count": 36, "len": 0.9, "pow": 1.0, "base": 0.893, "x": 0.5},
	"blaze_back": {"cell": Vector2(208, 208), "cols": 8, "count": 40, "len": 1.2, "pow": 1.0, "base": 0.90, "x": 0.5},
	"blaze_front": {"cell": Vector2(208, 208), "cols": 8, "count": 40, "len": 1.2, "pow": 1.0, "base": 0.90, "x": 0.5},
	"puff": {"cell": Vector2(64, 64), "cols": 8, "count": 32, "len": 1.0, "pow": 1.2, "base": 0.5, "x": 0.5},
	"slab_slam": {"cell": Vector2(288, 144), "cols": 6, "count": 30, "len": 1.0, "pow": 1.25, "base": 0.60, "x": 0.5},
	"slab_up": {"cell": Vector2(288, 144), "cols": 6, "count": 30, "len": 1.2, "pow": 1.25, "base": 0.60, "x": 0.5},
	"rocks": {"cell": Vector2(40, 40), "cols": 24, "count": 144, "len": 1.0, "pow": 1.0, "base": 0.5, "x": 0.5},
}
const SHADERS := "res://src/bossmaker/visuals/fxbook/shaders/"

## 技ごとに使う [本, シェーダー]（空白で区切る）。演出の事前読み込み（warm_paths）が add_warm() で受け取り、戦闘が始まる前から裏で読む。
## 使う物を変えたらここも変える（test_rbm_fx_books.gd が、本物の再生で使った物と同じかを確かめる）。
const USES := {
	"lava:pre_single": ["burst_a flame puff rocks slab_slam splash_a_back splash_a_front", "book pixel_add puffs rocks slab stage_light"],
	"lava:pre_all": ["air_a air_b burst_b puff rocks splash_a_back splash_a_front splash_b", "book liquid liquid_field pixel_add puffs rocks stage_light"],
	"lava:awaken": ["burst_a burst_b column_back column_front puff rocks slab_up", "book liquid liquid_field pixel_add puffs rocks slab stage_light"],
	"lava:post_single": ["air_b burst_b flame puff rocks slab_slam splash_b_back splash_b_front", "book liquid liquid_field pixel_add puffs rocks slab stage_light"],
	"lava:post_all": ["burst_a column_back column_front puff rocks slab_up splash_b_front surge", "book liquid liquid_field pixel_add puffs rocks slab stage_light"],
	"dragon:dive": ["burst_a puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"dragon:breath": ["air_a air_b burst_a burst_b flame puff rocks", "book puffs rocks stage_light wave"],
	"dragon:awakening": ["air_b blaze_back blaze_front burst_b column puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"dragon:focused_breath": ["air_a air_b burst_a flame puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"dragon:meteors": ["air_a burst_b column_back flame giant puff rocks slab_slam", "book giant puffs rocks slab stage_light vortex wave"],
	"astronaut:single": ["burst_a flame puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"astronaut:all": ["burst_a burst_b flame puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"astronaut:awakening": ["air_a burst_b puff rocks", "book cosmic_aura galaxy puffs rocks stage_light wave"],
	"astronaut:planet": ["air_a burst_a burst_b giant puff rocks slab_slam", "book giant puffs rocks sheath slab stage_light wave"],
	"astronaut:blackhole": ["air_b burst_b puff rocks slab_slam", "blackhole book puffs rift rocks slab stage_light wave"],
	"lion:pre_single": ["air_a flame puff rocks", "book halo pixel_add puffs rocks slash stage_light"],
	"lion:pre_all": ["burst_b column_back puff rocks slab_slam", "book halo pixel_add puffs rocks slab stage_light wave"],
	"lion:awaken": ["air_a burst_b column_back puff rocks slab_up splash_a_back", "book pixel_add puffs rocks slab stage_light wave"],
	"lion:post_single": ["air_a air_b burst_a puff rocks slab_slam", "book pixel_add puffs rocks slab slash stage_light wave"],
	"lion:post_all": ["air_b burst_a column_back puff rocks slab_slam splash_a splash_b", "book pixel_add puffs rocks shaft slab stage_light wave"],
	"flower:pre_single": ["air_a", "book pixel_add stage_light wave"],
	"flower:pre_all": ["air_a air_b burst_b puff", "book pixel_add puffs stage_light wave"],
	"flower:awaken": ["air_a air_b burst_a puff rocks slab_slam slab_up", "book pixel_add puffs rocks slab stage_light wave"],
	"flower:post_single": ["air_a burst_a puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"flower:post_all": ["air_a air_b burst_b column puff rocks slab_slam", "book pixel_add puffs rocks shaft slab stage_light wave"],
	"clock:pre_single": ["air_a puff", "book pixel_add puffs stage_light"],
	"clock:pre_all": ["air_a air_b burst_b puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"clock:awaken": ["air_a air_b burst_b column puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"clock:post_single": ["air_a air_b burst_a puff rocks slab_slam", "book pixel_add puffs rocks slab slash stage_light wave"],
	"clock:post_all": ["air_a air_b burst_a column_back puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"gentleman:single": ["air_a air_b", "book stage_light wave"],
	"gentleman:all": ["air_a air_b", "book stage_light wave"],
	"gentleman:awakening": ["air_a burst_b puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"gentleman:awakened_single": ["air_b burst_a puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"gentleman:awakened_all": ["air_b burst_b column_back puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"hero_boss:blade": ["air_b burst_a puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"hero_boss:array": ["air_a burst_b column_back rocks slab_slam", "book rocks slab stage_light wave"],
	"hero_boss:breach": ["air_a air_b burst_a burst_b column column_back puff rocks slab_slam", "book puffs rocks shaft slab stage_light wave"],
	"hero_boss:shear": ["air_a air_b burst_a puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"hero_boss:press": ["air_a air_b burst_b column column_back puff rocks slab_slam", "book puffs rocks slab stage_light wave"],
	"musha:single": ["puff rocks splash_a_back splash_a_front", "book cut liquid liquid_field pixel_add puffs rocks slash stage_light wave"],
	"musha:all": ["puff rocks splash_b_back splash_b_front", "book cut liquid liquid_field pixel_add puffs rocks slash stage_light wave"],
	"musha:awakening": ["rocks", "liquid liquid_field pixel_add rocks"],
	"musha:awakened_single": ["puff rocks splash_a_back splash_a_front", "book cut liquid liquid_field pixel_add puffs rocks slash stage_light wave"],
	"musha:awakened_all": ["puff rocks splash_a_back splash_b_back splash_b_front", "book cut liquid liquid_field pixel_add puffs rocks slash stage_light wave"],
	"plush:normal_single": ["puff", "puffs stage_light"],
	"plush:normal_all": ["puff", "puffs stage_light"],
	"plush:awakened_single": ["burst_b puff rocks slab_slam", "book puffs rocks slab slash stage_light"],
	"plush:awakened_all": ["air_a air_b burst_b puff", "book darkbloom puffs stage_light"],
}
## 登場・HP での撃破（2026-12-27 作り直し）が使う [本, シェーダー]。名前は "intro:<ボス>"・"defeat:<ボス>"（覚醒後の撃破は "defeat:<ボス>_awakened"）。
## 幽霊（登場・撃破）と白磁のカラー（登場）は本を使わない
const SCENES := {
	"intro:slime": ["splash_b_back splash_b_front", "book liquid liquid_field stage_light"],
	"defeat:slime": ["puff splash_a_back splash_a_front", "book liquid liquid_field pixel_add puffs stage_light"],
	"intro:wolf": ["puff rocks", "pixel_add puffs rocks stage_light"],
	"defeat:wolf": ["blaze_back puff", "book pixel_add puffs stage_light"],
	"intro:knight": ["puff rocks slab_slam surge", "book pixel_add puffs rocks slab slash stage_light"],
	"defeat:knight": ["puff rocks slab_slam", "pixel_add puffs rocks slab stage_light"],
	"intro:golem": ["slab_slam", "slab stage_light"],
	"defeat:golem": ["slab_slam", "slab stage_light"],
	"intro:dragon": ["air_b burst_a flame puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light"],
	"defeat:dragon": ["blaze_back blaze_front burst_a puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light"],
	"defeat:dragon_awakened": ["air_a air_b blaze_back burst_a burst_b column puff rocks slab_up", "book pixel_add puffs rocks slab stage_light wave"],
	"intro:astronaut": ["flame puff rocks", "book pixel_add puffs rocks stage_light"],
	"defeat:astronaut": ["air_a air_b burst_b puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"defeat:astronaut_awakened": ["air_a air_b puff rocks", "book galaxy halo pixel_add puffs rocks shaft stage_light wave"],
	"intro:musha": ["puff", "liquid liquid_field pixel_add puffs stage_light"],
	"defeat:musha": ["air_b flame puff", "book cut liquid liquid_field pixel_add puffs stage_light"],
	"defeat:musha_awakened": ["air_a column_back flame puff rocks splash_b_back splash_b_front", "book liquid liquid_field pixel_add puffs rocks stage_light"],
	"intro:gentleman": ["", "pixel_add stage_light"],
	"defeat:gentleman": ["puff", "pixel_add puffs stage_light"],
	"defeat:gentleman_awakened": ["air_a air_b burst_b puff rocks slab_slam surge", "book pixel_add puffs rocks slab stage_light wave"],
	"intro:plush": ["puff", "pixel_add puffs stage_light"],
	"defeat:plush": ["puff", "pixel_add puffs stage_light"],
	"defeat:plush_awakened": ["air_a air_b burst_b column_back puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"intro:hero_boss": ["burst_a burst_b column_back flame puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light"],
	"defeat:hero_boss": ["puff rocks", "pixel_add puffs rocks stage_light wave"],
	"defeat:hero_boss_awakened": ["air_a air_b burst_a column puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"intro:lion": ["air_a air_b burst_b column_back puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light"],
	"defeat:lion": ["air_a burst_b flame puff rocks slab_up", "book pixel_add puffs rocks slab stage_light wave"],
	"defeat:lion_awakened": ["air_a air_b burst_a column_back flame puff rocks slab_slam slab_up splash_b", "book pixel_add puffs rocks slab stage_light wave"],
	"defeat:flower": ["puff", "pixel_add puffs stage_light"],
	"defeat:flower_awakened": ["air_b blaze_back burst_b puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
	"intro:lava": ["burst_a flame puff rocks slab_slam slab_up splash_b_back splash_b_front", "book liquid liquid_field pixel_add puffs rocks slab stage_light"],
	"defeat:lava": ["puff rocks", "liquid liquid_field pixel_add puffs rocks stage_light"],
	"defeat:lava_awakened": ["burst_a column_back column_front puff rocks slab_up splash_a_back splash_a_front splash_b_back splash_b_front", "book liquid liquid_field pixel_add puffs rocks slab stage_light wave"],
	"intro:clock": ["", "pixel_add stage_light"],
	"defeat:clock": ["puff rocks", "pixel_add puffs rocks stage_light wave"],
	"defeat:clock_awakened": ["air_a burst_a column_back puff rocks slab_slam", "book pixel_add puffs rocks slab stage_light wave"],
}

const FIRE := ["#3b1c18", "#6e2817", "#b2400f", "#e0601a", "#f88a28", "#ffb23e", "#ffd66a", "#fff0b0", "#fffdf0"]
## 溶岩（冷えると黒い岩になる）
const MAGMA := ["#1d1517", "#33211f", "#64281a", "#b2420f", "#ea7418", "#ffa733", "#ffd05c", "#fff0b0", "#fffdf0"]
## 聖獣: 金の日の光 / 日蝕の獅皇: 黒と深紅の中で燃える金
const SOLAR := ["#a05a10", "#c67a16", "#e59a22", "#f8b638", "#ffce58", "#ffe186", "#fff0b8", "#fffae4", "#ffffff"]
const SOLAR_HAZE := ["#80602c", "#9a7636", "#b48e46", "#cda65a", "#e2be74", "#f2d594", "#ffebb8"]
const BLACKSUN := ["#1c0a09", "#43120e", "#86200f", "#cc4a18", "#f28a24", "#ffbc46", "#ffdc80", "#fff0c4", "#fffdf4"]
const BLACKSUN_SMOKE := ["#080506", "#100a0a", "#1a1110", "#281a18", "#392623", "#4d3631", "#654840"]
const MEADOW := ["#34372a", "#474b38", "#5e624a", "#787b60", "#939578", "#aeae92", "#cbc9b0"]
const TIME := ["#0e3a4e", "#155a74", "#1f86a4", "#38b2cc", "#6cd2e2", "#a2ecf2", "#d2fafa", "#f0ffff", "#ffffff"]
const TIME_MIST := ["#16222e", "#20323f", "#2e4756", "#42616f", "#5d8089", "#82a3a8", "#aec8c8"]
const BRASSLIGHT := ["#6a4e24", "#94702e", "#c29846", "#e8c676", "#f8e6ae", "#e6f8ec", "#ccf8fc", "#eeffff", "#ffffff"]
const BRASS_DUST := ["#4a4032", "#645845", "#80735b", "#9c8e73", "#b8aa8d", "#d1c5a9", "#e8dec8"]
const VERDICT := ["#2e0810", "#5c0e1c", "#98182c", "#cc2c3a", "#ee564c", "#ff9674", "#ffd0ae", "#fff2e0", "#ffffff"]
const VERDICT_SMOKE := ["#1a0e14", "#28161e", "#3a222a", "#50323a", "#6a474d", "#886365", "#a98584"]
const PARQUET := ["#1c100c", "#2c1a12", "#41281a", "#5a3a26", "#765036", "#946a4a", "#b38a64"]
const MOURNFIRE := ["#18040f", "#340822", "#5c1036", "#902250", "#c03c68", "#e47090", "#f8b0c0", "#ffe0e6", "#ffffff"]
const MOURN_SMOKE := ["#12070f", "#1f0e1c", "#30182b", "#44243b", "#5c364e", "#785066", "#9a7686"]
const POLLEN := ["#8c9a78", "#a9b592", "#c4cdac", "#dbe1c6", "#ecefda", "#f7f8ea", "#fefef8", "#ffffff", "#ffffff"]
const POLLEN_MIST := ["#66705f", "#7d8773", "#96a08a", "#aeb7a1", "#c6cdb9", "#dde2d2", "#f2f5e9"]
const FLAGSTONE := ["#131a17", "#1f2824", "#303b35", "#46524a", "#5f6b62", "#7c877c", "#9ea698"]
const GUNFIRE := ["#16040a", "#310812", "#5a0e1e", "#8e182a", "#c42836", "#ee4c42", "#ff9672", "#ffdcc0", "#ffffff"]
const INKSMOKE := ["#050409", "#0b0910", "#130f18", "#1d1722", "#2a212e", "#3b303f", "#52445a"]
const COBBLE := ["#090b13", "#131722", "#202635", "#323a4c", "#495367", "#667189", "#8c97ad"]
const BLUEPLASMA := ["#0a1838", "#10306e", "#1c56b8", "#2f8cee", "#62c6ff", "#a8eaff", "#e0fbff", "#ffffff", "#ffffff"]
const BLUESMOKE := ["#070912", "#0e111c", "#171c2b", "#232a3d", "#343d54", "#4a556f", "#66738f"]
const BEAMFIRE := ["#3a1208", "#7a2609", "#c04a0c", "#f07c1a", "#ffae3c", "#ffd676", "#fff0ba", "#ffffff", "#ffffff"]
const BEAMSMOKE := ["#0a0b12", "#14151e", "#20222e", "#313442", "#484c5c", "#646978", "#868b99"]
const VOIDFIRE := ["#10030c", "#260614", "#520a22", "#96122c", "#e02646", "#ff5f5a", "#ffa890", "#ffe4d6", "#ffffff"]
const VOIDSMOKE := ["#040207", "#09060e", "#110b17", "#1b1121", "#291a30", "#3b2742", "#543a5a"]
const ROOFTOP := ["#0a0d15", "#151a25", "#222938", "#343d50", "#4b5569", "#69748a", "#929db3"]
const VOIDDUST := ["#0a0509", "#160a13", "#26101d", "#3a1829", "#542439", "#73364b", "#955064"]
const CASTLESTONE := ["#0b1118", "#131c26", "#1e2a36", "#2d3d4b", "#425665", "#5f7584", "#859ba8"]
const STONEDUST := ["#15161c", "#20222a", "#2f323b", "#444852", "#5f6470", "#808692", "#a4aab5"]
const DRAGONSMOKE := ["#191a22", "#272934", "#393c49", "#505463", "#6d7282", "#9096a5", "#bac0cc"]
const BLACKSMOKE := ["#050307", "#0a070d", "#120c16", "#1c1320", "#291b2c", "#3a293b", "#523c50"]
const BLACKFLAME := ["#07040a", "#0f0710", "#1e0a16", "#430c1c", "#8c1429", "#d62a3e", "#ff6a55", "#ffc0a0", "#fff0e4"]
const DRAGONRED := ["#16040b", "#330812", "#640e1c", "#a5162f", "#ea2f44", "#ff6a55", "#ffae88", "#ffe6d2", "#ffffff"]
const BASALT := ["#070406", "#0e070b", "#190d13", "#27161c", "#3a2229", "#533439", "#744d4d"]
const CRIMSONFLAME := ["#17060f", "#36091a", "#680d20", "#a81a26", "#dc3226", "#ff6430", "#ffa85c", "#ffe2b4", "#fffdf2"]
const SILVERFLAME := ["#4c505e", "#686d7c", "#858b9a", "#a1a7b5", "#bdc3cf", "#d6dae3", "#ebeef3", "#f9fafc", "#ffffff"]
const ROCKETFIRE := ["#26100e", "#5a1c10", "#a5380e", "#e2620f", "#ff9226", "#ffbe50", "#ffe08c", "#fff4cc", "#ffffff"]
const SOOT := ["#08080c", "#111015", "#1c1a20", "#2a272e", "#3b373f", "#504b54", "#6a6570"]
const MOONROCK := ["#12121a", "#20202c", "#31303e", "#454352", "#5e5b6a", "#7e7a86", "#a5a0a6"]
const MOONDUST := ["#272733", "#363643", "#494855", "#5f5d6a", "#787580", "#96929a", "#bcb7bb"]
const METAL := ["#12141a", "#262a34", "#434956", "#6a7280", "#959dab", "#c5cbd4", "#f4f6fa"]
const EARTHROCK := ["#0a0e18", "#151b28", "#242a38", "#383b46", "#524e50", "#72675e", "#998a74"]
const COSMOSFIRE := ["#0d1030", "#1b2468", "#2c46ae", "#3a68d8", "#4e8af4", "#82c0ff", "#c8eeff", "#f4fdff", "#ffffff"]
const COSMOSSMOKE := ["#090b1a", "#11152b", "#1b2140", "#283058", "#394472", "#51608f", "#7485ae"]
const NOVAFIRE := ["#100a2c", "#221556", "#3c2596", "#5b44d6", "#7b78fb", "#a3b6ff", "#d0e4ff", "#f3faff", "#ffffff"]
const ACCRETION := ["#140a30", "#2c1764", "#4d2da6", "#6f52e4", "#9184ff", "#b3bcff", "#d6e4ff", "#f3f8ff", "#ffffff"]
const GALAXY := ["#0c0a26", "#1a1550", "#2f2688", "#4f3ec4", "#7263ee", "#97a2ff", "#c2daff", "#ecf6ff", "#ffffff"]
const GALAXYGAS := ["#7a2c96", "#c25ccc", "#ffa6e6"]
const NOVASMOKE := ["#080718", "#0f0c28", "#19133f", "#271d5e", "#3a297c", "#563a98", "#7f50b4"]
const GRAVDUST := ["#1a1926", "#252334", "#333045", "#444058", "#595470", "#746e8d", "#9891ae"]
const COURTDUST := ["#2a2019", "#3c2f24", "#514031", "#69543f", "#81694f", "#9a8063", "#b2977a"]
const COURTROCK := ["#14161b", "#22252c", "#343843", "#4a4f5c", "#656b79", "#858c99", "#b3b9c2"]
const COURTFIRE := ["#1d1612", "#30261e", "#483a2e", "#64513f", "#836c55", "#a58b70", "#c9b193", "#e6d4b8", "#fff4dc"]
const INKBODY := ["#040508", "#05070b", "#080a0f", "#0b0e15", "#10141d", "#1c2431", "#43526a"]
const INKFIRE := ["#050609", "#0a0d14", "#121722", "#1d2432", "#2e394c", "#4c5b73", "#7f90a6", "#bccad8", "#f2f7fb"]
const INKLIQUID := ["#030406", "#05060a", "#06080d", "#090c12", "#0d1119", "#151b27", "#263044", "#566a85", "#c8d6e2"]
const COTTON := ["#7b7190", "#9a90a8", "#b9b0bd", "#d3cbcf", "#e7e0dc", "#f5f0e8", "#fffdf6"]
const COTTONLIT := ["#7b7190", "#9a90a8", "#b9b0bd", "#d3cbcf", "#e7e0dc", "#f0e9e0", "#f8f3ea", "#fdfaf3", "#ffffff"]
const ATTICDUST := ["#24161f", "#38242c", "#50363a", "#6b4c48", "#87655a", "#a5836f", "#c4a68d"]
const PLANK := ["#1b0d12", "#2e171a", "#472522", "#66382b", "#884f36", "#a96d47", "#cb945f"]
const ROTCOTTON := ["#120b19", "#1e1428", "#2e2039", "#43314e", "#5e4969", "#7f6a88", "#a696ab"]
const DOLLFIRE := ["#0c0613", "#190b24", "#2d1540", "#48265f", "#684183", "#8c67a6", "#b496c8", "#dccae6", "#fbf6ff"]
## 呪いの炎（忘れ去られたぬいぐるみの、覚醒後の撃破の爆発）
const CURSEFIRE := ["#10041c", "#280a40", "#4c1474", "#7c24b4", "#b242e8", "#dc80ff", "#f4c0ff", "#fdeaff", "#ffffff"]
const DIMCOTTON := ["#040206", "#08050c", "#0f0a15", "#191122", "#251a31", "#352743", "#483859"]
const DOLLDIM := ["#040206", "#09050e", "#110a18", "#1c1228", "#2b1d3c", "#3e2c54", "#54406c", "#6d5887", "#8a76a2"]
const ASH := ["#120e12", "#1d1719", "#2b2325", "#3b3132", "#4d4241", "#625451", "#796862"]
const ROCK := ["#151013", "#231a1c", "#352829", "#4a3938", "#624d49", "#7d655e", "#9b8177"]
const DUST := ["#2a2325", "#3b3233", "#4e4442", "#645853", "#7c6e66", "#94857a", "#ab9c8e"]

static func path(book: String) -> String:
	return DIR + book + ".png"

static func tex(book: String) -> Texture2D:
	return load(path(book))

## 技 key（"lava:pre_single" など。USES）が使う絵とシェーダーの場所を、事前読み込みの一覧へ足す
static func add_warm(out: Array[String], key: String) -> void:
	var uses: Array = USES.get(key, SCENES.get(key, ["", ""]))
	for book in str(uses[0]).split(" ", false):
		_add(out, path(book))
		if book.begins_with("slab_"):
			_add(out, path(book + "_heat"))
	for name_ in str(uses[1]).split(" ", false):
		_add(out, SHADERS + name_ + ".gdshader")

static func _add(out: Array[String], one: String) -> void:
	if not out.has(one):
		out.append(one)

static var _shaders := {}

## 一度用意したシェーダーは捨てない（捨てると、次の再生でまた用意に時間がかかる）
static func shader(name_: String) -> Shader:
	if not _shaders.has(name_):
		_shaders[name_] = load(SHADERS + name_ + ".gdshader")
	return _shaders[name_]

## 計算の中の秒 → コマの番号（小数つき）
static func frame_at(book: String, sim: float) -> float:
	var b: Dictionary = BOOKS[book]
	return clampf(float(b["count"]) * pow(maxf(sim, 0.0) / float(b["len"]), 1.0 / float(b["pow"])) - 1.0, 0.0, float(b["count"]) - 1.0)
