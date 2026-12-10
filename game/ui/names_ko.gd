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
	&"sword_t2": "은 검", &"bow_t2": "은 활", &"holy_light_t2": "은 성광", &"pickaxe_t2": "은 곡괭이", &"sickle_t2": "은 낫",
	&"armor_t2": "은 갑옷", &"ingot_silver": "은 주괴",
	&"stone_block": "돌 블록", &"stone_wall": "돌벽", &"door": "문", &"stone_floor": "돌바닥", &"lantern": "등불 기둥",
	&"wild_healing": "회복 약초", &"wild_buff": "기운 약초", &"wild_poison": "독초", &"herb_clump": "풀 덤불",
	&"mushroom_a": "들버섯", &"mushroom_b": "갓버섯", &"mushroom_c": "점박이버섯", &"mushroom_d": "덩이버섯",
	&"mushroom_ash": "잿빛버섯",
	&"stone_a": "돌", &"stone_b": "돌", &"stone_c": "돌", &"stone_mossy": "이끼 낀 돌", &"stone_veined": "줄무늬 돌",
	&"stone_mould": "곰팡이 돌",
	&"ore_copper": "구리 광석", &"ore_iron": "철광석", &"ore_silver": "은광석", &"ingot_copper": "구리 주괴", &"ingot_iron": "철 주괴",
	&"log": "통나무", &"planks": "널빤지",
	&"torch": "횃불", &"alchemy_table": "조제대", &"workbench": "작업대", &"anvil": "모루", &"relic_bench": "성물 제작대",
	&"storage_chest": "창고 상자",
	&"potion_healing": "회복 물약", &"potion_buff": "기운 물약", &"potion_poison": "독 물약",
	&"seed_healing": "회복 약초 씨앗", &"seed_buff": "기운 약초 씨앗", &"seed_poison": "독초 씨앗",
	&"holy_water": "성수", &"money": "은화",
	&"hide_fine": "고운 가죽", &"hide_worn": "낡은 가죽", &"meat": "고기", &"snare": "올가미", &"rare_essence": "희귀 정수",
	&"boss_relic": "성유물", &"saint_relic": "성자의 성유물",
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


## 2-3: what the HUD says when a craft is refused (Crafting.WHY_*; a class's recipe: craft_refusal).
const CRAFT_REFUSALS: Dictionary[String, String] = {
	Crafting.WHY_MISSING: "재료가 모자랍니다", Crafting.WHY_NO_ROOM: "가방에 자리가 없습니다",
	Crafting.WHY_NOTHING_TO_REPAIR: "고칠 것이 없습니다",
	Crafting.WHY_TIER_MAX: "제단이 이미 가장 높은 단계입니다", Crafting.WHY_NO_ALTAR: "올릴 제단이 없습니다",
	Crafting.WHY_TIER_LOW: "제단이 아직 0단계입니다 · 먼저 이단 지도자의 성유물이 필요합니다",
	Crafting.WHY_TIER_PAST: "제단이 이미 1단계입니다 · 다음은 성자의 성유물이 필요합니다",
	Crafting.WHY_ALTAR_CARRIED: "제단을 내려놓은 다음 올리세요",
}
const CRAFT_REFUSED_ANY: String = "지금은 만들 수 없습니다"


## The HUD's words for a craft of `r` refused for `why` (never the English log string).
static func craft_refusal(r: Crafting.Recipe, why: String) -> String:
	if r != null and not r.classes.is_empty() and why == r.class_refusal():
		var who: PackedStringArray = []
		for id: String in r.classes:
			who.append(class_name_of(id))
		return "%s만 만들 수 있습니다" % "·".join(who)
	return CRAFT_REFUSALS.get(why, CRAFT_REFUSED_ANY)


## 2-3 (● R79): the altar went up to tier `tier`.
static func altar_raised(tier: int) -> String:
	return "제단이 %d단계가 되었습니다 · 빛이 %d칸까지 닿습니다" % [tier, Config.ALTAR_TIER_RADIUS_TILES[tier]]


## 2-3 (● R79): `cells` corrupted tiles of the new light and its edge went clean.
static func altar_cleansed(cells: int) -> String:
	return "새 빛이 오염된 땅 %d칸을 씻어 냈습니다" % cells


## 2-3 (● R79): what the silver armour does, said when it is first put on (no item has a description on screen).
const STEADY_ARMOR_NOTE: String = "은 갑옷 · 오염 웅덩이에 움찔하지 않습니다 (피해는 받습니다)"


## 2-3 (● gameplay-design §8 R73 table): the fifteen skills' names (Skills.ALL ids).
const SKILLS: Dictionary[StringName, String] = {
	&"taunt": "도발", &"piercing_arrow": "꿰뚫는 화살", &"heal": "치유", &"ground_slam": "땅 울리기", &"potion_throw": "약제 투척",
	&"crushing_blow": "내려치기", &"fan_shot": "부채 사격", &"holy_burst": "성광 폭발", &"heavy_strike": "내리찍기", &"sweep": "휩쓸기",
	&"guardian_oath": "수호의 맹세", &"arrow_rain": "화살비", &"blessing": "축복", &"rockfall": "낙석", &"healing_mist": "회복 안개",
}

## 2-3: what the HUD says over the skill row when a skill key is refused (Skills.WHY_* and the throw's Potions.WHY_*; the two that
## share a string with a Skills one, full hp and no arena, are the Skills keys). Skills.WHY_RESOURCE names the class meter (RESOURCES:
## the meters' ○ names in gameplay-design §2.2 R42, the herbalist's herbs).
const SKILL_REFUSALS: Dictionary[String, String] = {
	Skills.WHY_LOCKED: "잠긴 칸", Skills.WHY_LATER: "아직 없음", Skills.WHY_NO_SKILL: "스킬 없음", Skills.WHY_NO_WEAPON: "무기를 드세요",
	Skills.WHY_DOWN: "쓰러짐", Skills.WHY_DEAD: "죽음", Skills.WHY_CARRYING: "제단을 든 채", Skills.WHY_PANEL: "창이 열림",
	Skills.WHY_BUSY: "동작 중", Skills.WHY_COOLDOWN: "재사용 대기", Skills.WHY_NO_ALLY: "가까운 동료 없음",
	Skills.WHY_FULL_HP: "체력 가득", Skills.WHY_NO_ARENA: "쓸 수 없음", Skills.WHY_BROKEN: "무기가 부서짐", Skills.WHY_PRAYING: "기도 중",
	Potions.WHY_NOT_POTION: "물약을 드세요", Potions.WHY_HERBALIST: "약초사만", Potions.WHY_GONE: "물약 없음",
	Potions.WHY_NOT_UP: "쓰러짐", Potions.WHY_NOT_DRINKABLE: "마실 수 없음",
}
const RESOURCES: Dictionary[String, String] = {
	"paladin": "신념", "archer": "집중", "cleric": "신앙", "miner": "지구력", "herbalist": "약초",
}
const SKILL_REFUSED_ANY: String = "쓸 수 없음"


static func skill(id: StringName) -> String:
	return SKILLS.get(id, String(id))


## The HUD's words for a skill key of class `class_id` refused for `why` (never the English log string).
static func skill_refusal(why: String, class_id: String) -> String:
	if why == Skills.WHY_RESOURCE:
		return RESOURCES.get(class_id, "자원") + " 부족"
	return SKILL_REFUSALS.get(why, SKILL_REFUSED_ANY)
