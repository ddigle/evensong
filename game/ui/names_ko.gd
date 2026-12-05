class_name NamesKo
extends RefCounted
## 2-1a (game-concept §14): the Korean words the UI shows. PROVISIONAL (not in the docs): names the agent chose where the docs
## name nothing (doc words kept: 회복 약초, 독초, 성수, 성유물, 조제대, 작업대, 모루, 성물 제작대). The person changes any after
## playing. An id missing here shows as itself.

const ITEMS: Dictionary[StringName, String] = {
	&"pickaxe": "곡괭이", &"hoe": "괭이", &"sickle": "낫", &"watering_can": "물뿌리개", &"sword": "검", &"bow": "활",
	&"axe": "도끼", &"holy_light": "성광",
	&"sword_t1": "쇠 검", &"bow_t1": "쇠 활", &"holy_light_t1": "쇠 성광", &"pickaxe_t1": "쇠 곡괭이", &"sickle_t1": "쇠 낫",
	&"armor_t1": "쇠 갑옷", &"armor_rare": "희귀 갑옷",
	&"stone_block": "돌 블록", &"stone_wall": "돌벽", &"door": "문", &"stone_floor": "돌바닥", &"lantern": "등불 기둥",
	&"wild_healing": "회복 약초", &"wild_buff": "기운 약초", &"wild_poison": "독초", &"herb_clump": "풀 덤불",
	&"mushroom_a": "들버섯", &"mushroom_b": "갓버섯", &"mushroom_c": "점박이버섯", &"mushroom_d": "덩이버섯",
	&"mushroom_ash": "잿빛버섯",
	&"stone_a": "돌", &"stone_b": "돌", &"stone_c": "돌", &"stone_mossy": "이끼 낀 돌", &"stone_veined": "줄무늬 돌",
	&"stone_mould": "곰팡이 돌",
	&"ore_copper": "구리 광석", &"ore_iron": "철광석", &"ingot_copper": "구리 주괴", &"ingot_iron": "철 주괴",
	&"log": "통나무", &"planks": "널빤지",
	&"torch": "횃불", &"alchemy_table": "조제대", &"workbench": "작업대", &"anvil": "모루", &"relic_bench": "성물 제작대",
	&"storage_chest": "창고 상자",
	&"potion_healing": "회복 물약", &"potion_buff": "기운 물약", &"potion_poison": "독 물약",
	&"seed_healing": "회복 약초 씨앗", &"seed_buff": "기운 약초 씨앗", &"seed_poison": "독초 씨앗",
	&"holy_water": "성수", &"money": "은화",
	&"hide_fine": "고운 가죽", &"hide_worn": "낡은 가죽", &"meat": "고기", &"snare": "올가미", &"rare_essence": "희귀 정수",
	&"boss_relic": "성유물",
}

## Collection entries (Config.COLLECTION_ENTRIES ids).
const ENTRIES: Dictionary[StringName, String] = {
	&"hunt_hare": "토끼 사냥", &"hunt_deer": "사슴 사냥", &"take_lamp_fox": "등불 여우 포획",
	&"take_silver_stag": "은빛 사슴 포획", &"take_ash_owl": "재 올빼미 포획", &"first_hide_fine": "첫 고운 가죽",
	&"first_rare_essence": "첫 희귀 정수", &"hunted_ten": "사냥 열 마리",
}

const GRADE_FINE: String = "상급"


static func item(id: StringName, grade: int = ItemDB.Grade.NONE) -> String:
	var n: String = ITEMS.get(id, String(id))
	return n + " · " + GRADE_FINE if grade == ItemDB.Grade.FINE else n


static func entry(id: StringName) -> String:
	return ENTRIES.get(id, String(id))


## 2-2: the classes' names (docs words: game-concept §2).
const CLASSES: Dictionary[String, String] = {
	"paladin": "성기사", "miner": "광부", "archer": "궁수", "cleric": "성직자", "herbalist": "약초사",
}


static func class_name_of(id: String) -> String:
	return CLASSES.get(id, id)
