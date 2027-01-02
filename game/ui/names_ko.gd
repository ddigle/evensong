class_name NamesKo
extends RefCounted
## 2-1a (game-concept §14): the Korean words the UI shows. PROVISIONAL (not in the docs): names the agent chose where the docs
## name nothing (doc words kept: 회복 약초, 독초, 성수, 성유물, 조제대, 작업대, 모루, 성물 제작대). The person changes any after
## playing. An id missing here shows as itself.
## 2-3 text: what every item does, who and where (ITEM_INFO), the panels' words, the refusals (REFUSALS: one line for every WHY_*
## constant a key press can meet), the bosses, the effects, the collection's entries and benefits. Numbers are never typed here: a
## text names them ({heal}, {cap}, ... facts()) and Config gives them; a class is named by its id ({archer}), a key by its action.
## Plain, short 합쇼체; a refusal the player can act on ends with what to do ("부서졌습니다 · 모루에서 고치세요"). One word per thing:
## 가방 (the inventory), 창고 (the shared chest), 은화 (money), 제단 빛 (the safe light), 오염 / 정화, 상급 (FINE), 이단, 던전.

const ITEMS: Dictionary[StringName, String] = {
	&"pickaxe": "곡괭이", &"hoe": "괭이", &"sickle": "낫", &"watering_can": "물뿌리개", &"sword": "검", &"bow": "활",
	&"axe": "도끼", &"holy_light": "지팡이",
	&"sword_t1": "철 검", &"bow_t1": "강화 활", &"holy_light_t1": "강화 지팡이", &"pickaxe_t1": "철 곡괭이", &"sickle_t1": "철 낫",
	&"armor_t1": "철 갑옷", &"armor_rare": "희귀 갑옷",
	&"sword_t2": "은 검", &"bow_t2": "은 활", &"holy_light_t2": "은 지팡이", &"pickaxe_t2": "은 곡괭이", &"sickle_t2": "은 낫",
	&"armor_t2": "은 갑옷", &"ingot_silver": "은 주괴", &"axe_t2": "은 도끼", &"rune_steady": "버팀 룬석",
	&"hat_t1": "철 모자", &"hat_t2": "은 모자",
	&"ingot_third": "셋째 주괴", &"sword_t3": "셋째 검", &"bow_t3": "셋째 활", &"holy_light_t3": "셋째 지팡이", &"pickaxe_t3": "셋째 곡괭이",
	&"sickle_t3": "셋째 낫", &"armor_t3": "셋째 갑옷", &"hat_t3": "셋째 모자",  # 임시, as the ore's
	&"roast_meat": "구운 고기", &"mushroom_soup": "버섯 수프", &"pot_stew": "냄비 스튜",
	&"stone_block": "돌 블록", &"stone_wall": "돌벽", &"door": "문", &"stone_floor": "돌바닥", &"lantern": "등불 기둥",
	&"wild_healing": "회복 약초", &"wild_buff": "기운 약초", &"wild_poison": "독초", &"herb_clump": "풀 덤불",
	&"mushroom_a": "들버섯", &"mushroom_b": "갓버섯", &"mushroom_c": "점박이버섯", &"mushroom_d": "긴자루버섯",
	&"mushroom_ash": "잿빛버섯",
	# 2-3: the stones (R83: Config.STONES, every recipe takes any of them) told apart by their pictures.
	&"stone_a": "돌", &"stone_b": "조약돌", &"stone_c": "납작돌", &"stone_mossy": "이끼 낀 돌", &"stone_veined": "줄무늬 돌",
	&"stone_mould": "곰팡이 돌",
	&"ore_copper": "구리 광석", &"ore_iron": "철광석", &"ore_silver": "은광석", &"ore_third": "셋째 광석", &"ingot_copper": "구리 주괴", &"ingot_iron": "철 주괴",
	&"log": "통나무", &"planks": "널빤지",
	&"torch": "횃불", &"alchemy_table": "조제대", &"workbench": "작업대", &"anvil": "모루", &"relic_bench": "성물 제작대",
	&"storage_chest": "창고 상자",
	&"potion_healing": "회복 물약", &"potion_buff": "기운 물약", &"potion_poison": "독 물약",
	&"seed_healing": "회복 약초 씨앗", &"seed_buff": "기운 약초 씨앗", &"seed_poison": "독초 씨앗",
	&"holy_water": "성수", &"money": "은화",
	&"hide_fine": "고운 가죽", &"hide_worn": "낡은 가죽", &"meat": "고기", &"snare": "올가미", &"rare_essence": "희귀 정수",
	&"boss_relic": "성유물", &"saint_relic": "성자의 성유물", &"demon_relic": "가장 깊은 곳의 성유물",
	# R89 (docs/loop.md B): the docs' 원소 결정 and 마법진; the three elements' names are game-concept §9.5's 태우기, 얼리기 and 감응 (광맥) as things.
	&"crystal_fire": "불 결정", &"crystal_ice": "얼음 결정", &"crystal_earth": "땅 결정", &"magic_circle": "마법진",
	&"dust_fire": "불 가루", &"dust_ice": "얼음 가루", &"dust_earth": "땅 가루",
}
const ELEMENTS: Dictionary[StringName, String] = {Element.FIRE: "불", Element.ICE: "얼음", Element.EARTH: "땅"}
## What each element does on a weapon and on an armour.
const ELEMENT_WEAPON: Dictionary[StringName, String] = {
	Element.FIRE: "기본 공격이 이단에게 {fire}% 더 아픕니다.", Element.ICE: "기본 공격이 짐승에게 {ice}% 더 아픕니다(희귀 생물은 그대로).",
	Element.EARTH: "기본 공격이 우두머리, 이단의 제단, 사당에 +{earth}%.",
}
const ELEMENT_ARMOR: Dictionary[StringName, String] = {
	Element.FIRE: "던전에서 내 둘레를 더 넓게 비춥니다.", Element.ICE: "날아오는 공격이 {ice_guard} 덜 아픕니다(합쳐서 절반까지).",
	Element.EARTH: "몸으로 하는 공격이 {earth_guard} 덜 아픕니다(합쳐서 절반까지).",
}
const ELEMENT_GOES: String = "부서지면 원소가 사라집니다."
## An element moved off an older piece (Crafting.Recipe.moves). PROVISIONAL words.
const MOVE_ROW: String = "%s 옮기기"
const MOVE_DOES: String = "결정 없이 원소를 옮깁니다."  # one row: with a long name's rows under it no more fits (InfoCard.BESIDE_MAX_H)
const MOVE_COSTS: String = "{from} 원소가 없어지고, 되돌릴 수 없습니다."
## Which of two pieces an enchant goes on (Gear.to_enchant): the one in hand, or, with neither there, how to choose.
const ENCHANTS_HELD: String = "손에 쥔 것에 입힙니다."
const ENCHANTS_HOLD: String = "손에 쥐면 그것에 입힙니다."
const MOVE_NOTE: String = "마법진에서 {from}의 {element} 원소를 {to} 옮길 수 있습니다"

## 2-3: [what it does, who uses it / where it comes from] of every item. The stations it is a material for are added from the recipes
## (used_at), a worn item's durability from its stack (ui/info_card.gd). A third text warns (a click that hurts its own player).
## Between ‹ and ›: what the pictures of what it makes say again (InfoCard.of_gear); the marks are never shown (_unmarked).
const ITEM_INFO: Dictionary[StringName, Array] = {
	&"pickaxe": ["벽과 광석을 캡니다. 적도 때립니다.", "{miner_first}. 철광석은 {miner}만 캡니다."],
	&"hoe": ["풀밭을 갈아 밭을 만듭니다.", "제단 빛 안에서만 됩니다."],
	&"sickle": ["다 자란 작물을 거둡니다. 적도 벱니다.", "{herbalist_first}. 상급은 {herbalist}만 거둡니다."],
	&"watering_can": ["밭에 물을 줍니다. 작물은 젖은 밭에서만 자랍니다.", "물은 {water} 동안 갑니다."],
	&"sword": ["앞을 넓게 벱니다.", "{paladin_first}"],
	&"bow": ["화살을 멀리 쏩니다. 화살은 줄지 않습니다.", "{archer_first}"],
	&"holy_light": ["성스러운 빛을 쏩니다.", "{cleric_first}"],
	&"axe": ["나무를 베어 통나무를 얻습니다.", "무기로는 쓰지 못합니다. 나무 앞에서 {swap}: 들기"],
	&"sword_t1": ["피해가 {base}의 {t1}%입니다.", "{paladin_skills}. 모루에서 고칩니다."],
	&"bow_t1": ["피해가 {base}의 {t1}%입니다.", "{archer_skills}. 모루에서 고칩니다."],
	&"holy_light_t1": ["피해가 {base}의 {t1}%입니다.", "{cleric_skills}. 모루에서 고칩니다."],
	&"pickaxe_t1": ["피해가 {base}의 {t1}%입니다. 캐는 힘은 같습니다.", "{miner_skills}. 모루에서 고칩니다."],
	&"sickle_t1": ["피해가 {base}의 {t1}%입니다. 작물도 거둡니다.", "{herbalist_skills}. 모루에서 고칩니다."],
	&"armor_t1": ["입으면 맞을 때마다 피해가 {defence} 줄어듭니다(절반까지).", "들고 클릭하면 입습니다. 모루에서 고칩니다."],
	&"armor_rare": ["맞을 때마다 피해가 {defence} 줄고(절반까지), 대시에 스태미나가 {dash_light}만 듭니다.", "들고 클릭하면 입습니다. 모루에서 가죽 둘로 고칩니다."],
	&"stone_block": ["네모나게 다듬은 돌입니다.", "아직 쓰는 곳이 없습니다."],
	&"stone_wall": ["벽을 세웁니다. 적이 지나가지 못합니다.", "제단 빛 밖에 세우면 벽 {cost}개가 듭니다. 세운 벽 {demolish}: 철거"],
	&"door": ["벽 사이에 답니다. {f} 키로 여닫습니다.", "이단은 문을 열지 못합니다. 제단 빛 밖에 달면 문 {cost}개가 듭니다."],
	&"stone_floor": ["바닥에 깝니다.", "벽을 세울 자리라면 벽보다 먼저 까세요. 제단 빛 밖에 깔면 바닥 {cost}개가 듭니다."],
	&"lantern": ["세워 두면 둘레를 밝힙니다. 혼자서는 적을 막지 못합니다.", "제단 빛 밖에서도 1개로 세웁니다."],  # and LANTERN_ROAD
	&"wild_healing": ["조제대에서 회복 물약이 됩니다.", "들에서 캐거나 밭에서 기릅니다. {herbalist}의 스킬에도 듭니다."],
	&"wild_buff": ["조제대에서 기운 물약이 됩니다.", "들에서 캐거나 밭에서 기릅니다."],
	&"wild_poison": ["조제대에서 독 물약이 됩니다.", "들에서 캡니다. 독 물약은 {herbalist}만 만듭니다."],
	&"herb_clump": ["흔한 풀입니다.", "아직 쓰는 곳이 없습니다."],
	&"mushroom_a": ["들에 나는 버섯입니다.", "‹버섯 수프의 재료입니다.› 상인에게 팔 수도 있습니다."],
	&"mushroom_b": ["갓이 두툼한 버섯입니다.", "‹버섯 수프의 재료입니다.› 상인에게 팔 수도 있습니다."],
	&"mushroom_c": ["흰 점이 박힌 버섯입니다.", "‹버섯 수프의 재료입니다.› 상인에게 팔 수도 있습니다."],
	&"mushroom_d": ["자루가 긴 버섯입니다.", "‹버섯 수프의 재료입니다.› 상인에게 팔 수도 있습니다."],
	&"mushroom_ash": ["오염된 땅에서 자란 버섯입니다.", "상인에게 팔 수 있습니다."],
	&"stone_a": ["‹벽, 바닥, 도끼를 만드는 돌입니다.›", "땅에서 줍거나 곡괭이로 던전 벽을 캡니다. 철 곡괭이는 상인도 팝니다."],
	&"stone_b": ["자잘한 돌입니다. ‹벽, 바닥, 도끼에 돌 대신 씁니다.›", "땅에서 줍습니다."],
	&"stone_c": ["납작한 돌입니다. ‹벽, 바닥, 도끼에 돌 대신 씁니다.›", "땅에서 줍습니다."],
	&"stone_mossy": ["이끼가 앉은 돌입니다. ‹벽, 바닥, 도끼에 돌 대신 씁니다.›", "상인에게 팔 수도 있습니다."],
	&"stone_veined": ["오염된 땅의 돌입니다. ‹벽, 바닥, 도끼에 돌 대신 씁니다.›", "상인에게 팔 수도 있습니다."],
	&"stone_mould": ["오염된 땅의 돌입니다. ‹벽, 바닥, 도끼에 돌 대신 씁니다.›", "상인에게 팔 수도 있습니다."],
	&"ore_copper": ["‹모루에서 구리 주괴가 됩니다.›", "곡괭이로 던전 벽에서 캡니다. 상인도 조금 팝니다."],
	&"ore_iron": ["‹모루에서 철 주괴가 됩니다.›", "던전 벽에서 {miner}만 캡니다. 상인도 조금 팔고, 그곳의 정예도 가끔 떨굽니다."],
	&"ore_silver": ["‹은 장비를 만들 은이 들어 있습니다.›", "타락한 던전의 벽에서 캡니다. 성자가 쓰러지면 상인도 조금 팝니다."],
	&"ore_third": ["‹녹여서 은 장비를 다시 벼립니다.›", "갈라진 땅의 벽에서 캡니다."],  # 임시, and its name
	&"ingot_copper": ["‹장비와 성물 제작대에 드는 주괴입니다.›", "모루에서 구리 광석을 녹입니다."],
	&"ingot_iron": ["‹장비와 창고 상자에 드는 주괴입니다.›", "모루에서 철광석을 녹입니다."],
	&"log": ["‹작업대와 널빤지를 만드는 나무입니다.›", "도끼로 나무를 베어 얻습니다."],
	&"planks": ["‹문, 창고, 장비에 두루 드는 나무판입니다.›", "작업대에서 통나무를 켭니다."],
	&"torch": ["들거나 바닥에 놓으면 둘레를 밝힙니다.", "닫힌 방을 밝히면 그 안에는 적이 생기지 않습니다. {demolish}: 다시 줍기"],
	&"alchemy_table": ["곁에서 {tab}: 약초로 물약을 만듭니다.", "누구나 씁니다. 상급은 {herbalist}만 만듭니다. {demolish}: 다시 줍기"],
	&"workbench": ["곁에서 {tab}: 널빤지, 벽, 바닥을 만듭니다. 재료를 얻으면 문, 모루도 만듭니다.", "누구나 씁니다. {demolish}: 다시 줍기"],
	&"anvil": ["곁에서 {tab}: 광석을 녹이고 장비를 만들고 고칩니다.", "누구나 씁니다. {demolish}: 다시 줍기"],
	&"relic_bench": ["곁에서 {tab}: 성유물로 제단을 올립니다. 횃불도 만듭니다.", "누구나 씁니다. {demolish}: 다시 줍기"],
	&"storage_chest": ["모두가 함께 쓰는 {chest}칸 창고입니다.", "제단 빛이나 마을 안에 놓고 {f} 키로 엽니다."],
	&"potion_healing": ["마시면 체력이 {heal} 찹니다.", "{herbalist} 직업은 {skill_1} 키를 눌러 동료에게 던집니다."],
	&"potion_buff": ["마시면 {buff_time} 동안 {speed}% 빨리 걷습니다.", "{herbalist} 직업은 {skill_1} 키를 눌러 동료에게 던집니다."],
	&"potion_poison": ["맞은 적이 {poison_time}(우두머리는 {poison_boss}) 체력을 잃습니다.", "{herbalist}만 만들고 {skill_1} 키를 눌러 던집니다.", "클릭하면 마셔 독에 걸립니다."],
	&"seed_healing": ["갈아 둔 밭에 심고 물을 주면 회복 약초가 됩니다.", "누구나 심습니다."],
	&"seed_buff": ["갈아 둔 밭에 심고 물을 주면 기운 약초가 됩니다.", "누구나 심습니다."],
	&"seed_poison": ["갈아 둔 밭에 심고 물을 주면 독초가 됩니다.", "{herbalist}만 심습니다."],
	&"holy_water": ["뿌린 곳 둘레 {holy}칸의 오염을 씻습니다.", "누구나 씁니다. 상인이 팝니다."],
	&"money": ["상인과 주고받는 돈입니다.", "모은 것을 상인에게 팔아 법니다. 은 장비 재료가 아닙니다."],
	&"hide_fine": ["‹올가미와 ›희귀 갑옷에 드는 가죽입니다.", "{archer}의 사냥에서만 나옵니다."],
	&"hide_worn": ["‹올가미의 재료입니다.› 희귀 갑옷도 고칩니다.", "{archer} 말고 다른 직업이 사냥하면 나옵니다. 상인도 조금 팝니다."],
	&"meat": ["먹으면 체력이 {meat} 찹니다.", "사냥에서 나옵니다. 상인도 조금 팝니다."],
	&"roast_meat": ["먹으면 {roast_time}에 걸쳐 체력이 {roast} 찹니다.", "적이 쫓을 때와 맞은 뒤 {meal_wait} 동안은 못 먹습니다. 버섯 수프와 함께 듣습니다."],
	&"mushroom_soup": ["먹으면 {soup_time} 동안 {soup_every}마다 체력이 1씩 찹니다.", "적이 쫓을 때는 못 먹습니다. 맞으면 {meal_wait} 쉬고, 쉼터에서는 두 배로 찹니다. 반이 지나면 또 먹어 다시 {soup_time}으로 늘립니다."],
	&"pot_stew": ["먹으면 둘레 {stew}칸 안의 모두가 버섯 수프를 먹은 것이 됩니다.", "적이 쫓을 때와 맞은 뒤 {meal_wait} 동안은 못 먹습니다. 혼자라면 버섯 수프로 충분합니다."],
	&"snare": ["지친 희귀 생물을 산 채로 잡아 희귀 갑옷의 재료를 얻습니다.", "{archer}만 씁니다. 체력이 {cap}% 아래여야 잡힙니다."],
	&"rare_essence": ["‹희귀 갑옷에 꼭 드는 재료입니다.›", "{archer}가 희귀 생물을 올가미로 잡으면 나옵니다."],
	&"boss_relic": ["성물 제작대에서 제단을 1단계로 올립니다.", "이단의 지도자가 남깁니다. 죽어도 잃지 않습니다."],
	&"saint_relic": ["제단을 2단계로 올리는 성유물입니다.", "타락한 성자가 남깁니다. 죽어도 잃지 않습니다."],
	&"demon_relic": ["가장 깊은 곳에 있던 성유물입니다.", "등불을 삼킨 자가 남깁니다. 죽어도 잃지 않습니다."],  # 임시
	# ● R79: the silver gear.
	&"ingot_silver": ["‹은 장비에 드는 주괴입니다.›", "모루에서 은광석을 녹입니다."],
	&"sword_t2": ["피해가 {base}의 두 배입니다.", "{paladin_skills}. 모루에서 고칩니다."],
	&"bow_t2": ["피해가 {base}의 두 배입니다.", "{archer_skills}. 모루에서 고칩니다."],
	&"holy_light_t2": ["피해가 {base}의 두 배입니다.", "{cleric_skills}. 모루에서 고칩니다."],
	&"axe_t2": ["나무가 {silver_chops}번에 넘어갑니다. 보통 도끼로는 {chops}번입니다.", "무기로는 쓰지 못합니다. 닳지 않습니다."],
	&"pickaxe_t2": ["피해가 {base}의 두 배입니다. 누가 들어도 두 번 안에 무너질 벽은 한 번에 무너뜨립니다.", "{miner_skills}. 모루에서 고칩니다."],
	&"sickle_t2": ["피해가 {base}의 두 배입니다. 작물도 거둡니다.", "{herbalist_skills}. 모루에서 고칩니다."],
	&"armor_t2": ["맞을 때마다 피해가 {defence} 줄고(절반까지), 오염 웅덩이에 움찔하지 않습니다.", "들고 클릭하면 입습니다. 모루에서 고칩니다."],
	&"hat_t1": ["맞을 때 피해가 {defence} 줄고, 마시기, 씻기, 일으키기는 맞아도 안 끊깁니다.", "들고 클릭하면 입습니다. 모루에서 고칩니다."],
	&"hat_t2": ["맞을 때 피해가 {defence} 줄고, 마시기, 씻기, 일으키기는 맞아도, 다른 일은 날아온 것에 맞아도 안 끊깁니다.", "들고 클릭하면 입습니다. 모루에서 고칩니다."],
	&"ingot_third": ["‹은 장비를 다시 벼리는 주괴입니다.›", "모루에서 셋째 광석을 녹입니다."],
	&"sword_t3": ["피해가 {base}의 2.5배이고, 맞히면 곁의 불 하나를 끕니다.", "{paladin_skills}. 모루에서 고칩니다."],
	&"bow_t3": ["피해가 {base}의 2.5배이고, 맞히면 곁의 불 하나를 끕니다.", "{archer_skills}. 모루에서 고칩니다."],
	&"holy_light_t3": ["피해가 {base}의 2.5배이고, 맞히면 곁의 불 하나를 끕니다.", "{cleric_skills}. 모루에서 고칩니다."],
	&"pickaxe_t3": ["피해가 {base}의 2.5배이고, 맞히면 곁의 불 하나를 끕니다. 벽은 은 곡괭이처럼 부숩니다.", "{miner_skills}. 모루에서 고칩니다."],
	&"sickle_t3": ["피해가 {base}의 2.5배이고, 맞히면 곁의 불 하나를 끕니다. 작물도 거둡니다.", "{herbalist_skills}. 모루에서 고칩니다."],
	&"armor_t3": ["피해가 {defence} 줄고(절반까지), 웅덩이에 움찔하지 않고 불에도 안 멈춥니다.", "들고 클릭하면 입습니다. 모루에서 고칩니다."],
	&"hat_t3": ["맞을 때 피해가 {defence} 줄고, 마시기, 씻기, 일으키기는 맞아도, 다른 일은 날아온 것과 불에도 안 끊깁니다.", "들고 클릭하면 입습니다. 모루에서 고칩니다."],
	&"crystal_fire": ["마법진에서 모루로 만든 무기, 갑옷, 모자에 불을 입힙니다. 있던 원소는 바뀝니다.", "{crystal_from}"],
	&"crystal_ice": ["마법진에서 모루로 만든 무기, 갑옷, 모자에 얼음을 입힙니다. 있던 원소는 바뀝니다.", "{crystal_from}"],
	&"crystal_earth": ["마법진에서 모루로 만든 무기, 갑옷, 모자에 땅을 입힙니다. 있던 원소는 바뀝니다.", "{crystal_from}"],
	&"rune_steady": ["모루에서 은 장비나 희귀 갑옷에 박습니다. 그 장비는 두 번에 한 번만 닳습니다.", "성자가 쓰러진 뒤 상인이 하나씩 팝니다. 재능과 원소는 그대로 남습니다."],
	&"dust_fire": ["둘레의 나무를 태워 {burnt} 동안 길을 냅니다.", "나무를 겨누고 클릭해 씁니다. 통나무는 안 나옵니다."],
	&"dust_ice": ["{wet}을 {ice_time} 동안 얼려 건너고, 바닥의 불을 끕니다.", "곁의 {wet}이나 불을 겨누고 클릭해 씁니다."],
	&"dust_earth": ["둘레 벽 속의 광석을 {sense} 동안 보여 줍니다.", "던전에서 클릭해 씁니다. 나에게만 보입니다."],
	&"magic_circle": ["곁에서 {tab}: 결정으로 모루에서 만든 장비에 원소를 입힙니다.", "누구나 씁니다. {demolish}: 다시 줍기"],
}

## Collection entries (Config.COLLECTION_ENTRIES ids).
const ENTRIES: Dictionary[StringName, String] = {
	&"hunt_hare": "토끼 사냥", &"hunt_deer": "사슴 사냥", &"take_lamp_fox": "등불 여우 포획",
	&"take_silver_stag": "은빛 사슴 포획", &"take_ash_owl": "재 올빼미 포획", &"first_hide_fine": "첫 고운 가죽",
	&"first_rare_essence": "포획 세 번", &"hunted_ten": "사냥 열 마리",
	&"paladin_purify": "정화 이백 칸", &"paladin_taunt": "도발 서른", &"paladin_elite": "정예 셋",
	&"miner_dig": "채굴 육백 칸", &"miner_iron": "철 여덟 칸", &"miner_slam": "땅 울리기 서른",
	&"cleric_heal": "치유 일백", &"cleric_pray": "기도 사흘", &"cleric_burst": "성광 폭발 서른",
	&"herbalist_gather": "약초 서른 포기", &"herbalist_brew": "약제 열 병", &"herbalist_throw": "투척 여덟",
	&"crops_reaped": "작물 스무 칸", &"elite_down": "첫 정예", &"shrine_broken": "무너진 사당", &"favours_done": "부탁 다섯 번",
	&"star_found": "별똥별", &"dishes_made": "음식 셋", &"called_down": "다시 부른 보스",
	&"paladin_cleanse": "정화 열두 번", &"paladin_corrupted": "타락한 정예 셋", &"miner_pillar": "기둥 셋", &"miner_root": "뿌리 열",
	&"cleric_douse": "불과 웅덩이 서른", &"cleric_deep_heal": "깊은 곳의 치유", &"herbalist_reap": "작물 마흔 칸", &"herbalist_poison": "독에 쓰러진 열",
	# 임시, as the third dungeon's name (BELOW)
	&"paladin_third": "갈라진 땅의 도발", &"archer_third": "포획 열 번", &"miner_third": "갈라진 땅 삼백 칸", &"cleric_third": "갈라진 땅의 치유",
	&"herbalist_third": "갈라진 땅의 투척", &"paladin_third_elite": "갈라진 땅의 정예", &"archer_third_elite": "갈라진 땅의 정예",
	&"miner_third_elite": "갈라진 땅의 정예", &"cleric_third_elite": "갈라진 땅의 정예", &"herbalist_third_elite": "갈라진 땅의 정예",
	&"thief_run": "연계 다섯 번", &"thief_behind": "파고들기 서른", &"thief_finish": "마무리 열",
}
const PAGE_ALL: String = "공용"
## The captured creatures that live in the altar's light (VillageBeasts).
const BEASTS: Dictionary[StringName, String] = {&"lamp_fox": "등불 여우", &"silver_stag": "은빛 사슴", &"ash_owl": "재 올빼미", &"hare": "토끼", &"fawn": "새끼 사슴"}
const STROKE: String = "쓰다듬기"
## F at the smith's new grindstone (VillageTales): with what is in hand (honing), and when it has nothing to do for that. PROVISIONAL words.
## It says what it gives: "손질하기" alone was read as mending it or making it hit harder, by all three who were asked.
const HONE: String = "{keeps}번은 안 닳게 손질하기 · {item}"
const GRINDSTONE: String = "숫돌"
## F at the miller's pinwheel, and what it says by the weather of tomorrow morning (Weather.Kind).
const PINWHEEL: String = "바람개비 보기"
const PINWHEEL_SAYS: Array[String] = [
	"바람개비: 내일 아침은 맑겠습니다", "바람개비: 내일 아침은 비가 오겠습니다",
	"바람개비: 내일 아침은 안개가 끼겠습니다", "바람개비: 내일 아침은 바람이 세겠습니다",
]
## F at the innkeeper's table: what everybody wants today, how much of it is in the bag and what it pays. PROVISIONAL words.
const TABLE: String = "오늘의 부탁 보기"
const TABLE_SHUT: String = "닫기"
const BOARD: String = "오늘의 부탁"
const BOARD_DONE: String = "들어주었습니다"
const BOARD_NOT_YET: String = "아직 없습니다"
const BOARD_PAYS: String = "은화 {money}닢"
const BOARD_HOW: String = "찾아가서 건네주세요"
const BOARD_POT: String = "저녁에 냄비가 걸립니다"
const BEAST_CAME: String = "{beast} 제단 빛 안에 와서 삽니다"
## The hare in the first dungeon (LostHare): it comes after him, falls behind, was left there, came up with him. PROVISIONAL words.
const HARE_COMES: String = "토끼가 따라옵니다 · 걸음이 느리니 계단까지 함께 가세요"
const HARE_LOST: String = "토끼가 뒤처져서 기다립니다"
const HARE_LEFT: String = "토끼를 두고 왔습니다 · 던전의 그 자리에서 기다립니다"
const HARE_CAME: String = "토끼가 마을로 뛰어갑니다 · 농부의 밭 곁에 삽니다"
const HARE_CAME_BARE: String = "토끼가 제단 쪽으로 뛰어갑니다 · 그 곁에 삽니다"
## 2-3: how an entry is registered, by its rule (Config.COLLECTION_ENTRIES `how`).
const ENTRY_HOW: Dictionary[String, String] = {
	"hunt": "들에서 한 마리를 사냥합니다. 누가 잡아도 됩니다.",
	"capture": "체력을 {cap}% 아래로 낮춰 {archer}가 작업대에서 만든 올가미로 잡습니다. 잡으면 제단 빛 안에 와서 삽니다.",
	"item": "누구든 처음으로 손에 넣으면 됩니다.",
	"kills": "짐승을 모두 합쳐 {need}마리 사냥합니다.",
}
## And a "deed" row, by its `what`. PROVISIONAL words.
## An entry of a place nobody can go to yet (Collection.shut).
const ENTRY_SHUT: String = "아직 열리지 않은 곳의 일입니다"
## And of a creature that comes from an altar tier on. PROVISIONAL words.
const ENTRY_NOT_YET: String = "제단이 {tier}단계가 되면 들에 나타납니다"
const ENTRY_AFTER: String = "제단이 {tier}단계가 된 뒤부터 셉니다"
## By what is done, or a row's own by its id.
const DEEDS: Dictionary[StringName, String] = {
	&"paladin_corrupted": "타락한 던전에서 {paladin}이 때리거나 도발한 정예 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"cleric_deep_heal": "타락한 던전에서 {cleric}가 치유와 축복으로 체력을 {need} 되돌립니다.",
	&"herbalist_reap": "{herbalist}가 밭에서 익은 작물을 {need}칸 거둡니다.",
	&"paladin_third": "갈라진 땅에서 {paladin}이 적 {need}명을 도발합니다. 같은 적은 한 번만 셉니다.",
	&"archer_third": "제단이 {after}단계가 된 뒤에 {archer}가 올가미로 희귀 생물을 {need}번 잡습니다. 같은 종류도 됩니다.",
	&"miner_third": "갈라진 땅에서 {miner}가 바위와 광석을 {need}칸 캡니다.",
	&"cleric_third": "갈라진 땅에서 {cleric}가 치유와 축복으로 체력을 {need} 되돌립니다.",
	&"herbalist_third": "갈라진 땅에서 {herbalist}가 던진 약제로 적이나 동료를 {need}번 맞힙니다. 적은 저마다 한 번만, 동료는 맞을 때마다 셉니다.",
	&"paladin_third_elite": "갈라진 땅에서 {paladin}이 때리거나 도발한 정예 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"archer_third_elite": "갈라진 땅에서 {archer}가 맞힌 정예 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"miner_third_elite": "갈라진 땅에서 {miner}가 때린 정예 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"cleric_third_elite": "갈라진 땅에서 {cleric}가 때린 정예 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"herbalist_third_elite": "갈라진 땅에서 {herbalist}가 때린 정예 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"cleanse": "{paladin}이 오염된 땅이나 웅덩이를 {need}번 정화합니다. 한 번에 넓게 해도 한 번입니다. 월드에 오염이 더 없으면 다 한 것으로 칩니다.",
	&"pillar": "{miner}가 보스 방의 금 간 기둥을 {need}개 무너뜨립니다.",
	&"root": "타락한 던전에서 {miner}가 뿌리 아가리 {need}마리를 곡괭이로 파냅니다. 같은 것은 한 번만 셉니다.",
	&"douse": "{cleric}가 성광 폭발 같은 기술로 바닥의 불이나 오염 웅덩이를 {need}개 끕니다.",
	&"venom": "타락한 던전에서 {herbalist}의 독에 걸린 적 {need}마리가 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"capture": "{archer}가 올가미로 희귀 생물을 {need}번 잡습니다. 같은 종류도 됩니다.",
	&"purify": "{paladin}이 오염된 땅을 {need}칸 정화합니다. 월드에 오염이 더 없으면 다 한 것으로 칩니다.",
	&"taunt": "{paladin}이 적 {need}명을 도발합니다. 같은 적은 한 번만 셉니다.",
	&"elite": "{paladin}이 때리거나 도발한 정예 이단 {need}명이 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"dig": "{miner}가 바위와 광석을 {need}칸 캡니다.",
	&"iron": "{miner}가 철광석을 {need}칸 캡니다. 월드에 철이 더 없으면 다 한 것으로 칩니다.",
	&"slam": "{miner}가 땅 울리기로 적 {need}명을 맞힙니다. 같은 적은 한 번만 셉니다.",
	&"heal": "{cleric}가 치유와 축복으로 체력을 {need} 되돌립니다.",
	&"pray": "{cleric}가 {need}일 동안 기도나 묵상을 마칩니다. 하루에 한 번만 셉니다.",
	&"burst": "{cleric}가 성광 폭발로 적 {need}명을 맞힙니다. 같은 적은 한 번만 셉니다.",
	&"gather": "{herbalist}가 약초를 {need}포기 거둡니다. 밭의 것도 들의 것도 됩니다.",
	&"brew": "{herbalist}가 약제를 {need}병 만듭니다.",
	&"throw": "{herbalist}가 던진 약제로 적이나 동료를 {need}번 맞힙니다. 적은 저마다 한 번만, 동료는 맞을 때마다 셉니다.",
	&"reap": "밭에서 익은 작물을 {need}칸 거둡니다.",
	&"elite_down": "정예 이단 하나가 쓰러집니다. 누가 쓰러뜨려도 됩니다.",
	&"shrine": "이단의 제단이나 이단 사당 하나를 부숩니다. 이미 부순 것도 칩니다.",
	&"favour": "주민의 부탁을 {need}번 들어줍니다. 지금까지 들어준 것도 셉니다.",
	&"star": "밤에 떨어진 별똥별을 찾아 줍습니다.",
	&"cook": "작업대에서 음식을 {need}개 만듭니다.",
	&"called": "다시 부른 보스 하나를 쓰러뜨립니다.",
	&"run": "{thief}가 연계를 {run_most}까지 {need}번 채웁니다. 다 쓰거나 끊긴 뒤에 다시 채워야 셉니다.",
	&"behind": "{thief}가 파고들기로 적 {need}명을 등 뒤에서 벱니다. 같은 적은 한 번만 셉니다.",
	&"finish": "{thief}가 마무리 일격으로 적 {need}명을 쓰러뜨립니다.",
}
## What the units of the entries are called, and what the benefits say before their numbers: the ones that count every page, and the class's own on its page
## (not "이 쪽", "모든 쪽": all four who saw those first took them for a direction, and for so many on each page).
const UNITS: Dictionary[String, String] = {"creature": "생물", "resource": "자원", "achievement": "업적"}
const PAGES_TOGETHER: String = "아무 그림"
const PAGE_HERE: String = "그림"
## A benefit's line at its end: how many entries of which page it still waits for, and that it is his.
const BENEFIT_WAITS: String = "{page} {n}개 더"
## Over those lines: what is counted, and what fills it.
const BENEFITS_FOR: String = "그림의 할 일을 해내면 받는 것"
const BENEFIT_HELD: String = "받음"
## 2-3: what each benefit (Collection.benefits) gives, as one line of the panel, and as it is lit. PROVISIONAL words.
const BENEFITS: Dictionary[StringName, String] = {
	&"archer": "화살 피해 +{arrow}%", &"paladin": "맞아도 계속 정화함", &"miner": "땅 울리기로 바위 깸",
	&"cleric": "치유로 불·웅덩이 끔", &"herbalist": "세 칸씩 물 주고 벰",
	&"all": "모두의 방어 +{all_defence}", &"world": "상인이 빨리 채움",
}
## The same in full, on the card of its line, and under that what it takes. PROVISIONAL words.
const BENEFITS_DO: Dictionary[StringName, String] = {
	&"archer": "{archer}가 쏘는 화살의 피해가 {arrow}% 늘어납니다.", &"paladin": "{paladin}이 정화하다가 적에게 맞아도 끊기지 않습니다.",
	&"miner": "{miner}의 땅 울리기가 둘레의 바위도 깹니다.", &"cleric": "{cleric}가 치유하면 그 사람 발밑의 불과 오염 웅덩이도 꺼집니다.",
	&"herbalist": "{herbalist}의 물뿌리개와 낫이 양옆까지 세 칸에 닿습니다.",
	&"all": "이 월드에 들어온 사람은 모두 방어가 {all_defence} 늘어납니다. 갑옷이 없어도 됩니다.",
	&"world": "상인이 물건을 채우는 사이가 {restock_slow}에서 {restock_fast}으로 줄어듭니다.",
}
const BENEFIT_TAKES: String = "{page}의 그림에서 할 일 {need}개를 해내면 받습니다"
const BENEFIT_TAKES_ANY: String = "공용과 모든 직업의 그림에서 할 일 {need}개를 해내면 받습니다"
## Under what a benefit or a choice skill takes, a line of its own: how many of it he has.
const DEEDS_NOW: String = "지금 {have}개"
const BENEFIT_TAKEN: String = "받았습니다"
const BENEFITS_LIT: Dictionary[StringName, String] = {
	&"archer": "{archer} · 이제 화살 피해가 {arrow}% 늘었습니다", &"paladin": "{paladin} · 이제 맞아도 정화가 끊기지 않습니다",
	&"miner": "{miner} · 이제 땅 울리기가 둘레의 바위도 깹니다", &"cleric": "{cleric} · 이제 치유가 발밑의 불과 웅덩이도 끕니다",
	&"herbalist": "{herbalist} · 이제 물뿌리개와 낫이 세 칸에 닿습니다",
	&"all": "컬렉션 · 이제 모두의 방어가 {all_defence} 늘었습니다", &"world": "컬렉션 · 이제 상인이 {restock_fast}마다 물건을 채웁니다",
}

## An archer who opens a world his arrows were stronger in (Collection.arrows_dimmed).
const ARROWS_DIMMED: String = "화살 피해 +{arrow}%는 이제 {page} 쪽의 그림 {need}개를 채우면 켜집니다 · 지금 {have}개"

const GRADE_FINE: String = "상급"


## R89: the earth dust: how many ore tiles show; `away` of them out of the picture, one of which, `ore`, lies `tiles` off toward `way` of COMPASS (Dust.to_tell).
static func sensed(n: int, away: int = 0, ore: StringName = &"", way: int = 0, tiles: int = 0) -> String:
	if n == 0:
		return "둘레 벽에는 광석이 없습니다"
	if away == 0:
		return "벽 속의 광석 %d곳이 반짝입니다" % n
	return "벽 속의 광석 %d곳이 %s %s %d칸" % [n, "모두 화면 밖입니다 ·" if away == n else "반짝입니다 · 화면 밖 %d곳," % away, "%s %s" % [josa(item(ore), "은", "는"), side(way)], tiles]


## The merchant's card of a crystal to who never had one: the circle and what an element is replaced by come with the first. PROVISIONAL words.
const CRYSTAL_NEW: String = "무기와 갑옷에 {element}을 입히는 결정입니다."
## What a material's card says of selling it: not before the merchant, where the price stands under it.
const SELLS: Array[String] = ["상인에게 팔 수도 있습니다.", "상인에게 팔 수 있습니다."]
const CRYSTAL_FROM: String = "광석과 바위를 캐면 가끔, 정예 이단에게서는 늘 나옵니다. 상인도 조금 팝니다."


## The name of item `id` (with 상급 for a FINE one); an id without one shows as itself.
static func item(id: StringName, grade: int = ItemDB.Grade.NONE) -> String:
	var n: String = ITEMS.get(Element.plain(id), THIEF_ITEMS.get(Element.plain(id), String(id)))
	if not Element.of(id).is_empty():
		return n + " · " + ELEMENTS[Element.of(id)]  # R89: "철 검 · 불"
	return n + " · " + GRADE_FINE if grade == ItemDB.Grade.FINE else n


## 2-3: what item `id` (at `grade`: a potion's numbers) does ("" for an unknown id).
## `drawn`: without what the pictures beside it show.
static func item_does(id: StringName, grade: int = ItemDB.Grade.NONE, drawn: bool = false) -> String:
	var row: Array = ITEM_INFO.get(Element.plain(id), THIEF_ITEM_INFO.get(Element.plain(id), ["", ""]))
	var text: String = _unmarked(str(row[0]), drawn)
	if not Element.of(id).is_empty():
		text += " " + element_does(id)
	return text.format(facts(id, grade))


## How the card of a station begins (ITEM_INFO). In its own window he stands there and it is open: station_does leaves it out.
const STATION_BESIDE: String = "곁에서 {tab}: "


## What a station of `kind` is for: the first sentence of its thing's card ("": that card does not say it).
static func station_does(kind: StringName) -> String:
	var id: StringName = Crafting.station_icon(kind)
	var text: String = item_does(id)
	var beside: String = STATION_BESIDE.format(facts(id, ItemDB.Grade.NONE))
	return text.trim_prefix(beside).get_slice(". ", 0).trim_suffix(".") + "." if text.begins_with(beside) else ""


## Of item_does what a comparison's numbers do not say: what follows its first sentence (the tier-1 sickle also reaps); "" = nothing.
static func item_does_too(id: StringName, grade: int = ItemDB.Grade.NONE) -> String:
	var text: String = item_does(id, grade)
	var at: int = text.find(". ")
	return text.substr(at + 2) if at >= 0 else ""


## R89: what the element on `id` does.
static func element_does(id: StringName) -> String:
	var text: String = (ELEMENT_ARMOR if Gear.is_armor(id) else ELEMENT_WEAPON).get(Element.of(id), "")
	if Gear.part_of(id) == Gear.PART_HAT:
		text = text.replace("(합쳐서 절반까지)", "")  # the armours' cards say it; a hat's has no row for it (InfoCard.BAG_MAX_H)
	return text.format(facts(id))


## 2-3: who uses item `id`, or where it comes from ("" for an unknown id).
static func item_note(id: StringName, drawn: bool = false) -> String:
	var row: Array = ITEM_INFO.get(Element.plain(id), THIEF_ITEM_INFO.get(Element.plain(id), ["", ""]))
	var text: String = _unmarked(str(row[1]), drawn)
	if id in THROWN and not throws_told:
		return ""
	if id == Building.LANTERN:
		text += " " + (LANTERN_ROAD if road_on else LANTERN_ROOM)
	return text.format(facts(id))


## The marked words of `text` gone (`drawn`), or the marks alone.
static func _unmarked(text: String, drawn: bool) -> String:
	while drawn and text.contains("‹"):
		text = text.left(text.find("‹")) + text.substr(text.find("›") + 1)
	return text.replace("‹", "").replace("›", "").strip_edges()


## Whether the cards of the potions that are thrown to a friend say who throws them: to a herbalist, and to anyone in a session (Main).
static var throws_told: bool = true
const THROWN: Array[StringName] = [&"potion_healing", &"potion_buff"]


## Where lanterns keep enemies from coming up (Arena.kept_quiet), as the lantern's card says it: the road's where that rule is in force (Main: its
## surface's Arena.road_on), else a closed room's, which holds everywhere.
static var road_on: bool = false
## Whether the map the local player is on has lava (Main._show_map): what the ice dust's card says it freezes. Nobody reads of it before he has been there.
static var lava_here: bool = false
const LANTERN_ROAD: String = "제단부터 이어 밝힌 순례길 구간에는 적이 생기지 않습니다."
const LANTERN_ROOM: String = "닫힌 방을 밝히면 그 안에는 적이 생기지 않습니다."


## 2-3: what item `id` does to the one who clicks with it, when that is bad ("" for most).
static func item_warns(id: StringName) -> String:
	var row: Array = ITEM_INFO.get(id, [])
	return row[2] if row.size() > 2 else ""


## What stays in `piece` when it is forged anew: what it has of an element, a talent and a stone ("" = nothing to lose).
static func forge_keeps(piece: ItemStack, w: int) -> String:
	if piece == null:
		return ""
	var has: PackedStringArray = []
	for i: int in FORGE_PARTS.size():
		if [not Element.of(piece.id).is_empty(), piece.rune > 0, piece.stone > RuneStone.NONE][i]:
			has.append(FORGE_PARTS[i])
	if has.is_empty():
		return ""
	var what: String = josa(", ".join(has), "은", "는")
	var says: String = ""
	for form: String in FORGE_KEEPS:
		says = form.format({"what": what})
		if UiText.width(says) <= w:
			break
	return says


## 2-3: the stations whose recipes take item `id` ("작업대 · 모루"; "" = no recipe takes it). Repairs are not counted.
static func used_at(id: StringName) -> String:
	var out: PackedStringArray = []
	for r: Crafting.Recipe in Crafting.recipes():
		if r.is_repair() or r.sets_fight() or r.for_him() or r.forges and id != r.inputs[1].item or out.has(station(r.station)):  # money is no material, and a call (the tomb's too) and what silver is forged to are secrets till then
			continue
		for i: Crafting.Ingredient in r.inputs:
			if i.items().has(id):
				out.append(station(r.station))
				break
	return " · ".join(out)


## 2-3: the numbers, class names and keys the texts name. `id` / `grade`: the item a text is about (its base weapon, its armour's
## defence, its potion's row of Config).
static func facts(id: StringName = &"", grade: int = ItemDB.Grade.NONE) -> Dictionary:
	var g: int = maxi(grade, ItemDB.Grade.COMMON)
	var defence: int = Config.ARMOR_DEFENCE.get(Element.plain(id), 0)
	var holy: int = 2 * Config.HOLY_WATER_RADIUS_TILES + 1
	var out: Dictionary = {
		"heal": Config.POTION_HEAL_HP[g], "speed": Config.BUFF_SPEED_PCT[g] - 100, "buff_time": span(Config.BUFF_TICKS[g]),
		"poison_time": span(Config.POISON_TICKS[g]), "poison_boss": span(Config.POISON_BOSS_TICKS[g]), "meat": Config.MEAT_HEAL_HP, "roast": Config.ROAST_HEAL_HP, "roast_time": span(Config.ROAST_TICKS),
		"soup_time": span(Config.SOUP_TICKS), "soup_every": span(Config.SOUP_EVERY_TICKS), "soup_again": span(Config.SOUP_AGAIN_TICKS), "meal_wait": span(Config.MEAL_WAIT_TICKS), "stew": Config.STEW_RADIUS_TILES, "t1": Config.GEAR_T1_DAMAGE_PCT, "dash_light": Config.DASH_ARMOR.get(Element.plain(id), Config.DASH_STAMINA), "defence": defence,
		"base": item(StringName(String(id).get_slice("_t", 0))), "cost": Config.BUILD_COST_OUTSIDE_LIGHT, "chest": Config.CHEST_SLOTS,
		"water": span(Config.WATER_TICKS), "holy": "%d×%d" % [holy, holy], "cap": Config.CAPTURE_HP_PCT, "faith": Config.PRAYER_FAITH_COST,
		"tier": Config.ENTRANCE2_TIER, "arrow": Config.COLLECTION_ARROW_PCT, "all_defence": Config.COLLECTION_DEFENCE,
		"fire": Config.ELEMENT_FIRE_HERETIC_PCT, "ice": Config.ELEMENT_ICE_BEAST_PCT, "earth": Config.ELEMENT_EARTH_BOSS_PCT,
		"ice_guard": Config.ELEMENT_ICE_SHOT_DEFENCE, "earth_guard": Config.ELEMENT_EARTH_BLOW_DEFENCE, "crystal_from": CRYSTAL_FROM,
		"burnt": span(Config.BURNT_TICKS), "ice_time": span(Config.ICE_TICKS), "wet": "용암" if lava_here else "물", "sense": span(Config.SENSE_TICKS),
		"restock_fast": span(Config.COLLECTION_RESTOCK_TICKS), "restock_slow": span(Config.SHOP_RESTOCK_TICKS), "f": GameSettings.action_label(&"interact"),
		"tab": GameSettings.action_label(&"toggle_inventory"), "demolish": GameSettings.action_label(&"demolish"),
		"drop": GameSettings.action_label(&"drop"),  # R83
		"chops": Config.TREE_CHOP_HITS, "silver_chops": Config.TREE_CHOP_HITS - Config.SILVER_AXE_LEFT_HITS,
		"green": green_side(),
		"hand": GameSettings.action_label(&"craft_hand"), "swap": GameSettings.action_label(&"hotbar_swap"),
		"heal_key": GameSettings.action_label(&"drink_heal"),
		"pad_pin": Pad.label(Pad.PIN), "pad_mark": Pad.label(Pad.MARK),
		"skill_1": GameSettings.action_label(&"skill_1"),  # playtest 12-11: the herbalist's throw on the potions' cards
	}
	out[Thief.ID] = THIEF
	out["run_most"] = Config.THIEF_RUN_MOST
	for class_id: String in CLASSES:
		out[class_id] = CLASSES[class_id]
		# R85 (사람이 정함): anyone uses any weapon; the card says whose it is at the start ("팔라딘이 처음 드는 무기")
		out[class_id + "_first"] = josa(CLASSES[class_id], "이", "가") + " 처음 드는 무기"
		out[class_id + "_skills"] = CLASSES[class_id] + "의 무기 스킬에 쓰입니다"  # ● R116: a better one's card (nobody starts with it)
	return out


## 2-3: `ticks` of game time in words ("10분", "20초", "1분 30초").
static func span(ticks: int) -> String:
	var s: int = ceili(float(ticks) / Config.NET_TICK_RATE)
	if s < 60:
		return "%d초" % s
	return "%d분" % (s / 60) if s % 60 == 0 else "%d분 %d초" % [s / 60, s % 60]


## How long a soup still works (Meal), in whole minutes, the last one in tens of seconds: both rounded up.
static func fed(ticks: int) -> String:
	var step: int = (60 if ticks > 60 * Config.NET_TICK_RATE else 10) * Config.NET_TICK_RATE
	return FED.format({"time": span(ceili(float(ticks) / step) * step)})


static func entry(id: StringName) -> String:
	return ENTRIES.get(id, String(id))


## The refusal of what the merchant has none left of, under the line which says when he has more (InfoCard.of_offer).
const SOLD_OUT: String = "다 팔렸습니다"


## The note of entries `ids`, new in the collection, which has `at` of `of` with them: of several the first by name, "컬렉션 5/84 · 첫 정예 외 둘". The numbers
## stand by the collection's name: behind the entry's they read as so many of that beast.
static func entries_new(ids: Array[StringName], at: int, of: int) -> String:
	var more: int = ids.size() - 1
	var what: String = entry(ids[0]) + (" 외 " + (PEOPLE[more - 1] if more <= PEOPLE.size() else str(more)) if more > 0 else "")
	return "컬렉션 %d/%d · %s" % [at, of, what]


## 2-3: how the collection entry of Config row `row` is registered.
static func entry_how(row: Dictionary) -> String:
	var how: String = row["how"]
	var text: String = DEEDS.get(row["id"], DEEDS.get(row["what"], "")) if how == "deed" else ENTRY_HOW.get(how, "")
	var f: Dictionary = facts()
	f["need"] = row["count"]
	f["after"] = row.get("after", 0)
	return text.format(f)


static func benefit(id: StringName) -> String:
	var text: String = BENEFITS.get(id, String(id))
	return text.format(facts())


static func benefit_does(id: StringName) -> String:
	return BENEFITS_DO[id].format(facts())


## What benefit `id` takes: `need` entries.
static func benefit_takes(id: StringName, need: int) -> String:
	return (BENEFIT_TAKES if Config.CLASSES.has(String(id)) else BENEFIT_TAKES_ANY).format({"page": page(String(id)), "need": need})


static func deeds_now(have: int) -> String:
	return DEEDS_NOW.format({"have": have})


static func benefit_lit(id: StringName) -> String:
	return BENEFITS_LIT[id].format(facts())


## 2-2: the classes' names. 2-3: the docs' words (game-concept §2, gameplay-design §2.2); until now 성기사 and 궁수, which no doc says.
const CLASSES: Dictionary[String, String] = {
	"paladin": "팔라딘", "miner": "광부", "archer": "아처", "cleric": "인도자", "herbalist": "약초사",
}


static func class_name_of(id: String) -> String:
	return THIEF if id == Thief.ID else CLASSES.get(id, id)


## Whose a recipe is, for one who may never make it.
static func whose(ids: PackedStringArray) -> String:
	var names: PackedStringArray = []
	for id: String in ids:
		names.append(class_name_of(id))
	return "·".join(names)


static func arrows_dimmed(have: int) -> String:
	return ARROWS_DIMMED.format({"arrow": Config.COLLECTION_ARROW_PCT, "page": page(Config.COLLECTION_CLASS), "have": have,
		"need": Config.COLLECTION_BENEFITS[&"class"]})


## The collection's page `page`: a class's, or everybody's ("").
static func page(id: String) -> String:
	return PAGE_ALL if id.is_empty() else class_name_of(id)


## 2-3: the crafting stations (Crafting's kinds: the item's name; the hand panel's).
const STATIONS: Dictionary[StringName, String] = {
	Crafting.HAND: "손 제작", Crafting.ALCHEMY: "조제대", Crafting.WORKBENCH: "작업대", Crafting.ANVIL: "모루", Crafting.RELIC: "성물 제작대",
	Crafting.CIRCLE: "마법진",
}


static func station(kind: StringName) -> String:
	return STATIONS.get(kind, String(kind))


const REPAIR: String = "수리"
## 2-3: an upgrade, by the tier it raises to (● R79: one relic for each).
const ALTAR_RAISE: String = "제단 %d단계"
## 2-3: C with no hand recipe known yet. playtest (craft-1): the first thing to do (the axe is two plain stones, Config.BUILD_RECIPES; the logs
## need it, and the village's log piles are scenery).
const HAND_EMPTY: String = "아직 손으로 만들 것이 없습니다 · 마을 밖 들에서 돌 2개를 주우면 도끼를 만듭니다"
## Playtest 12-11 integration: the same where no start village stands (a world made without one, underground), as the next step's
## NEXT_STONES_OPEN.
const HAND_EMPTY_OPEN: String = "아직 손으로 만들 것이 없습니다 · 들에서 돌 2개를 주우면 도끼를 만듭니다"

# --- playtest: interact (the first-hour playtest, 2026-12-11: what a key does on the tile looked at) ---
## F found nothing (Main.nothing_here): a way to another map in reach but not looked at, a standing piece of the start village, ash for a
## class that cannot channel ({paladin}: facts()).
const F_FACE_ENTRANCE: String = "입구를 바라보고 누르세요"
const F_FACE_STAIRS: String = "계단을 바라보고 누르세요"
const F_VILLAGE: String = "마을의 것입니다 · 나무와 돌은 들에서 구하세요"  # R92: true in both villages (the oak one has trees to fell round its edge)
const F_ASH: String = "{paladin}의 정화나 성수로 씻습니다"
## F on a ripe crop (Main.pick_up): the sickle harvests it.
const F_CROP: String = "낫으로 거두세요"
## ○ X with the weapon in hand (RightTool): the tool that is for what he aims at is not in the hotbar. And after a line that names one that is (with_swap).
const NO_TOOL: Dictionary[StringName, String] = {&"axe": "도끼가 없습니다 · 손으로 만듭니다", &"pickaxe": "곡괭이가 없습니다 · 철 곡괭이는 상인이 팝니다",
	&"sickle": "낫이 없습니다 · 철 낫은 상인이 팝니다"}
const TOOL_IN_BAG: String = " 가방에 있습니다 · 핫바로 옮기세요"
const TOOL_BROKEN: String = " 부서졌습니다 · 모루에서 고치세요"
const SWAP_TAKES: String = "{line} · {swap}: 들기"
## The local player lifted the altar (Main.pick_up_altar).
const ALTAR_LIFTED: String = "제단을 들었습니다 · 내려놓기 전까지 빛이 꺼집니다"
## What a click does on the tile looked at (Main._aimed_prompt): a whole boss pillar (a miner with a pickaxe), the dungeon's heretic shrine and
## an ash zone's (while the corruption spreads), a ripe crop, a sown dry field.
## Quality 12-11: each ends before the skill row (its line stands on nearly the same rows, tests/test_text.gd); what it leaves out is a note the
## first time it shows (PROMPT_NOTES, Hud.show_prompt).
const PROMPT_CHEST: String = "창고"
## Beside it while the chest aimed at holds nothing (Hud._draw_peek).
const CHEST_EMPTY: String = "비어 있음"
const PROMPT_PILLAR: String = "기둥 무너뜨리기"
## Their names over them, near (Main._name_shrine).
const SHRINE_NAMES: Dictionary[int, String] = {WorldData.PLACEABLE_SHRINE: "이단의 제단", WorldData.PLACEABLE_ASH_SHRINE: "이단 사당"}
const PROMPT_SHRINE: String = "이단의 제단 부수기"
const PROMPT_ASH_SHRINE: String = "이단 사당 부수기"
## With something in hand whose click does not strike (it would drink the potion).
const PROMPT_SHRINE_ARM: String = "무기로 이단의 제단 부수기"
const PROMPT_ASH_SHRINE_ARM: String = "무기로 이단 사당 부수기"
const PROMPT_HARVEST: String = "낫으로 거두기"
const PROMPT_DRY: String = "물뿌리개로 물 주기"
## A wet crop that grows (crop_grows; no key does anything there): how long it still needs, and the water's time where that is shorter.
## PROVISIONAL words.
const CROP_RIPE_IN: String = "익기까지 {time}"
const CROP_WATER_FOR: String = " · 물은 {time}"
## PROVISIONAL (not in the docs): both times are told in steps of this many seconds, rounded up.
const CROP_STEP_SEC: int = 10
const SHRINE_STOPS: String = "이단의 제단을 부수면 입구의 오염이 멈춥니다"
const ASH_SHRINE_STOPS: String = "이단 사당을 부수면 이 구역의 오염이 멈춥니다"
## To a paladin, as a small shrine falls (Purify.stopped_source; 임시).
const SEAL_HERE: String = "무너진 사당 곁에서 정화하면 훨씬 넓게 걷힙니다"
const PROMPT_PURIFY_WIDE: String = "넓게 정화"
## Everywhere else. It names the ground: "정화" alone, a shrine in sight, read as something done to the shrine.
const PROMPT_PURIFY: String = "오염된 땅 정화"
## The note the two bring once where it is so (Purify.comes_back). PROVISIONAL words.
const PURIFY_IN_VAIN: String = "이단 사당이 서 있으면 오염이 다시 번집니다"
## The same while the ring on the ground shows how far (Main._tells_reach): alone, nothing said that the ring was F's.
const PROMPT_IN_RING: Dictionary[String, String] = {PROMPT_PURIFY: "원 안의 오염된 땅 정화", PROMPT_PURIFY_WIDE: "원 안을 넓게 정화"}
## Quality 12-11: the note a prompt brings the first time it shows (by its words).
const PROMPT_NOTES: Dictionary[String, String] = {
	PROMPT_PILLAR: PILLAR_DEBRIS, PROMPT_SHRINE: SHRINE_STOPS, PROMPT_ASH_SHRINE: ASH_SHRINE_STOPS,
	PROMPT_SHRINE_ARM: SHRINE_STOPS, PROMPT_ASH_SHRINE_ARM: ASH_SHRINE_STOPS,
}
## Those of them that wait for the end of a fight and till the rest is read: what a shrine does he can read by it later; the pillars' warns him of the
## fight he is in.
const PROMPT_NOTES_WAIT: Array[String] = [SHRINE_STOPS, ASH_SHRINE_STOPS, PURIFY_IN_VAIN]
## 2-3: what a click or a key does in a panel (ui/info_card.gd).
const HINTS: Dictionary[String, String] = {
	"craft": "클릭 · Space · Enter: 만들기", "craft_many": "Shift+클릭: 한꺼번에 5회까지", "craft_or_many": "클릭: 1회 · Shift+클릭: 5회", "craft_n": "Shift+클릭: {n}회", "craft_n_spares": "Shift+클릭: {n}회 · 상급은 남김", "craft_or_n": "클릭: 1회 · Shift+클릭: {n}회", "repair": "클릭 · Space · Enter: 고치기", "enchant": "클릭 · Space · Enter: 입히기", "talent": "클릭 · Space · Enter: 새기기", "stone": "클릭 · Space · Enter: 박기", "gleam": "클릭 · Space · Enter: 벼리기", "move": "클릭 · Space · Enter: 옮기기", "raise": "클릭 · Space · Enter: 올리기", "call": "클릭 · Space · Enter: 부르기", "day": "클릭 · Space · Enter: 걸기",
	"pin": "{drop}: 재료 메모", "unpin": "{drop}: 메모 끄기", "pad_pin": "{pad_pin}: 재료 메모", "pad_unpin": "{pad_pin}: 메모 끄기",
	"buy": "클릭 · Enter: 하나 사기", "sell": "클릭: 하나 · Shift+클릭: 모두", "sell_one": "클릭: 팔기",
	"store": "클릭: 창고에 넣기 · Shift+클릭: 반", "take": "클릭: 가방으로 꺼내기 · Shift+클릭: 반", "swap": "클릭: 손에 든 칸과 바꾸기", "wear": "Shift+클릭: 입기",
	"rename": "클릭: 다음 이름으로",
	"stow": "{drop}: 같은 것 넣기", "pad_stow": "{pad_pin}: 같은 것 넣기", "stow_short": "{drop}: 넣기", "pad_stow_short": "{pad_pin}: 넣기",
	"fill": "{drop}: 쓴 것 채우기", "pad_fill": "{pad_pin}: 쓴 것 채우기", "fill_short": "{drop}: 채우기", "pad_fill_short": "{pad_pin}: 채우기",
	"suit": "{hand}: 갈아입기", "suit_short": "{hand}: 입기",
	"sweep": "{drop}: 주운 것 팔기 +{n}닢", "pad_sweep": "{pad_pin}: 주운 것 팔기 +{n}닢", "sweep_short": "{drop}: 팔기 +{n}닢", "pad_sweep_short": "{pad_pin}: 팔기 +{n}닢",
	"sweep_sure": "한 번 더 {drop}: 모두 팔기 +{n}닢", "pad_sweep_sure": "한 번 더 {pad_pin}: 모두 팔기 +{n}닢", "sweep_sure_short": "{drop}: 모두 팔기 +{n}닢",
	"pad_sweep_sure_short": "{pad_pin}: 모두 팔기 +{n}닢",
	"stay": "우클릭: 가방에 남겨 두기", "unstay": "우클릭: 남겨 두지 않기", "pad_stay": "{pad_mark}: 가방에 남겨 두기", "pad_unstay": "{pad_mark}: 남겨 두지 않기",
	"drop": "{drop}: 내려놓기 · Shift+{drop}: 반",  # R83 (together-8): the held stack's card
	"pad_drop": "{pad_mark}: 내려놓기", "pad_drop_half": "{pad_mark}: 내려놓기 · {pad_pin}: 반",
	"heal": "{heal_key}: 무기를 든 채 마시기",  # ● R124
}
## Where a Shift+click on armour puts it on at once (Main.wear_slot), before its hint on the empty armour slot's card (InfoCard.of_armor):
## the whole bag (format-29: in a session too, where it was the hotbar alone).
const WEAR_FROM_BAG: String = "가방에서"


## A dead boss called back at the relic bench, and one that fell after a call. PROVISIONAL, these and the row's names (recipe, its short one and what
## it does): whether it is a rite or a vision is the person's to choose (docs/design/spine.md, foes.md).
const CALL_STANDS: String = "{boss}가 제 방에 다시 섰습니다"
const CALL_FRIEND: String = "{who} 님이 {boss}를 다시 불렀습니다"
const CALL_EACH: String = "깨어나기 전에 성물 제작대에서 값을 낸 사람만 보상을 받습니다"
const CALL_EACH_HERE: String = "깨어나기 전에 값을 낸 사람만 보상을 받습니다"  # by his door with a broken vow: F there pays too (Main._press_again)
const CALL_PAID: String = "값을 냈습니다 · {boss}를 쓰러뜨리면 보상을 받습니다"
const CALL_PAID_FRIEND: String = "{who} 님도 {boss}의 값을 냈습니다"
const CALL_REFUSED: String = "지금은 부를 수 없습니다"
const CALL_WON: String = "{boss}가 다시 쓰러졌습니다"
const CALL_SHARE_LEFT: String = "{class}의 몫이 {boss}가 섰던 자리에 있습니다"

## The vows (Vow; docs/design/gear-late.md). PROVISIONAL, every word: the name a deed gives the weapon and what the vow asks.
const VOWS: Dictionary[StringName, String] = {&"few_wounds": "온전한", &"stepped_aside": "비켜선", &"short_night": "재빠른",
	&"dry_flask": "목마른", &"remembers_iron": "소박한", &"unburied": "살아 나온", &"worn_in": "길든", &"unchanging": "변함없는", &"empty_handed": "빈손의", &"unstopped": "거침없는",
	&"first_ambush": "매복을 이긴", &"first_chapel": "기도를 끊은", &"first_leader": "지도자를 꺾은", &"first_procession": "행렬을 막은", &"first_shrines": "사당을 허문"}
const VOW_ASKS: Dictionary[StringName, String] = {
	&"few_wounds": "{blows}번까지만 맞고 이기기", &"stepped_aside": "아슬아슬 {near}번 피하고 {seconds}초 안에 이기기",
	&"short_night": "{seconds}초 안에 이기기", &"dry_flask": "병과 음식 없이, {blows}번까지만 맞고 이기기", &"remembers_iron": "철 장비만 지니고, {blows}번까지만 맞고 이기기",
	&"unburied": "방 안에서 {blows}번{others}만 맞고 이기기", &"worn_in": "오늘의 차림을 {days}번 해내기", &"unchanging": "오늘의 차림을 {days}번 해내기",
	&"empty_handed": "빈손으로 새 월드에서 {boss} 이기기", &"unstopped": "빈손으로 새 월드에서 {most}일 안에 {boss} 이기기",
	&"first_ambush": "던전의 매복 이기기", &"first_chapel": "던전의 기도 끊기", &"first_leader": "이단의 지도자 꺾기", &"first_procession": "행렬의 사제 잡기", &"first_shrines": "사당 모두 부수기"}
## Its row at the relic bench: what it asks, for the pictures and the prices there are alike (the name it gives is on the card). PROVISIONAL words; no numbers,
## which are each class's own.
const VOW_ROWS: Dictionary[StringName, String] = {&"few_wounds": "덜 맞기 다짐", &"stepped_aside": "피하기 다짐", &"short_night": "빨리 잡기 다짐",
	&"dry_flask": "물약 끊기 다짐", &"remembers_iron": "철 장비 다짐"}
const VOW_DOES: String = "{asks}. 지키면 {weapon}에 '{name}' 이름만 붙습니다."  # a name for the one he has: no other weapon, and none stronger
## By the door of a boss who fell with the vow on him broken (Main._press_again; PROVISIONAL words): what F does, once and once more; what the first says, and short of money.
## Once a friend has called him back he pays for his own alone: PROMPT_AGAIN's last, AGAIN_JOIN.
const PROMPT_AGAIN: Array[String] = ["깨진 {row} 다시 하기 · {price}", "{price} 내고 다시 부르기", "{price} 내고 함께하기"]
const AGAIN_OFFER: String = "다시 부릅니다: {asks} · {price} · 한 번 더 누르세요"
const AGAIN_JOIN: String = "함께합니다: {asks} · {price} · 한 번 더 누르세요"
const AGAIN_SHORT: String = "다시 부르는 데 {price}닢이나 결정 {crystals}개가 듭니다 · 지금 {have}닢"
const VOW_TAKEN: String = "다짐: {asks} · 깨지면 이번에는 이름만 못 얻습니다"  # one try with each call (the bench: the boss waits already), and nothing else is lost
const VOW_DOES_SHORT: String = "{asks}. 지키면 '{name}' 이름만 붙습니다."  # in a session, whose card has more to ask (VOW_SHARE_SHORT)
const VOW_DOES_STILL: String = "{asks}. 지키면 {weapon}에 '{name}' 이름만 붙고, 못 지켜도 보상은 그대로입니다."  # where the card has the room (InfoCard.vow_words)
const VOW_DOES_SHORT_STILL: String = "{asks}. 지키면 '{name}' 이름만 붙고, 못 지켜도 보상은 그대로입니다."
## In the row of a vow that takes nothing, where the others show what they take.
const VOW_FREE: String = "무료"
## The tomb's: by the word the prompt at the tomb has (PROMPT_TOMB), and all of it from when on it counts, and where; in the room with the tomb open or
## empty, the vow not begun, the last. Let go for another.
const VOW_ROW_TOMB: String = "무덤 싸움 다짐"
const VOW_DOES_TOMB: String = "{asks}. 타락한 던전의 무덤이 열릴 때부터 셉니다. 지키면 {weapon}에 '{name}' 이름만 붙습니다."
const VOW_TAKEN_TOMB: String = "다짐: {asks} · 무덤이 열릴 때부터 셉니다"
const VOW_TOMB_COST: String = "무덤이 비어 있습니다 · 그 앞에서 결정 {n}개를 묻어야 다시 열립니다"  # as it is taken
const VOW_TOMB_NEXT: String = VOW_ROW_TOMB + " · 무덤이 다시 열릴 때부터 셉니다"
const VOW_LET_GO_TOMB: String = VOW_ROW_TOMB + "은 풀렸습니다"
const VOW_ON: String = "건 다짐: {asks}"
const VOW_BROKEN: String = "다짐이 깨졌습니다 · {why}"
const VOW_WHY: Dictionary[String, String] = {"blows": "{n}번째로 맞았습니다", "ticks": "{seconds}초가 지났습니다", "near": "피한 수 {near_now}/{near}",
	"drank": "병이나 음식을 썼습니다", "held": "{held}", "worn": "{worn} 입었습니다", "fell": "전투불능이 되었습니다", "reset": "싸움이 처음으로 돌아갔습니다", "left": "무덤의 방을 나섰습니다", "gone": "싸우다 던전을 나섰습니다",
	"absent": "처음부터 끝까지 싸우지 않았습니다", "share": "제 몫 {given}/{share}"}
## In a session, on the row's card and as it is taken: what more it asks where two or more fight.
const VOW_SHARE: String = "여럿이면 피해·치유·막기로 제 몫 절반을 채웁니다"
## In what the tomb's asks, "others": where another number goes for another pack (Config.TOMB_VOW_BLOWS, WIDE_TOMB_VOW_BLOWS), one after another.
const VOW_FOR_PACKS: String = "({each}번)"
const VOW_PACKS: Dictionary[int, String] = {1: "부푼 자", 2: "뿌리"}
const VOW_ROOM: String = "방을 나서면 깨짐"  # on the tomb's line all through the fight: the room is left sooner than the blows are full
const VOW_SHARE_SHORT: String = "여럿이면 제 몫의 절반도 채웁니다"  # on a card with no row left for all of it: he hears that as he takes it
## The same on the card of a vow that counts blows dashed through: the boss looks at one at a time, and the others have few to dash through.
const VOW_SHARE_NEAR: String = "여럿이면 더 어렵고 제 몫 절반도 채웁니다"  # as short as VOW_SHARE_SHORT, whose rows it takes
## What would break it if he went in now: in the row's card, and said as he takes it, comes to the dungeon and to the room.
const VOW_HOLDS: String = "지금 어김: {held}"
const VOW_MORE: String = "{held} 등 {n}개"  # of all of them, those named too
const VOW_WOULD_BREAK: String = "이대로 깨우면 다짐이 깨집니다 · {held}"
const DAY_WOULD_BREAK: String = "이대로 싸우면 오늘의 차림이 깨집니다 · {held}"
const VOW_LEAVE: String = "{held} 두고 가세요"
## How many pieces of gear to leave behind are named before the rest is only counted.
const VOW_NAMED: int = 3
## Last on the card of a thing marked in the bag (Hud.vow_mark): it breaks the vow by being on him, or by being used in the fight.
const VOW_CARRIED: String = "다짐: 지니고 들어가면 깨집니다"
const VOW_USED: String = "다짐: 이 싸움에서 쓰면 깨집니다"
## The same of armour, where none may be worn in the fight: on what he still wears, and in the fight on what lies in his bag.
const VOW_STRIP: String = "다짐: 싸우기 전에 벗으세요"
const VOW_WEAR: String = "다짐: 이 싸움에서 입으면 깨집니다"
## The vow of the day (DayVow), every word PROVISIONAL: what is asked of whom (Config.DAY_VOWS' "boss"), the same short, and what became of it.
const DAY_ROW: String = "오늘의 차림"
const DAY_FIGHTS: Dictionary[StringName, String] = {Config.DAY_AMBUSH: "타락한 던전의 매복 이기기", Config.DAY_PACK: "타락한 던전을 도는 무리의 대장 잡기"}
const DAY_PLACES: Dictionary[StringName, String] = {Config.DAY_AMBUSH: "매복", Config.DAY_PACK: "도는 무리"}
const DAY_HOWS: Dictionary[String, String] = {"iron": "철 장비만 지니고", "dry": "병과 음식 없이", "bare": "갑옷과 모자를 벗고"}
## The bare one's: on its card (a row each: they take the place of day_count's) what it costs him (all armour together takes half off a blow at most: Config.ARMOR_MAX_CUT_PCT) and what breaks it, as he takes it
## when to undress, by the fight what is still on, and that one begun with it on is none.
const DAY_BARE_WARNS: String = "맞으면 두 배까지 아픕니다"
const DAY_BARE_BREAKS: String = "싸우다 도로 입으면 깨집니다"
const DAY_BARE_TAKEN: String = "싸움이 시작되기 전에 벗고, 이길 때까지 입지 마세요"
const DAY_BARE_STILL: String = "벗을 것: {held}"
const DAY_BARE_DRESSED: String = "입은 채 시작한 싸움은 세지 않습니다 · 오늘의 차림은 그대로"
const DAY_DOES: String = "{asks}. 해내면 {gives}."
## In a session (DayFights): on its row's card in place of what it gives, as he takes it, and as it is kept.
const DAY_DOES_TOGETHER: String = "{asks}. 세션에서는 날만 셉니다."
const DAY_TAKEN_TOGETHER: String = "시작부터 끝까지 곁에 있으면 저마다 셉니다 · 세션에서는 결정이 없습니다"
const DAY_KEPT_TOGETHER: String = "오늘의 차림을 해냈습니다 · 해낸 날 {n}"
const DAY_COUNT: String = "해낸 날 {n} · {next}번에 새 이름"
const DAY_TAKEN: String = "%s · 깨져도 다시 걸 수 있습니다"
const DAY_BROKEN: String = "오늘의 차림이 깨졌습니다 · {why}"
const DAY_KEPT: String = "오늘의 차림을 해냈습니다 · {gives} 하나"
const DAY_KEPT_FULL: String = "오늘의 차림을 해냈습니다 · {gives} 하나를 발밑에 두었습니다"
const DAY_UNDECIDED: String = "끝까지 싸우지 않아 세지 않았습니다 · 오늘의 차림은 그대로"
const DAY_LET_GO: String = "오늘의 차림은 풀렸습니다"
## Begun again with empty hands (Afresh), every word PROVISIONAL.
const AFRESH_BEGUN: String = "빈손으로 {boss} 이기기까지의 날을 셉니다 · 다른 월드나 세션에 들면 끝납니다"
const AFRESH_OVER: String = "빈손으로 다시가 끝났습니다 · {why}"
const AFRESH_ELSEWHERE: String = "다른 월드에 들었습니다"
const AFRESH_SESSION: String = "세션에 들었습니다"
const AFRESH_DONE: String = "빈손으로 {n}일 만에 {boss} 이겼습니다"
const AFRESH_FASTER: String = " · 전 기록 {before}일"
const AFRESH_SLOWER: String = " · 가장 빠른 기록 {before}일"
const AFRESH_NAMED: String = "은 무기의 새 이름: {weapon}"
const AFRESH_NOW: String = "빈손으로 {n}일째"
const AFRESH_FEWEST: String = "가장 빠른 기록 {n}일"
const AFRESH_OFFER: String = "빈손으로 들어가면 {boss} 이기기까지의 날을 셉니다"
const AFRESH_OFFER_AGAIN: String = "빈손으로 들어가면 날을 셉니다 · 가장 빠른 기록 {n}일"
const DEED_DONE: String = "지킨 다짐: {asks}."
## What was done first in iron (FirstDeed), every word PROVISIONAL: on the weapon's card; the one not yet done to tell of there; as the weapon is made; as it gets the name.
const FIRST_DONE: String = "해낸 일: {asks}."
const FIRST_NEXT: String = "다음 이름: {asks}"
const SILVER_NEXT: String = "다음 이름: {name} · {how}"
const SILVER_AT_BENCH: String = "성물 제작대의 다짐"
const FIRST_MADE: String = "이 무기로 처음 해낸 일이 이름이 됩니다 · {asks}"
const FIRST_NAMED: String = "처음 해낸 일이 이름이 됐습니다 · {weapon}"
const DEED_OTHERS: String = "다른 이름: %s"
const OTHER_NAMED: String = "{who} 님이 이름을 얻었습니다 · {weapon}"
const OTHERS_NAMED: String = "{who} 님 등 {n}명이 이름을 얻었습니다 · 일시정지 창에 있습니다"
const VOW_KEPT: String = "다짐을 지켰습니다 · 은 무기의 새 이름: {weapon}"


static func vow_asks(id: StringName, class_id: String) -> String:
	if Vow.of_day(id):
		return "%s %s" % [_day_how(id, class_id), DAY_FIGHTS[Vow.boss_of(id)]]
	var asks: String = VOW_ASKS.get(id, "")
	var days: Variant = Config.DAY_NAMES.find_key(id)
	var others: PackedStringArray = []
	if Vow.boss_of(id) == Config.TOMB_ROOT:
		var r: FightRecord = FightRecord.new()
		for turn: int in VOW_PACKS:
			r.pack = turn
			if Vow.blows(id, class_id, r) != Vow.number(id, "blows", class_id):
				others.append("%s %d" % [VOW_PACKS[turn], Vow.blows(id, class_id, r)])
	return asks.format({"boss": _afresh_boss(), "most": Config.AFRESH_NAMES.get(id, 0), "days": days if days != null else 0, "blows": Vow.number(id, "blows", class_id), "others": "" if others.is_empty() else VOW_FOR_PACKS.format({"each": ", ".join(others)}), "near": Vow.number(id, "near", class_id),
		"seconds": Vow.number(id, "ticks", class_id) / Config.NET_TICK_RATE})


## In the card of the weapon's row ("내 장비"): the vow he holds here, on whom or what and what it asks.
static func vow_on(id: StringName, class_id: String) -> String:
	var whose: String = "" if Vow.of_day(id) else "마른 뿌리 · " if Vow.boss_of(id) == Config.TOMB_ROOT else BOSS_NAMES[Vow.boss_of(id)] + " · "
	return VOW_ON.format({"asks": whose + vow_asks(id, class_id)})


## What gives a weapon its next name: done with it in iron (Config.FIRST_NAMES), a vow of the relic bench, or the day's so many times.
static func next_name(id: StringName, class_id: String) -> String:
	if Config.FIRST_NAMES.has(id):
		return FIRST_NEXT.format({"asks": vow_asks(id, class_id)})
	return SILVER_NEXT.format({"name": VOWS[id], "how": SILVER_AT_BENCH if Config.VOWS.has(id) else vow_asks(id, class_id)})


## The boss of Afresh, as what is beaten.
static func _afresh_boss() -> String:
	return "성자를" if Config.AFRESH_BOSS == Config.CALL_SAINT else "지도자를"


static func afresh_begun() -> String:
	return AFRESH_BEGUN.format({"boss": _afresh_boss()})


## It was done on day `n`; `before`: the fewest days till then (0: the first time).
static func afresh_done(n: int, before: int) -> String:
	return (AFRESH_DONE + ("" if before == 0 or n == before else AFRESH_FASTER if n < before else AFRESH_SLOWER)).format({"n": n, "boss": _afresh_boss(), "before": before})


## Under the new world's name, for one who may begin so: what it is; who has done it reads his record.
static func afresh_offer(fewest: int) -> String:
	return (AFRESH_OFFER if fewest == 0 else AFRESH_OFFER_AGAIN).format({"boss": _afresh_boss(), "n": fewest})


## The line under the boss's bar while a vow holds: its name and how it stands in fight `r` of the player with node instance id `who`; `since`: the ticks that have
## gone by since `r` (a guest's, NetCombat.fight_since).
static func vow_now(id: StringName, r: FightRecord, who: int, class_id: String, since: int = 0) -> String:
	var parts: PackedStringArray = [VOWS.get(id, "")]
	var blows: int = Vow.blows(id, class_id, r)
	if blows > 0 and r.pack >= 0:  # else a guest nobody has told yet who is in the tomb
		parts.append("맞은 수 %d/%d" % [r.of(who, FightRecord.Did.BLOWS), blows])
	var near: int = Vow.number(id, "near", class_id)
	if near > 0:
		parts.append("피한 수 %d/%d" % [r.of(who, FightRecord.Did.NEAR), near])
	if Vow.number(id, "dry", class_id) > 0:
		parts.append("쓴 것 없음")
	if Vow.number(id, "iron", class_id) > 0:
		parts.append("철 장비만")
	var ticks: int = Vow.number(id, "ticks", class_id)
	if ticks > 0:
		parts.append("%d초" % ceili(maxi(ticks - r.ticks - since, 0) / float(Config.NET_TICK_RATE)))
	if Vow.boss_of(id) == Config.TOMB_ROOT:
		parts.append(VOW_ROOM)
	return " · ".join(parts)


static func _day_how(id: StringName, class_id: String) -> String:
	for what: String in DAY_HOWS:
		if Vow.number(id, what, class_id) > 0:
			return DAY_HOWS[what]
	return ""


## The line of the day's vow `id` near its fight and in it: where, and in what; or what he has that breaks it (`what`: Vow.holding's).
static func day_now(id: StringName, class_id: String, what: Array) -> String:
	var breaks: String = DAY_BARE_STILL if Vow.number(id, "bare", class_id) > 0 else VOW_HOLDS
	return " · ".join([DAY_ROW, DAY_PLACES[Vow.boss_of(id)], _day_how(id, class_id) if what.is_empty() else breaks.format({"held": held(what)})])


static func day_count(of: Vow) -> String:
	return DAY_COUNT.format({"n": of.days, "next": of.next_name()})


## The day's vow `id` was kept; `down`: there was no room in the bag for what it gives.
static func day_kept(id: StringName, down: bool) -> String:
	return (DAY_KEPT_FULL if down else DAY_KEPT).format({"gives": item(Vow.gives(id))})


## What Vow.holding found: the piece (without its element: the row is short) and how many more there are, or what works on and how long.
static func held(what: Array) -> String:
	var id: StringName = what[0]
	var ticks: int = what[1]
	var name: String = effect(EffectMarks.Kind.BUFF) if id == &"buff" else item(Element.plain(id))
	return "%s %s" % [name, span(ticks)] if ticks > 0 else name if what.size() <= 2 else VOW_MORE.format({"held": name, "n": what.size() / 2})


## The same as he can still do something about it: every piece to leave behind, those alike together and whatever their element (whose name has the
## dot in it that parts the note); of more than VOW_NAMED kinds two, and how many more pieces.
static func would_break(what: Array, day: bool = false) -> String:
	var how: String = DAY_WOULD_BREAK if day else VOW_WOULD_BREAK
	var ticks: int = what[1]
	if ticks > 0:
		return how.format({"held": held(what)})
	var many: Dictionary[String, int] = {}
	for i: int in range(0, what.size(), 2):
		var id: StringName = what[i]
		var name: String = item(Element.plain(id))
		many[name] = many.get(name, 0) + 1
	var names: PackedStringArray = []
	var left: int = what.size() / 2
	for name: String in many:
		if many.size() <= VOW_NAMED or names.size() < VOW_NAMED - 1:
			names.append(name if many[name] == 1 else "%s %d개" % [name, many[name]])
			left -= many[name]
	var all: String = ", ".join(names) if left == 0 else VOW_MORE.format({"held": ", ".join(names), "n": what.size() / 2})
	return how.format({"held": VOW_LEAVE.format({"held": josa(all, "을", "를")})})


## Why vow `id` was broken (Vow.missed's words, "drank", "held", "worn", "fell", "reset") in fight `r` (null: it is gone), `what` held.
static func vow_broken(id: StringName, why: String, r: FightRecord, who: int, class_id: String, what: Array = []) -> String:
	return (DAY_BROKEN if Vow.of_day(id) else VOW_BROKEN).format({"why": VOW_WHY[why].format({"held": held(what) if not what.is_empty() else "", "worn": josa(held(what), "을", "를") if not what.is_empty() else "", "n": Vow.blows(id, class_id, r) + 1, "near": Vow.number(id, "near", class_id),
		"seconds": Vow.number(id, "ticks", class_id) / Config.NET_TICK_RATE, "near_now": r.of(who, FightRecord.Did.NEAR) if r != null else 0,
		"given": r.given(who) if r != null else 0, "share": Vow.part(id, r, who) if r != null else 0})})


## Item `id` as deed `vow` names it in the hands of `class_id` (&"" = none, or one this build has no word for: the item's own name).
static func item_of_deed(id: StringName, grade: int, vow: StringName, class_id: String) -> String:
	return "%s %s" % [VOWS[vow], item(id, grade)] if VOWS.has(vow) and Vow.names_it(id, class_id, vow) else item(id, grade)




## A priest at prayer: who he is comes first, for the warning says to strike "the priest" (`trick`: his name else, "" if he has none).
static func at_prayer(trick_name: String) -> String:
	return PRIEST if trick_name.is_empty() else "%s · %s" % [PRIEST, trick_name]


## Who stands by a lamp of the pilgrims' road to put it out (Snuffer; 임시 글).
const SNUFFER: String = "등불을 끄는 이단"


## Elite `h`'s trick.
static func trick(h: HereticSim) -> String:
	return TRICKS[h.kind][1 if h.trick else 0]


## 2-3: what recipe `r` makes, as a title ("횃불 ×4", "철 검 수리").
static func recipe(r: Crafting.Recipe) -> String:
	if not r.call.is_empty() and not r.vow.is_empty():
		return "%s · %s" % [BOSS_NAMES[r.call].get_slice(" ", 1), VOW_ROWS[r.vow]]  # its row's name: the card is that row's
	if not r.call.is_empty():
		return BOSS_NAMES[r.call] + (" 부르기" if r.call == Config.CALL_DEMON else " 다시 부르기")  # as much as the card has room for; 임시, with his name
	if r.tomb:
		return VOW_ROW_TOMB
	if r.day:
		return DAY_ROW
	if r.is_upgrade():
		return ALTAR_RAISE % (r.from_tier() + 1)
	if r.is_repair():
		return item(r.repair) + " " + REPAIR
	if r.rune > 0:
		return item(r.output) + " · " + talent(r.rune)
	if r.gleams:
		return GLEAM_ROW
	if r.stone > RuneStone.NONE:
		return item(r.output) + " · " + item(RuneStone.ITEMS[r.stone])
	return item(r.output, r.out_grade) + (" ×%d" % r.out_count if r.out_count > 1 else "")


## IMPL (px): the widest a row of the circle may be with its panel clear of the bag grid (tests/test_text.gd); a wider one goes without the spaces
## round its dot, and still wider without any ("강화지팡이·얼음", the one there is).
const ENCHANT_ROW_W: int = 74


## 2-3: the same short enough for the crafting panel's rows (the icons say the rest: a count). Quality 12-11: a repair's row names the kind of
## thing it repairs, its item's last word ("곡괭이 수리"; the anvil's rows all read "수리" before): the tier shows in the row's worn icon and
## the card names it whole ("은 곡괭이 수리"), which on the row (up to 68 px) would push the anvil's panel over the bag grid (tests/test_text.gd).
static func recipe_label(r: Crafting.Recipe) -> String:
	if r.day:
		return DAY_ROW
	if not r.vow.is_empty():
		return VOW_ROW_TOMB if r.tomb else VOW_ROWS[r.vow]
	if not r.call.is_empty():
		return BOSS_NAMES[r.call].get_slice(" ", 1) + " 부르기"
	if r.is_upgrade():
		return ALTAR_RAISE % (r.from_tier() + 1)
	if r.is_repair():
		var words: PackedStringArray = item(r.repair).split(" ", false)
		return words[words.size() - 1] + " " + REPAIR
	if r.rune > 0:  # its own name, as wide as the anvil's window has room for beside three materials; its card says the rest
		var name_of: String = talent(r.rune)
		return name_of if UiText.width(name_of) <= TALENT_ROW_W else name_of.replace("두 번", "두번")
	if r.gleams:
		return GLEAM_ROW
	if r.stone > RuneStone.NONE:  # as a repair's: the piece by its last word, its tier by the picture
		var of: PackedStringArray = item(r.output).split(" ", false)
		return of[of.size() - 1] + " " + STONES[r.stone]
	if r.moves():
		return MOVE_ROW % ELEMENTS[Element.of(r.output)]
	if r.enchants():  # R89: "은 검 · 불", with its tier: the bag may hold an iron one too, and both rows stand there
		var whole: String = item(r.inputs[0].item) + " · " + ELEMENTS[Element.of(r.output)]
		for spaced: String in [" · ", " "] as Array[String]:
			if UiText.width(whole) > ENCHANT_ROW_W:
				whole = whole.replace(spaced, spaced.strip_edges())
		return whole
	return item(r.output, r.out_grade)


## The stones every stone recipe takes (Config.STONES), short (playtest2 dungeon1-4: the anvil card's stone line ran into the frame). R83:
## every kind counts now, so the line says so instead of naming six.
const ANY_STONE: String = "아무 돌"
const ANY_CRYSTAL: String = "아무 결정"
const ANY_MUSHROOM: String = "풀밭 버섯"


static func stones() -> String:
	return ANY_STONE


## 2-3: the item recipe input `i` takes; every one that does ("널빤지나 통나무"), since the count beside it counts them together. The plain
## stones: stones().
static func ingredient(i: Crafting.Ingredient) -> String:
	var text: String = ""
	var ids: Array[StringName] = i.items()
	if i.stays:
		return item(i.item)
	if ids.size() == Element.CRYSTALS.size() and ids.has(Element.CRYSTALS[0]):
		return ANY_CRYSTAL
	if ids.size() == Config.MUSHROOMS.size() and ids.all(func(id: StringName) -> bool: return Config.MUSHROOMS.has(id)):
		return ANY_MUSHROOM
	if ids.size() == Config.STONES.size() and ids.all(func(id: StringName) -> bool: return Config.STONES.has(id)):
		return stones()
	for id: StringName in ids:
		if not text.is_empty():
			text += ("이나 " if _ends_closed(text) else "나 ")
		text += item(id, maxi(i.grade, 0))
	return text


## Whether `text` ends in a syllable with a final consonant (the particle after it).
static func _ends_closed(text: String) -> bool:
	return _final_of(text) != 0


## The final consonant `text` is read with at its end (0 = none, FINAL_R = ㄹ): a syllable's own; a digit's ("마우스 8"), a lone letter's and a
## named key's ("Tab") as they are read in Korean. Any other end counts as open.
const FINAL_R: int = 8
const READ_FINALS: Dictionary[String, int] = {"0": 21, "1": FINAL_R, "3": 16, "6": 1, "7": FINAL_R, "8": FINAL_R}
const LETTER_FINALS: Dictionary[String, int] = {"L": FINAL_R, "M": 16, "N": 4, "R": FINAL_R}
const KEY_FINALS: Dictionary[String, int] = {"Tab": 17, "Home": 16, "PgUp": 17, "PgDn": 4, "Up": 17, "Down": 4, "Ctrl": FINAL_R, "ScrLk": 1}
static func _final_of(text: String) -> int:
	if text.is_empty():
		return 0
	if KEY_FINALS.has(text):
		return KEY_FINALS[text]
	var last: int = text.unicode_at(text.length() - 1)
	if last >= 0xAC00 and last <= 0xD7A3:
		return (last - 0xAC00) % 28
	return LETTER_FINALS.get(text, 0) if text.length() == 1 and LETTER_FINALS.has(text) else READ_FINALS.get(text[-1], 0)


## recipe_does of a boss's vow in `words`: the fewest (VOW_DOES_SHORT), or with what a broken one costs too (the two _STILL).
static func vow_does(words: String, r: Crafting.Recipe, class_id: String) -> String:
	return words.format({"asks": vow_asks(r.vow, class_id), "weapon": item(Vow.silver(class_id)), "name": VOWS[r.vow]})


## Beside the money one is short of for the call `r`: what would do in its stead.
static func or_crystals(r: Crafting.Recipe, inv: Inventory) -> String:
	return " · 결정 %d/%d" % [Element.CRYSTALS.reduce(func(n: int, id: StringName) -> int: return n + inv.count_of(id), 0), Config.CALL_CRYSTALS[r.call]]


## What `inv` pays for the call `r` now (Crafting.as_paid).
static func call_cost(r: Crafting.Recipe, inv: Inventory) -> String:
	var i: Crafting.Ingredient = Crafting.as_paid(r, inv).inputs[0]
	return ("%d닢" if i.item == ItemDB.MONEY else "결정 %d개") % i.count


## 2-3: what making `r` gives (`opens`: this raise opens a way down in this world, as the first does in every one; an upgrade: how far the light will reach; ● R79: the second cleans the land the new light takes in).
static func recipe_does(r: Crafting.Recipe, class_id: String = "", opens: bool = false) -> String:
	if r.day:
		return DAY_DOES.format({"asks": vow_asks(r.vow, class_id), "gives": item(r.icon())})
	if not r.vow.is_empty():
		return vow_does(VOW_DOES_TOMB if r.tomb else VOW_DOES, r, class_id)
	if not r.call.is_empty():
		var ore: StringName = Config.BOSS_CALL_REWARD[r.call][0][0]
		var n: int = Config.BOSS_CALL_REWARD[r.call][0][1]
		return "잡을 때까지 제 방에서 기다립니다. 저마다 값을 내고, 보상은 %s %d개와 결정 1개." % [item(ore), n]
	if r.is_repair():
		return "닳은 장비의 내구를 모두 채웁니다."
	if r.moves():
		return MOVE_DOES
	if r.rune > 0:
		return talent_does(r.rune)
	if r.gleams:
		return GLEAM_DOES
	if r.stone > RuneStone.NONE:
		return STONE_DOES[r.stone] + " " + TALENT_STAYS
	if r.enchants():
		return element_does(r.output) + " " + ELEMENT_GOES
	if not r.is_upgrade():
		return item_does(r.output, r.out_grade)
	var tier: int = r.from_tier()
	var reach: Array = [Config.ALTAR_TIER_RADIUS_TILES[tier], Config.ALTAR_TIER_RADIUS_TILES[tier + 1]]
	if opens and r.cleanses():  # all three in the card's two lines
		return "제단 빛이 %d칸에서 %d칸으로 넓어지며 오염을 걷습니다. 먼 곳의 봉인도 풀립니다." % reach
	var text: String = "제단 빛이 %d칸에서 %d칸으로 넓어집니다." % reach
	if tier + 1 == Config.ENTRANCE2_TIER or opens:
		text += " 먼 곳의 봉인도 풀립니다."
	return text + (" 새 빛 안의 오염도 걷힙니다." if r.cleanses() else "")


## What the older piece of move `r` is left as, said before the press.
static func move_costs(r: Crafting.Recipe) -> String:
	return MOVE_COSTS.format({"from": josa(item(Element.plain(r.inputs[1].item)), "은", "는")})


## A better piece was made while the one it takes the place of has an element: where that can go on (`r`: Crafting.move_to).
static func move_note(r: Crafting.Recipe) -> String:
	return MOVE_NOTE.format({"from": item(Element.plain(r.inputs[1].item)), "element": ELEMENTS[Element.of(r.output)], "to": with_key(item(r.inputs[0].item))})


## The row under the next step's line, for a talent that is open and not cut in, and for a name of his silver weapon `weapon` by a vow (with what the
## call before it costs; 0: nothing). PROVISIONAL words.
const HINT_TALENT: String = "{kind} 재능을 모루에서 은 {part}에 새깁니다"
const HINT_STONE: String = "상인의 {stone} · 모루에서 장비에 박기 · {price}닢"
const HINT_NAME: String = "{weapon}의 {which} 이름 · {how}"
const HINT_NAME_PRICE: String = HINT_NAME + " · {price}닢"
const HINT_NAME_CRYSTALS: String = "{weapon}의 {which} 이름 · 성물 제작대 · 결정 {crystals}개"
const HINT_NAME_SHORT: String = "{weapon}의 {which} 이름 · 성물 제작대 · {money}/{price}닢"  # with all of {how} it would be too wide


static func hint_talent(kind: StringName) -> String:
	return HINT_TALENT.format({"kind": TALENT_KINDS[kind], "part": talent_part(kind)})


## The merchant's rune stone (Main.stone_to_buy).
static func hint_stone(stone: int) -> String:
	var id: StringName = RuneStone.ITEMS[stone]
	return HINT_STONE.format({"stone": item(id), "price": Shop.price_of(id)})


## `named`: he has one by a vow. `crystals`: he is short of money, and has so many to pay with in its stead.
static func hint_name(weapon: String, price: int, money: int, named: bool = false, crystals: int = 0) -> String:
	return (HINT_NAME if price == 0 else HINT_NAME_PRICE if money >= price else HINT_NAME_CRYSTALS if crystals > 0 else HINT_NAME_SHORT).format({"crystals": crystals, "weapon": weapon, "which": "다음" if named else "새", "how": SILVER_AT_BENCH, "price": price, "money": money})


## The same as the row under the next step's line.
static func hint_move(r: Crafting.Recipe) -> String:
	return HINT_MOVE.format({"element": ELEMENTS[Element.of(r.output)], "to": with_key(item(r.inputs[0].item))})


## Whether the card's second line on what `r` makes says only that this station makes it of this input ("모루에서 은광석을 녹입니다."): so does its row.
static func only_made(r: Crafting.Recipe) -> bool:
	var note: String = item_note(r.output)
	return r.inputs.size() == 1 and note.count(".") == 1 and note.begins_with(station(r.station) + "에서 " + item(r.inputs[0].item))


## The name `named` of the torch in hand with how it is thrown (TorchThrow).
static func torch_tip(named: String) -> String:
	var use: String = GameSettings.action_label(&"use_item")
	if Pad.on:
		return "%s · 오른쪽 스틱 끝까지+%s: 던지기" % [named, use]
	var key: Key = TorchThrow.key()
	return "%s · %s%s+%s: 던지기" % [named, "서서 " if TorchThrow.on_it(&"walk", key) else "", TorchThrow.KEYS.get(key, ""), use]


static func field_done(table: bool) -> String:
	return FIELD_DONE.format({"seeds": josa(PEOPLE[Config.CROP_HARVEST_SEEDS - 1], "과", "와"), "herbs": PEOPLE[Config.CROP_HARVEST_HERBS - 1], "use": FIELD_USE[int(table)]})


static func hint(what: String) -> String:
	var text: String = HINTS.get(what, "")
	if not Pad.on:
		if not GameSettings.space_free():
			text = text.replace(" · Space", "")
		var closes: Array[StringName] = [&"toggle_inventory"]
		if what != "buy":
			closes.append_array([&"craft_hand", &"interact"])
		if closes.any(func(a: StringName) -> bool: return GameSettings.action_label(a) == "Enter"):
			text = text.replace(" · Enter", "")  # it closes the window (Main._crafting_input, _shop_input)
	return text.format(facts())


## 2-3 (● game-concept §6, gameplay-design §9): the bosses' names over their bar, and why its frame or fill changed.
const BOSS_LEADER: String = "이단의 지도자"
const BOSS_SAINT: String = "타락한 성자"
const BOSS_DEMON: String = "등불을 삼킨 자"  # 임시 이름 (docs/design/foes.md 8)
const BOSS_OPEN: String = "빈틈 · 피해 {n}%"
const BOSS_WARDED: String = "웅덩이 위 · 받는 피해 {n}%"  # playtest 12-11 dungeon2-7: whose feet, which damage


## Boss `who`'s (BossSim.id).
static func boss(who: StringName) -> String:
	return BOSS_DEMON if who == BossSim.DEMON else BOSS_SAINT if who == BossSim.SAINT else BOSS_LEADER


## The record of a won fight (FightRecord), said to the player `id` of `class_id` who was in it: how long (`before`: the best time's ticks
## till now, 0 none; one called back says so and has its own), what every class does, and what is its own. PROVISIONAL (docs/design/combat.md "싸움의
## 기록"): what each class's own line tells, and its words.
static func fight_record(r: FightRecord, who: StringName, id: int, class_id: String, before: int) -> PackedStringArray:
	var first: String = "%s%s%s · %s" % ["%d명이 함께 · " % r.people if r.people > 1 else "", "다시 부른 " if r.called else "", boss(who), span(r.ticks)]
	if before > 0:
		first += " (가장 빨랐을 때 %s)" % span(before)
	var out: PackedStringArray = [first, "준 피해 %d · 맞은 횟수 %d · 아슬아슬하게 비킴 %d" % [r.of(id, FightRecord.Did.DAMAGE) + r.of(id, FightRecord.Did.DEBRIS),
		r.of(id, FightRecord.Did.BLOWS), r.of(id, FightRecord.Did.NEAR)]]
	match class_id:
		"paladin": out.append("멈춰 세움 %d · 맹세가 막은 피해 %d" % [r.of(id, FightRecord.Did.STUNS), r.of(id, FightRecord.Did.WARDED)])
		"archer": out.append("맞힌 공격 %d · 1초에 피해 %d" % [r.of(id, FightRecord.Did.HITS),
			roundi(r.of(id, FightRecord.Did.DAMAGE) * float(Config.NET_TICK_RATE) / maxi(r.ticks, 1))])
		"cleric": out.append("채운 체력 %d · 지운 웅덩이 %d" % [r.of(id, FightRecord.Did.HEALED), r.of(id, FightRecord.Did.POOLS)])
		"miner": out.append("무너뜨린 기둥 %d · 잔해로 준 피해 %d" % [r.of(id, FightRecord.Did.PILLARS), r.of(id, FightRecord.Did.DEBRIS)])
		"herbalist": out.append("독으로 준 피해 %d · 채운 체력 %d" % [r.of(id, FightRecord.Did.POISON), r.of(id, FightRecord.Did.HEALED)])
	return out


## What the boss bar's state means ("" = nothing special): a pillar's debris opened it, or the saint stands on a pool.
static func boss_state(who: StringName, exposed: bool, warded: bool) -> String:
	var pct: float = BossSim.table_of(who)["exposed_damage_pct"] if exposed else 100.0
	if warded:
		pct *= Config.BOSS2["pool_damage_pct"] / 100.0
	if not exposed and not warded:
		return ""
	var text: String = BOSS_WARDED if warded else BOSS_OPEN
	return text.format({"n": roundi(pct)})

## The state of a player who is down is called 전투불능 (the user, 12-31); a foe, a tree still 쓰러지다.
## 2-3: over the down bars (playtest: guide: with the seconds left), over the respawn countdown. That he wakes at the altar then stands beside the seconds: with
## "25초" alone two judges guessed at death (75, 70 of 100) or that he would get up by himself (20), so told both read it (95). "돌아갑니다", not "깨어납니다": the five seconds of DEAD come first.
const DOWN: String = "전투불능이 되었습니다 · %d초 뒤 제단으로 돌아갑니다"
## PROVISIONAL (docs/design/combat.md): what put him down (Player.felled_by: a foe's kind, Arena._burn's key, BossFight._hurt_player's `what`), before DOWN.
const FELLED_BY: Dictionary[StringName, String] = {
	&"knife": "칼에", &"crossbow": "석궁에", &"flagellant": "돌진에", &"hound": "이빨에", &"root": "뿌리의 침에",
	&"horned": "뿔 방패꾼에", &"shadow": "그림자 발톱에", &"scorcher": "불줄기에",  # 임시 이름 (docs/design/foes.md 8)
	&"fire_hits": "불에", &"pool_hits": "오염 웅덩이에", &"burst_hits": "터진 몸에",
	&"cleave": "휘두르기에", &"bolt": "불 화살에", &"burn": "솟는 불에", &"scatter": "떨어진 오염에", &"cross": "빛줄기에", &"slam": "내려침에",
	&"embers": "떨어진 불씨에", &"fan": "뻗은 불길에", &"crush": "내려찍기에",
	&"debris": "기둥 잔해에", &"roof": "무너진 천장에"}
const DEAD: String = "제단에서 깨어나기까지"
const DEAD_WAITS: String = "누군가 제단을 들고 있습니다 · 제단이 놓이면 깨어납니다"  # loop 12-24: the time is up, no altar to wake at

# --- playtest: guide (2026-12-11 first-hour playtest) ----------------------------------------------------------------------------
## The first hour's next step at the top middle (Main.next_step): {have}/{need} of a recipe's input; the craft lines follow the hand key.
## playtest2 start-2: the stones that count (R83: every kind, Config.STONES).
## {gate}: where the picture shows the village's south gate from its square (its first stones lie before it: Config.GATE_STONES).
const NEXT_STONES: String = "마을 {gate} 문 밖에서 아무 돌이나 줍기 · {have}/{need}"
const NEXT_STONES_OPEN: String = "들에서 아무 돌이나 줍기 · {have}/{need}"  # a world with no start village
const NEXT_AXE: String = "손 제작 · 도끼"
const NEXT_LOGS: String = "{gate} 문 밖에서 도끼로 나무 베기 · 통나무 {have}/{need}"  # the front village's own trees are its pieces (Forest.WHY_VILLAGE)
const NEXT_LOGS_OPEN: String = "도끼로 나무 베기 · 통나무 {have}/{need}"  # no village, or R92 the oak one: a real wood round its edge
const NEXT_BENCH: String = "손 제작 · 작업대"
const NEXT_PLACE_BENCH: String = "작업대를 손에 들고 마을 밖 빈 땅을 클릭해 놓기"  # the village's ground refuses it (WorldItems.WHY_VILLAGE)
const NEXT_PLACE_BENCH_OPEN: String = "작업대를 손에 들고 곁의 빈 땅을 클릭해 놓기"  # no start village, or the oak one with its open grass
const NEXT_PLACE_BENCH_GREEN: String = "작업대를 손에 들고 광장 {green} 풀밭을 클릭해 놓기"  # PROVISIONAL words: the river village's green (Village.has_green), {green}: where the picture shows it from the plaza (green_side)
## playtest2 dungeon1-2: past the workbench, the documented way to the tier-1 raise (Main.tier1_stage): the anvil's iron ({have}/{need} of
## its recipe's; the miner mines it, the merchant sells a little), the leader, the relic bench at the anvil, the raise at the relic bench.
## loop 12-23: what the anvil and the relic bench still lack, one input at a time (Main.station_step: {what} = the station, {of} = the input),
## then where they are made, then put down like the workbench (NEXT_PLACE).
const NEXT_ANVIL: String = "모루 만들기 · 철광석 {have}/{need} · 광부나 상인에게서"
const NEXT_ANVIL_MINER: String = "모루 만들기 · {side}던전 벽에서 철광석 {have}/{need}"
const NEXT_ANVIL_BOUGHT: String = "모루 만들기 · 철광석 {have}/{need} · {from}"  # no miner about
const NEXT_INPUT: String = "{what} 재료 · {of} {have}/{need}"
const NEXT_INPUT_ORE: String = "{what} 재료 · {of} {have}/{need} · {from}"
const ORE_ANYONE: String = "던전이나 상인"  # {from}: copper is anyone's, iron the miner's
const ORE_IRON: String = "광부나 상인"
const ORE_IRON_MINER: String = "던전 벽"
const ORE_SHOP: String = "상인"  # the merchant alone: iron with no miner about, copper without a pickaxe. What it costs is in the row under the line
const ORE_BOUGHT: String = "상인에게 {price}닢"  # the same with its price, on a card. PROVISIONAL words
const NEXT_INPUT_PLANKS: String = "작업대에서 널빤지 만들기 · {have}/{need}"
const NEXT_INPUT_SMELT: String = "모루에서 {of} 만들기 · {have}/{need}"
const NEXT_MAKE_ANVIL: String = "작업대에서 모루 만들기"
const NEXT_PLACE: String = "{what} 들고 마을 밖 빈 땅을 클릭해 놓기"
const NEXT_PLACE_OPEN: String = "{what} 들고 곁의 빈 땅을 클릭해 놓기"
const NEXT_PLACE_GREEN: String = "{what} 들고 광장 {green} 풀밭을 클릭해 놓기"
const NEXT_RELIC_LIES: String = "바닥에 떨어진 성유물 줍기"
const NEXT_RELIC_LIES_FULL: String = "가방을 한 칸 비우고 바닥의 성유물 줍기"
const NEXT_LEADER: String = "{where}에서 이단의 지도자 쓰러뜨리기"  # PROVISIONAL, as the next six
## Before him, to a herbalist: what his mist is made of, and the row under it. PROVISIONAL words.
const NEXT_HERBS: String = "{mist}에 쓸 {herb} 모으기 · {have}/{need}"
const HINT_HERBS: String = "들에서 줍기 · {key} 한 번 쓸 만큼 · 없이 가도 됩니다"
const HINT_HERBS_TOO: String = "들의 {herb} 셋이면 {key} 스킬을 한 번 씁니다"  # by turns with HINT_POTIONS
## {where}, {side}: up on the surface with the way in off the screen, on which side of him the first dungeon is (Main.Errand.way).
const IN_THE_DEEP: String = "던전 깊은 곳"
const DUNGEON_WAY: String = "{way} 던전"
const DEEP_WAY: String = "{way} 깊은 곳"  # down there, but in the leader's room and close by it (Main.Errand.deep)
## Before it, to who never had one of his class's better weapons.
const NEXT_WEAPON: String = "{item} 마련하기 · 모루나 상인에게서"
const NEXT_WEAPON_BOUGHT: String = "{item} 마련하기 · 상인에게서"
## The row under the line, dim: what the thing it asks for costs, his money, and what brings the rest; or that the merchant has none left
## (Main.Errand.hint). PROVISIONAL words, all of them.
const HINT_BUY: String = "상인에게 하나 {price}닢 · 가진 돈 {money}닢"
const HINT_SHORT: String = "하나 {price}닢 · 가진 돈 {money}닢 · {how}"
const HINT_BESIDES: String = "상인에게 하나 {price}닢 · {how}"  # under a line that does not name him; with the money too it would be too wide
const HOW_BAG: String = "가방에 팔 것 {n}닢"
const HOW_TREE: String = "한 그루 베어 팔면 {n}닢"
const HOW_HERB: String = "약초를 팔면 하나 {n}닢"
const HOW_WITHOUT: String = "없이 가도 됩니다"
## The same row where that is only advice, or nothing: what the village has today that he was not told of yet (VillagerTalk.Visit.calls).
const HINT_ASKS: String = "{who}의 부탁을 들어주면 은화를 받습니다"
const HINT_LAMPS: String = "오늘 해 질 녘에 마을의 등을 켭니다"
## The farmer's three seeds (FirstField). PROVISIONAL words, all of them (docs/design/life.md 44).
const FIELD_GIVEN: String = "씨앗이 셋 남았는데, 텃밭에 심어 보시겠어요? 물은 제가 댈게요."
const FIELD_SICKLE: String = "씨앗이 셋 남았는데, 텃밭에 심어 보시겠어요? 물은 제가 댈게요. 쓰던 낫도 드릴게요."
const FIELD_SOW: String = "{way} 텃밭에 씨앗 심기 · {n}/{all}"
const FIELD_SOW_HERE: String = "씨앗을 들고 텃밭의 빈 땅을 클릭해 심기 · {n}/{all}"
const FIELD_RIPE: String = "마을 텃밭의 약초가 다 익었습니다 · 낫으로 거두세요"
const FIELD_REAP: String = "{way} 텃밭의 익은 약초 거두기 · 남은 {n}칸"
const FIELD_REAP_HERE: String = "낫을 들고 익은 약초를 클릭해 거두기 · 남은 {n}칸"
const FIELD_PRAISE: String = "잘 키우셨네요! 이제 저보다 나으신데요."
## The first harvest: what each tile gave, which is why one sows again, and what the herbs are good for (by whether he has had an alchemy table).
const FIELD_DONE: String = "첫 수확 · 한 칸에 씨앗 {seeds} 약초 {herbs} · {use}"
const FIELD_USE: Array[String] = ["조제대를 만들면 물약이 됩니다", "조제대에서 물약이 됩니다"]
## Under the leader's line, by turns with the rest of the row, till he has been in the leader's room (Main.Errand.why). PROVISIONAL words.
const HINT_WHY_LEADER: String = "지도자의 성유물로 제단의 빛을 넓힙니다"
## Under it while he has fewer than Main.LEADER_POTIONS: a word of advice, not a count (taken for a thing he must have; art.md).
const HINT_POTIONS: String = "물약은 셋쯤 챙기면 든든합니다 · {how}"
const HOW_PRICE: String = "상인에게 {price}닢씩"
## The row for who is to brew (Main._brew_says): with the alchemy table up, with it in his bag, with none. PROVISIONAL words.
const HINT_BREW: String = "조제대에서 {herb} 둘로 {potion}을 만듭니다"  # Config.POTION_HERBS
const HINT_BREW_PLACE: String = "조제대를 놓으면 약초가 물약이 됩니다"
const HINT_BREW_TABLE: String = "작업대에서 조제대를 만들면 약초가 물약이 됩니다"
const HINT_POTIONS_OUT: String = "상인의 물약이 다 팔렸습니다 · 없이 가도 됩니다"
## Instead of that, to who has no armour and something towards it (Main.coat_row; what is short of it is said as a station's is, NEXT_INPUT_ORE). PROVISIONAL words.
const HINT_COAT: String = "철 갑옷이면 덜 아픕니다 · {how}"  # shorter than LACKS_ARMOR: what the bag brings may have three figures
## Under the saint's line down there, and under the way to her: what silver is for, to who never had a silver weapon of his own (Main.silver_way). PROVISIONAL words.
const HINT_SILVER: String = "이곳 벽의 은광석으로 은 장비를 만듭니다 · {have}/{need}"
const HINT_SILVER_TOO: String = "이곳 벽의 은광석으로 {item}도 만듭니다 · {have}/{need}"  # the armour and the hat, once he has the weapon
const HINT_SILVER_UP: String = "{item}의 은광석 {have}/{need} · 타락한 던전에서 캡니다"  # up on the surface, where nothing else is to be said
const HINT_SILVER_ALL: String = "은이 모였습니다 · {where}에서 {item}"
const HINT_SILVER_SHORT: String = "은이 모였습니다 · {item}에는 {more}"
## The same three of the armour and its hat together: the line has no room for the words of one (the middle half of the picture).
const HINT_SILVER_TWO: String = "이곳 은광석으로 {item}도 만듭니다 · {have}/{need}"
const HINT_SILVER_TWO_UP: String = "{item}의 은광석 {have}/{need} · 타락한 던전에서"
const HINT_SILVER_TWO_ALL: String = "은이 모였습니다 · 지상 모루에서 {item}"
const UP_ANVIL: String = "지상의 모루"
## The same row when nothing else is left for it, to who has an element's crystal and none on his weapon (Main.element_way). PROVISIONAL words.
const HINT_ELEMENT: String = "{crystal} {have}/{need} · 모이면 {weapon}에 입힙니다"
const HINT_ELEMENT_ONE: String = "상인의 {crystal} 하나면 {weapon}에 입힙니다"  # he has the money for it
const HINT_ELEMENT_ALL: String = "{crystal} {have}/{need} · 마법진에서 {weapon}에 입힙니다"
const HINT_ELEMENT_UP: String = "{crystal} {have}/{need} · 지상의 마법진에서 {weapon}에"  # from a dungeon; with the verb it would be too wide
const HINT_MOVE: String = "마법진에서 {element} 원소를 {to} 옮깁니다"  # MOVE_NOTE is too wide to stand there
const HINT_CIRCLE: String = "무기에 원소를 입힐 마법진 만들기 · {short}"
const HINT_CIRCLE_ALL: String = "무기에 원소를 입힐 마법진 · 작업대에서 만들기"  # not "… 입힙니다 · 작업대에서": read as if the workbench did it
const HOW_ANVIL: String = "모루에서"
## His weapon is broken (Main.mend_way): where it is mended, or what that takes while he is short of it.
const HINT_MEND: String = "{what} 부서졌습니다 · 모루에서 고치기"
const HINT_MEND_NO_ANVIL: String = "{what} 부서졌습니다 · 모루를 만들어 고치기"
const HINT_MEND_SHORT: String = "부서진 {item} 고치기 · {more}"
const HOW_MORE: String = "{of} {have}/{need}"
const HINT_OUT: String = "상인의 것은 다 팔렸습니다"  # there is another way to it
const HINT_BACK_IN: String = "다 팔렸습니다 · " + BACK_IN
const BACK_IN: String = "상인에게 {when} 다시 들어옵니다"
const HINT_BACK_LATER: String = "나중에"  # a guest: the merchant's clock is the host's
const HINT_FELL: String = "떨어뜨린 가방에 있습니다 · {where}"
## Up again from a fall at the leader's: the one thing he went in without (Main.lacks), the potions first (docs/design/balance.md: they help the most).
const LACKS_POTIONS: String = "회복 물약 셋이면 훨씬 오래 버팁니다 · 상인에게 {price}닢씩"
const LACKS_HERBS: String = "{herb} {need}개면 {key} {mist}를 한 번 씁니다"
const LACKS_ARMOR: String = "철 갑옷을 입으면 덜 아픕니다 · 모루나 상인에게서"
const LEADER_EARTH: String = "땅 원소를 입힌 무기는 지도자에게 더 셉니다 · {how}"  # PROVISIONAL (FirstDeed's PR): once at his door
const EARTH_HOW: Array[String] = ["마법진을 만들어 입힙니다", "마법진에서 입힙니다"]  # with none yet: who read the second looked for one in the dungeon


static func leader_earth(circle: bool) -> String:
	return LEADER_EARTH.format({"how": EARTH_HOW[1 if circle else 0]})


const LACKS_DODGE: String = "땅의 표시가 다 차면 맞습니다 · 그 전에 {dash} 벗어나세요"
## Over his own head, the first time one lies under him (FirstDodge). PROVISIONAL words.
const GET_OUT: String = "{key} 벗어나세요"
const FRIEND_SKILL: String = "동료의 스킬에는 다치지 않습니다"  # FriendSkill, the first time one comes down on him
const NEXT_RELIC_STORED: String = "창고의 성유물을 꺼내 성물 제작대로"
const NEXT_RELIC_BENCH: String = "모루에서 성물 제작대 만들기"
const NEXT_RAISE: String = "성물 제작대에서 제단을 1단계로 올리기"
## QA 12-15 (사람이 정함): past the tier-1 raise (Main.tier2_stage): the second entrance (on the surface), the saint (down there), the raise.
## loop 12-23: by the names the prompts and notes use (타락한 던전), and on which side the way in lies ({side}: ENTRANCE2_OPEN's).
const NEXT_ENTER2: String = "{side}의 타락한 던전에 들어가기"
const NEXT_ENTER3: String = "{side}의 갈라진 땅에 들어가기"  # 임시, as the name (BELOW)
const NEXT_SAINT: String = "타락한 던전의 타락한 성자 쓰러뜨리기"
const NEXT_RAISE2: String = "성물 제작대에서 제단을 2단계로 올리기"
const NEXT_DEMON: String = "갈라진 땅의 {name} 쓰러뜨리기"  # 임시 이름 둘
const NEXT_RAISE3: String = "성물 제작대에서 제단을 3단계로 올리기"
## A hand recipe the bag's things just unlocked (several: joined by " · ").
const NEW_RECIPE: String = "새 제작법 · %s"
const AT_STATION: String = "%s (%s)"  # the circle, which the first crystal brings: no other station's rows are told of from afar
## Under the down bars: nobody else on the map, or someone who could come, or a rose window's light over him that gets him up; the revive bar's
## label; F held while down.
const DOWN_ALONE: String = "곁에 아무도 없습니다"
## In its place for who fell to a blow without having dashed (Player.missed_the_dash): he has time to read it now. PROVISIONAL words.
const DOWN_DASH: String = "{dash} 대시로 지나가면 맞지 않습니다"
## But of what runs or flies along a line a dash at it, from farther than it takes him (40 px), ends on that line while it still only warns; and of what comes down on a
## circle one across it ends inside, but from its middle. What is never struck, by what put him down (tests/test_down_way.gd counts every tick of each). The leader's bolts
## are three lines: far from him a dash aside goes from one to the next. PROVISIONAL words.
const DOWN_ASIDE: String = "바닥의 줄 옆으로 {dash} 대시하면 맞지 않습니다"
const DOWN_OFF: String = "바닥의 줄 밖으로 {dash} 대시하면 맞지 않습니다"
const DOWN_OUT: String = "바닥의 테 밖으로 {dash} 대시하면 맞지 않습니다"
const DOWN_WAYS: Dictionary[StringName, String] = {&"crossbow": DOWN_ASIDE, &"flagellant": DOWN_ASIDE, &"hound": DOWN_ASIDE, &"root": DOWN_ASIDE,
	&"bolt": DOWN_OFF, &"scatter": DOWN_OUT, &"embers": DOWN_OUT, &"debris": DOWN_OUT, &"roof": DOWN_OUT}
## By what put him down (Player.felled_by), whether he dashed or not: what is never struck. The saint's slam goes off once, when the circle round him is full: a dash out
## of it is in time in every tick of it, in the middle of a swing too; one through him is struck in most, and who swings cannot walk. So with his beams and a dash
## between two of them: at him or away from him it stays on the line. The leader's sweep is a fan before him that fills: out of it is in time whenever, and through him too
## but from its edge, where that ends at his feet. Out of the circle round a swelling body he walks, if he sets out in the first half of it; but one that he struck down
## himself bursts before his own swing is over, and a dash cuts that short. "다음에는": without it a judge took it for a way to get up now. PROVISIONAL words.
const DOWN_HOW: Dictionary[StringName, String] = {
	&"cleave": "다음에는 바닥의 부채꼴이 다 차기 전에, 휘두르던 중이라도 그 밖으로 {dash} 대시",
	&"slam": "다음에는 바닥의 테가 다 차기 전에, 휘두르던 중이라도 테 밖으로 {dash} 대시",
	&"burst_hits": "다음에는 부푸는 몸의 테가 다 차기 전에 테 밖으로 걷고, 휘두르던 중이면 {dash} 대시",
	&"cross": "다음에는 바닥의 빛줄기 넷이 다 차기 전에, 휘두르던 중이라도 그 사이로 {dash} 대시",
	&"crush": "다음에는 바닥의 테가 다 차기 전에, 휘두르던 중이라도 테 밖으로 {dash} 대시",
	&"fan": "다음에는 바닥의 줄 셋이 다 차기 전에, 휘두르던 중이라도 줄 옆으로 {dash} 대시",
	&"scorcher": "다음에는 바닥에 줄지은 테가 다 차기 전에, 휘두르던 중이라도 그 밖으로 {dash} 대시"}
## Without the friend's key: it is told on the friend's own screen (friend_down), and on this one F held gives up (DOWN_GIVE_UP). While it stood here both judges
## who were to press something at once held F to get up.
const DOWN_HELP: String = "그 전에 동료가 곁에서 일으켜 주면 이 자리에서 일어납니다"
const DOWN_LIGHT: String = "빛이 끝나면 이 자리에서 일어납니다"
const DOWN_RISING: String = "동료가 나를 일으키고 있습니다"
const DOWN_REVIVE: String = "소생"
const DOWN_GIVE_UP: String = "포기하고 제단으로"
## Nobody can come: F held only saves the wait (then the five seconds of DEAD). In the words of DOWN ("제단에서 깨어나기") a judge could not tell waiting from pressing.
const DOWN_WAKE: String = "기다리지 않고 제단으로"
## A cleric in the circle with somebody to pray with; the second while the faith does not reach (F would be refused). PROVISIONAL words.
const PROMPT_PRAY: String = "기도 시작"
## F in the altar's circle; till he has meditated once this sitting, with how long he stands for it and what it brings. PROVISIONAL words.
const PROMPT_MEDITATE: String = "묵상"
const PROMPT_MEDITATE_FIRST: String = "묵상 · {stand} · {lasts} 동안 피해 +{pct}%"


static func prompt_meditate(first: bool) -> String:
	return PROMPT_MEDITATE_FIRST.format({"stand": span(Config.MEDITATE_TICKS), "lasts": span(Config.MEDITATE_ZEAL_TICKS), "pct": Config.MEDITATE_ZEAL_PCT}) if first else PROMPT_MEDITATE


const PROMPT_PRAY_SHORT: String = "기도 시작 · 신앙 {have}/{need}"
## Under the respawn countdown when a bag fell (● gameplay-design §2.6).
## Over it, or in its place: what took the most of him in the whole fight with a boss, where that is not what put him down (Player.worst). PROVISIONAL words.
const DEAD_WORST: String = "이 싸움에서는 %s %d번 맞아 가장 많이 다쳤습니다"
const DEAD_BAG: String = "재료·소모품의 절반을 전투불능이 된 자리에 떨어뜨렸습니다"
## The surface's evening (the world's first one says what the night does, in two notes), and the morning.
const DUSK_FIRST: String = "해가 집니다 · 밤에는 이단이 늘어납니다"
const NIGHT_JOINED: String = "밤입니다 · 이단이 늘어나 있습니다"
const DAWN_JOINED: String = "새벽입니다 · 아직 이단이 늘어나 있습니다"
const DUSK_SAFE: String = "제단 빛 안은 안전합니다"
const DUSK_SAFE_BELOW: String = "지상의 제단 빛 안은 밤에도 안전합니다"  # in a dungeon: there "제단" alone is the heretics' too. PROVISIONAL words
const DUSK: String = "해가 집니다"
const DAWN: String = "날이 밝았습니다"
## The morning's note, by what grew again outside (WildGrowth).
enum Grown { NONE, SOME, AFTER_RAIN, STONES, AFTER_LAMPS }
const DAWN_GROWN: Array[String] = ["", " · 들에 약초와 버섯이 다시 돋았습니다", " · 비를 맞고 들에 버섯이 무성합니다",
	" · 들에 돌이 다시 드러났습니다", " · 등을 모두 켠 다음 날이라 들에 약초와 버섯이 두 배로 돋았습니다"]
## A morning of fog brought a ring of mushrooms (WildGrowth.ring), `way` (px) from the player.
const RING_GREW: String = "안개 낀 아침, {way} 들에 버섯이 둥글게 돋았습니다"
## Deer cross the fields today (DeerHerd). PROVISIONAL words.
const DEER_PASS: String = "사슴 떼가 {way} 들을 지나갑니다 · 해 질 녘이면 떠납니다"
## A young one stayed behind (LostFawn): as it does, as he strokes it and it comes, as it waits for him, as it is with them again, as they are gone before
## that. PROVISIONAL words.
const FAWN_STAYED: String = "사슴 떼가 옮겨 간 자리에 새끼 하나가 남았습니다 · {way} 들"
const FAWN_COMES: String = "새끼 사슴이 따라옵니다 · 떼가 보이는 데까지 함께 가세요"
const FAWN_WAITS: String = "새끼 사슴이 멈춰서 기다립니다"
const FAWN_HOME: String = "새끼 사슴이 떼에 돌아갔습니다 · 오늘 이 떼는 다가가도 놀라지 않습니다"
const FAWN_GOES_ON: String = "사슴 떼가 들을 떠납니다 · 새끼 사슴이 그 뒤를 따라갑니다"
## A villager's word the day before (VillagerTalk.Visit.tells_of_deer). PROVISIONAL words.
const DEER_TOMORROW: String = "밤새 {way}에서 사슴 우는 소리가 났어요. 내일 해가 뜨면 떼가 그쪽 들로 들어오겠네요."
## Herbs came up in one that was left whole a day (WildGrowth.kept).
const FLOCK_DOWN: String = "{what} 돋은 들에 참새 떼가 내려앉았습니다 · {way}"
## The fireflies that lead him (FireflyNight). PROVISIONAL words.
const FIREFLIES: String = "반딧불이 모여듭니다 · {way}"
const RING_KEPT: String = "그대로 둔 버섯 고리 한가운데에 약초가 돋았습니다 · {way} 들"
## Herbs came up by the first dungeon's entrance, its heretic shrine broken (WildGrowth.by_entrance). PROVISIONAL words.
const ENTRANCE_HERBS: String = "이단의 제단이 부서진 뒤로 던전 입구 둘레에 약초가 돋습니다 · {way}"
## Ground taken back round a broken shrine (Reclaimed): the row while he stands by it, once the last ash is gone, and each morning something came up there.
## PROVISIONAL words.
const ASH_LEFT: String = "무너진 사당 둘레의 오염 {n}칸 남음 · 다 씻으면 터를 되찾습니다"
const RECLAIMED: String = "터를 되찾았습니다 · 아침마다 되찾은 터 하나에 약초나 버섯이 돋습니다"
const RECLAIMED_EVERY: String = "터를 되찾았습니다 · 아침마다 되찾은 터에 약초나 버섯이 돋습니다"  # from Reclaimed.ALL_TIER on
const RECLAIMED_GREW: String = "되찾은 터에 {what} 돋았습니다 · {way}"
const RECLAIMED_GREW_ON: String = "되찾은 터 {n}곳에 {what} 돋았습니다 · {way}"
## What a villager's tale brought this morning (VillageTales).
const TALE_NEW: Dictionary[StringName, String] = {
	&"farmer": "농부가 새 허수아비를 세우고 씨앗을 두었습니다 · {way} 밭", &"smith": "대장장이가 숫돌을 새로 놓았습니다 · {way} 대장간",
	&"miller": "방앗간 주인이 바람개비를 세웠습니다 · {way} 풍차", &"innkeeper": "여관 주인이 식탁에 오늘의 부탁을 적어 두었습니다 · {way} 여관",
}
## The pilgrims' road (PilgrimRoad, Pilgrim): the morning of a day he is due, with the way from the player to the nearest place for a lamp; at nightfall; a
## lamp set up. All (임시): who he is and what he tells is the world's story, for a person to settle.
const PILGRIM: String = "순례자"
const ROAD_FIRST: String = "오늘 밤 순례자가 지나갑니다 · {way} 길에 등불 기둥 {n}개를 세워 새벽까지 두면 찾아옵니다"
## A while after it, to who never had one. PROVISIONAL words.
const LANTERN_HOW: String = "등불 기둥은 작업대에서 널빤지와 돌로 만듭니다"
const ROAD_SHORT: String = "제단이 던전 입구에 가까워 오늘 밤 순례자가 걸어올 길이 없습니다"
const ROAD_WHOLE: String = "오늘 밤 순례자가 밝은 길로 옵니다 · 밝힌 길에는 적이 생기지 않습니다"
const ROAD_COMES: String = "순례자가 등불을 따라옵니다"
const ROAD_DARK: String = "길이 어두워 순례자가 다가오지 못합니다"
const ROAD_BARRED: String = "등불은 밝지만 제단까지 걸어올 길이 막혀 있습니다"
const ROAD_LATE: String = "길이 늦게 밝아져 오늘 밤 순례자는 지나갔습니다"
const ROAD_GIFT: String = "순례자가 제단 곁에 {item} 두고 떠났습니다"
const ROAD_SILVER: String = "은화 {n}닢을"  # in place of the item, on a night he has no lamp to thank for
const ROAD_LAMP: String = "순례길에 등불이 섰습니다 · 이 구간에 {n}개 남았습니다"
const ROAD_STRETCH: String = "순례길 한 구간이 밝아졌습니다"
## R124: a lamp of it was put out, which way from him and how it burns again; and it does, by somebody's hand. PROVISIONAL words.
const ROAD_OUT: String = "순례길의 등불이 꺼졌습니다 · {way} · 곁에서 {key}로 다시 켭니다"
const ROAD_RELIT: String = "순례길의 등불을 다시 켰습니다"
## What he tells: a line of his night's own first (mostly all that is heard of him in a night), then these in turn. Who he is (● 01-02, a person): one who walks
## till he finds an altar where all nine lamps burn. Each that comes is another, and has found it here.
const PILGRIM_TALES: Array[String] = [
	"등불을 보고 따라왔습니다. 아홉 등불이 모두 켜진 제단을 찾고 있었는데, 여기였군요.",
	"등불 아홉을 아홉 사람이 지킨다지요. 어느 등불을 지키십니까?",
	"발밑이 보이니 걸음이 빨라지더군요.",
	"불빛이 하나일 때는 별인 줄 알았습니다. 셋이 되니 길이더군요.",
	"등불 하나를 지나면 다음 등불이 보였습니다. 그래서 멈추지 않았습니다.",
	"걷다 보면 등불보다 등불을 세운 사람이 궁금해집니다.",
	"누가 이 등불을 세웠습니까? 멀리서 보고 따라왔습니다.",
]
const PILGRIM_LINES: Array[String] = ["아침까지만 곁에 있겠습니다.", "제단 빛은 따뜻하군요.", "길에서는 말할 사람이 없어서요."]
## The farmer on the day one is due, as long as none was led in yet.
const PILGRIM_TONIGHT: String = "오늘 밤 순례자가 지나간대요. 아홉 등불이 모두 켜진 제단을 찾아 걷는 분이래요."
## The altar's nine lamps (● 01-02, a person): the nine classes are an order, 아홉 등불, and each keeps one of them; the altar is where they come together. The
## farmer's on one of the first evenings ({own}: the hearer's class), and what he answers to who asks on: who is missing has not come yet, and till then the
## village keeps his lamp alight. Why they have not come is not settled, and no line may say it (a person's to tell).
const ORDER_LAMP: String = "아홉 등불 교단에서 오셨지요? 제단의 저 아홉 가운데 하나가 {own}의 등불이라면서요."
const ORDER_KEPT: String = "제단의 나머지 등불도 지킬 분이 있대요. 아직 안 오신 분의 것은 제가 기름을 채워 둡니다."
## The evening the village's lamps are lit by hand (LampEvening), PROVISIONAL words: F at one, as it begins and as each is lit, the last, and the farmer that day.
const LIGHT_LAMP: String = "등 켜기"
const LAMPS_OUT: String = "마을의 등을 켜는 저녁입니다 · 어두워지기 전에 모두 켜 주세요 {lit}/{all}"
const LAMPS_LIT: String = "마을의 등을 켰습니다 {lit}/{all}"
const LAMPS_ALL: String = "마을의 등을 모두 켰습니다 · 내일 아침 들에 약초와 버섯이 두 배로 돋습니다"
const LAMPS_TONIGHT: String = "오늘은 마을의 등을 손으로 켜는 날이에요. 해가 질 때 같이 켜 주시겠어요?"
## The same once the villagers go out too (LampHelp), and what the nearest says on the evening after which they will. PROVISIONAL words.
const LAMPS_TOGETHER: String = "오늘은 등을 켜는 날이에요. 저녁에 저희도 하나씩 켜러 나갈게요. 나머지를 부탁드려도 될까요?"
const LAMPS_PROMISE: String = "늘 혼자 도셨지요. 다음부터는 저희도 하나씩 켤게요."
const LAMPS_PROMISE_ALL: String = "늘 여러분끼리 도셨지요. 다음부터는 저희도 하나씩 켤게요."
## The day after somebody put out lamps of the pilgrims' road (LampNight): what the first villager met says of it. PROVISIONAL words.
const NIGHT_BY_HIM: String = "간밤에 순례길이 어두워졌다가 다시 환해지던데요. 켜고 오신 거죠?"  # a session: only to who lit one
const NIGHT_FELLED_BY_HIM: String = "등불을 끄고 다니던 이단을 쓰러뜨리셨다면서요. 고맙습니다."  # a session: only to who was by
const NIGHT_ENDED: Dictionary[LampNight.End, Array] = {
	LampNight.End.RELIT: [NIGHT_BY_HIM, "밤에 꺼진 등불을 다 다시 켜셨다면서요. 덕분에 길이 환했어요."],
	LampNight.End.DARK: ["간밤에 순례길 쪽이 캄캄했어요. 이단이 등불을 끄고 다녔나 봐요.", "순례길 등불이 밤새 꺼져 있었어요. 아침에 다시 켜진 걸 보니 마음이 놓이네요."],
	LampNight.End.FELLED: [NIGHT_FELLED_BY_HIM, "순례길 등불을 끄던 이단이 쓰러졌다고 들었어요. 애쓰셨어요."],
}
## A star falls (FallingStar), `way` (px) from the player.
const POT_TONIGHT: String = "오늘의 부탁을 모두 들어주었습니다 · 저녁에 제단 앞에 냄비가 걸립니다"
const POT_HANGS: String = "제단 앞에 냄비가 걸렸습니다 · 다가서면 수프 한 그릇, 곁에 {item}"
const POT_HANGS_BARE: String = "제단 앞에 냄비가 걸렸습니다 · 다가서면 수프 한 그릇"
const STAR_FALLS: String = "별똥별이 {way}으로 떨어집니다"
## The night many fall (StarShower), PROVISIONAL words: as each falls, with the ways so far; what lies there still; the farmer that day, at his first word.
const SHOWER_FALLS: String = "별이 쏟아집니다 · {ways}"
const SHOWER_LEFT: String = "떨어진 별이 {n}개 남았습니다 · 가까운 별은 {way}"
const SHOWER_DONE: String = "떨어진 별을 모두 찾았습니다"
## That evening again, once and on any map (Main._shower_words): at dusk, and to who reads it only by night; and the row under the line till the first falls.
const SHOWER_SOON: String = "오늘 밤 별이 쏟아집니다 · 밤이 되면 곧, 지상에서 보입니다"
const SHOWER_NOW: String = "별이 쏟아지는 밤입니다 · 지상에서 보입니다"
const HINT_SHOWER: String = "곧 별이 쏟아집니다 · 지상에서 기다려 보세요"
const SHOWER_TONIGHT: String = "오늘 밤에는 하늘이 맑겠어요. 별이 많이 떨어질 것 같으니 한번 올려다보세요."
## The farmer's word on the rare kinds the altar's light brought (VillagerTalk.Visit.tells_of_new_rare). PROVISIONAL words.
const NEW_RARE: String = "못 보던 발자국이 보여요. {beasts} 같아요. 아침에 따라가 보세요."
const NEW_RARE_TELL: String = "못 보던 발자국이 보여요. {beasts} 같아요. 아처 분께 알려 주세요."  # he is none, and another player is
const NEW_RARE_SEE: String = "못 보던 발자국이 보여요. {beasts} 같아요. 사냥은 아처만 하지만, 따라가면 구경은 하실 거예요."  # no archer here
const FEAST_TONIGHT: String = "주민들이 춤을 추러 제단 앞에 모입니다"
const LAST_EVENING: String = "오늘은 모두 제단 곁에 모입니다"  # LastEvening. PROVISIONAL words
## What a dancer says to who went round with them (DanceAlong). PROVISIONAL words.
const FEAST_ALONG: Dictionary[StringName, String] = {&"farmer": "한 바퀴 다 도셨네요! 발이 아주 가벼우세요.",
	&"innkeeper": "같이 도니까 더 좋네요. 한 바퀴 더 도실래요?", &"smith": "박자를 잘 맞추시는군요. 저보다 낫습니다.",
	&"miller": "빙글빙글 잘 도십니다. 풍차가 부러워하겠어요."}
## What a new character is told of the keys (FirstKeys), after each.
const KEYS_WALK: String = "걷기"
const KEYS_STRIKE: String = "공격"
const KEYS_DODGE: String = "대시로 피하기"
## A closed room (Shelter): the HUD's sign in one, what the first says, and what another lacks.
const SHELTER: String = "쉼터"
const FED: String = "든든함 {time}"
const SHELTER_FIRST: String = "쉼터입니다 · 문을 닫아 두면 체력이 천천히 찹니다"
const SHELTER_DARK: String = "막힌 방입니다 · 등불이나 횃불을 놓으면 쉼터가 됩니다"
const SHELTER_BY_WAY: String = "계단이나 입구 곁은 쉼터가 될 수 없습니다"
const SHELTER_BY_BOSS: String = "우두머리의 방 곁은 쉼터가 될 수 없습니다"
## The first rain of a game (Weather: it waters the crops).
const RAIN_FIRST: String = "비가 옵니다 · 심은 작물이 저절로 젖습니다"
## A dungeon reached the first time with no torch in the bag (● §3.0 R11: the merchant sells them).
const DARK_FIRST: String = "어둡습니다 · 횃불을 들거나 바닥에 놓으세요 (상인이 팝니다)"
## R92: a house of the oak village is due and something lies on its ground (Main._note_waiting_plots); by the plot's id.
const PLOT_WAITS: String = "{what} 터가 막혀 있습니다 · 터 곁에서 비켜서고 가방과 벽, 제단은 치우세요"
## The same for one plot when the map shows what it is (Village.in_the_way), with the way to it.
const PLOT_WAITS_FOR: Dictionary[StringName, String] = {
	&"bag": "{what} 터에 떨어진 가방이 있습니다 · 집으면 지어집니다 · {way}",
	&"altar": "제단이 {what} 터에 너무 가깝습니다 · 제단을 옮겨 주세요 · {way}",
	&"wall": "벽이나 문이 {what} 터를 가립니다 · 헐어 주세요 · {way}"}
## A house rose where things lay (Main._note_moved).
const DROPS_MOVED: String = "집터에 떨어져 있던 물건은 집 옆으로 옮겨 두었습니다"
const PLOTS: Dictionary[StringName, String] = {&"inn": "여관", &"smithy": "대장간", &"mill": "풍차", &"house_w": "집", &"house_e": "집",
	&"lamps1": "등불", &"lamps2": "등불", Belfry.PLOT: TOWER}
## The rare zone entered the first time (● game-concept §4: its rare creatures are the archer's).
const RARE_ZONE: String = "희귀 생물 구역 · {archer}만 사냥하거나 산 채로 잡습니다"
## Eight ways from east, clockwise on the screen (y grows south): the map's, which rules and messages count by, and the picture's, which is said (side).
const COMPASS: PackedStringArray = ["동쪽", "남동쪽", "남쪽", "남서쪽", "서쪽", "북서쪽", "북쪽", "북동쪽"]
## Where a bag on another map than the respawn's lies.
const BAG_MAPS: Dictionary[int, String] = {Config.MAP_SURFACE: "지상", Config.MAP_DUNGEON: "던전 안", Config.MAP_DUNGEON2: "타락한 던전 안",
	Config.MAP_DUNGEON3: "갈라진 땅 안"}
const BAG_NEAR: String = "바로 곁"


static func road_out(way: Vector2) -> String:
	return ROAD_OUT.format({"way": _compass(way), "key": GameSettings.action_label(&"interact")})


## The note for the plots `ids` that wait (each name once).
static func plot_waits(ids: Array[StringName]) -> String:
	var names: PackedStringArray = []
	for id: StringName in ids:
		var called: String = PLOTS.get(id, "")
		if not called.is_empty() and not names.has(called):
			names.append(called)
	return PLOT_WAITS.format({"what": " · ".join(names)})


## The note for plot `id` alone, kept down by `why` (Village.in_the_way), `way` (px) from him.
static func plot_waits_for(id: StringName, why: StringName, way: Vector2) -> String:
	if not PLOT_WAITS_FOR.has(why):
		return plot_waits([id] as Array[StringName])
	return PLOT_WAITS_FOR[why].format({"what": PLOTS.get(id, ""), "way": _compass(way)})


static func beast(kind: StringName) -> String:
	return BEASTS.get(kind, "")


static func beast_came(kind: StringName) -> String:
	return BEAST_CAME.format({"beast": josa(beast(kind), "이", "가")})


static func entry_shut(row: Dictionary) -> String:
	var what: StringName = row["what"]
	if row.has("after"):
		return ENTRY_AFTER.format({"tier": row["after"]})
	return ENTRY_NOT_YET.format({"tier": Creatures.tier_of(what)}) if row["unit"] == "creature" else ENTRY_SHUT


## `hunts`: to an archer. `hunter_about`: to somebody else, and another player is one.
static func new_rare(kinds: Array[StringName], hunts: bool = true, hunter_about: bool = false) -> String:
	return (NEW_RARE if hunts else NEW_RARE_TELL if hunter_about else NEW_RARE_SEE).format({"beasts": "하고 ".join(kinds.map(beast))})


static func dawn(grown: Grown) -> String:
	return DAWN + DAWN_GROWN[grown]


## The evening's pot (EveningPot) with its crystal `id`. PROVISIONAL words.
static func pot_hangs(id: StringName) -> String:
	return POT_HANGS.format({"item": item(id)})


## What the pilgrim left: crystal `id`, or `silver`.
static func road_gift(id: StringName, silver: int = 0) -> String:
	return ROAD_GIFT.format({"item": ROAD_SILVER.format({"n": silver}) if silver > 0 else josa(item(id), "을", "를")})


## The morning's word on the road: `n` lamps are wanted, the nearest `way` (px) from the player; `known`: some stretch is lit already.
static func road_wants(way: Vector2, n: int, known: bool) -> String:
	if n <= 0 or known:
		return ROAD_WHOLE
	return ROAD_FIRST.format({"n": n, "way": _compass(way)})


## What the pilgrim says as his line number `said` on his visit number `visit`.
static func pilgrim_line(visit: int, said: int) -> String:
	return PILGRIM_TALES[visit % PILGRIM_TALES.size()] if said == 0 else PILGRIM_LINES[(visit + said) % PILGRIM_LINES.size()]


static func ring_grew(way: Vector2) -> String:
	return RING_GREW.format({"way": _compass(way)})


static func fireflies_gather(way: Vector2) -> String:
	return FIREFLIES.format({"way": _compass(way)})


## `herbs`, `mushrooms`: which of the two stand there.
static func flock_down(way: Vector2, herbs: bool, mushrooms: bool) -> String:
	return FLOCK_DOWN.format({"what": "약초와 버섯이" if herbs and mushrooms else ("버섯이" if mushrooms else "약초가"), "way": _compass(way)})


## `from`: RigData.Dir's order (DeerHerd.side_of).
static func deer_tomorrow(from: int) -> String:
	return DEER_TOMORROW.format({"way": _compass(PlayerSim.facing_vector(from))})


static func deer_pass(way: Vector2) -> String:
	return DEER_PASS.format({"way": _compass(way)})


static func fawn_stayed(way: Vector2) -> String:
	return FAWN_STAYED.format({"way": _compass(way)})


static func tale_new(id: StringName, way: Vector2) -> String:
	return TALE_NEW[id].format({"way": _compass(way)})


static func entrance_herbs(way: Vector2) -> String:
	return ENTRANCE_HERBS.format({"way": _compass(way)})


static func reclaimed(every: bool) -> String:
	return RECLAIMED_EVERY if every else RECLAIMED


## `all`: the broken shrines on `land` where it came up; `way`: to the first of them.
static func reclaimed_grew(land: WorldData, all: Array[Vector2i], way: Vector2) -> String:
	var there: Array[Vector2i] = Reclaimed.lying_by(land, all)
	var herbs: bool = there.any(func(c: Vector2i) -> bool: return WildGrowth.HEART_OF.has(WorldItems.gatherable_at(land, c)))
	var mushrooms: bool = there.any(func(c: Vector2i) -> bool: return WildGrowth.RING_OF.has(WorldItems.gatherable_at(land, c)))
	var ways: PackedStringArray = []
	for by: Vector2i in all:
		var side: String = _compass(way + Vector2(by - all[0]) * Config.TILE)
		if not ways.has(side):
			ways.append(side)
	return (RECLAIMED_GREW if all.size() == 1 else RECLAIMED_GREW_ON).format({"n": all.size(), "way": ", ".join(ways),
		"what": "약초와 버섯이" if herbs and mushrooms else "버섯이" if mushrooms else "약초가"})


static func ring_kept(way: Vector2) -> String:
	return RING_KEPT.format({"way": _compass(way)})


static func star_falls(way: Vector2) -> String:
	return STAR_FALLS.format({"way": _compass(way)})


## The many of a night so far, `ways` (px from the player) in the order they fell: each side once.
static func shower_falls(ways: Array) -> String:
	var said: PackedStringArray = []
	for way: Vector2 in ways:
		if not said.has(_compass(way)):
			said.append(_compass(way))
	return SHOWER_FALLS.format({"ways": ", ".join(said)})


## The village's lamps on their evening: `lit` of `all`; `first`: it only begins, or he only comes up to it.
static func lamps(lit: int, all: int, first: bool) -> String:
	if lit >= all:
		return LAMPS_ALL
	return (LAMPS_OUT if first else LAMPS_LIT).format({"lit": lit, "all": all})


static func shower_left(n: int, way: Vector2) -> String:
	return SHOWER_LEFT.format({"n": n, "way": _compass(way)}) if n > 0 else SHOWER_DONE


static func _compass(way: Vector2) -> String:
	return side(Procession.compass(way))


## The word for the map's `way` of COMPASS: where the picture shows it.
static func side(way: int) -> String:
	return COMPASS[MapCam.now.side(way)]


## The respawned player's bag: `way` of COMPASS and `tiles` away on the same map (way < 0: on map `map`; tiles 0: right there).
static func bag_dropped(way: int, tiles: int, map: int = Config.MAP_SURFACE) -> String:
	return "떨어뜨린 가방 · %s · %s 되찾습니다" % [bag_where(way, tiles, map), with_key(GameSettings.action_label(&"interact"))]


static func bag_where(way: int, tiles: int, map: int) -> String:
	return BAG_MAPS.get(map, "") if way < 0 else (BAG_NEAR if tiles <= 1 else "%s %d칸" % [side(way), tiles])


## Playtest together-7 (v21): a player in the room: its character's name, else its class (a game without a named character).
static func member_name(name: String, class_id: String) -> String:
	return name if not name.is_empty() else class_name_of(class_id)


static func room_joined(name: String, class_id: String) -> String:
	return "%s 님이 들어왔습니다" % cut_to(member_name(name, class_id), ROOM_NAME_MAX_W)


## What word `note` of map `map` with number `n` reads here; `friend`: whose doing it was (friend_name), "" for one's own.
static func told(note: int, n: int, map: int, friend: String = "") -> String:
	var words: String = TOLD_FRIEND[note] if not friend.is_empty() and TOLD_FRIEND.has(note) else TOLD[note]
	if note == NetProtocol.Note.DEN_QUIET and n == 0:
		words = DENS_QUIET
	elif note == NetProtocol.Note.SHRINE_CRIES and map == Config.MAP_DUNGEON:
		words = ALTAR_CRIES
	elif note == NetProtocol.Note.AMBUSHED and AMBUSHED_BY.has(map) and n >= 1 and n <= AMBUSHED_BY[map].size():
		words = AMBUSHED_BY[map][n - 1]
	elif note == NetProtocol.Note.AMBUSH_MORE:
		words = AMBUSH_MORE.get(Ambush.ring_of(n), "")
		n = Ambush.silver_of(map, n)
	elif note == NetProtocol.Note.TOMB_WARNED and friend.is_empty() and Tomb.warned_of(n) in range(1, TOMB_INSIDE.size() + 1):
		words = TOMB_INSIDE[Tomb.warned_of(n) - 1]
	return words.format({"who": friend, "held": TOMB_HELD[clampi(Tomb.warned_of(n), 0, TOMB_HELD.size() - 1)], "boss": BOSS_NAMES[WorldProgress.call_on(map)],
		"class": class_name_of(Config.CLASSES[clampi(n, 0, Config.CLASSES.size() - 1)]), "way": side(n), "n": n,
		"at": bag_where(posmod(n, COMPASS.size()), n / COMPASS.size(), map)})


## Of the empty tomb: what `n` crystals do and which go (`due`: Element.spare; {}: he has only `have`).
static func tomb_offer(n: int, due: Dictionary[StringName, int], have: int) -> String:
	if due.is_empty():
		return TOMB_SHORT.format({"n": n, "have": have})
	return TOMB_OFFER.format({"n": n, "which": crystals(due)})


## Which crystals go, and how many of each (Element.spare).
static func crystals(due: Dictionary[StringName, int]) -> String:
	var which: PackedStringArray = []
	for id: StringName in Element.CRYSTALS:
		if due.has(id):
			which.append("%s %d" % [ELEMENTS[Element.ALL[Element.CRYSTALS.find(id)]], due[id]])
	return " · ".join(which)


static func friend_name(name: String, class_id: String) -> String:
	return cut_to(member_name(name, class_id), ROOM_NAME_MAX_W)


static func room_left(name: String, class_id: String) -> String:
	return "%s 님이 나갔습니다" % cut_to(member_name(name, class_id), ROOM_NAME_MAX_W)


## The pause menu's line for a player in the room: its name and class ("fern · 아처"; the class alone without a name), "(나)" for this machine's.
## By what name of deeds `deed` it goes comes last, without the metal: the name is the character's, whatever weapon he has now (Vow).
static func room_line(name: String, class_id: String, me: bool, deed: StringName = &"") -> String:
	var rest: String = class_name_of(class_id)
	if VOWS.has(deed):
		rest += " · %s %s" % [VOWS[deed], item(Combat.class_weapon(class_id))]
	if me:
		rest += " (나)"
	if name.is_empty():
		return rest
	rest = " · " + rest
	if ROOM_LINE_MAX_W - UiText.width(rest) < mini(UiText.width(name), ROOM_NAME_LEAST_W):
		rest = rest.replace(" · ", "·")  # the longest deed and weapon there is: room for the name's first letters
	return cut_to(name, mini(ROOM_NAME_MAX_W, ROOM_LINE_MAX_W - UiText.width(rest))) + rest  # R85


## Others in the room gained a name of deeds: `of` has [character's name, class, name of deeds] of each. One line, however many they are.
static func others_named(of: Array) -> String:
	if of.is_empty():
		return ""
	var first: Array = of[0]
	var name: String = first[0]
	var class_id: String = first[1]
	var deed: StringName = first[2]
	var who: String = friend_name(name, class_id)
	if of.size() > 1:
		return OTHERS_NAMED.format({"who": who, "n": of.size()})
	var weapon: StringName = Vow.iron(class_id) if Config.FIRST_NAMES.has(deed) else Vow.silver(class_id)
	return OTHER_NAMED.format({"who": who, "weapon": item_of_deed(weapon, 0, deed, class_id)})


## R85 (사람이 정함: the room's list checked with three and more): a name in the pause menu's room list is cut to this width (px, UiText;
## 12 Hangul syllables) so nine long names stay beside the buttons on the 480 px screen (a 32-syllable one made a 384 px line).
const ROOM_NAME_MAX_W: int = 120
## IMPL (px): what a row leaves of a name at the least: four letters and CUT_MARK.
const ROOM_NAME_LEAST_W: int = 50
## And the whole line to this one: with a name of deeds behind it a long name has less.
const ROOM_LINE_MAX_W: int = 216
const CUT_MARK: String = "…"


## `text` cut to at most `w` px (UiText), its end CUT_MARK when cut.
static func cut_to(text: String, w: int) -> String:
	if UiText.width(text) <= w:
		return text
	var n: int = text.length()
	while n > 1 and UiText.width(text.left(n) + CUT_MARK) > w:
		n -= 1
	return text.left(n) + CUT_MARK


## Another player on this map went down, said by its class (Main reads it from the Player, which has no name; v21's room names are only in
## the join and leave notes and the pause menu).
## `can_help`: the local player is up (down or dead itself, only who fell: it cannot go to raise anyone); `afar`: its key 3 raises too.
static func friend_down(class_id: String, can_help: bool = true, afar: bool = false) -> String:
	if not can_help:
		return "%s 전투불능" % class_name_of(class_id)
	if afar:
		return "%s 전투불능 · 곁에서 %s 길게, 멀리서는 %s %s으로 일으키세요" % [class_name_of(class_id), josa(GameSettings.action_label(&"interact"), "을", "를"),
			GameSettings.action_label(&"skill_3"), skill(Skills.ROSE_WINDOW)]
	return "%s 전투불능 · 곁에서 %s 길게 눌러 일으키세요" % [class_name_of(class_id), josa(GameSettings.action_label(&"interact"), "을", "를")]


## The down screen's second line: a light over him is about to get him up (○: nothing of F then, which held gives up), somebody holds F beside him
## (`rising`: whose the bar "소생" is), alone on the map, or with someone who could come.
static func down_line(alone: bool, light: bool = false, rising: bool = false) -> String:
	return DOWN_LIGHT if light else DOWN_RISING if rising else DOWN_ALONE if alone else DOWN_HELP


## The rare zone's note.
static func rare_zone() -> String:
	return RARE_ZONE.format(CLASSES)


## playtest2 base-6: the prompt beside a station: what Tab opens, by the station's name (its icon item's: Crafting.station_icon).
const STATION_PROMPT: String = "제작 · %s"


## `repairs`: how many pieces the player has that are worth a repair there (Gear.to_repair; an anvil's alone). `fresh`: how many of its rows are new to him
## (FreshRows), said in place of them, till he has looked: both would be too long, and so would the first word with it.
## `day`: the relic bench has a vow of the day to be taken (Main._prompt_at).
static func station_prompt(kind: StringName, repairs: int = 0, fresh: int = 0, day: bool = false) -> String:
	if fresh > 0:
		return item(Crafting.station_icon(kind)) + new_recipes(fresh)
	if day:
		return item(Crafting.station_icon(kind)) + " · " + DAY_ROW
	return STATION_PROMPT % item(Crafting.station_icon(kind)) + (to_mend(repairs) if kind == Crafting.ANVIL else "")


## After a station's name, and after the count of the rows its window does not show ("" = none).
static func new_recipes(n: int) -> String:
	return " · 새 제작법 %d" % n if n > 0 else ""


## The dungeons by name (the third's: 임시, docs/design/life-third.md).
const BELOW: Dictionary[int, String] = {Config.MAP_DUNGEON: "던전", Config.MAP_DUNGEON2: "타락한 던전", Config.MAP_DUNGEON3: "갈라진 땅"}


## The way to map `to`. `repairs`: as station_prompt's, told before a dungeon: gear is mended up here (docs/design/gear.md, ○). `bottle`: the healing potion he
## takes along as a rule and has none of (Loadout.out_of; empty: he has), said in place of them: both would reach into the skill row. It holds nobody back.
static func way_prompt(to: int, repairs: int = 0, bottle: StringName = &"") -> String:
	if to == Config.MAP_SURFACE:
		return "지상으로"
	if not bottle.is_empty():
		return "%s · %s 없음" % ["던전으로" if to == Config.MAP_DUNGEON else BELOW[to], item(bottle)]
	return BELOW[to] + "으로" + to_mend(repairs)


const MEND: String = "모루 수리: "


## The note of gear `id` with what the anvil takes for it (held / needed, as its row's materials read) in place of "모루에서 고칩니다.", its last words.
## The rare armour's either hide is a hide, as those words have it: with both named it is a row longer.
static func mend_note(id: StringName, i: Crafting.Ingredient, have: int) -> String:
	return "%s%s%s %d/%d" % [item_note(id).get_slice("모루에서 ", 0), MEND, ingredient(i) if i.others.is_empty() else "가죽", have, i.count]


static func to_mend(repairs: int) -> String:
	return " · 고칠 것 %d" % repairs if repairs > 0 else ""


## The next step's words with the facts they name.
static func next_step(text: String, have: int = 0, need: int = 0) -> String:
	return text.format({"have": have, "need": need, "gate": side(Aim.Sector.SOUTH)})


## `digger`: another player is the miner (else the merchant alone has iron for who is none). `way`: the dungeon's side of him (COMPASS; "": not said).
static func next_anvil(have: int, need: int, miner: bool = false, digger: bool = true, way: String = "") -> String:
	if miner:
		return NEXT_ANVIL_MINER.format({"have": have, "need": need, "side": way + " " if not way.is_empty() else ""})
	if not digger:
		return NEXT_ANVIL_BOUGHT.format({"have": have, "need": need, "from": ore_bought(&"ore_iron")})
	return next_step(NEXT_ANVIL, have, need)


## `bought`: before the anvil stands.
static func next_weapon(weapon: StringName, bought: bool = false) -> String:
	return (NEXT_WEAPON_BOUGHT if bought else NEXT_WEAPON).format({"item": item(weapon)})


## The leader's line. `way`: as next_anvil's; `deep`: down there, the side his room lies on.
static func next_leader(way: String = "", deep: String = "") -> String:
	return NEXT_LEADER.format({"where": DUNGEON_WAY.format({"way": way}) if not way.is_empty() else DEEP_WAY.format({"way": deep}) if not deep.is_empty() \
		else IN_THE_DEEP})


static func next_herbs(have: int, need: int) -> String:
	return NEXT_HERBS.format(_mist()).format({"have": have, "need": need})


static func hint_herbs() -> String:
	return HINT_HERBS.format(_mist())


static func hint_herbs_too() -> String:
	return HINT_HERBS_TOO.format(_mist())


static func _mist() -> Dictionary:
	return {"mist": skill(Skills.HEALING_MIST), "herb": item(Config.HERBALIST_MATERIAL_ITEM),
		"key": GameSettings.action_label(&"skill_signature")}


## `minutes` till the merchant has it again (-1: not known here).
static func hint_back_in(minutes: int) -> String:
	return HINT_BACK_IN.format({"when": back_when(minutes)})


static func back_when(minutes: int) -> String:
	return "%d분 뒤" % minutes if minutes >= 0 else HINT_BACK_LATER


## The way down that opens with the altar's first raise (Whence.By.SEALED).
const WHENCE_SEALED: String = "타락한 던전 · 먼저 제단을 {tier}단계로"


## Where input `i`, which a recipe is short of, is to be had (Whence).
static func whence(i: Crafting.Ingredient, by: Whence.By, minutes: int) -> String:
	var how: String = comes_from(i.item)
	match by:
		Whence.By.MERCHANT:
			how = ore_bought(i.item)
		Whence.By.MERCHANT_LATER:
			how = BACK_IN.format({"when": back_when(minutes)})
		Whence.By.SEALED:
			how = WHENCE_SEALED.format({"tier": Config.ENTRANCE2_TIER})
	return "%s: %s" % [ingredient(i), how] if not how.is_empty() else ""


## The sentence of material `id`'s own card that says where it comes from: its note's first, a meadow mushroom's own words.
static func comes_from(id: StringName) -> String:
	var text: String = item_does(id) if Config.MUSHROOMS.has(id) else item_note(id)
	var at: int = text.find(". ")
	return text.substr(0, at + 1) if at >= 0 else text


static func hold_out(lack: StringName) -> String:
	if lack == Main.LACK_DODGE:
		return LACKS_DODGE.format({"dash": with_key(GameSettings.action_label(&"dash"))})
	if lack == Config.HERBALIST_MATERIAL_ITEM:
		return LACKS_HERBS.format(_mist()).format({"need": Main.LEADER_HERBS})
	return LACKS_ARMOR if lack == &"armor_t1" else LACKS_POTIONS.format({"price": Shop.price_of(lack)})


static func get_out() -> String:
	return GET_OUT.format({"key": Hud.key_tag(GameSettings.action_label(&"dash"))})


static func ore_bought(ore: StringName) -> String:
	return ORE_BOUGHT.format({"price": Shop.price_of(ore)})


## What silver is to be had for, said the first time it is short: `id` from his own bag, or (empty) what lies outside of the lanes he still buys
## today (`outside`; "": none of them).
static func sells_how(id: StringName, outside: Array[StringName] = [&"herb", &"wood"]) -> String:
	if id.is_empty():
		var things: PackedStringArray = []
		for lane: StringName in outside:
			things.append(SELLS_OUTSIDE[lane])
		if things.is_empty():
			return ""
		var last: String = josa(things[-1], "을", "를")
		return SELLS_NONE.format({"things": last if things.size() == 1 else josa(things[0], "이나 ", "나 ") + last, "price": Shop.pays_for(&"log")})
	return SELLS_HOW.format({"item": josa(item(id), "을", "를"), "price": Shop.pays_for(id)})


static func still_buys(lane: StringName, left: int) -> String:
	return (STILL_BUYS if left > 0 else SOLD_TODAY).format({"lane": LANES[lane], "left": left})


## `text` (a NEXT_INPUT line) for input `of` of station `what`.
static func next_input(text: String, what: StringName, of: String, have: int, need: int, from: String = "") -> String:
	return text.format({"what": item(what), "of": of, "have": have, "need": need, "from": from})


## A station made and still in the bag: put it down (`village`: outside the start village; `green`: on that village's green).
static func next_place(what: StringName, village: bool, green: bool = false) -> String:
	return (NEXT_PLACE_GREEN if green else NEXT_PLACE if village else NEXT_PLACE_OPEN).format({"what": josa(item(what), "을", "를"), "green": green_side()})


static func next_place_bench_green() -> String:
	return NEXT_PLACE_BENCH_GREEN.format({"green": green_side()})


## The green lies south of the river village's plaza on the map.
static func green_side() -> String:
	return side(Aim.Sector.SOUTH)


static func next_enter2(way: Vector2i) -> String:
	return NEXT_ENTER2.format({"side": entrance2_side(way)})


static func next_demon() -> String:
	return NEXT_DEMON.format({"name": BOSS_DEMON})


static func next_enter(map: int, way: Vector2i) -> String:
	return NEXT_ENTER3.format({"side": entrance2_side(way)}) if map == Config.MAP_DUNGEON3 else next_enter2(way)
# --- end playtest: guide ---------------------------------------------------------------------------------------------------------

## 2-3: the effects on the HUD (EffectMarks.Kind): the name, and what it does ({n} = the percent it has now).
const EFFECTS: Dictionary[int, Array] = {
	EffectMarks.Kind.BUFF: ["기운", "걸음 +{n}%"], EffectMarks.Kind.POISON: ["독", "체력이 줄어듦"],
	EffectMarks.Kind.WARD: ["수호", "받는 피해 -{n}%"], EffectMarks.Kind.ZEAL: ["열정", "주는 피해 +{n}%"],
}


static func effect(kind: int) -> String:
	var row: Array = EFFECTS.get(kind, ["", ""])
	return row[0]


static func effect_does(kind: int, n: int) -> String:
	var row: Array = EFFECTS.get(kind, ["", ""])
	var text: String = row[1]
	return text.format({"n": n})


## 2-3 (● R79): the altar went up to tier `tier`.
static func altar_raised(tier: int) -> String:
	return "제단이 %d단계가 되었습니다 · 빛이 %d칸까지 닿습니다" % [tier, Config.ALTAR_TIER_RADIUS_TILES[tier]]


## R83 (the human picked the 12-11 report's dungeon2-10): the altar reached its top tier, the slice's last goal.
const ALTAR_TOP: String = "제단이 가장 높은 단계에 올랐습니다 · 이 판의 목표를 모두 이뤘습니다"


## 2-3 (● R79): `cells` corrupted tiles of the new light and its edge went clean.
static func altar_cleansed(cells: int) -> String:
	return "새 빛이 오염된 땅 %d칸을 씻어 냈습니다" % cells


## 2-3 (● R79): what the silver armour does, said when it is first put on.
const STEADY_DOES: String = " · 오염 웅덩이에 움찔하지 않습니다 (피해는 받습니다)"
const STEADY_ARMOR_NOTE: String = "은 갑옷" + STEADY_DOES
const FIRE_COAT_DOES: String = " · 불에도 걸음이 안 멈춥니다 (피해는 받습니다)"  # Config.FIRE_ARMOR's coat; the pool he knows from the silver it was


## ● R116: what an armour of Config.DASH_ARMOR does, said when it is first put on.
static func dash_armor_note(id: StringName) -> String:
	return "%s · 대시 스태미나가 %d에서 %d로 줄어듭니다" % [item(id), Config.DASH_STAMINA, Config.DASH_ARMOR[id]]


## What a hat does (Config.HATS_HANDS, HATS_SHOT, FIRE_ARMOR), said when it is first put on: what the one before it did not.
static func hat_note(id: StringName) -> String:
	if Config.FIRE_ARMOR.has(id):
		return item(id) + " · 불에 데어도 하던 일이 끊기지 않습니다"
	return item(id) + (" · 날아오는 것에 맞아도 하던 일이 끊기지 않습니다" if Config.HATS_SHOT.has(id) else " · 마시거나 일으키다 맞아도 끊기지 않습니다")

# --- playtest: milestones (12-11: the boss, the relics, the altar's lead and the prayer said in words) ---------------------------
## The altar reached the tier that opens the second entrance (● R75): where it is from the altar (for whom the next step's line does not say it), and what
## waits there, said by itself a little later (Main._note_opened). The third's is a PROVISIONAL word.
const ENTRANCE2_OPEN: String = "{side}에 타락한 던전이 열렸습니다"
const ENTRANCE3_OPEN: String = "{side}의 땅이 갈라졌습니다"
const ENTRANCE2_HOLDS: String = "성자의 성유물이 타락한 던전에 있습니다"
const ENTRANCE3_HOLDS: String = "가장 깊은 곳의 성유물이 갈라진 땅에 있습니다"  # 임시, as the two names
const VILLAGE_UNDRAWN: String = "이 버전에는 이 마을의 그림이 없어 집이 보이지 않습니다"
## Named elites (temporary names, 사람에게 물을 것): each kind's first trick and its other one (Config.HERETIC_TRICKS), at most 8 syllables (HeadName).
const TRICKS: Dictionary[StringName, Array] = {
	&"knife": ["두 번 베는 칼", "물러서는 칼"], &"crossbow": ["세 발 쏘는 활", "넓은 활"], &"firebomb": ["두 개의 불", "불의 고리"],
	&"flagellant": ["두 번의 돌진", "피의 서약"], &"priest": ["여럿을 덮는 손", "일으키는 기도"], &"hound": ["두 번의 이빨", "우두머리"],
	&"bloated": ["넓은 웅덩이", "흩어지는 몸"], &"root": ["세 갈래 침", "숨는 뿌리"],
	&"horned": ["두 번 내려찍기"], &"shadow": ["두 번 나타남"], &"scorcher": ["엇갈린 불길"]}  # 임시, and each has the one
## The talents (Talents), each named after the trick it is. ○ words.
const TALENT_DOES: Array[String] = ["", "예고를 대시로 피하면 첫 타격이 보통 적을 멈춥니다.",
	"쓰러뜨리면 {tiles}칸 안의 보통 적이 {cower} 움츠립니다.", "내 {pools}칸 안의 웅덩이가 두 배로 빨리 마릅니다(보스 빼고).", "웅덩이 {pools}칸 안이면 적이 나를 절반 거리에서 봅니다.",
	"내 {drag}칸 안의 화살과 침이 느려집니다(보스 빼고).", "{marks}칸 안 정예가 있는 쪽을 알려 줍니다."]
## And what the piece's own card has the room to add.
const TALENT_MORE: Array[String] = ["", " 기본 공격만, {slip} 안에. 쓰러지면 곁의 적이 멈춥니다.", " 기본 공격만, 적마다 한 번.", "", "", "", ""]
## The rune stones (RuneStone), by number: the word for one in a piece, what it does there. ○ words.
const STONES: Array[String] = ["", "버팀"]
const STONE_DOES: Array[String] = ["", "두 번에 한 번만 닳습니다."]
const STONE_IN: Array[String] = ["", "버팀: 반만 닳음"]
## Which of two pieces it is set into (Gear.to_enchant), as CUTS_HELD and CUTS_HOLD.
const SETS_HELD: String = "손에 쥔 것에 박습니다."
const SETS_HOLD: String = "손에 쥐면 그것에 박습니다."
## A name's gleam (Vow.gleams). ○ words.
const GLEAM_ROW: String = "이름 벼리기"
const GLEAM_DOES: String = "맞힐 때 튀는 조각의 빛깔만 바뀝니다. 세지지 않습니다."
const GLEAM_DOES_SHORT: String = "튀는 조각의 빛깔만 바뀝니다."
const GLEAM_ON: String = "지금 붙은 이름 '{name}'의 빛깔입니다."
const TALENT_STAYS: String = "부서져도 남습니다."
## Silver forged anew (Crafting.Recipe.forges): what goes along, and which of two it is (as ENCHANTS_HELD and ENCHANTS_HOLD). PROVISIONAL words.
const FORGE_KEEPS: PackedStringArray = ["{what} 그대로 남습니다.", "{what} 남습니다."]  # the first that has the room
const FORGE_PARTS: PackedStringArray = ["원소", "재능", "룬석"]
const FORGES_HELD: String = "손에 쥔 것을 벼립니다."
const FORGES_HOLD: String = "손에 쥐면 그것을 벼립니다."
const TALENT_ROW: String = "재능 · %s"
const TALENT_ROW_W: int = 55
const TALENT_GOES: String = "{name} 대신 새깁니다."
## Which of two pieces it is cut into (Gear.to_enchant), as ENCHANTS_HELD and ENCHANTS_HOLD; over a talent that goes, the material's own name says it.
const CUTS_HELD: String = "손에 쥔 것에 새깁니다."
const CUTS_HOLD: String = "손에 쥐면 그것에 새깁니다."
const CUTS_INTO: Dictionary[StringName, String] = {&"held": "손에 쥔 %s", &"worn": "입은 %s", &"bag": "가방의 %s"}
const TALENT_COUNT_SHORT: String = "정예 {kind} {n}/{need}"  # while the row under the next step's line says what for
const TALENT_TILL: String = " · 다 채우면 재능이 열립니다"
const TALENT_COUNT: String = TALENT_COUNT_SHORT + TALENT_TILL
const TALENT_OPEN: String = "{kind}의 재능 둘이 열렸습니다 · 모루에서 은 {part}에 새기세요"
const TALENT_KINDS: Dictionary[StringName, String] = {&"hound": "타락한 개", &"bloated": "부푼 자", &"root": "뿌리 아가리"}


static func gleam_on(id: StringName) -> String:
	return GLEAM_ON.format({"name": VOWS.get(id, "")})


static func talent(rune: int) -> String:
	return TRICKS[Talents.kind_of(rune)][(rune - 1) % 2]


static func talent_does(rune: int, whole: bool = false) -> String:
	return (TALENT_DOES[rune] + (TALENT_MORE[rune] if whole else "")).format({"tiles": roundi(Config.TALENT_COWER_PX / Config.TILE),
		"drag": roundi(Config.TALENT_DRAG_PX / Config.TILE), "pools": roundi(Config.TALENT_POOL_PX / Config.TILE), "marks": Config.TALENT_MARKS_TILES, "cower": span(Config.TALENT_COWER_TICKS), "slip": "%.1f초" % (float(Config.TALENT_SLIP_TICKS) / Config.NET_TICK_RATE)})


## What is cut into `s`, for its card ("": nothing, or nothing this build knows).
static func talent_of(s: ItemStack) -> String:
	return TALENT_ROW % talent(s.rune) if Talents.fits(s.id, s.rune) else ""


## The piece `s` of `inv` a talent is cut into, by where he has it.
static func cuts_into(s: ItemStack, inv: Inventory) -> String:
	return CUTS_INTO[&"held" if s == inv.stack_at(inv.selected) else &"worn" if Gear.wearing(inv).has(s) else &"bag"] % item(Element.plain(s.id))


static func talent_goes(rune: int) -> String:
	return TALENT_GOES.format({"name": talent(rune)})


## The `n`th elite of `kind` fell.
static func talent_count(kind: StringName, n: int, short: bool = false) -> String:
	return (TALENT_OPEN if n >= Config.TALENT_ELITES else TALENT_COUNT_SHORT if short else TALENT_COUNT).format({"kind": TALENT_KINDS[kind], "n": n, "need": Config.TALENT_ELITES, "part": talent_part(kind)})


## The part of the silver gear a kind's talents go into.
static func talent_part(kind: StringName) -> String:
	var part: int = Talents.PART_OF[Talents.KINDS.find(kind)]
	return "무기" if part < 0 else PARTS[Gear.PARTS[part]]


## A relic came into the bag: what it is for (Hud._watch_relics), and why a click with one in hand does nothing.
const RELIC_GOT: Dictionary[StringName, String] = {
	Config.BOSS_RELIC: "성유물을 얻었습니다 · 성물 제작대에서 제단을 1단계로 올리세요",
	Config.SAINT_RELIC: "성자의 성유물을 얻었습니다 · 성물 제작대에서 제단을 2단계로 올리세요",
	Config.DEMON_RELIC: "가장 깊은 곳의 성유물 · 성물 제작대에서 제단을 3단계로 올리세요",  # 임시 이름. With "을 얻었습니다" it is too wide
}
const RELIC_FELL: String = "가방이 가득 차 성유물이 바닥에 떨어졌습니다"
## The thief's trial (--test-thief): his name, what the screen says all the while, what he is told at the start and on his empty skill slots, how his
## run fills, and the word over his head when a blow broke it.
const THIEF: String = "시프"
const TRIAL: String = "시험 판 · 저장하지 않습니다"
## R130, in the list of worlds: one that has not the village a new world gets.
const OLD_VILLAGE: String = "옛 마을"
const THIEF_START: String = "시프: 맞힐수록 연계가 쌓여 피해가 오르고, 맞으면 끊깁니다"
const THIEF_SKILLS: Dictionary[StringName, String] = {&"slip_behind": "파고들기", &"flurry": "연속 베기", &"finisher": "마무리 일격",
	&"shadow_chain": "그림자 잇기", &"shed_skin": "허물벗기"}
const THIEF_INFO: Dictionary[StringName, String] = {
	&"slip_behind": "마우스 가까운 적의 뒤로 파고들어 피해 {damage}. 가는 동안 다치지 않습니다.",
	&"flurry": "선 자리에서 앞을 {cuts}번 벱니다. 한 번에 피해 {damage}.",
	&"finisher": "앞의 적 하나를 내리쳐 피해 {damage}~{damage_most}. 쓰러뜨리면 쓴 연계가 돌아옵니다.",
	&"shadow_chain": "그림자가 마우스 가까운 적부터 {link_px} 안의 다음 적으로 다섯까지 이어 벱니다. 피해 {damage}~{damage_most}, 뒤로 갈수록 깊습니다. 베는 동안 다치지 않습니다.",
	&"shed_skin": "{husk_ticks} 동안 맞는 첫 공격을 허물이 대신 맞습니다. 연계가 끊기지 않고, 곁의 적이 멈칫합니다. 불과 독, 웅덩이는 막지 못합니다.",
}
## His blades (● game-concept §3: 쌍검), ITEMS' and ITEM_INFO's way.
const THIEF_ITEMS: Dictionary[StringName, String] = {&"dagger": "쌍검", &"dagger_t1": "철 쌍검", &"dagger_t2": "은 쌍검", &"dagger_t3": "셋째 쌍검"}
const THIEF_ITEM_INFO: Dictionary[StringName, Array] = {
	&"dagger": ["앞을 짧고 빠르게 벱니다.", "시프가 처음 드는 무기"],
	&"dagger_t1": ["피해가 {base}의 {t1}%입니다.", "시프의 무기 스킬에 쓰입니다. 모루에서 고칩니다."],
	&"dagger_t2": ["피해가 {base}의 두 배입니다.", "시프의 무기 스킬에 쓰입니다. 모루에서 고칩니다."],
	&"dagger_t3": ["피해가 {base}의 2.5배이고, 맞히면 곁의 불 하나를 끕니다.", "시프의 무기 스킬에 쓰입니다. 모루에서 고칩니다."],
}
const THIEF_SPENDS: String = "연계 %d부터 쓸 수 있고 모두 씁니다"
const THIEF_RUN_NAME: String = "연계"
const THIEF_RUN: String = "연계 · 맞히면 +{blade}(대시 뒤 +{dash}). {most}이면 피해 +{pct}%, 맞으면 0"
const THIEF_RUN_BROKEN: String = "연계 끊김"
## His husk took a blow (Feel.shed).
const THIEF_SHED: String = "허물이 맞음"
## Dashed through a blow (Feel.near_miss).
const NEAR_MISS: String = "비켰다"
## His hat kept on what he was at (Feel.hat_held).
const HAT_HELD: String = "버텼다"
const RELIC_USE: String = "성물 제작대에서 씁니다"
## playtest2 dungeon2-q6: where the bench the first relic needs is made (an anvil recipe, Config.STATION_RECIPES), said under its goal (one
## line would run over the effects' words).
const RELIC_BENCH_HOW: Dictionary[StringName, String] = {Config.BOSS_RELIC: "성물 제작대는 모루에서 구리·철 주괴와 널빤지로 만듭니다",
	Config.SAINT_RELIC: "성물 제작대는 모루에서 구리·철 주괴와 널빤지로 만듭니다",
	Config.DEMON_RELIC: "성물 제작대는 모루에서 구리·철 주괴와 널빤지로 만듭니다"}
## The procession (Procession; 임시 글).
const PROCESSION_COMES: String = "제단의 {way} 사당에서 불빛이 움직입니다 · 밤에 이단의 행렬이 옵니다"
const PROCESSION_PRAYS: String = "이단의 행렬이 제단의 {way}에서 기도합니다 · 끝나면 땅이 오염됩니다"
const PROCESSION_STOPPED: String = "이단의 행렬이 멈췄습니다 · 땅은 무사합니다"
const PROCESSION_DONE: String = "기도가 끝나 제단의 {way} 땅이 오염됐습니다 · 정화로 되돌립니다"
const PROCESSION_NONE: String = "이단의 행렬은 오지 않았습니다"
## The chapel (Chapel; 임시 글).
const PRIEST: String = "사제"
const CHAPEL_SEEN: String = "이단들이 등을 돌리고 기도합니다 · 끝나기 전에 사제를 쓰러뜨리세요"
const CHAPEL_BROKEN: String = "기도가 끊겨 남은 이단들이 비틀거립니다"
const CHAPEL_DONE: String = "기도가 끝나 이단들이 보호막을 둘렀습니다"
## The elite of the day has fallen (DayMark; 임시 글), to who was told of it.
const DAY_MARK_FELL: String = "결정을 지녔다던 적이 쓰러졌습니다"
## The last one of a fight runs for help (Runner; 임시 글).
const RUNNER_RUNS: String = "하나가 알리러 뛰어갑니다 · 닿기 전에 쓰러뜨리세요"
const RUNNER_CAUGHT: String = "아무도 부르지 못했습니다"
const RUNNER_CAME: String = "불려 온 이단들이 이쪽으로 옵니다"
## Who carries the day's load through the first dungeon (Hauler; 임시 글).
const HAULER_RUNS: String = "짐을 진 자가 달아납니다 · 땅을 파고 숨기 전에 잡으세요"
const HAULER_FAR: String = "짐을 진 자가 달아납니다 · {at}"
const HAULER_CAUGHT: String = "짐이 바닥에 쏟아졌습니다"
const HAULER_GONE: String = "짐을 진 자를 놓쳤습니다 · 날이 바뀌면 다시 지나갑니다"
## The quiet thing of the day (DayFind; 임시 글): what the pilgrim's load is called, and what is said once the lantern burns.
const FIND_LOAD: String = "순례자의 짐"
const FIND_LIT: String = "등불이 켜졌습니다 · 오늘은 이 방에서 적이 나오지 않습니다"
## The sealed tomb (Tomb; 임시 글): what F does at it before and after the first press, what is said.
const PROMPT_TOMB: Array[String] = ["봉인된 무덤", "무덤 열기"]
const TOMB_WARNED: String = "안에서 개 떼가 긁는 소리가 납니다 · 열면 이길 때까지 닫히지 않습니다"
## Brought back, others are in it (Config.TOMB_TURNS from the second on).
const TOMB_INSIDE: Array[String] = ["안에서 부푼 것들이 뒤척입니다 · 열면 이길 때까지 닫히지 않습니다",
	"안에서 뿌리가 뻗고 개 떼가 긁습니다 · 열면 이길 때까지 닫히지 않습니다"]
## The same on the others' screens: who pressed, and who is in it (by its turn), for they choose together.
const TOMB_FRIEND: String = "{who} 님이 무덤을 열려고 합니다 · 안에 {held}"
const TOMB_HELD: Array[String] = ["개 떼", "부푼 것들", "뿌리와 개 떼"]
const TOMB_OPENED: String = "촛불이 꺼지고 땅이 흔들립니다"
const TOMB_WON: String = "뿌리가 말라 무덤이 비었습니다 · 무덤 앞에 부장품이 있습니다"
## The empty one (Main._offer_tomb): what F does before and after the first press; what the crystals do, and which of his go; too few; done.
const PROMPT_TOMB_EMPTY: Array[String] = ["빈 무덤", "결정 묻기"]
const TOMB_OFFER: String = "결정 {n}개를 묻으면 마른 뿌리가 되살아납니다 · {which}"
const TOMB_SHORT: String = "빈 무덤입니다 · 결정 {n}개를 묻으면 뿌리가 되살아납니다 ({have}/{n})"
const TOMB_RENEWED: String = "마른 뿌리가 되살아나 무덤이 다시 닫혔습니다"
const TOMB_OPEN: String = "무덤의 뿌리를 쓰러뜨려야 끝납니다"
## An ambush was sprung (Ambush; 임시 글).
const AMBUSHED: String = "발소리가 다가옵니다"
## By dungeon, those of its other orders (Config.AMBUSH_OTHERS): who comes first.
const AMBUSHED_BY: Dictionary[int, Array] = {
	Config.MAP_DUNGEON: ["중얼거리는 소리가 다가옵니다", "타는 냄새가 다가옵니다"],
	Config.MAP_DUNGEON2: ["발밑에서 뿌리가 꿈틀거립니다", "젖은 발소리가 다가옵니다"],
	Config.MAP_DUNGEON3: ["벽에서 그림자가 길어집니다", "뜨거운 바람이 불어옵니다"]}
const AMBUSH_BEATEN: String = "발소리가 그쳤습니다"
## The ring it leaves in the second dungeon, by Ambush.Ring (임시 글; none: nothing is said).
const AMBUSH_MORE: Dictionary[int, String] = {Ambush.Ring.OPEN: "발자국을 밟으면 한 물결이 더 옵니다 · 은광석 {n}개", Ambush.Ring.PROMISED: "곧 다음 물결이 옵니다",
	Ambush.Ring.APART: "모두 방 안에 있어야 다음 물결이 옵니다"}
## The first growl of an elite hound on its way within hearing (Roamers; 임시 글).
const PACK_ROAMS: String = "으르렁거리는 소리가 돌아다닙니다"
## ● R124 (MixedDay; 임시 글): which heretics are among the corrupted of the second dungeon today, said by the way down to it.
const MIXED: Dictionary[StringName, String] = {
	&"knife": "오늘은 타락한 던전에 칼을 든 이단이 섞여 있습니다", &"crossbow": "오늘은 타락한 던전에 석궁을 든 이단이 섞여 있습니다",
	&"firebomb": "오늘은 타락한 던전에 불을 던지는 이단이 섞여 있습니다", &"flagellant": "오늘은 타락한 던전에 달려드는 이단이 섞여 있습니다",
	&"priest": "오늘은 타락한 던전에 이단의 사제가 섞여 있습니다"}
## Who most of those in the first dungeon are today (DayPair; 임시 글), said by the way down to it.
const PAIRS: Dictionary[StringName, String] = {
	&"priest_flagellant": "오늘은 던전에 이단의 사제와 달려드는 이단이 많습니다", &"firebomb_flagellant": "오늘은 던전에 불을 던지는 이단과 달려드는 이단이 많습니다",
	&"knife_firebomb": "오늘은 던전에 칼을 든 이단과 불을 던지는 이단이 많습니다", &"knife_crossbow": "오늘은 던전에 칼과 석궁을 든 이단이 많습니다",
	&"crossbow_priest": "오늘은 던전에 석궁을 든 이단과 이단의 사제가 많습니다"}
## A shrine was struck: who keep it rise (ShrineWatch; 임시 글); the heretics' altar in the first dungeon.
const SHRINE_CRIES: String = "사당이 울부짖습니다 · 지키는 자가 서 있는 동안은 단단합니다"
const ALTAR_CRIES: String = "제단이 울부짖습니다 · 지키는 자가 서 있는 동안은 단단합니다"
## The leader of such a pack has seen somebody and howls (Roamers; 임시 글).
const PACK_HOWLS: String = "대장이 울부짖습니다 · 뒤에서 무리가 더 옵니다"
## It fell: the way to the room its pack came from; one of those rooms purified, and the last of them (Roamers; 임시 글).
const PACK_DEN: String = "무리의 굴: {at} · 그 방의 바닥을 정화하면 다시 나오지 않습니다"
const DEN_QUIET: String = "무리의 굴이 조용해졌습니다 · 남은 굴 {n}곳"
const DENS_QUIET: String = "마지막 굴이 영영 조용해졌습니다 · 이제 무리는 오지 않습니다"
## The rock was struck for the first time near the buried room (BuriedRoom; 임시 글).
const WALL_RINGS: String = "벽 안쪽이 울립니다"
## The first breath of the second dungeon's ground in view (Breath; 임시 글).
const GROUND_BREATHES: String = "땅이 숨을 쉽니다. 정화한 자리는 조용합니다"
## The first lava that runs over in view (LavaSpill; 임시 글).
const LAVA_SPILLS: String = "용암이 넘칩니다. 적도 데고, 얼리면 넘치지 않습니다"
## The first root that swallowed its spit (Gulp; 임시 글).
const ROOT_GULPED: String = "침이 찬 입을 때리면 제 침을 삼킵니다 · 뱉는 때는 일정합니다"
## The first bloated one that a root's spit burst (Config.SPIT_BURSTS_BLOATED; 임시 글).
const SPIT_BURST: String = "뿌리의 침이 부푼 자를 터뜨립니다 · 그를 사이에 두고 서 보세요"
## What an arena has said to those on its map (Arena.told).
const TOLD: Dictionary[int, String] = {NetProtocol.Note.AMBUSHED: AMBUSHED, NetProtocol.Note.AMBUSH_BEATEN: AMBUSH_BEATEN,
	NetProtocol.Note.TOMB_WARNED: TOMB_WARNED, NetProtocol.Note.TOMB_OPENED: TOMB_OPENED, NetProtocol.Note.TOMB_WON: TOMB_WON,
	NetProtocol.Note.RUNNER_RUNS: RUNNER_RUNS, NetProtocol.Note.RUNNER_CAUGHT: RUNNER_CAUGHT, NetProtocol.Note.RUNNER_CAME: RUNNER_CAME,
	NetProtocol.Note.MEAL_REFUSED: REFUSED_ANY, NetProtocol.Note.CAME_TO_NOTHING: REFUSED_ANY,
	NetProtocol.Note.CALL_STANDS: CALL_STANDS, NetProtocol.Note.CALL_PAID: CALL_PAID, NetProtocol.Note.CALL_REFUSED: CALL_REFUSED,
	NetProtocol.Note.CALL_WON: CALL_WON, NetProtocol.Note.CALL_SHARE_LEFT: CALL_SHARE_LEFT,
	NetProtocol.Note.CHAPEL_SEEN: CHAPEL_SEEN, NetProtocol.Note.CHAPEL_BROKEN: CHAPEL_BROKEN, NetProtocol.Note.CHAPEL_DONE: CHAPEL_DONE,
	NetProtocol.Note.PROCESSION_COMES: PROCESSION_COMES, NetProtocol.Note.PROCESSION_PRAYS: PROCESSION_PRAYS,
	NetProtocol.Note.PROCESSION_STOPPED: PROCESSION_STOPPED, NetProtocol.Note.PROCESSION_DONE: PROCESSION_DONE, NetProtocol.Note.PROCESSION_NONE: PROCESSION_NONE,
	NetProtocol.Note.DAY_MARK_FELL: DAY_MARK_FELL, NetProtocol.Note.PACK_HOWLS: PACK_HOWLS,
	NetProtocol.Note.HAULER_RUNS: HAULER_RUNS, NetProtocol.Note.HAULER_CAUGHT: HAULER_CAUGHT, NetProtocol.Note.HAULER_GONE: HAULER_GONE,
	NetProtocol.Note.PACK_DEN: PACK_DEN, NetProtocol.Note.DEN_QUIET: DEN_QUIET,
	NetProtocol.Note.DEER_PASS: DEER_PASS, NetProtocol.Note.SHRINE_CRIES: SHRINE_CRIES,
	NetProtocol.Note.AMBUSH_MORE: "",  # by what has become of the ring: AMBUSH_MORE
	NetProtocol.Note.LAMPS_NIGHT: ROAD_RELIT,  # never shown: a villager says how it was (NIGHT_ENDED)
	NetProtocol.Note.FIRST_FIELD: FIELD_RIPE,  # never shown by it: each machine says it when he may be called (Main._step_first_field)
	NetProtocol.Note.FELLED: "전투불능이 되었습니다"}  # never shown: down() says it
## Those of them that come at him or his place, with something still to be done about it (Hud.warn).
const TOLD_WARNS: Array[int] = [NetProtocol.Note.AMBUSHED, NetProtocol.Note.TOMB_WARNED, NetProtocol.Note.TOMB_OPENED, NetProtocol.Note.RUNNER_RUNS,
	NetProtocol.Note.RUNNER_CAME, NetProtocol.Note.CHAPEL_SEEN, NetProtocol.Note.CHAPEL_DONE, NetProtocol.Note.PROCESSION_COMES, NetProtocol.Note.PROCESSION_PRAYS,
	NetProtocol.Note.PACK_HOWLS, NetProtocol.Note.HAULER_RUNS, NetProtocol.Note.SHRINE_CRIES]
## What each of these makes an end of: the note that told him what to do about it goes as this one comes (Main._on_told).
const TOLD_ENDS: Dictionary[int, int] = {NetProtocol.Note.AMBUSH_BEATEN: NetProtocol.Note.AMBUSHED, NetProtocol.Note.AMBUSHED: NetProtocol.Note.AMBUSH_MORE,
	NetProtocol.Note.AMBUSH_MORE: NetProtocol.Note.AMBUSH_MORE,
	NetProtocol.Note.TOMB_OPENED: NetProtocol.Note.TOMB_WARNED, NetProtocol.Note.TOMB_WON: NetProtocol.Note.TOMB_OPENED,
	NetProtocol.Note.RUNNER_CAUGHT: NetProtocol.Note.RUNNER_RUNS, NetProtocol.Note.RUNNER_CAME: NetProtocol.Note.RUNNER_RUNS,
	NetProtocol.Note.CHAPEL_BROKEN: NetProtocol.Note.CHAPEL_SEEN, NetProtocol.Note.CHAPEL_DONE: NetProtocol.Note.CHAPEL_SEEN,
	NetProtocol.Note.PROCESSION_PRAYS: NetProtocol.Note.PROCESSION_COMES, NetProtocol.Note.PROCESSION_NONE: NetProtocol.Note.PROCESSION_COMES,
	NetProtocol.Note.PROCESSION_STOPPED: NetProtocol.Note.PROCESSION_PRAYS, NetProtocol.Note.PROCESSION_DONE: NetProtocol.Note.PROCESSION_PRAYS,
	NetProtocol.Note.HAULER_CAUGHT: NetProtocol.Note.HAULER_RUNS, NetProtocol.Note.HAULER_GONE: NetProtocol.Note.HAULER_RUNS,
	NetProtocol.Note.PACK_DEN: NetProtocol.Note.PACK_HOWLS}
## Those whose number is a player's slot, as the others read them.
const TOLD_FRIEND: Dictionary[int, String] = {NetProtocol.Note.TOMB_WARNED: TOMB_FRIEND, NetProtocol.Note.CALL_STANDS: CALL_FRIEND,
	NetProtocol.Note.CALL_PAID: CALL_PAID_FRIEND}
## A boss fell; went back to its room and got its strength back (its HP full again); the first pillar of a fight came down.
const BOSS_NAMES: Dictionary[StringName, String] = {Config.CALL_LEADER: "이단의 지도자", Config.CALL_SAINT: "타락한 성자",
	Config.CALL_DEMON: BOSS_DEMON}
const BOSS_FELL: String = "이단의 지도자가 쓰러졌습니다"
const SAINT_FELL: String = "타락한 성자가 쓰러졌습니다 · 먼 입구의 오염이 멈춥니다"
const DEMON_FELL: String = "등불을 삼킨 자가 쓰러졌습니다"  # 임시 이름
const BOSS_RESET: String = "{boss}가 방으로 돌아가 힘을 되찾았습니다"
## It wakes with more than one on its map, or another comes as it fights (임시 글; docs/design/spine.md 7): how many, and its HP against a lone player's.
const BOSS_GROWN: String = "사람이 {n}이라 {boss}의 체력이 {times}배입니다"
const PEOPLE: PackedStringArray = ["하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟", "아홉"]
const PILLAR_DEBRIS: String = "기둥이 무너지면 둘레의 우두머리와 사람에게 잔해가 떨어집니다"
## The first time in a fight the saint stands on a pool (● R77: the blows on him are cut to {n}%), and what to do (two lines).
const SAINT_WARDED_NOTE: String = "성자가 웅덩이 위에 있으면 받는 피해가 {n}%입니다"
const SAINT_WARDED_HOW: String = "끌어내거나 성수로 웅덩이를 지우세요"
## The group prayer (● R45): its gather to everyone on the surface (the cleric's own words: its F would stop it), the turn under the
## prompt (yours, another's), and how it ended (a participant's, another's), stopped, or no one joined (the cleric meditates). Its
## notes stay right of the HUD's lamps grid (tests/test_text.gd).
const PRAYER_OPENS: String = "인도자가 기도를 엽니다 · 원 안에서 {f} ({gather})"
const PRAYER_OPENED: String = "기도를 열었습니다 · 동료를 기다립니다 ({gather})"
const PRAYER_ANSWER: String = "{keys} 답하세요"
const PRAYER_TURN_OF: String = "{who} 차례"
const PRAYER_DONE: String = "등잔 {lit}/{n} · 열정 +{pct}%"
const PRAYER_DONE_NO_FAITH: String = "등잔 {lit}/{n} · 신앙이 모자라 열정은 없습니다"
const PRAYER_DONE_OTHERS: String = "기도가 끝났습니다 · 등잔 {lit}/{n}"
const PRAYER_STOPPED: String = "기도가 멈췄습니다"
const PRAYER_NOBODY: String = "아무도 참여하지 않아 묵상합니다"
const PRAYER_NOBODY_OTHERS: String = "아무도 참여하지 않아 인도자가 묵상합니다"
const PRAYER_NOBODY_ENDED: String = "아무도 참여하지 않아 기도가 끝났습니다"  # he may not meditate now (its zeal is on him still, he walks)


## Where the second entrance is from the altar (`way`: tiles), as a note.
static func entrance2_open(way: Vector2i) -> String:
	return ENTRANCE2_OPEN.format({"side": entrance2_side(way)})


static func entrance_open(map: int, way: Vector2i) -> String:
	return ENTRANCE3_OPEN.format({"side": entrance2_side(way)}) if map == Config.MAP_DUNGEON3 else entrance2_open(way)


## PROVISIONAL: up to this many tiles away it is near by (somewhat more than the picture shows).
const ENTRANCE2_NEAR: float = 24.0


static func entrance2_side(way: Vector2i) -> String:
	return "%s %s" % [_compass(Vector2(way)), "가까운 곳" if is_near2(way) else "먼 곳"]


static func is_near2(way: Vector2i) -> bool:
	return Vector2(way).length() <= ENTRANCE2_NEAR


static func fell(who: StringName) -> String:
	return DEMON_FELL if who == BossSim.DEMON else SAINT_FELL if who == BossSim.SAINT else BOSS_FELL


## The boss (`who`) went home and is whole again.
static func boss_reset(who: StringName) -> String:
	return BOSS_RESET.format({"boss": boss(who)})


## The boss (`who`) fights `n` players, `times` as strong as for one.
static func boss_grown(who: StringName, n: int, times: float) -> String:
	return BOSS_GROWN.format({"boss": boss(who), "n": PEOPLE[clampi(n, 1, PEOPLE.size()) - 1], "times": "%.1f" % times})


## The saint's ward, once a fight (its pool's cut of the blows).
static func saint_warded_note() -> String:
	return SAINT_WARDED_NOTE.format({"n": roundi(Config.BOSS2["pool_damage_pct"])})


## A prayer's gather, to the cleric who opened it (`cleric`) or to everyone else on the surface.
static func prayer_opens(cleric: bool) -> String:
	return (PRAYER_OPENED if cleric else PRAYER_OPENS).format({"f": facts()["f"], "gather": span(Config.PRAYER_GATHER_TICKS)})


## The words under the prompt on your own turn: the four move keys as the settings have them.
static func prayer_answer() -> String:
	if Pad.on:
		return PRAYER_ANSWER.format({"keys": with_key(Pad.STICK)})
	var keys: PackedStringArray = []
	var short: bool = true
	for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		keys.append(GameSettings.action_label(action))
		short = short and keys[-1].length() == 1
	return PRAYER_ANSWER.format({"keys": with_key(("" if short else " ").join(keys))})


## Another's turn: its class.
static func prayer_turn_of(class_id: String) -> String:
	return PRAYER_TURN_OF.format({"who": class_name_of(class_id)})


## How a prayer ended (Prayer.Result `r`) for one who was in it at the end (`member`) or not.
static func prayer_done(r: Prayer.Result, member: bool) -> String:
	var said: Dictionary = {"lit": r.lit, "n": Config.PRAYER_TURNS, "pct": r.zeal_pct}
	if not member:
		return PRAYER_DONE_OTHERS.format(said)
	return (PRAYER_DONE if r.zeal_pct > 0 else PRAYER_DONE_NO_FAITH).format(said)


## 2-3 (● gameplay-design §8 R73 table): the fifteen skills' names (Skills.ALL ids).
const SKILLS: Dictionary[StringName, String] = {
	&"taunt": "도발", &"piercing_arrow": "꿰뚫는 화살", &"heal": "치유", &"ground_slam": "땅 울리기", &"potion_throw": "약제 투척",
	&"crushing_blow": "내려치기", &"fan_shot": "부채 사격", &"holy_burst": "성광 폭발", &"heavy_strike": "내리찍기", &"sweep": "휩쓸기",
	&"guardian_oath": "수호의 맹세", &"arrow_rain": "화살비", &"blessing": "축복", &"rockfall": "낙석", &"healing_mist": "회복 안개",
}

## The choice skills' (slot 3, Config.CHOICE_ROWS; PROVISIONAL, docs/design/combat.md §3: every name is a working one).
const CHOICE_SKILLS: Dictionary[StringName, String] = {&"judgement": "심판의 검", &"upheaval": "대지 융기", &"spirit_herd": "숲의 영혼들",
	&"night_forest": "하룻밤 숲", &"bulwark": "빛의 성벽", &"star_rain": "별비", &"evening_bell": "저녁 종", &"rose_window": "장미창",
	&"bright_vein": "빛나는 광맥", &"moon_caps": "달버섯"}

## 2-3: what the HUD says over the skill row when a skill key is refused (Skills.WHY_* and the throw's Potions.WHY_*; the two that
## share a string with a Skills one, full hp and no arena, are the Skills keys). Skills.WHY_RESOURCE names the class meter (RESOURCES:
## the meters' ○ names in gameplay-design §2.2 R42, the herbalist's herbs).
const SKILL_REFUSALS: Dictionary[String, String] = {
	Skills.WHY_LOCKED: "잠긴 칸", Skills.WHY_SHUT: "컬렉션을 더 채우면 열립니다", Skills.WHY_NO_LIGHT: "제단 빛 안에서 바꿉니다", Skills.WHY_NO_MARK: "먼저 적을 맞히세요", Skills.WHY_LATER: "아직 없음", Skills.WHY_NO_SKILL: "스킬 없음", Skills.WHY_NO_WEAPON: "무기를 손에 드세요",
	Skills.WHY_DOWN: "전투불능", Skills.WHY_DEAD: "죽음", Skills.WHY_CARRYING: "제단을 든 채", Skills.WHY_PANEL: "창이 열림",
	Skills.WHY_BUSY: "동작 중", Skills.WHY_COOLDOWN: "재사용 대기", Skills.WHY_NO_ALLY: "마우스를 나나 동료에게 대세요",
	Skills.WHY_ALLY_FAR: "동료가 너무 멈", Skills.WHY_ALLY_DOWN: "전투불능 동료에게는 쓸 수 없음",
	Skills.WHY_FULL_HP: "체력 가득", Skills.WHY_NO_ARENA: "쓸 수 없음", Skills.WHY_BROKEN: "무기가 부서짐", Skills.WHY_PRAYING: "기도 중",
	Skills.WHY_CUT: "맞아서 끊김 · 다시 쓸 수 있음",  # playtest2 dungeon2-q5
	Skills.WHY_NO_FOE: "겨눈 곳에 적이 없음", Skills.WHY_NO_ROOM: "적의 뒤로 갈 길이 없음", Skills.WHY_NONE_IN_REACH: "닿는 적이 없음",
	Potions.WHY_NOT_POTION: "던질 물약을 손에 드세요", Potions.WHY_HERBALIST: "약초사만", Potions.WHY_GONE: "물약 없음", Potions.WHY_NO_HEAL: "회복 물약 없음",
	Potions.WHY_NOT_UP: "전투불능", Potions.WHY_STRONGER: "더 센 효과 중", Potions.WHY_NOT_DRINKABLE: "마실 수 없음",
}
## PROVISIONAL (docs/design/combat.md): the throw refused with no potion in the bag at all, as it is for a new herbalist until he has been to the merchant.
const SKILL_NO_POTION: String = "물약 없음 · 상인이 팝니다"
const RESOURCES: Dictionary[String, String] = {
	"paladin": "신념", "archer": "집중", "cleric": "신앙", "miner": "지구력", "herbalist": "회복 약초",
}
const SKILL_REFUSED_ANY: String = "쓸 수 없음"


static func skill(id: StringName) -> String:
	return SKILLS.get(id, CHOICE_SKILLS.get(id, THIEF_SKILLS.get(id, String(id))))


## PROVISIONAL (docs/design/combat.md): Space without the stamina for a dash, as skill_refusal says it of a class's meter.
const DASH_REFUSED: String = "스태미나 부족"


## The line over the down bars: `by` = Player.felled_by.
static func down(by: StringName, seconds: int) -> String:
	return (FELLED_BY[by] + " " if FELLED_BY.has(by) else "") + DOWN % seconds


## The HUD's words for a skill key of class `class_id` refused for `why` (never the English log string).
static func skill_refusal(why: String, class_id: String) -> String:
	if why == Skills.WHY_RESOURCE:
		return (THIEF_RUN_NAME if class_id == Thief.ID else RESOURCES.get(class_id, "자원")) + " 부족"
	return SKILL_REFUSALS.get(why, SKILL_REFUSED_ANY)


# --- 2-3: the refusals ----------------------------------------------------------------------------------------------------

## What the HUD says when a key or a click is refused (Hud.refuse), by the reason's log string. One row per string: several files say
## the same one (GDScript takes a key once), then the first file's constant stands here. "<class> only" is worked out (refusal), so
## those constants have no row. tests/test_text.gd walks every WHY_* constant of the game.
const REFUSALS: Dictionary[String, String] = {
	# The player itself (Skills, Prayer, Capture, SessionHost).
	Skills.WHY_DOWN: "전투불능입니다", Skills.WHY_DEAD: "죽어 있습니다", Capture.WHY_NOT_UP: "전투불능입니다",
	Skills.WHY_PANEL: "창을 먼저 닫으세요", Skills.WHY_BUSY: "하던 동작이 끝나면 누르세요", SessionHost.WHY_BUSY: "하던 동작이 끝나면 누르세요",
	Skills.WHY_PRAYING: "기도 중입니다 · {f} 키로 나갑니다", Skills.WHY_NO_ARENA: "지금은 쓸 수 없습니다",
	# The bag, the ground, picking up and putting down (WorldItems, Gear).
	WorldItems.WHY_OUTSIDE: "지도 밖입니다", WorldItems.WHY_REACH: "너무 멉니다", WorldItems.WHY_NOTHING: "여기에는 아무것도 없습니다",
	WorldItems.WHY_FULL: "가방이 가득 찼습니다", WorldItems.WHY_EMPTY: "빈 칸입니다", WorldItems.WHY_NOT_TOOL: "클릭으로 쓰는 물건이 아닙니다",
	WorldItems.WHY_BLOCKED: "막혀 있습니다", TorchThrow.WHY_IN_THE_WAY: "사이가 막혀 던질 수 없습니다", WorldItems.WHY_TOO_MANY: "바닥에 떨어진 것이 너무 많습니다",
	WorldItems.WHY_BAD_ITEM: "모르는 물건입니다", WorldItems.WHY_BAD_SLOT: "없는 칸입니다", WorldItems.WHY_BAD_COUNT: "수가 맞지 않습니다",
	WorldItems.WHY_NOT_OPEN: "빈 바닥이 아닙니다", WorldItems.WHY_NOT_PLACEABLE: "놓을 수 있는 물건이 아닙니다",
	WorldItems.WHY_PORTAL: "길목에서는 주울 수 없습니다", WorldItems.WHY_NOT_PORTAL: "다른 곳으로 가는 길이 없습니다",
	WorldItems.WHY_SEALED: "봉인되어 있습니다 · 제단을 {tier}단계로 올리세요", WorldItems.WHY_WRONG_MAP: "방금 다른 곳으로 옮겨 왔습니다",
	WorldItems.WHY_LOADING: "아직 불러오는 중입니다", WorldItems.WHY_NOTHING_TO_DROP: "떨어뜨릴 것이 없습니다",
	WorldItems.WHY_NO_ROOM: "둘레에 내려놓을 자리가 없습니다", WorldItems.WHY_BODY: "누가 서 있습니다",
	WorldItems.WHY_BOSS_HOME: "쓰러진 방 주인의 자리입니다 · 비워 두세요",
	WorldItems.WHY_TOO_CLOSE: "같은 것이 너무 가까이 있습니다", WorldItems.WHY_RESERVED: "사람이 나타나는 자리입니다",
	WorldItems.WHY_WORN: "닳은 장비는 내려놓을 수 없습니다", WorldItems.WHY_CUT_IN: "재능이나 룬석이 든 장비는 내려놓을 수 없습니다", SessionHost.WHY_SLOT_CHANGED: "가방이 방금 바뀌었습니다 · 다시 누르세요",
	# playtest: interact (craft-2)
	WorldItems.WHY_SELF: "한 칸 물러서서 놓으세요", WorldItems.WHY_VILLAGE: "마을의 길과 집에는 놓을 수 없습니다 · 빈 풀밭에 놓으세요",
	Gear.WHY_NOT_ARMOR: "입는 것이 아닙니다", Gear.WHY_NO_ARMOR: "입은 것이 없습니다", Gear.WHY_BROKEN: "부서졌습니다 · 모루에서 고치세요",
	# The altar (AltarMove, Prayer).
	AltarMove.WHY_NO_ALTAR: "제단이 없습니다", AltarMove.WHY_SURFACE: "제단은 지상에만 둡니다",
	AltarMove.WHY_CARRYING: "제단을 든 채로는 할 수 없습니다", AltarMove.WHY_NOT_OPEN: "제단을 놓을 빈 땅이 아닙니다",
	AltarMove.WHY_CORRUPTED: "오염된 땅입니다 · 먼저 정화하세요", AltarMove.WHY_GROWING: "자라는 것이 있습니다",
	AltarMove.WHY_SLOTS: "제단 둘레에 설 자리가 모자랍니다", AltarMove.WHY_WALLED_IN: "제단 둘레가 벽에 갇힙니다",
	AltarMove.WHY_HERETIC: "제단 빛이 닿을 곳에 이단이 있습니다", AltarMove.WHY_LIGHT_CORRUPTED: "제단 빛이 닿을 곳이 오염되어 있습니다",
	AltarMove.WHY_HOLD: "{f} 키를 더 길게 누르세요", AltarMove.WHY_NOT_CARRYING: "들고 있는 제단이 없습니다",
	Prayer.WHY_SURFACE: "제단은 지상에 있습니다", Prayer.WHY_NO_ALTAR: "누가 제단을 옮기는 중입니다",
	Prayer.WHY_OUTSIDE: "제단에 더 가까이 가세요", Prayer.WHY_MOVING: "멈춰 서서 누르세요",
	Prayer.WHY_REVIVE: "전투불능 동료가 먼저입니다 · {f} 키를 길게", Prayer.WHY_RUNNING: "이미 기도가 시작되었습니다",
	Prayer.WHY_NO_PRAYER: "참여할 기도가 없습니다", Prayer.WHY_JOINED: "이미 기도하고 있습니다",
	Prayer.WHY_CLOSED: "차례가 시작되어 끼어들 수 없습니다", Prayer.WHY_FULL: "기도할 자리가 다 찼습니다",
	Prayer.WHY_ZEAL: "열정이 남아 있습니다 · 끝나면 다시 하세요", Prayer.WHY_FAITH: "신앙이 모자랍니다 · {faith} 필요 · 치유나 성광 폭발로 찹니다",
	Prayer.WHY_COMBAT: "싸우는 중이거나 방금 다쳤습니다 · 잠시 뒤에 하세요", Prayer.WHY_MEDITATING: "이미 묵상하고 있습니다",
	Prayer.WHY_MEDITATED_AT: "누가 묵상하고 있습니다 · 끝나면 드세요",
	Prayer.WHY_NOBODY: "아무도 참여하지 않았습니다", Prayer.WHY_NOT_PRAYING: "기도 중이 아닙니다",
	Prayer.WHY_OTHER_PRAYER: "그 기도는 끝났습니다", Prayer.WHY_NOT_YET: "아직 그 차례가 아닙니다", Prayer.WHY_TURN_OVER: "차례가 지나갔습니다",
	Prayer.WHY_NOT_YOURS: "내 차례가 아닙니다", Prayer.WHY_ANSWERED: "이미 답했습니다", Prayer.WHY_BAD_ANSWER: "알 수 없는 답입니다",
	# Building and doors.
	Building.WHY_NOT_PIECE: "지을 수 있는 물건이 아닙니다", Building.WHY_DUNGEON: "던전에는 지을 수 없습니다",
	Building.WHY_COST: "모자랍니다 · 제단 빛 밖에서는 {cost}개가 듭니다", Building.WHY_PIECE_THERE: "이미 지은 것이 있습니다",
	Building.WHY_OVER_WAY: "마을의 길이나 집터를 가립니다 · 한 칸 옮겨 지으세요",
	Building.WHY_PAVED: "마을의 길과 집에는 할 수 없습니다 · 빈 풀밭을 고르세요",
	Building.WHY_FLOOR_FIRST: "바닥은 벽보다 먼저 깔아야 합니다", Building.WHY_ON_TOP: "위에 놓인 것이 있습니다",
	Building.WHY_TOP_CHANGED: "방금 바뀌었습니다 · 다시 누르세요", Building.WHY_GROWING: "밭이나 풀이 있습니다",
	Building.WHY_DOOR_BELOW: "문 앞 칸이 비어 있어야 합니다", Building.WHY_HIDES: "벽이 앞 칸의 물건을 가립니다",
	Building.WHY_SEALS: "사람이 갇히는 자리입니다", Building.WHY_NOT_BUILT: "철거할 것이 없습니다",
	Building.WHY_NATURAL: "던전 벽은 곡괭이로 캡니다", Building.WHY_NO_DOOR: "문이 없습니다", Building.WHY_DOORWAY: "문간이 비어 있지 않습니다",
	Building.WHY_DOOR_ANYONE: "내 문이 아닙니다", Building.WHY_NEAR: "누가 너무 가까이 있습니다",
	Building.WHY_SELF_FACE: "벽·문의 앞 칸에 서 있습니다 · 옆이나 뒤에서 지으세요",  # playtest2 base-1; review 12-12: a door's too
	WorldItems.WHY_CHEST_HOLDS: "창고를 비워야 다시 주울 수 있습니다",  # R82 (start-11)
	# Hunting and the snare.
	Capture.WHY_NO_SNARE: "올가미가 없습니다", Capture.WHY_PREY: "흔한 짐승에게는 쓰지 않습니다 · 그냥 사냥하세요",
	Capture.WHY_HEALTHY: "아직 기운이 넘칩니다 · 체력을 {cap}% 아래로", Capture.WHY_GONE: "생물이 달아났습니다",
	# Crafting.
	Crafting.WHY_NO_STATION: "제작대 곁이 아닙니다", Crafting.WHY_LOCKED: "아직 모르는 제작법입니다 · 재료를 먼저 얻으세요",
	Crafting.WHY_MISSING: "재료가 모자랍니다", Crafting.WHY_NO_ROOM: "넣을 자리가 없습니다", Crafting.WHY_BAD_RECIPE: "없는 제작법입니다",
	Crafting.WHY_NOTHING_TO_REPAIR: "고칠 것이 없습니다", Crafting.WHY_BROKEN_PIECE: "부서진 장비입니다. 모루에서 먼저 고치세요", Crafting.WHY_HAS_ELEMENT: "이미 이 원소를 입혔습니다", Crafting.WHY_HAS_TALENT: "이미 이 재능을 새겼습니다", Crafting.WHY_HAS_STONE: "이미 이 룬석을 박았습니다", Crafting.WHY_GLEAMS: "이미 벼린 이름입니다",
	Crafting.WHY_NO_REPAIR: "지금은 고칠 수 없습니다",
	Crafting.WHY_NO_CALL: "여기서는 아직 부를 수 없습니다", Crafting.WHY_CALLED: "이미 제 방에서 기다립니다", Crafting.WHY_CALL_PAID: "값을 이미 냈습니다 · 제 방에서 기다립니다", Crafting.WHY_CALL_AWAKE: "싸우는 중입니다 · 잠들면 낼 수 있습니다",
	Crafting.WHY_ROOM_TAKEN: "그 방에 누가 있습니다 · 나온 다음 부르세요", Crafting.WHY_ROOM_BUILT: "방 주인과 기둥이 설 자리에 놓인 것을 치우세요",
	Crafting.WHY_TIER_MAX: "제단이 이미 가장 높은 단계입니다", Crafting.WHY_NO_ALTAR: "올릴 제단이 없습니다",
	Crafting.WHY_TIER_LOW: "제단이 아직 0단계입니다 · 먼저 이단의 지도자의 성유물이 필요합니다",
	Crafting.WHY_TIER_PAST: "제단이 이미 1단계입니다 · 다음은 성자의 성유물이 필요합니다",
	Crafting.WHY_TIER_LOW1: "제단이 아직 1단계입니다 · 먼저 성자의 성유물이 필요합니다",
	Crafting.WHY_TIER_PAST2: "제단이 이미 2단계입니다 · 다음은 가장 깊은 곳의 성유물이 필요합니다",
	Crafting.WHY_TIER_NEVER: "이 월드의 제단은 3단계까지 오르지 않습니다",  # 임시
	Crafting.WHY_ALTAR_CARRIED: "제단을 내려놓은 다음 올리세요", Crafting.WHY_VOW_HELD: "이미 걸었습니다",
	# The fields.
	Farming.WHY_NO_GROUND: "밭으로 만들 수 없는 땅입니다", Farming.WHY_TILLED: "이미 갈아 둔 땅입니다", Farming.WHY_DARK: "제단 빛 안에서만 됩니다",
	Farming.WHY_ASH_NEAR: "오염이 너무 가깝습니다 · 먼저 정화하세요", Farming.WHY_NOT_TILLED: "먼저 괭이로 땅을 가세요",
	Farming.WHY_PLANTED: "이미 심은 밭입니다", Farming.WHY_NOT_SEED: "씨앗이 아닙니다", Farming.WHY_NO_CROP: "거둘 작물이 없습니다",
	Farming.WHY_NOT_RIPE: "아직 덜 자랐습니다", Farming.WHY_WITHERED: "시들었습니다 · 제단 빛과 오염을 살피세요",
	# Digging, chopping, purifying, drinking.
	Mining.WHY_NO_WALL: "캘 벽이 없습니다", Mining.WHY_TOO_HARD: "너무 단단합니다 · 캘 수 없는 벽입니다",
	Mining.WHY_BUILT: "지은 것은 캐지 않습니다 · {demolish}: 철거",
	Mining.WHY_IRON: "철광석은 {miner}만 캡니다 · 상인도 조금 팝니다",  # playtest2 dungeon1-3
	Mining.WHY_PICK: "던전 벽은 곡괭이로 캡니다", Mining.WHY_NO_PICK: "던전 벽은 곡괭이로 캡니다 · 철 곡괭이는 상인이 팝니다",
	Forest.WHY_VILLAGE: F_VILLAGE, Forest.WHY_NO_TREE: "벨 나무가 없습니다", Forest.WHY_NOT_AXE: "나무는 도끼로 벱니다",
	Dust.WHY_NO_WATER: "얼리거나 끌 것이 없습니다", Dust.WHY_NO_TREE: "태울 나무가 없습니다", Dust.WHY_NO_ORE_HERE: "던전에서 쓰는 가루입니다",
	Dust.WHY_GONE: "가루가 없습니다",
	Purify.WHY_NOTHING: "정화할 오염이 없습니다", Purify.WHY_NOT_HOLY: "성수가 아닙니다", Purify.WHY_GONE: "성수가 없습니다",
	Purify.WHY_FLINCH: "움찔하는 중에는 정화할 수 없습니다 · 잠시 뒤에 누르세요",  # playtest2 dungeon2-1
	Purify.WHY_FLINCH_POOL: "움찔하는 중에는 정화할 수 없습니다 · 웅덩이에서 나오세요",
	Purify.WHY_CLEARED: "그새 오염이 사라졌습니다",  # playtest2 dungeon2-q2
	Potions.WHY_NOT_POTION: "물약이 아닙니다", Potions.WHY_FULL_HP: "체력이 이미 가득합니다", Potions.WHY_NO_HEAL: "회복 물약이 없습니다", Potions.WHY_STRONGER: "더 센 효과가 남아 있습니다",
	Potions.WHY_NOT_DRINKABLE: "마실 수 없는 물약입니다",
	Potions.WHY_GONE: "물약이 없습니다",
	Meal.WHY_FOES: "적이 쫓는 동안에는 먹을 수 없습니다 · 급하면 물약이나 날고기", Meal.WHY_HURT: "맞은 뒤 {meal_wait} 동안은 먹을 수 없습니다", Meal.WHY_EATING: "먹은 것이 아직 체력을 채우고 있습니다", Meal.WHY_FED: "아직 든든합니다 · {soup_again} 아래로 남으면 또 먹습니다",
	# The merchant and the storage chest.
	Shop.WHY_MONEY: "은화가 모자랍니다", Shop.WHY_SOLD_OUT: SOLD_OUT + " · 나중에 다시 들어옵니다", Shop.WHY_FULL: "가방이 가득 찼습니다",
	Shop.WHY_NOT_BOUGHT: "상인이 사지 않는 물건입니다", Shop.WHY_WORN_OUT: "다 닳아서 값을 쳐주지 않습니다", Shop.WHY_EMPTY: "빈 칸입니다",
	Shop.WHY_DAY: "오늘은 이런 물건을 더 사지 않습니다 · 내일 다시 삽니다",
	Shop.WHY_NOT_SOLD: "상인이 팔지 않는 물건입니다", Shop.WHY_NO_MERCHANT: "상인이 그 자리에 없습니다",
	Storage.WHY_HOME: "제단 빛 안이나 마을 안의 빈 풀밭에 놓으세요", Storage.WHY_PAVED: "길과 집에는 못 놓습니다 · 마을 안의 빈 풀밭에 놓으세요",
	Storage.WHY_NOTHING_ALIKE: "가방에 창고와 같은 재료가 없습니다", Storage.WHY_ALIKE_FULL: "같은 것이 든 창고가 가득 찼습니다",
	Storage.WHY_LEFT: "같은 것은 모두 남겨 두기로 했습니다", Storage.WHY_STAYS_ANYWAY: "한 번에 넣을 때 늘 남는 물건입니다",
	Storage.WHY_ON_BAR: "핫바의 것은 한 번에 넣을 때 남습니다",
	Sweep.WHY_NONE: "한꺼번에 팔 약초, 버섯, 통나무가 없습니다", Sweep.WHY_STAYS: "모두 남겨 두기로 했습니다", Sweep.WHY_PINNED: "화면에 둔 메모의 재료는 남겨 둡니다",
	Sweep.WHY_ASKED: "마을 사람이 부탁한 것은 남겨 둡니다", Sweep.WHY_TOWER: "종루에 보탤 통나무는 남겨 둡니다", Sweep.WHY_MIST: "던져 쓸 회복 약초는 남겨 둡니다",
	Sweep.WHY_FINE: "상급 약초는 남겨 둡니다", Shop.WHY_KEPT_ANYWAY: "한꺼번에 팔 때 늘 남는 물건입니다",
	Shop.WHY_ARMOR_WHOLE: "갑옷과 모자는 하나씩만 팝니다 · 클릭: 팔기",
	Loadout.WHY_HAS: "늘 챙기던 만큼 이미 지녔습니다", Loadout.WHY_NONE: "창고에 남은 것이 없습니다", Loadout.WHY_NOT_ALONG: "챙겨 다니는 것이 아닙니다",
	Suit.WHY_NOTHING: "창고의 물건이 방금 바뀌었습니다 · 다시 누르세요", Suit.WHY_FOES: "적이 쫓는 동안에는 갈아입을 수 없습니다",
	Storage.WHY_NO_CHEST: "창고가 없습니다", Storage.WHY_CHEST_FULL: "창고가 가득 찼습니다",
	# The villagers' requests (R92; the full bag is the shop's line).
	VillagerTalk.WHY_SERVED: "오늘 부탁은 이미 들어주었습니다", VillagerTalk.WHY_SHORT: "부탁받은 것이 모자랍니다",
	VillagerTalk.WHY_OTHER_DAY: "날이 바뀌어 부탁도 바뀌었습니다", Belfry.WHY_NONE: "종루에 보탤 몫이 이미 찼습니다",
	VillagerTalk.WHY_FULL_GIFT: "선물을 받을 자리가 가방에 모자랍니다",
	# The smith's grindstone (VillageTales.hone_refusal). PROVISIONAL words.
	VillageTales.WHY_DONE: "오늘은 이미 손질했습니다 · 내일 아침에 다시", VillageTales.WHY_HAND: "손질할 무기나 연장을 손에 드세요",
	VillageTales.WHY_PLAIN: "이것은 닳지 않아 손질할 것이 없습니다", VillageTales.WHY_BROKEN: "부서진 것은 모루에서 먼저 고치세요",
	VillageTales.WHY_KEEN: "방금 손질한 듯합니다 · 쓰고 나서 다시 오세요",
}
## 2-3: the same reason said for what was tried (the `what` Main's handlers pass), where the plain line would mislead.
const REFUSALS_FOR: Dictionary[String, Dictionary] = {
	"pickup": {WorldItems.WHY_NOTHING: "주울 것이 없습니다"},
	"capture": {WorldItems.WHY_NOTHING: "올가미를 던질 생물이 없습니다"},
	# 2-4b: sessions open the second dungeon too, so no way there is the plain line (2-3 said "solo only" here).
	"travel": {AltarMove.WHY_CARRYING: "제단을 든 채로는 지상을 떠날 수 없습니다"},
	"hunt": {Capture.WHY_NOT_ARCHER: "희귀 생물은 {archer}만 사냥합니다"},
	"pillar": {RequestHint.WHY_PILLAR: "기둥은 {miner}만 곡괭이로 부술 수 있습니다 · {miner}가 무너뜨리면 우두머리가 깔립니다"},  # playtest (dungeon1-12)
	"use": {WorldItems.WHY_EMPTY: "손에 든 것이 없습니다"},
}
## The same reasons said in a village whose lawn is its own but for a green (Village.has_green, the river village): "빈 풀밭" would send him to grass
## that refuses too, so the green is named. PROVISIONAL words.
const REFUSALS_GREEN: Dictionary[String, String] = {
	WorldItems.WHY_VILLAGE: "마을 땅에는 놓을 수 없습니다 · 광장 {green} 풀밭에 놓으세요", Building.WHY_PAVED: "마을 땅에는 할 수 없습니다 · 광장 {green} 풀밭을 고르세요",
	Storage.WHY_HOME: "제단 빛 안이나 광장 {green} 풀밭에 놓으세요", Storage.WHY_PAVED: "마을 땅에는 못 놓습니다 · 광장 {green} 풀밭에 놓으세요",
}
const REFUSED_ANY: String = "지금은 할 수 없습니다"
const ONLY: String = " only"


## 2-3: whether reason `why` has words of its own (a row, or the "<class> only" of known classes).
static func knows_refusal(why: String) -> bool:
	return REFUSALS.has(why) or not _only(why).is_empty()


## 2-3: what the HUD says for a key refused for `why` while doing `what` ("" = anything). Never the log's string. `green`: in a village with
## a green (REFUSALS_GREEN).
static func refusal(why: String, what: String = "", green: bool = false) -> String:
	var here: Dictionary = REFUSALS_FOR.get(what, {})
	var text: String = here.get(why, REFUSALS_GREEN.get(why, "") if green else "")
	if text.is_empty():
		text = REFUSALS.get(why, "")
	if text.is_empty():
		var only: String = _only(why)
		text = only + ("만 만듭니다" if what == "recipe" else "만 할 수 있습니다") if not only.is_empty() else REFUSED_ANY
	return text.format(facts())


## The classes of a "<class>[/<class>] only" reason (Crafting.Recipe.class_refusal and the files' constants), "" for another.
static func _only(why: String) -> String:
	if not why.ends_with(ONLY):
		return ""
	var out: PackedStringArray = []
	for class_id: String in why.trim_suffix(ONLY).split("/"):
		if not CLASSES.has(class_id):
			return ""
		out.append(CLASSES[class_id])
	return " · ".join(out)


# --- playtest: panels (12-11 first-hour playtest: the class, skill and recipe words the panels and cards were missing) -------------

## What each class is for, two lines beside the new character's figure (ui/title_menu.gd): its weapon and role, then what only it does in the
## slice (gameplay-design §3.0 R11, as the code has it: the paladin's purification channel, the miner's 3x3 and iron, the archer's fine hide
## and snare, the cleric's prayer and quick revive, the herbalist's fine herbs and poison). {weapon} = its class weapon's name.
const CLASS_INFO: Dictionary[String, Array] = {
	"paladin": ["{weapon} · 적을 끌어모으고 동료를 지킵니다", "{f} 키로 둘레의 오염을 한꺼번에 정화합니다"],
	"miner": ["{weapon} · 땅을 울리고 바위를 떨굽니다", "한 번에 3×3을 캐고 철광석도 캡니다"],
	"archer": ["{weapon} · 멀리서 쏘아 맞힙니다", "고운 가죽을 얻고 희귀 생물을 잡습니다"],
	"cleric": ["{weapon} · 동료를 치유하고 축복합니다", "기도를 이끌고 동료를 빨리 일으킵니다"],
	"herbalist": ["{weapon} · 물약을 던져 동료를 돕습니다", "상급 약초를 거두고 독 물약을 만듭니다"],
}


## The two lines of CLASS_INFO for class `class_id` (["", ""] for an unknown one).
static func class_info(class_id: String) -> PackedStringArray:
	var row: Array = CLASS_INFO.get(class_id, ["", ""])
	var f: Dictionary = facts()
	var weapon: StringName = Config.CLASS_WEAPONS.get(class_id, &"")
	f["weapon"] = item(weapon)
	var out: PackedStringArray = []
	for text: String in row:
		out.append(text.format(f))
	return out


## Why X takes no `tool` (RightTool.Lack).
static func no_tool(tool: StringName, lack: RightTool.Lack) -> String:
	if lack == RightTool.Lack.NONE:
		return NO_TOOL.get(tool, "")
	return josa(item(tool), "이", "가") + (TOOL_IN_BAG if lack == RightTool.Lack.BAG else TOOL_BROKEN)


## The row under the next step's line while the farmer's seeds are to be sown or cut: `way`: where the garden lies ("": on his screen), `n` done or left.
static func field_row(at: FirstField.At, way: String, n: int) -> String:
	var line: String = (FIELD_SOW_HERE if way.is_empty() else FIELD_SOW) if at == FirstField.At.GIVEN else FIELD_REAP_HERE if way.is_empty() else FIELD_REAP
	return line.format({"way": way, "n": n, "all": FirstField.SEEDS})


## His words with what he gives (FirstField.gifts).
static func field_given(its: Array) -> String:
	return FIELD_SICKLE if its.size() > 1 else FIELD_GIVEN


static func with_swap(line: String) -> String:
	return SWAP_TAKES.format({"line": line, "swap": GameSettings.action_label(&"hotbar_swap")})


## `word` with the particle that follows it: `closed` after a final consonant, else `open` ("검을", "활과", "낫과", "곡괭이를"). A word not
## ending in Hangul takes `open`.
static func josa(word: String, closed: String, open: String) -> String:
	return word + (closed if _ends_closed(word) else open)


## "은 갑옷과 모자": of two names that begin with the same word the second goes without it.
static func both(ids: Array[StringName]) -> String:
	if ids.size() < 2:
		return item(ids[0])
	var first: String = item(ids[0])
	var second: String = item(ids[1])
	var word: String = first.get_slice(" ", 0) + " "
	return josa(first, "과", "와") + " " + (second.trim_prefix(word) if first.begins_with(word) else second)


## How far he is with the silver for `pieces` (Main.silver_way), down where it is or up here.
static func hint_silver(pieces: Array[StringName], have: int, need: int, down: bool) -> String:
	var words: String = (HINT_SILVER_TWO if down else HINT_SILVER_TWO_UP) if pieces.size() > 1 else HINT_SILVER_UP if not down else HINT_SILVER_TOO if Gear.is_armor(pieces[0]) else HINT_SILVER
	return words.format({"item": both(pieces), "have": have, "need": need})


static func hint_silver_all(pieces: Array[StringName], up: bool) -> String:
	return (HINT_SILVER_TWO_ALL if pieces.size() > 1 and not up else HINT_SILVER_ALL).format({"where": station(Crafting.ANVIL) if up else UP_ANVIL, "item": with_key(both(pieces))})


## A key's name with 로 or 으로 ("F로", "휠로", "우클릭으로": after a final ㄹ it is 로).
static func with_key(label: String) -> String:
	return label + "로" if _final_of(label) == FINAL_R else josa(label, "으로", "로")


## What is worn and what it comes to, beside the open bag (ui/worn_panel.gd).
const WORN_TITLE: String = "내 장비"
const WORN_NO_WEAPON: String = "든 무기가 없습니다"
const WORN_KNIFE: String = "적의 칼"
const WORN_SHOT: String = "화살"  # "적의" has no room: "얼음 +3, 절반" follows
const WORN_HALF: String = "절반"
const WORN_STRUCK: String = "{of}에 맞으면 피해"  # the first of those blows, where there is room


## On an armour's card while no hat is on (InfoCard.with_hat).
const WITH_HAT: String = "{hat}까지 입으면 방어 {n}"


## The parts worn (WornPanel.PARTS), what an empty one's card says, all that is worn in one word, one part's defence, and the sum of them.
const PARTS: Dictionary[StringName, String] = {
	&"hat": "모자", &"armor": "상의", &"gloves": "장갑", &"bottom": "하의", &"shoes": "신발", &"cloak": "망토",
}
const PART_EMPTY: String = "비어 있습니다."
const PART_MAKE: String = "{part} 모루에서 만듭니다."
const WORN_ALL: String = "입은 것"


## `part` is bare and something in the bag goes there.
static func part_wear(part: StringName) -> String:
	return "가방의 %s %s" % [PARTS[part], hint("wear")]


static func part_make(part: StringName) -> String:
	return PART_MAKE.format({"part": josa(PARTS[part], "은", "는")})


static func part_defence(n: int) -> String:
	return "방어 %d" % n


static func worn_sum(worn: int, shared: int) -> String:
	return "방어 %d" % worn if shared == 0 else "방어 %d = 장비 %d + 컬렉션 %d" % [worn + shared, worn, shared]


## A heretic's blow of `amount` as it lands (`left`), with what the armour's element adds against it (`more`) and whether the half held. One number
## when nothing is taken off: "12→12" read as an upgrade that does nothing.
static func worn_hit(of: String, amount: int, left: int, element: StringName, more: int, half: bool) -> String:
	var why: PackedStringArray = []
	if more > 0:
		why.append("%s +%d" % [ELEMENTS[element], more])
	if half:
		why.append(WORN_HALF)
	return "%s %s%s" % [of, str(amount) if left == amount else "%d→%d" % [amount, left], "" if why.is_empty() else " (%s)" % ", ".join(why)]


## `other`: the last of `names` is not the weapon the panel shows (it is carried, not in use).
static func worn_death(names: PackedStringArray, other: bool = false) -> String:
	var last: String = ("지닌 " if other else "") + names[-1]
	var all: String = last if names.size() == 1 else josa(names[0], "과", "와") + " " + last
	return "전투불능이 되면 %s의 내구가 %d%% 줄어듭니다" % [all, Config.GEAR_DEATH_WEAR_PCT]


## What a piece of gear is set beside on its card (InfoCard.compare), and what changes.
const COMPARE_WORN: String = "입은 것보다"
const COMPARE_HAND: String = "든 것보다"
const COMPARE_BAG: String = "가진 것보다"
const COMPARE_REPAIR: String = "고치면"
const COMPARE_ENCHANT: String = "입히면"
const COMPARE_FORGE: String = "벼리면"
const COMPARE_STEADY: String = "웅덩이에 움찔하지 않음"  # armor_t2's own words
const COMPARE_FLINCHES: String = "웅덩이에 움찔함"
const COMPARE_SHOT: String = "날아오는 것에 안 끊김"
const COMPARE_SHOT_NOT: String = "날아오는 것에 끊김"
const COMPARE_FIRE_COAT: String = "불에 안 멈춤"  # Config.FIRE_ARMOR: armor_t3's and hat_t3's, in one line with the durability's
const COMPARE_FIRE_COAT_NOT: String = "불에 멈춤"
const COMPARE_FIRE_HAT: String = "불에 안 끊김"
const COMPARE_FIRE_HAT_NOT: String = "불에 끊김"
const COMPARE_DASH: String = "대시 스태미나"
const NO_ELEMENT: String = "원소 없음"
const NEVER_WEARS: String = "닳지 않음"


## The one more blow after a repair (Hammer): the header's word while the metal brightens and after, the card's, the note, what a card says of it.
## (Short calls in the plain form on purpose, the smith's own voice; the card and the note speak as every other does.)
const HAMMER_NOW: String = "한 번 더!"
const HAMMER_MENDED: String = "놓쳐도 다 고쳐졌습니다."
const HAMMER_MADE: String = "놓쳐도 다 만들어졌습니다."
## On a new piece's card before it: one row, for a piece of gear leaves room for no more. How much it gives the note says.
## With what it gives: "once more!" alone was read as the press that makes it. The card is of the piece that wears less: its name in the row read worse.
const HAMMER_AFTER_MADE: String = "빛날 때 또 누르면 덜 닳음"
const HAMMER_ENDS: Dictionary[Hammer.Blow, String] = {
	Hammer.Blow.EARLY: "빨랐다", Hammer.Blow.HIT: "딱 맞았다!", Hammer.Blow.LATE: "늦었다",
}


## On the repair's card before it: what the blow is for and when. While the metal brightens there is no time to read it (HAMMER_FROM_TICKS).
static func hammer_then() -> String:
	return "고친 뒤 가장 밝을 때 한 번 더 누르면 %d번은 닳지 않습니다." % Config.HAMMER_KEEPS


## `how`: what became of it (taken_how), once it is on him or in its place. The third dungeon's has its own word (Gear.first_third), PROVISIONAL as its name.
static func first_silver(id: StringName, how: String = "") -> String:
	return ("불을 이기는 장비: %s" if Gear.is_third(id) else "첫 은 장비: %s") % item(id) + ("" if how.is_empty() else " · " + how)


## What the third dungeon's gear does about fire, said as the first of each part is made (Main._first_made).
static func third_does(id: StringName) -> String:
	return "이제 맞히면 곁의 불 하나가 꺼집니다." if not Gear.is_armor(id) else "이제 하던 일이 불에 끊기지 않습니다." if Gear.part_of(id) == Gear.PART_HAT \
		else "이제 불을 밟아도 멈추지 않습니다."


## What he just made is on him, or in the place of his weapon (Main._take_up): in hand, or `slot` of the hotbar (from 0; -1: in hand).
static func taken_up(id: StringName, slot: int = -1) -> String:
	return "만든 %s %s" % [josa(item(id), "을", "를"), taken_how(id, slot)]


static func taken_how(id: StringName, slot: int = -1) -> String:
	if slot >= 0:
		return "%d번 칸에 놓았습니다" % (slot + 1)
	return "바로 " + ("들었습니다" if not Gear.is_armor(id) else "썼습니다" if Gear.part_of(id) == Gear.PART_HAT else "입었습니다")


## F at the grindstone with `id` in hand.
static func honing(id: StringName) -> String:
	return HONE.format({"keeps": Config.HAMMER_KEEPS, "item": item(id)})


## The pot at the alchemy table (Brew): the card's row; the header's words while it heats, at its brightest and once it was stirred (stir_done); the note of the
## herb. PROVISIONAL words.
const STIR_THEN: String = "빛날 때 또 누르면 약초 아낌"
const STIR_WAIT: String = "끓는 중"
const STIR_NOW: String = "지금 저어!"
const STIR_LEFT: String = "약초가 남았다!"


## `stirred`: how many there are of the potions that leave a herb (0: it has).
static func stir_done(stirred: int) -> String:
	return STIR_LEFT if stirred == 0 else "잘 저었다! %d/%d" % [mini(stirred, Config.STIR_POTIONS), Config.STIR_POTIONS]


static func herb_left(herb: StringName) -> String:
	return "잘 저어 %s 하나 남았습니다." % josa(item(herb), "이", "가")


static func hammered(id: StringName) -> String:
	return "%s: 앞으로 %d번은 닳지 않습니다." % [item(id), Config.HAMMER_KEEPS]


static func tempered(left: int) -> String:
	return "%d번은 안 닳음" % left


## The other set in the chest (Suit): how worn it is, what a plain one is good for, and the note once it is on. PROVISIONAL words.
const SUIT_LOW: String = "닳음"
const SUIT_BROKEN: String = "부서짐"
const SUIT_PLAIN: String = "소박한 다짐에 입을 철 한 벌"
## The coat of a set in the chest and what it alone does (COMPARE_STEADY, COMPARE_DASH: the cards' words); a broken one does nothing.
const SUIT_COAT: String = "{coat}: {does}"
const SUIT_COAT_W: int = 154  # the window's: the third coat's name is a letter too long for the card's words
const SUIT_STEADY: String = "웅덩이를 버팀"
const SUIT_DONE: String = "창고의 한 벌로 갈아입었습니다"
const SUIT_DONE_LEFT: String = SUIT_DONE + " · 벗은 것은 이 창고에"  # where he took something off for it
## One with a talent is told by that: it is what tells it from the other one there.
static func suit_coat(coat: ItemStack) -> String:
	var name: String = item(Element.plain(coat.id))
	if Talents.working(coat) != Talents.NONE:
		return name + " · " + talent(coat.rune)
	if Gear.steady_piece(coat):
		var says: String = SUIT_COAT.format({"coat": name, "does": COMPARE_STEADY})
		return says if UiText.width(says) <= SUIT_COAT_W else SUIT_COAT.format({"coat": name, "does": SUIT_STEADY})
	if Gear.dash_cost(coat) < Config.DASH_STAMINA:
		return SUIT_COAT.format({"coat": name, "does": "%s %d→%d" % [COMPARE_DASH, Config.DASH_STAMINA, Gear.dash_cost(coat)]})
	return name


## What went into the chests at once (Storage.stow): the first two by name (one where both of the rest are to be said), whether a chest beside the open one took some, and whether some stayed.
static func stowed(m: Storage.Stowed) -> String:
	var parts: PackedStringArray = []
	for id: StringName in m.items:
		if parts.size() < (1 if m.beside and m.full else 2):
			parts.append("%s %d" % [item(id), m.items[id]])
	var more: int = m.items.size() - parts.size()
	return "넣음: " + " · ".join(parts) + (" 외 %d가지" % more if more > 0 else "") + (" (곁 창고에도)" if m.beside else "") + (" · 일부 남음" if m.full else "")


## What the merchant's key sells, pressed once (Sweep): how many of each lane. Of wood it is logs alone.
static func sweep_takes(s: Sweep) -> String:
	var parts: PackedStringArray = []
	for lane: StringName in s.lanes:
		parts.append("%s %d" % [item(&"log") if lane == &"wood" else LANES[lane], s.lanes[lane]])
	return ", ".join(parts)


## That key, what it does (`sure`: pressed once already) and what it brings, in fewer words where its name is a long one.
static func sweep_key(s: Sweep, sure: bool) -> String:
	var what: String = ("pad_" if Pad.on else "") + ("sweep_sure" if sure else "sweep")
	var long: String = hint(what).format({"n": s.money})
	return long if UiText.width(long) <= SWEEP_W else hint(what + "_short").format({"n": s.money})


## What came out of the chests to take along (Loadout.fill): the first two by name (one where something is short still), then the first of what is short.
static func filled(m: Loadout.Filled) -> String:
	var parts: PackedStringArray = []
	for id: StringName in m.items:
		if parts.size() < (2 if m.short.is_empty() else 1):
			parts.append("%s %d" % [item(id), m.items[id]])
	var more: int = m.items.size() - parts.size()
	return "채움: " + " · ".join(parts) + (" 외 %d가지" % more if more > 0 else "") + ("" if m.short.is_empty() else " · 가방이 가득 참" if m.full else " · " + short_still(m.short))


## What he takes along and neither he nor the chests have, `short`: the first by name.
static func short_still(short: Dictionary[StringName, int]) -> String:
	var id: StringName = short.keys()[0]
	return "모자람: %s %d" % [item(id), short[id]] + (" 외 %d가지" % (short.size() - 1) if short.size() > 1 else "")


## After the name of what is made at a station: so many are missing of what he takes along (Loadout). In words: of eight who saw it first (AI), "+3" was taken
## for what it heals, "1/4" for how many one may carry.
static func short_by(n: int) -> String:
	return "%d개 모자람" % n


## And on its card, of how many.
static func takes_along(want: int, short: int) -> String:
	return "늘 %d개 챙김 · %s" % [want, short_by(short)]


## What a Shift+click makes now (Crafting.batch): on a row of its own, or (`tight`) the one row for both keys.
static func batch(b: Crafting.Batch, tight: bool = false) -> String:
	return hint("craft_or_n" if tight else "craft_n_spares" if b.spares else "craft_n").format({"n": b.times})


## What a recipe's card adds to a material's line: how many of it come out of the chests beside the station (Crafting.plan).
static func from_chests(n: int) -> String:
	return "창고에서 %d" % n


## What is made first for a recipe (Crafting.Chain), before he presses it: how much of what goes for how much, how many of those come out of the chests, and what is left.
const CHAIN: String = "{raw} {n}→{made} {m}"
const CHAIN_AT: String = " (%s)"  # made at another station beside this one: at which
const CHAIN_STORED: String = "그중 %d개는 창고에서"
const CHAIN_LEFT: String = "쓰고 남는 %s"  # "남는" alone: before it or after?
const CHAIN_LEFT_ORES: String = "쓰고 남는 광석: %s"  # of two kinds: on the line under "구리 광석 1→" the second was read as one more that is wanted
const CHAIN_LEFT_ORES_TIGHT: String = "남는 광석: %s"
const CHAIN_LEFT_ALL: String = "쓰고 남는 것: %s"  # wood among them
const CHAIN_LEFT_ALL_TIGHT: String = "남는 것: %s"
const ORE_OF: Dictionary[StringName, String] = {&"ore_iron": "철", &"ore_copper": "구리", &"ore_silver": "은"}
const CHAIN_NONE: String = "만들지 못했습니다 · 재료는 그대로입니다"  # in a session, the host having made none


## `here`: the station the whole is made at.
static func chain(by: Crafting.Recipe, times: int, here: StringName = &"") -> String:
	var raw: Crafting.Ingredient = by.inputs[0]
	return CHAIN.format({"raw": ingredient(raw), "n": times * raw.count, "made": item(by.output), "m": times * by.out_count}) \
		+ (CHAIN_AT % station(by.station) if not here.is_empty() and by.station != here else "")


## What is `left` of each raw thing (item -> how many), on one row of a card `wide` px wide.
static func chain_left(left: Dictionary[StringName, int], wide: int) -> String:
	var each: PackedStringArray = []
	var brief: PackedStringArray = []
	for id: StringName in left:
		each.append("%s %d" % [item(id), left[id]])
		brief.append("%s %d" % [ORE_OF.get(id, item(id)), left[id]])
	if left.size() == 1:
		return CHAIN_LEFT % each[0]
	var ores: bool = left.keys().all(func(id: StringName) -> bool: return ORE_OF.has(id))
	var ways: PackedStringArray = [CHAIN_LEFT_ORES % " · ".join(brief), CHAIN_LEFT_ORES_TIGHT % " · ".join(brief)] if ores \
		else [CHAIN_LEFT_ALL % " · ".join(each), CHAIN_LEFT_ALL_TIGHT % " · ".join(each), CHAIN_LEFT_ALL_TIGHT % " · ".join(brief)]
	for way: String in ways:
		if UiText.width(way) <= wide:
			return way
	return ways[-1]


## On the card of a recipe that would use up what the one kept on the screen takes.
const PIN_TAKES: String = "고정한 {item} 몫을 씁니다"
const PIN_TAKES_SHORT: String = "고정해 둔 것의 몫을 씁니다"  # where its name is too wide for the card


static func pin_takes(pinned: Crafting.Recipe) -> String:
	return PIN_TAKES.format({"item": recipe_label(pinned)})


## The recipe kept on the screen (Hud.pin_line): what is still short, or where it is made; the note when the last of it came.
static func pin_short(r: Crafting.Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> String:
	var parts: PackedStringArray = []
	for i: Crafting.Ingredient in Crafting.held_up_by(r, inv, chests):
		parts.append("%s %d/%d" % [ingredient(i), Crafting.have_input(inv, i, Crafting.stores(r, chests)), i.count])
	return " · ".join(parts)


static func pin_ready(r: Crafting.Recipe) -> String:
	return "재료가 다 모였습니다: %s (%s)" % [recipe_label(r), station(r.station)]


static func pin_where(r: Crafting.Recipe) -> String:
	return ("손으로" if r.station == Crafting.HAND else station(r.station) + "에서") + (" 올릴 수 있음" if r.is_upgrade() else " 만들 수 있음")


## What to do with what broke, after the word of it: at the anvil, or with none anywhere (not `anvil`) to make one first.
static func _mend_it(anvil: bool) -> String:
	return " · 모루에서 고치세요" if anvil else " · 모루를 만들어 고치세요"


## A piece of gear (`id`, with its element or not) is down to its last quarter, or broke just now (Hud._watch_wear).
static func gear_low(id: StringName) -> String:
	return josa(item(Element.plain(id)), "이", "가") + " 곧 부서집니다"


## IMPL (px): a longer note of what broke says it in fewer words ("강화 지팡이와 원소가 부서졌습니다 · …"): as wide as STEADY_ARMOR_NOTE (tests/test_gear.gd).
const BROKE_W: int = 284


## `spare`: what he has to go on with (Gear.spare; empty: nothing), said in place of the anvil: in his bag, or in slot `slot` of the hotbar (from 0).
## Where it is comes last: with its name last they could not tell whether it was in his hand already.
static func gear_broke(id: StringName, lost_element: bool, anvil: bool = true, spare: StringName = &"", slot: int = -1) -> String:
	var then: String = _mend_it(anvil)
	if not spare.is_empty():
		then = " · %s %s" % [josa(item(Element.plain(spare)), "은", "는"), "가방에" if slot < 0 else "%d번 칸에" % (slot + 1)]
	var gone: String = item(Element.plain(id))
	var says: String = josa(gone, "이", "가") + (" 원소와 함께 부서졌습니다" if lost_element else " 부서졌습니다") + then
	if lost_element and not spare.is_empty() and UiText.width(says) > BROKE_W:
		says = josa(gone, "과", "와") + " 원소가 부서졌습니다" + then
	return says


## The row under "what to do next" while the weapon `id` he fights with is broken. `more`: what the repair takes and he has not got enough of ("": he has).
static func hint_mend(id: StringName, anvil: bool, more: String = "") -> String:
	var name: String = item(Element.plain(id))
	if anvil and not more.is_empty():
		return HINT_MEND_SHORT.format({"item": name, "more": more})
	return (HINT_MEND if anvil else HINT_MEND_NO_ANVIL).format({"what": josa(name, "이", "가")})


## Several at once: how many `broke`, how many are `low`, whether an element went with them.
static func gear_worn(broke: int, low: int, lost_element: bool, anvil: bool = true) -> String:
	if broke == 0:
		return "장비 %d개가 곧 부서집니다" % low
	if low > 0:
		return "장비 %d개가 부서졌습니다 · %d개도 곧" % [broke, low] + _mend_it(anvil)
	return "장비 %d개가 %s부서졌습니다" % [broke, "원소와 함께 " if lost_element else ""] + _mend_it(anvil)


## What a broken weapon or armour still does (Gear.attack_damage, defence).
static func gear_broken(id: StringName) -> String:
	if Gear.is_armor(id):
		return "부서져서 피해를 막지 못합니다. 모루에서 고치세요."
	return "부서져서 %s만큼만 아프게 합니다. 모루에서 고치세요." % item(Gear.base(id))


## What the third blow in a row does where it meets somebody (Config.THIRD_HITS), on the weapon's card.
const THIRD_HITS: Dictionary[StringName, String] = {
	&"sword": "이어서 셋째로 친 것이 맞으면 적을 멀리 밀칩니다.",
	&"bow": "이어서 셋째로 쏜 화살이 맞으면 뒤의 적 하나까지 꿰뚫습니다.",
	&"holy_light": "이어서 셋째로 쏜 빛이 맞으면 옆의 적 둘에게도 절반의 피해를 줍니다.",
	&"pickaxe": "이어서 셋째로 친 것이 맞으면 적이 비틀거립니다.",
	&"sickle": "이어서 셋째로 친 것이 맞으면 적이 1초 동안 느려집니다.",
}
## Under that on the card of one that is swung (Swat).
const SWAT: String = "때맞춰 휘두르면 석궁의 화살을 쳐 냅니다."


## What each skill does, one line of its card (InfoCard.of_skill; Skills.ALL ids). The numbers are its Config.SKILLS row's: {damage},
## {heal_hp}, ... as they are, a *_ticks one as a span ({stun_ticks} = "1초"), a *_px one in tiles ({radius_px} = "4칸").
const SKILL_INFO: Dictionary[StringName, String] = {
	&"taunt": "둘레 {pull_radius_px}의 적이 {taunt_ticks} 동안 나만 노리고 다가옵니다.",
	&"piercing_arrow": "적을 꿰뚫는 화살을 쏩니다. 맞는 적마다 피해 {damage}. 석궁의 화살도 부러뜨립니다.",
	&"heal": "마우스로 가리킨 동료를 {heal_hp} 치유합니다. 가리킨 동료가 없으면 나를 치유합니다.",
	&"ground_slam": "둘레의 적을 밀쳐 내고 피해 {damage}. 벽에 부딪힌 적은 더 다칩니다.",
	&"potion_throw": "손에 든 물약을, 없으면 핫바의 독 물약을 던집니다. 회복·기운 물약은 마우스 가까운 동료가 받습니다.",
	&"crushing_blow": "앞을 내려쳐 피해 {damage}, 살아남은 적은 {stun_ticks} 기절합니다.",
	&"fan_shot": "화살 {arrows}발을 부채꼴로 쏩니다. 한 발에 피해 {damage}, 두 칸 안의 적은 {arrows}발을 다 맞습니다.",
	&"holy_burst": "마우스 자리에서 성광이 터져 피해 {damage}. 불과 오염 웅덩이가 꺼집니다.",
	&"heavy_strike": "앞을 세게 내리찍어 피해 {damage}.",
	&"sweep": "둘레를 넓게 베어 밀어내고 피해 {damage}, 적이 {slow_ticks} 동안 {slow_pct}% 느려집니다. 뛰어드는 개는 넘어집니다.",
	&"guardian_oath": "나와 둘레 {radius_px}의 동료가 {ward_ticks} 동안 받는 피해가 {ward_pct}% 줄어듭니다.",
	&"arrow_rain": "마우스 자리에 화살비를 내려 피해 {damage}~{damage_most}. 쓴 집중이 많을수록 피해가 큽니다.",
	&"blessing": "{duration_ticks} 동안 나를 따르는 빛이 나와 둘레 {radius_px}의 동료를 {interval_beat}마다 {heal_hp} 치유합니다.",
	&"rockfall": "마우스 자리에 바위가 떨어져 피해 {damage}, 살아남은 적은 {stun_ticks} 기절합니다.",
	&"healing_mist": "마우스 자리에 {duration_ticks} 동안 안개를 남겨 나와 동료를 {interval_beat}마다 {heal_hp} 치유합니다.",
}
## Whom it answers best (● gameplay-design §8, one kind for every class: Config.TAUNT_PULLS_KEEPERS and the ones below it), the line under what it does.
## The holy burst and the sweep say it in their own.
const SKILL_ANSWERS: Dictionary[StringName, String] = {
	&"taunt": "쏘거나 던지는 적도 물러서지 않습니다.",
	&"piercing_arrow": "적이 두른 보호막은 한 번에 깨지고 피해도 다 들어갑니다.",
	&"potion_throw": "중독된 적은 적 사제의 치유와 보호막을 받지 못합니다.",
	&"ground_slam": "칼을 휘두르던 적은 밀려나 헛칩니다.",
	&"rockfall": "채찍 든 적이 돌진할 때 맞으면 {wall_stun} 기절합니다.",
}
## The same for the choice skills.
const CHOICE_INFO: Dictionary[StringName, String] = {
	&"judgement": "마우스 자리에 빛의 검이 떨어져 피해 {damage}. 맞은 적은 {taunt_ticks} 동안 나만 노리고, 밀려나 벽에 부딪히면 더 다칩니다.",
	&"upheaval": "앞 {reach_px}에 바위가 솟아 피해 {damage}. 벽까지 밀린 적은 더 다칩니다. 뿌리 아가리를 뽑고 화살·침을 {cover_ticks} 막습니다.",
	&"spirit_herd": "숲의 짐승들이 앞으로 {reach_px}을 달려 피해 {damage}, 지나간 자리의 적을 양옆으로 밀어냅니다. 벽에 부딪힌 적은 더 다칩니다.",
	&"night_forest": "마우스 자리에 숲이 돋아 피해 {damage}, 뿌리가 감긴 적은 {slow_ticks} 동안 {slow_pct}% 느려집니다.",
	&"bulwark": "{delay_ticks} 동안 둘레 {radius_px}에 오는 화살·침·불 화살을 막고, 끝나면 피해 {damage}. 벽·나무까지 밀린 적은 더 다칩니다.",
	&"star_rain": "지난 {marks_ticks} 동안 맞힌 적에게 별이 하나씩(모두 {most}개까지) 떨어져 피해 {damage}. {range_px} 안에서 벽에 안 가린 적만 맞습니다.",
	&"evening_bell": "둘레 {radius_px}에 종이 {tolls}번 울려 불과 오염 웅덩이를 끄고, 적을 밀치며 피해 {damage}씩. 벽에 부딪힌 적은 더 다칩니다.",
	&"rose_window": "마우스 자리의 빛이 {heal_every}마다 나와 동료를 {heal_hp} 치유하고, {delay_ticks} 뒤 꺼지며 전투불능 동료 하나를 일으키고 피해 {damage}.",
	&"bright_vein": "둘레 {radius_px}의 적에게 피해 {damage}, 맞은 적 하나마다 지구력이 {endurance}씩(한 번에 {endurance_max}까지) 찹니다.",
	&"moon_caps": "마우스 자리 둘레 {radius_px}의 적을 {poison_ticks}(우두머리는 {poison_boss_ticks}) 동안 중독시켜 {poison_every}마다 피해 {damage}. 적 사제의 기도도 끊습니다.",
}
## How each class meter fills, on its signature's card (Config "M9a 자원"; {per} = the miner's rate; the paladin's and the cleric's "만큼" is
## their rate of 1 a HP, which tests/test_text.gd holds them to; faith comes of the skill of key 1 alone, no other heal gives any). The herbalist's is the healing herb he carries.
const RESOURCE_HOW: Dictionary[String, String] = {
	"paladin": "신념 · 받은 피해만큼 차고, 도발하면 적 하나마다 {pull}(한 번에 {most}까지) 찹니다. {calm} 동안 맞지 않으면 빠집니다", "archer": "집중 · 멈춰 서면 차고 걸으면 빠집니다. 대시로는 줄지 않습니다",
	"cleric": "신앙 · 치유 스킬로 채운 체력만큼 차고, 성광 폭발로 적을 맞혀도 찹니다", "miner": "지구력 · 벽 한 칸을 캐면 {per}, 곡괭이로 적을 치면 {blow} 찹니다",
	"herbalist": "회복 약초 · 들에서 캐거나 밭에서 기릅니다",
}
## A skill card's other lines: what the signature spends (the meter, the herbalist's herbs, the archer's all), the cooldown, the weapon slot,
## the choice slot where a game has none of its skills (a session).
const SKILL_SPENDS: String = "%s %d만큼 씁니다"
const SKILL_SPENDS_HERBS: String = "회복 약초 %d개를 씁니다"
const SKILL_SPENDS_ALL: String = "집중 %d부터 쓸 수 있고 모두 씁니다"
const SKILL_COOLDOWN: String = "재사용 %s"
## After it, for a skill put down where the mouse is or on somebody there: how far off that may be.
const SKILL_REACHES: String = " · 거리 %d칸까지"
const SKILL_NEEDS_WEAPON: String = "%s 들고 있어야 씁니다"
const SKILL_CHOICE: String = "선택 스킬 칸"
const SKILL_CHOICE_NONE: String = "이번 판에는 없습니다"
## The panel that chooses it: a row with nothing in it yet, and where it is changed.
const CHOICE_ROW_NONE: String = "아직 없음"
## Over the rows of the choice panel: what they are, and that the choice is not for good. PROVISIONAL words.
const CHOICE_HEAD: String = "{three} 키에 넣을 스킬 · 나중에 바꿀 수 있음"
## At the end of a row of the choice panel: the one key 3 is, one it can be, one he can change to where he stands (the altar's light), one that still
## waits for so many cells of the page. PROVISIONAL words.
const CHOICE_ROW_WORN: String = "{three} 키에 있음"
const CHOICE_ROW_OPEN: String = "제단 빛 안에 서야 바꿈"
const CHOICE_ROW_NOW: String = "{three} 키 눌러 바꾸기"
const CHOICE_ROW_NOW_PAD: String = "골라서 A로 바꾸기"  # in a window the shoulders turn the hotbar (Pad._window_button)
const CHOICE_ROW_WAITS: String = "그림 {n}개 더"
## A choice skill his page has not opened yet (Config.CHOICE_OPENS), on the locked slot's card and on its own. PROVISIONAL words, as the two below.
const CHOICE_SHUT: String = "{page}의 그림에서 할 일 {need}개를 해내면 열립니다"
const CHOICE_SHUT_WHERE: String = "컬렉션({key}) · "
## The slot has opened with its first skill, and later a further one to choose, told in the altar's light, where he can.
const CHOICE_OPENED: String = "{three} 키에 새 스킬이 생겼습니다 · {skill}"
const CHOICE_MORE: String = "{three} 키의 스킬을 바꿀 수 있습니다 · {skill} · 컬렉션({key})에서 고르기"


static func choice_head() -> String:
	return CHOICE_HEAD.format({"three": GameSettings.action_label(&"skill_3")})


## `where`: the card is not beside the collection itself, so it says where that is.
static func choice_shut(class_id: String, need: int, where: bool) -> String:
	return (CHOICE_SHUT_WHERE.format({"key": GameSettings.action_label(&"collection")}) if where else "") + CHOICE_SHUT.format({"page": page(class_id), "need": need})


static func choice_opened(id: StringName) -> String:
	return CHOICE_OPENED.format({"three": GameSettings.action_label(&"skill_3"), "skill": skill(id)})


static func choice_more(id: StringName) -> String:
	return CHOICE_MORE.format({"three": GameSettings.action_label(&"skill_3"), "skill": skill(id), "key": GameSettings.action_label(&"collection")})


## What skill `id` does (its SKILL_INFO line with its numbers; "" for an unknown one). `damage` (>= 0): what it does with the weapon carried;
## `most`: the same with the whole meter spent (the arrow rain).
static func skill_does(id: StringName, damage: int = -1, most: int = -1) -> String:
	var text: String = SKILL_INFO.get(id, CHOICE_INFO.get(id, THIEF_INFO.get(id, "")))
	var row: Dictionary = Skills.row_of(id)
	var f: Dictionary = {"poison_every": _beat(Config.POISON_INTERVAL_TICKS)}
	for key: String in row:
		if key.ends_with("_every"):
			var beat: int = row[key]
			f[key] = _beat(beat)
		elif key.ends_with("_ticks"):
			var ticks: int = row[key]
			f[key] = span(ticks)
			if key == "interval_ticks":
				f["interval_beat"] = _beat(ticks)
		elif key.ends_with("_px"):
			var px: float = row[key]
			f[key] = "%d칸" % roundi(px / Config.TILE)
		else:
			f[key] = row[key]
	if id == Skills.ARROW_RAIN:
		f["damage"] = Skills.focus_damage(Config.SKILL_SIGNATURE_COST["archer"])
		f["damage_most"] = most if most >= 0 else Skills.focus_damage(Config.SKILL_RESOURCE_CAP["archer"])
	elif most >= 0:
		f["damage_most"] = most
	if damage >= 0:
		f["damage"] = damage
	return text.format(f)


static func skill_answers(id: StringName) -> String:
	var line: String = SKILL_ANSWERS.get(id, "")
	return line.format({"wall_stun": _beat(roundi(HereticSim.kind_num(HereticSim.FLAGELLANT, "wall_stun")))})


## What skill `id` that stuns, slows or pushes does of that to a leader (BossFight.stun, slow; Config.BOSS_PUSHABLE: both are alike), one line ("" = it does
## none of it, or is a choice skill, whose card has no room for it).
const ON_BOSS: String = "우두머리는 %s."
const ON_BOSS_STUN: String = "%s만 기절하고, 깬 뒤 %s 동안 다시 기절하지 않습니다"
const ON_BOSS_SLOW: String = "%s 동안 %d%%만 느려집니다"
const ON_BOSS_FIRM: String = "밀리지 않고 "
const ON_BOSS_PUSH: String = "밀리지 않습니다"
const ON_BOSS_TAUNT: String = "우두머리도 나만 노립니다."  # BossFight._aside


static func skill_on_boss(id: StringName) -> String:
	if not SKILL_INFO.has(id):
		return ""
	if id == Skills.TAUNT:
		return ON_BOSS_TAUNT
	var said: String = SKILL_INFO[id]
	var stun_share: float = Config.BOSS["stun_pct"] / 100.0
	var slow_share: float = Config.BOSS["slow_pct"] / 100.0
	if said.contains("{stun_ticks}"):
		return ON_BOSS % ON_BOSS_STUN % [_beat(roundi(Skills.num_i(id, "stun_ticks") * stun_share)), span(roundi(Config.BOSS["stun_immune_ticks"]))]
	if said.contains("{slow_ticks}"):
		var firm: String = ON_BOSS_FIRM if Skills.num_f(id, "push_px") > 0.0 and not Config.BOSS_PUSHABLE else ""
		return ON_BOSS % (firm + ON_BOSS_SLOW) % [_beat(roundi(Skills.num_i(id, "slow_ticks") * slow_share)), roundi(Skills.num_i(id, "slow_pct") * slow_share)]
	if Skills.num_f(id, "push_px") > 0.0 and not Config.BOSS_PUSHABLE:
		return ON_BOSS % ON_BOSS_PUSH
	return ""


## The last line of skill `id`'s card: how long it rests, and how far it reaches where its own line does not say ("" for one that never rests).
static func skill_rests(id: StringName) -> String:
	var rest: int = Skills.cooldown_ticks(id)
	if rest <= 0:
		return ""
	var far: float = Skills.num_f(id, "range_px")
	var told: bool = str(SKILL_INFO.get(id, CHOICE_INFO.get(id, THIEF_INFO.get(id, "")))).contains("{range_px}")
	return SKILL_COOLDOWN % span(rest) + (SKILL_REACHES % roundi(far / Config.TILE) if far > 0.0 and not told else "")


## A beat shorter than a second: "0.5초".
static func _beat(ticks: int) -> String:
	return "%s초" % String.num(float(ticks) / Config.NET_TICK_RATE, 1)


## How class `class_id`'s meter fills ("" for none).
static func resource_how(class_id: String) -> String:
	if class_id == Thief.ID:
		return THIEF_RUN.format({"blade": Config.THIEF_RUN_PER_BLADE, "dash": Config.THIEF_DASH_RUN, "most": Config.THIEF_RUN_MOST, "pct": roundi(Config.THIEF_RUN_MOST * Config.THIEF_RUN_PCT)})
	var text: String = RESOURCE_HOW.get(class_id, "")
	return text.format({"per": Config.MINER_ENDURANCE_PER_BLOCK, "blow": Config.MINER_ENDURANCE_PER_BLOW,
		"pull": Config.PALADIN_CONVICTION_PER_TAUNTED, "most": Config.PALADIN_CONVICTION_TAUNT_MAX, "calm": span(Config.PALADIN_CONVICTION_DECAY_DELAY_TICKS)})



## Playtest 12-11 (dungeon2-10): an altar upgrade already made (the altar past its tier): its card says so, with no material short nor refusal;
## before it, the saint's relic's upgrade says where the relic comes from (the corrupted dungeon's boss, BossFight.setup_saint), under the
## relic's own line (one card row: tests/test_text.gd).
const UPGRADE_DONE: String = "다 올렸습니다"
const SAINT_RELIC_FROM: String = "타락한 성자가 남깁니다"
const DEMON_RELIC_FROM: String = "등불을 삼킨 자가 남깁니다"  # 임시 이름
const RELIC_FROM: Dictionary[StringName, String] = {Config.SAINT_RELIC: SAINT_RELIC_FROM, Config.DEMON_RELIC: DEMON_RELIC_FROM}
## A made upgrade's card while the altar may go higher: the relic of the next (the tier-2 row shows only once that relic was seen).
const UPGRADE_NEXT: String = "다음은 %s"


## The line naming the next upgrade's relic `relic` (and who leaves it, RELIC_FROM).
static func upgrade_next(relic: StringName) -> String:
	var text: String = UPGRADE_NEXT % item(relic)
	return text + " · " + RELIC_FROM[relic] if RELIC_FROM.has(relic) else text


# --- R92: the oak village's people (world/villagers.gd, items/villager_talk.gd) ------------------------------------------------------
# PROVISIONAL words. What a line says of the game's rules is true in it (제단 빛, 밤, 농사, 던전, 상인); {names} are facts().

const VILLAGERS: Dictionary[StringName, String] = {
	&"farmer": "농부", &"innkeeper": "여관 주인", &"smith": "대장장이", &"miller": "방앗간 주인",
}
## The HUD's words for F beside a villager: plain, with an open request not yet in the bag, and with enough of it.
const TALK: String = "말 걸기"
const TALK_WANTS: String = "말 걸기 · {item} {have}/{need}"
const HAND_OVER: String = "건네기 · {item} {have}/{need}"
## The note as the bag comes to hold more of what `who` asked for (errand), and what follows with all of it. PROVISIONAL words.
const ERRAND: String = "{who}의 부탁 · "
const ERRAND_TWO: String = "{one} {two}"
const ERRAND_MORE: String = "{one} 외 {more}"
const ERRAND_OTHERS: Array[String] = ["둘", "셋"]
const ERRAND_COUNT: String = "{item} {have}/{need}"
const ERRAND_WHOLE: String = " · 다 모았습니다"
## In a session: someone else has brought what this villager had told us it wants. PROVISIONAL words.
const ERRAND_BY_OTHER: String = "{who}의 부탁은 다른 이가 들어주었습니다"
## The merchant's price is past his silver for the first time (Main._say_what_sells). PROVISIONAL words.
const SELLS_HOW: String = "{item} 팔면 하나 {price}닢 · 가방에서 그 칸을 고르세요"
const SELLS_NONE: String = "들의 {things} 가져오면 상인이 하나 {price}닢에 삽니다"
const SELLS_OUTSIDE: Dictionary[StringName, String] = {&"herb": "약초", &"wood": "통나무"}
## What the merchant still buys today of a lane (Config.SHOP_LANES), and the note when his day's money ended within a stack. PROVISIONAL words.
const LANES: Dictionary[StringName, String] = {&"stone": "돌", &"mushroom": "버섯", &"herb": "약초", &"potion": "약제", &"wood": "나무",
	&"ore": "광물과 장비", &"hunt": "사냥감"}
const STILL_BUYS: String = "{lane} · 오늘 {left}닢어치 더 삽니다"
const SOLD_TODAY: String = "{lane} · 오늘은 더 사지 않습니다 · 내일 다시 삽니다"
## IMPL (px): the room in the strip of the merchant's panel (ShopPanel).
const SWEEP_W: int = 154
const SOLD_PART: String = "오늘은 여기까지 삽니다 · 남은 것은 내일 다시 삽니다"
## The bell tower the village builds together (Belfry): the miller's word as they begin and on the day it stands, what each asks for his share, the thanks,
## F beside him, the note after a share and after the last of a stage, and the row when the bag holds one. PROVISIONAL words and name (life.md, 38).
const TOWER: String = "종루"
const TOWER_BEGINS: String = "저녁이 온 줄 모르고 늦게 오시는 분이 많더군요. 다 같이 종을 하나 달려고 합니다. 함께 지어 주시겠어요?"
const TOWER_STANDS: String = "오늘 저녁에 처음 울립니다. 던전 안에서도 들릴 거예요."
const TOWER_ASKS: Dictionary[StringName, String] = {
	&"farmer": "종을 받칠 기둥으로 쓸 거예요. {item} {n}개를 부탁드려요. 되는 날 주시면 돼요.",
	&"innkeeper": "종값을 모으고 있어요. {item} {n}닢만 보태 주실래요?",
	&"smith": "종을 걸 고리는 제가 만들겠습니다. {item} {n}개를 구해 주십시오.",
	&"miller": "종루에 오를 층계를 짜려고요. {item} {n}개가 필요합니다. 서두르지 않으셔도 됩니다.",
}
const TOWER_THANKS: String = "고맙습니다. 종루에 잘 쓰겠습니다."
const TOWER_HAND: String = "건네기 · {item} {n} · 종루"
const TOWER_WANTS: String = "말 걸기 · 종루 · {item} {have}/{n}"
const TOWER_GAVE: String = "종루에 {item} {n}개를 보탰습니다 · 남은 몫 {left}"
const TOWER_GAVE_MONEY: String = "종루에 {item} {n}닢을 보탰습니다 · 남은 몫 {left}"
const TOWER_BY_OTHER: String = "다른 이가 종루에 {item} 몫을 보탰습니다 · 남은 몫 {left}"
const TOWER_FULL: String = "종루에 들 몫이 모두 찼습니다 · 새벽에 한 단계 올라갑니다"
## The silver axe's card at the anvil while the tower wants wood (Belfry.wants_wood).
const TOWER_AXE: String = "종루에 보탤 나무를 더 빨리 모읍니다."
const TOWER_LEFT: PackedStringArray = ["", "하나", "둘", "셋"]
const HINT_TOWER: String = "종루에 보탤 것이 가방에 다 모였습니다 · {who}"
## How far he is with a share (life.md, 52): the note as more of it comes into the bag, and the row when it has nothing else to say.
const TOWER_COUNT: String = "종루에 보탤 {item} {have}/{n}"
const TOWER_COUNT_MONEY: String = TOWER_COUNT + "닢"
const HINT_TOWER_COUNT: String = "{count} · {who}"
## What the dawn brought of it, by the stage that begins then (Belfry.stage).
const TOWER_DAWN: PackedStringArray = ["", "마을에 종루를 지을 터를 잡았습니다 · {way}", "종루의 터를 닦았습니다", "종루의 뼈대가 섰습니다", "종루에 지붕을 올렸습니다",
	"종루를 다 지었습니다 · 해 질 녘마다 종이 울립니다"]
## In a dungeon as the evening begins, once it stands: instead of DUSK.
const TOWER_BELL: String = "마을의 종이 울립니다 · 곧 밤입니다"
## The note beside the thanks: what the hand-over paid.
const VILLAGER_PAID: String = "은화 {money}닢을 받았습니다"
const VILLAGER_BAG_FULL: String = "드릴 은화가 있는데 가방이 가득 찼네요. 한 칸만 비우고 다시 말씀해 주세요."
const PAID_GIFT: String = "은화 {money}닢과 함께 {items}를 받았습니다"
const VILLAGER_BAG_FULL_GIFT: String = "오늘은 따로 드릴 것도 있는데 가방에 자리가 모자라네요. 두어 칸 비우고 다시 말씀해 주세요."
## A villager's tale (VillageTales), by the number of favours it takes. PROVISIONAL words, all of them, and what they say of his past is the
## person's to settle (life.md, what is to be chosen).
const VILLAGER_TALES: Dictionary[StringName, Dictionary] = {
	&"farmer": {
		VillageTales.BEGINS: "재가 밭을 덮던 해에 고향을 떠났습니다. 손에 쥔 건 씨앗 한 줌뿐이었지요.",
		VillageTales.GIVES: "낡은 허수아비를 새로 세웠습니다. 아침마다 그 곁에 씨앗 하나를 놓아둘게요.",
		VillageTales.ENDS: "고향에서 가져온 흙을 오늘 여기 밭에 섞었습니다. 이제 여기가 제 밭이에요. 이 씨앗도 받아 주세요.",
	},
	&"smith": {
		VillageTales.BEGINS: "마지막으로 벼린 칼이 하나 있습니다. 누구 손에 갔는지는 지금도 모릅니다.",
		VillageTales.GIVES: "대장간 앞에 숫돌을 새로 놓았습니다. 떠나기 전에 하루 한 번, 손에 든 것을 손질하고 가십시오.",
		VillageTales.ENDS: "그 칼이 돌아왔습니다. 녹여서 등불 기둥을 만들었습니다. 이번에는 누구 손에 가는지 알겠군요.",
	},
	&"miller": {
		VillageTales.BEGINS: "바람이 멎었던 날을 셉니다. 풍차가 서 있으면 마을이 유난히 조용하거든요.",
		VillageTales.GIVES: "풍차 곁에 바람개비를 세웠습니다. 도는 모양을 보면 내일 아침 날씨를 알 수 있어요.",
		VillageTales.ENDS: "바람이 멎은 날을 이제 세지 않습니다. 멎으면 멎은 대로 수프를 끓이면 되더군요. 식기 전에 가져가세요.",
	},
	&"innkeeper": {
		VillageTales.BEGINS: "위층에 비워 둔 방이 하나 있어요. 곧 돌아온다던 손님이 짐을 두고 갔거든요.",
		VillageTales.GIVES: "여관 앞 식탁에 오늘의 부탁을 모두 적어 두었어요. 나서기 전에 한번 들여다보세요.",
		VillageTales.ENDS: "그 방을 오늘 다른 손님에게 내드렸어요. 짐은 제가 맡아 두려고요. 스튜가 넉넉하니 가져가세요.",
	},
}
## [the line, when it is true]: at = the hours (DayClock.Phase), tier / below = the altar's tier, leader / saint = that boss fell or still stands,
## plot = that house stands, home = the altar is on the plaza (they gather there in the evening only then), tale = so many favours of his or more.
const _LIT: Array = [DayClock.Phase.DAY]
const _LATE: Array = [DayClock.Phase.DUSK, DayClock.Phase.NIGHT, DayClock.Phase.DAWN]
## [the line, the deed of the players it is of (VillageDeeds; a creature by its kind)]. PROVISIONAL words, all of them.
## The two that speak of what he did himself: in a session only to who did (VillagerTalk.Visit._may_hear).
const ROAD_BY_HIM: String = "순례길에 등불 기둥을 세우셨더군요. 이제 손이 제법 여무셨습니다."
const POSTS_BY_HIM: String = "그 등불 기둥은 어디에 세우셨습니까? 언제 한번 보러 가지요."
const VILLAGER_NOTICES: Dictionary[StringName, Array] = {
	&"farmer": [
		["저녁이면 등불 여우가 제단 빛 안에 와 앉던데요. 꼬리가 등불처럼 환해요.", &"lamp_fox"],
		["아침에 은빛 사슴이 빛 끝에 서 있는 걸 봤어요. 일하던 손이 멈추더군요.", &"silver_stag"],
		["순례길에 등불이 섰던데요. 멀리서도 길이 보이니 마음이 놓입니다.", &"road"],
		["풀밭에 버섯이 둥글게 돋았더군요. 안개 낀 아침에나 보는 거예요.", &"ring"],
		["익은 작물이 밭에 남아 있던데요. 이제 거두셔도 됩니다.", &"ripe"],
		["밭에 오던 토끼 한 마리가 던전으로 뛰어 들어갔어요. 겁이 많아서 혼자서는 못 나올 텐데요.", &"hare_gone"],
		["토끼가 돌아왔더군요. 밭 곁에 앉아서 제가 일하는 걸 빤히 봅니다.", &"hare"],
	],
	&"innkeeper": [
		["등불 여우가 밤새 꼬리를 밝히고 있어요. 등불 하나는 덜 걸어도 되겠어요.", &"lamp_fox"],
		["재 올빼미는 낮에 졸고 밤에만 눈을 떠요. 새벽까지 깨어 있는 손님이 하나 늘었네요.", &"ash_owl"],
		["순례자가 등불을 보고 찾아온다지요. 따뜻한 물이라도 데워 둘까 봐요.", &"road"],
		["바깥에 벽을 두르고 불을 켠 방이 생겼다면서요? 그 정도면 여관이지요.", &"shelter"],
		["밭 곁의 토끼 보셨어요? 쓰다듬어 주면 한 바퀴를 뛰어요.", &"hare"],
	],
	&"smith": [
		[ROAD_BY_HIM, &"road"],
		["밖에 지은 방 말입니다. 문을 꼭 닫아야 쉴 수 있습니다. 문단속부터 하세요.", &"shelter"],
		["재 올빼미가 낮에는 옆에 가도 졸고 있더군요. 배짱이 좋습니다.", &"ash_owl"],
	],
	&"miller": [
		["은빛 사슴이 저를 가만히 바라보더군요. 저도 한참 서 있었습니다.", &"silver_stag"],
		["순례길에 등불이 켜지니 땅에도 별자리가 생긴 것 같습니다.", &"road"],
		["둥글게 돋은 버섯 보셨습니까? 어릴 때는 그 안에 들어가면 안 된다고 들었습니다.", &"ring"],
	],
}
## What each says of what the player carries (Renown), by its kind. A name that was earned is told of as that; a gleam, which is paid for, only as what it
## does. {weapon} = it, as that deed names it. PROVISIONAL words, all of them.
const VILLAGER_RENOWN: Dictionary[StringName, Dictionary] = {
	&"farmer": {
		Renown.FIRST: "{weapon}, 이름 들었어요. 처음 해내신 일이 그대로 이름이 됐다면서요?",
	},
	&"innkeeper": {
		Renown.VOW: "{weapon}, 손님들이 그 이름을 다 알아요. 다짐을 끝까지 지키셨다면서요?",
		Renown.RARE: "입으신 갑옷, 처음 보는 가죽이네요. 손님들이 자꾸 쳐다봐요.",
	},
	&"smith": {
		Renown.VOW: "{weapon}. 다짐을 지켜서 얻은 이름이라지요. 그런 이름은 모루에서 나오지 않습니다.",
		Renown.FIRST: "{weapon}, 다들 그렇게 부르더군요. 철 무기로 해내신 일이 이름이 됐습니다.",
		Renown.GLEAM: "이름에 은을 먹이셨더군요. 이제 때린 자리에서 그 빛이 튈 겁니다.",
		Renown.SILVER: "은 무기를 드셨군요. 고칠 때도 은이 듭니다. 주괴 하나는 남겨 두십시오.",
	},
	&"miller": {
		Renown.DAY: "{weapon}, 좋은 이름입니다. 하루하루 해내신 일이 쌓여 이름이 됐다지요.",
		Renown.AFRESH: "빈손으로 시작해 얻으신 이름이라지요. {weapon}, 다들 그렇게 부릅니다.",
	},
}
## The innkeeper's on the third way down, which she has before anything else once (VillagerTalk.Visit.tells_of_ground). PROVISIONAL words, as the other three's of it.
const GROUND_OPEN: String = "땅이 갈라졌다고 손님들이 창가에서 떨어지질 않아요. 가시더라도 따뜻한 것 드시고 가세요."
const VILLAGER_LINES: Dictionary[StringName, Array] = {
	&"farmer": [
		["마을 텃밭은 빛이 없어도 되지만, 다른 밭은 제단 빛이 떠나면 시들어요.", {}],
		["물은 {water}이면 마릅니다. 젖은 밭에서만 자라니 자주 들여다보세요.", {}],
		["약초는 {herbalist}가 거두면 상급이 되더군요. 손끝이 다른가 봅니다.", {}],
		["벤 나무도 때가 되면 그루터기에서 다시 자랍니다. 서두를 것 없지요.", {}],
		["안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요.", {"at": _LIT, "sky": [Weather.Kind.CLEAR]}],
		["아직은 조용한 마을입니다. 제단이 밝아지면 사람들이 돌아올 거예요.", {"below": 1}],
		["여관에 불이 켜지니 저녁 먹을 데가 생겼습니다. 다 덕분이에요.", {"tier": 1, "plot": &"inn"}],
		["해가 지면 저는 제단 곁으로 갑니다. 거기까지는 이단이 못 들어오거든요.", {"at": _LATE, "home": true}],
		[ORDER_LAMP, {"at": _LATE, "home": true}],  # the same hours as VillagerTalk.ORDER_WHEN
		["밤에는 이단이 두 배로 늘어요. 먼 밭일은 내일 하세요.", {"at": _LATE}],
		["지도자가 쓰러졌다지요. 오랜만에 푹 잤습니다.", {"leader": true, "saint": false}],
		["성자까지 쉬게 해 주셨군요. 이제 먼 땅에도 풀이 나겠지요.", {"saint": true, "ground": false}],
		["텃밭은 제가 보고 있을게요. 거긴 불이 땅에 남는다니 발밑부터 보세요.", {"ground": true}],
		["그쪽이 조용하니 밭일이 손에 잡힙니다. 다음 씨앗을 골라 두려고요.", {"demon": true}],
		["비가 오면 물뿌리개는 쉬어도 됩니다. 심은 작물은 알아서 젖어요.", {"sky": [Weather.Kind.RAIN]}],
		["이런 날은 흙이 부드러워서 괭이가 쑥쑥 들어가요.", {"sky": [Weather.Kind.RAIN]}],
		["안개가 깊네요. 밭두렁에서 발을 헛디디지 않게 조심하세요.", {"sky": [Weather.Kind.FOG]}],
		["둥글게 돋은 버섯은 하루 그냥 둬 보세요. 이튿날 한가운데에 약초가 나더군요.", {"sky": [Weather.Kind.FOG]}],
		["바람이 세네요. 울타리가 또 넘어갈까 봐 걱정입니다.", {"sky": [Weather.Kind.WIND]}],
		["바람 분 이튿날에는 빈 밭을 보세요. 심지도 않은 싹이 나 있기도 해요.", {"sky": [Weather.Kind.WIND]}],
		["새벽 공기는 달아요. 그때 물을 주면 작물이 더 좋아하는 것 같아요.", {}],
		["씨앗은 심은 만큼 돌아옵니다. 몇 알은 꼭 남겨 두세요.", {}],
		["오늘은 밭일을 일찍 접으려고요. 저녁에 제단 앞에서 다 같이 춤추기로 했거든요.", {"feast": true, "at": _LIT}],
		["발이 꼬여도 아무도 안 웃어요. 같이 도시지요.", {"feast": true, "at": _LATE}],
		["그때 쥐고 온 씨앗이 아직도 이 밭에서 돌고 있습니다.", {"tale": VillageTales.BEGINS}],
		["허수아비 옷은 집에 있던 헌 옷이에요. 새들이 사람인 줄 알더군요.", {"tale": VillageTales.GIVES + 1}],
		["흙을 섞고 나니 밭 냄새가 고향하고 똑같아졌어요.", {"tale": VillageTales.ENDS}],
	],
	&"innkeeper": [
		["먼 길 가시기 전에 고기라도 챙기세요. 먹으면 다친 데가 좀 나아요.", {}],
		["창고 상자는 다 같이 쓰는 거예요. 무거운 건 넣어 두고 다니세요.", {}],
		["죽으면 가방 속 재료를 절반쯤 떨어뜨린답니다. 귀한 건 두고 가세요.", {}],
		["상인 물건은 떨어져도 얼마 지나면 다시 들어와요.", {}],
		["어서 오세요. 아침 수프는 다 나갔지만 이야기라면 얼마든지 있어요.", {"at": _LIT}],
		["오늘도 무사히 저녁이네요. 제단 불빛을 보면 마음이 놓여요.", {"at": _LATE, "home": true}],
		["어두운데 어디 가시려고요? 횃불은 길만 밝힐 뿐 이단은 못 막아요.", {"at": _LATE}],
		["타락한 던전이 열렸다고 손님들이 수군거려요. 부디 조심하세요.", {"tier": 1, "saint": false}],
		["풍차가 도니까 빵 굽는 날이 늘었어요. 창문만 열면 냄새가 나지요?", {"tier": 2, "plot": &"mill"}],
		["성자 이야기를 들었어요. 그분도 이제는 편히 쉬시겠지요.", {"saint": true}],
		[GROUND_OPEN, {"ground": true}],
		["손님들이 이제 갈라진 땅 얘기를 안 하세요. 저녁이 뭐냐고만 물으시네요.", {"demon": true}],
		["비 맞지 말고 처마 밑으로 들어오세요. 수건 드릴까요?", {"sky": [Weather.Kind.RAIN]}],
		["빗소리 들으면서 마시는 약초 차가 제일이에요.", {"sky": [Weather.Kind.RAIN]}],
		["안개 낀 날엔 손님들이 길을 헤매요. 등불을 하나 더 걸어 둬야겠어요.", {"sky": [Weather.Kind.FOG]}],
		["바람이 불어서 빨래가 금방 마르겠어요. 날아가지만 않으면요.", {"sky": [Weather.Kind.WIND]}],
		["새벽에 떠나는 손님들은 늘 말수가 적더라고요. 저도 조용히 배웅만 해요.", {}],
		["모두 제단에 모여 기도하는 저녁이 저는 제일 좋아요.", {"at": _LATE, "home": true}],
		["날이 맑으니 오늘 저녁엔 다들 춤추러 나올 거예요. 해 질 녘에 제단 앞으로 오세요.", {"feast": true, "at": _LIT, "sky": [Weather.Kind.CLEAR, Weather.Kind.WIND]}],
		["여관을 비워 두고 나왔어요. 이런 밤에 방에 있을 손님은 없으니까요.", {"feast": true, "at": _LATE}],
		["떠나는 손님에게는 언제 오시는지 꼭 여쭤봐요. 대답을 못 들은 적이 있어서요.", {"tale": VillageTales.BEGINS}],
		["식탁의 부탁은 새벽마다 새로 써요. 글씨가 삐뚤어도 봐주세요.", {"tale": VillageTales.GIVES + 1}],
		["그 방 창에 불이 켜지니까 여관이 꽉 찬 것 같아요.", {"tale": VillageTales.ENDS}],
	],
	&"smith": [
		["장비는 부서지기 전에 고치세요. 모루에 주괴만 있으면 됩니다.", {}],
		["철광석은 {miner}만 캡니다. 급하면 상인에게도 조금 있고요.", {}],
		["구리는 던전 벽에서 누구나 캘 수 있습니다. 곡괭이만 챙기세요.", {}],
		["한 번 죽었다 깨어나면 장비도 같이 상합니다. 돌아오면 모루부터 들르세요.", {}],
		["불은 아침에 붙여야 종일 갑니다. 필요한 게 있으면 말씀하세요.", {"at": _LIT}],
		["망치질은 해 지면 멈춥니다. 다들 자야 하니까요.", {"at": _LATE}],
		["이단은 문을 못 엽니다. 벽만 잘 쌓아도 밤이 한결 편하지요.", {"at": _LATE}],
		["은이 묻힌 곳은 타락한 던전뿐입니다. 은 장비는 철보다 오래갑니다.", {"tier": 1}],
		["제단을 더 올리려면 성자의 성유물이 있어야 한답니다.", {"tier": 1, "below": 2, "saint": false}],
		["성자를 쓰러뜨린 무기라니, 언제 한번 구경시켜 주십시오.", {"saint": true}],
		["이제 상인도 은광석을 조금 들여옵니다. 급할 때 들러 보십시오.", {"saint": true}],
		["갈라진 땅 속 돌은 은보다 단단하답니다. 캐 오시면 모루에서 벼려 보십시오.", {"ground": true}],
		["망치를 내려놓고 한참 서 있었습니다. 급한 일이 없는 날이 오긴 오는군요.", {"demon": true}],
		["비 오는 날은 쇠가 빨리 식습니다. 손을 재게 놀려야지요.", {"sky": [Weather.Kind.RAIN]}],
		["이 비에 장작까지 젖으면 큰일입니다.", {"sky": [Weather.Kind.RAIN]}],
		["안개가 끼면 망치 소리가 멀리 못 갑니다. 조용해서 좋다는 사람도 있더군요.", {"sky": [Weather.Kind.FOG]}],
		["바람이 불면 풀무질을 덜 해도 됩니다. 이런 날은 불이 잘 붙지요.", {"sky": [Weather.Kind.WIND]}],
		["무기는 떠나기 전에 한 번 더 보십시오. 싸우다 부러지면 늦습니다.", {}],
		["칼을 넘길 때는 이름을 물어 두어야 합니다. 저는 한 번 그러지 못했습니다.", {"tale": VillageTales.BEGINS}],
		["숫돌은 물을 아끼지 말아야 합니다. 마른 돌은 날을 태웁니다.", {"tale": VillageTales.GIVES + 2}],  # his comes a favour later (VillageTales.LATER)
		[POSTS_BY_HIM, {"tale": VillageTales.ENDS}],
		["지도자가 쓰러졌다는 소식에 망치가 다 가볍습니다.", {"leader": true, "saint": false}],
		["저녁에 춤을 춘답니다. 저는 박자만 맞출 겁니다. 아마도요.", {"feast": true, "at": _LIT}],
		["망치질보다 이게 더 숨이 찹니다.", {"feast": true, "at": _LATE}],
	],
	&"miller": [
		["바람 좋은 날엔 풍차가 노래를 합니다. 가만히 들어 보세요.", {}],
		["기운 물약을 마시면 한동안 발이 빨라집니다. 급할 때 좋지요.", {}],
		["{archer} 손에 잡힌 짐승은 가죽이 고와요. 저는 흉내도 못 냅니다.", {}],
		["제단 단계가 오를수록 빛이 멀리 닿습니다. 풍차 위에서도 보여요.", {}],
		["소매가 하얗다고 웃지 마세요. 이게 다 밀가루입니다.", {"at": _LIT}],
		["밤바람이 차네요. 저는 조금만 더 빛을 쬐다 들어가렵니다.", {"at": _LATE, "home": true}],
		["밤에는 유난히 사나운 이단이 섞여 다닙니다. 혼자 멀리 가지 마세요.", {"at": _LATE}],
		["여기에 다시 풍차가 돌 줄은 몰랐습니다. 고맙습니다.", {"tier": 2}],
		["이단 사당을 부수면 그 구역은 더 번지지 않습니다. 풍차 위에서 다 보이지요.", {"saint": false}],
		["성자가 잠든 뒤로 먼 하늘이 맑아졌습니다. 자꾸 올려다보게 되네요.", {"saint": true, "ground": false}],
		["풍차 위에 올라가면 갈라진 땅이 보입니다. 한 번 보고 얼른 내려왔습니다.", {"ground": true}],
		["이제는 풍차 위에서 그쪽을 봐도 괜찮습니다. 내려오기가 싫어지네요.", {"demon": true}],
		["비가 오면 밀가루가 눅눅해집니다. 자루를 안으로 들여야겠어요.", {"sky": [Weather.Kind.RAIN]}],
		["풍차 지붕을 두드리는 빗소리가 꼭 박수 같지 않습니까?", {"sky": [Weather.Kind.RAIN]}],
		["안개 낀 날 풍차 위에 서면 구름 속에 있는 것 같아요.", {"sky": [Weather.Kind.FOG]}],
		["바람이 참 좋습니다. 오늘은 밀을 두 배는 빻겠습니다.", {"sky": [Weather.Kind.WIND]}],
		["바람이 셀 때는 날개 가까이 가지 마세요. 보기보다 빠릅니다.", {"sky": [Weather.Kind.WIND]}],
		["새벽에는 온 마을에 빵 냄새가 퍼집니다. 제 자랑이지요.", {}],
		["오늘 저녁엔 풍차도 쉬고 저도 춤을 춥니다. 하늘을 보니 비는 안 오겠어요.", {"feast": true, "at": _LIT, "sky": [Weather.Kind.CLEAR, Weather.Kind.WIND]}],
		["밀가루가 날려도 봐주세요. 돌다 보면 어쩔 수가 없습니다.", {"feast": true, "at": _LATE}],
		["지도자가 쓰러진 뒤로는 던전 쪽 바람에서도 재 냄새가 덜 납니다.", {"leader": true, "saint": false}],
	],
}
## What each says when it asks ({item} {n} for {money} silver), by the thing asked for.
const VILLAGER_ASKS: Dictionary[StringName, Dictionary] = {
	&"farmer": {
		&"meat": "고된 날엔 고깃국이 제일이지요. {item} {n}개만 구해 주시면 은화 {money}닢 드릴게요.",
		&"roast_meat": "밭에서 먹을 점심을 못 챙겨 나왔습니다. {item} {n}개만 구해 주시면 은화 {money}닢 드릴게요.",
		&"potion_buff": "오늘은 밭을 두 뙈기나 갈아야 해요. {item} {n}개만 부탁드려요. 은화 {money}닢 드릴게요.",
		&"wild_healing": "모종으로 쓸 {item}가 모자랍니다. {n}개만 구해 주시면 은화 {money}닢을 드릴게요.",
		&"wild_buff": "허리가 뻐근해서 {item}를 달여 먹으려고요. {n}개만 부탁드려요. 은화 {money}닢이면 될까요?",
		&"log": "울타리가 또 넘어갔네요. {item} {n}개만 가져다주시면 은화 {money}닢을 드리겠습니다.",
		&"stone_a": "밭둑을 다시 쌓으려고 합니다. {item}이나 {n}개만 모아 주시겠어요? 은화 {money}닢 드릴게요.",
		&"planks": "닭장 문이 떨어졌어요. {item} {n}개만 있으면 되는데, 은화 {money}닢에 부탁드려도 될까요?",
	},
	&"innkeeper": {
		&"crystal_fire": "손님방 등잔에 넣을 결정이 필요해요. {item}이나 하나만 부탁드려요. 은화 {money}닢 드릴게요.",
		&"torch": "밤길 가시는 손님께 들려 드릴 {item}이 떨어졌어요. {n}개만 부탁드려요. 은화 {money}닢이에요.",
		&"meat": "저녁에 스튜를 끓이려는데 {item}가 없네요. {n}개만 구해 주시면 은화 {money}닢 드릴게요.",
		&"mushroom_soup": "감기 든 손님이 계셔서요. {item} {n}그릇만 부탁드려요. 은화 {money}닢 드릴게요.",
		&"log": "난로에 넣을 {item}가 간당간당해요. {n}개만 부탁드려요. 은화 {money}닢을 챙겨 둘게요.",
		&"wild_healing": "손님들께 {item} 차를 내드리고 싶어요. {n}개만 구해 주시면 은화 {money}닢 드릴게요.",
		&"potion_healing": "다친 손님이 있어서요. {item} {n}개만 구해 주실 수 있나요? 은화 {money}닢을 드릴게요.",
		&"potion_buff": "새벽에 떠날 손님이 {item}을 찾으세요. {n}개만 부탁드려요. 은화 {money}닢이에요.",
	},
	&"smith": {
		&"planks": "연장 자루를 깎을 {item}가 필요합니다. {n}개만 가져오시면 은화 {money}닢을 드리지요.",
		&"meat": "불 앞에서 종일 서 있으려면 든든히 먹어야 합니다. {item} {n}개에 은화 {money}닢 드리겠습니다.",
		&"ore_copper": "화덕이 놀고 있습니다. {item} {n}개만 가져오시면 은화 {money}닢을 드리지요.",
		&"log": "숯을 구울 {item}가 떨어졌습니다. {n}개면 됩니다. 은화 {money}닢 드리겠습니다.",
		&"stone_a": "화덕 벽에 금이 갔습니다. {item}이나 {n}개만 모아 주십시오. 은화 {money}닢 드리지요.",
		&"ingot_copper": "경첩을 만들려는데 {item}가 모자랍니다. {n}개에 은화 {money}닢, 어떻습니까?",
		&"ore_silver": "제단 등잔을 손보려고 합니다. {item} {n}개만 구해 주시면 은화 {money}닢을 드리지요.",
		&"ore_third": "한번 녹여 보고 싶은 돌이 있습니다. {item} {n}개만 캐 오시면 은화 {money}닢을 드리지요.",
		&"crystal_fire": "연장에 박을 결정이 필요합니다. {item}이나 하나만 가져다주십시오. 은화 {money}닢 드리지요.",
	},
	&"miller": {
		&"stone_a": "풍차 언덕의 돌담이 헐었습니다. {item}이나 {n}개만 모아 주시겠어요? 은화 {money}닢 드릴게요.",
		&"potion_healing": "자루를 나르다 손목을 삐끗했어요. {item} {n}개만 구해 주시면 은화 {money}닢을 드리겠습니다.",
		&"planks": "풍차 날개에 덧댈 {item}가 필요합니다. {n}개만 부탁드려요. 은화 {money}닢 드릴게요.",
		&"wild_buff": "밀가루 자루를 나르다 지쳤습니다. {item} {n}개만 구해 주시겠어요? 은화 {money}닢 드릴게요.",
		&"log": "굴대를 받칠 {item}가 있어야겠어요. {n}개 가져다주시면 은화 {money}닢을 드리겠습니다.",
		&"meat": "빵만 먹고 살 수는 없더군요. {item} {n}개만 구해 주시면 은화 {money}닢 드릴게요.",
		&"pot_stew": "오늘은 다 같이 둘러앉아 먹고 싶습니다. {item} 하나만 끓여다 주시면 은화 {money}닢 드릴게요.",
		&"ingot_copper": "맷돌 축에 두를 {item}가 모자랍니다. {n}개만 부탁드려요. 은화 {money}닢입니다.",
	},
}
## The same of a crystal while the elite of the day is to be found (DayMark; 임시 글): {way} NamesKo.COMPASS from the stairs down there, {trick} its trick's name with 을 or 를.
const VILLAGER_MARKS: Dictionary[StringName, String] = {
	&"smith": "던전 층계에서 {way} 깊은 곳에 {trick} 쓰는 자가 있답니다. 그자의 결정을 가져오시면 은화 {money}닢 드리지요.",
	&"innkeeper": "던전 층계에서 {way} 깊은 곳에 {trick} 쓰는 자가 있대요. 그 결정을 가져다주시면 은화 {money}닢 드릴게요.",
}
## Of one in the second dungeon, where none of them is a person: {trick} its trick's name with 이라 or 라.
const VILLAGER_MARKS_BELOW: Dictionary[StringName, String] = {
	&"smith": "타락한 던전 층계에서 {way} 깊은 곳에 {trick} 불리는 것이 있답니다. 그 결정을 가져오시면 은화 {money}닢 드리지요.",
	&"innkeeper": "타락한 던전 층계에서 {way} 깊은 곳에 {trick} 불리는 게 있대요. 그 결정을 가져오시면 은화 {money}닢 드릴게요.",
}
## The same from the second who asks for one that day: he has heard of that elite already.
const VILLAGER_MARKS_TOO: Dictionary[StringName, String] = {
	&"smith": "던전 {way}의 그자 얘기는 들으셨지요? 저도 결정이 하나 필요합니다. 은화 {money}닢 드리지요.",
	&"innkeeper": "던전 {way}의 그자 얘기는 들으셨죠? 저도 결정이 하나 필요해요. 은화 {money}닢 드릴게요.",
}
const VILLAGER_MARKS_BELOW_TOO: Dictionary[StringName, String] = {
	&"smith": "타락한 던전 {way}의 그것 얘기는 들으셨지요? 저도 결정이 하나 필요합니다. 은화 {money}닢 드리지요.",
	&"innkeeper": "타락한 던전 {way}의 그것 얘기는 들으셨죠? 저도 결정이 하나 필요해요. 은화 {money}닢 드릴게요.",
}
## The farmer to who tries a weapon on his scarecrow (StrawWord): the first time in a day (in this order, then the one heard longest ago), and the once that
## another weapon of the same kind did more, or less, than the one before it. PROVISIONAL words.
const STRAW_FIRST: Array[String] = [
	"지푸라기가 튀는 걸 보니 제법 아프겠는데요. 더 쳐 보셔도 돼요.",
	"또 시험하러 오셨어요? 그 친구는 맞는 게 일이니 걱정 마세요.",
	"짚은 얼마든지 다시 묶으면 되니까 마음껏 해 보세요.",
]
const STRAW_BETTER: String = "아까 것보다 훨씬 매섭네요. 그걸로 하세요."
const STRAW_WORSE: String = "번갈아 쳐 보시는군요. 저라면 아까 걸 들겠어요."
const VILLAGER_THANKS: Dictionary[StringName, Array] = {
	&"farmer": ["아이고, 고맙습니다. 덕분에 오늘 일을 마치겠네요.", "제가 구하러 다녔으면 밭을 하루 비웠을 거예요. 정말 고맙습니다.",
		"이렇게 빨리 구해 오시다니요. 여기 은화 받으세요.", "이제 마음 놓고 괭이를 잡겠어요. 고맙습니다."],
	&"innkeeper": ["정말 고마워요. 다음에 오시면 따뜻한 자리로 드릴게요.", "고마워요. 손님들 앞에서 난처할 뻔했는데, 덕분에 살았어요.",
		"때맞춰 와 주셨네요. 약속한 은화예요.", "어머, 고마워요. 여관에 꼭 있어야 했거든요."],
	&"smith": ["좋은 물건입니다. 약속한 값입니다.", "말한 대로 가져오셨군요. 쇠도 사람도 이렇게 믿음직해야 합니다.",
		"고맙습니다. 이제 불을 다시 올려야겠군요.", "망치를 놓을 틈이 없었는데, 고맙습니다."],
	&"miller": ["고맙습니다. 은화에 밀가루가 묻었네요. 제 손이 늘 이렇습니다.", "풍차를 멈추고 구하러 갈 참이었습니다. 고맙습니다.",
		"고맙습니다. 힘이 나서 밀가루 자루도 번쩍 들겠어요.", "제 기분이 꼭 바람 만난 풍차 같습니다. 고맙습니다."],
}


## What each says to a player it sees for the first time that day (VillagerHello): that it has a request (another one the next day), else a word in the
## rain, by day, and from dusk on. PROVISIONAL words, all of them.
const VILLAGER_HELLOS: Dictionary[StringName, Dictionary] = {
	&"farmer": {
		&"asks": ["마침 잘 오셨어요! 부탁드릴 게 하나 있는데요.", "안녕하세요! 바쁘지 않으시면 저 좀 도와주실래요?", "안 그래도 찾아뵈려던 참이에요. 부탁이 있어서요."],
		&"rain": ["비 맞으셨네요! 이쪽으로 오세요."],
		&"day": ["안녕하세요! 오늘도 부지런하시네요."],
		&"late": ["이제 들어오세요? 고생하셨어요."],
	},
	&"innkeeper": {
		&"asks": ["어머, 오셨네요! 부탁 하나만 들어주실래요?", "어서 오세요! 안 그래도 찾고 있었어요.", "어머, 마침 잘됐네요. 부탁 좀 드려도 될까요?"],
		&"rain": ["어머, 다 젖으셨네요! 어서 오세요."],
		&"day": ["어서 오세요! 잘 주무셨어요?"],
		&"late": ["어서 오세요. 오늘도 무사히 오셨네요."],
	},
	&"smith": {
		&"asks": ["거기, 잠깐만요. 부탁할 일이 있습니다.", "오셨습니까. 일손이 하나 필요하던 참입니다.", "바쁘십니까? 부탁이 하나 있습니다만."],
		&"rain": ["비가 옵니다. 쇠붙이는 닦아 두십시오."],
		&"day": ["오셨습니까. 다친 데는 없으시지요?"],
		&"late": ["늦으셨군요. 살펴 다니십시오."],
	},
	&"miller": {
		&"asks": ["아, 여기예요! 부탁이 하나 있습니다.", "반갑습니다! 잠깐 시간 좀 내 주시겠어요?", "지나가시는 길이세요? 부탁 하나만 드릴게요."],
		&"rain": ["비가 오네요. 밀가루가 젖지 않아야 할 텐데요."],
		&"day": ["반갑습니다! 오늘 바람은 어떻던가요?"],
		&"late": ["반갑습니다. 저녁 바람이 좋지요?"],
	},
}


## What each says to a player who comes near with all that it asked for (VillagerHello), another each day. PROVISIONAL words, all of them.
const VILLAGER_BROUGHT: Dictionary[StringName, Array] = {
	&"farmer": ["벌써 다 모아 오셨어요? 고생하셨어요!", "어, 그거 제가 부탁드린 거지요? 이리 주세요!", "다 구해 오셨네요! 여기저기 다니셨겠어요."],
	&"innkeeper": ["어머, 부탁드린 걸 다 구해 오셨네요!", "벌써요? 이렇게 빨리 오실 줄은 몰랐어요!", "가방을 보니 알겠어요. 다 구해 오셨지요?"],
	&"smith": ["부탁한 것을 다 가져오셨군요. 이리 주십시오.", "빠르십니다. 마침 그게 있어야 할 참이었습니다.", "수고하셨습니다. 어디, 한번 보겠습니다."],
	&"miller": ["아, 다 모아 오셨군요! 기다리고 있었습니다.", "오, 그겁니다! 딱 필요하던 참이에요.", "벌써 다 구하셨어요? 발이 참 빠르십니다."],
}


## `id`'s hello on day `day`, in phase `phase` (DayClock.Phase) under `sky` (Weather.Kind); `asks`: it has a request to tell of.
static func villager_hello(id: StringName, asks: bool, phase: int, sky: int, day: int) -> String:
	var all: Dictionary = VILLAGER_HELLOS.get(id, {})
	var when: StringName = &"asks" if asks else (&"rain" if sky == Weather.Kind.RAIN else (&"day" if phase == DayClock.Phase.DAY else &"late"))
	var lines: Array = all.get(when, [""])
	return lines[posmod(day, lines.size())]


static func villager_brought(id: StringName, day: int) -> String:
	var all: Array = VILLAGER_BROUGHT.get(id, [""])
	return all[posmod(day, all.size())]


static func villager(id: StringName) -> String:
	return VILLAGERS.get(id, "")


## A crop that is ripe in `ripe` ticks on earth that stays wet for `wet` (-1: as long as it needs).
static func crop_grows(ripe: int, wet: int) -> String:
	var step: int = CROP_STEP_SEC * Config.NET_TICK_RATE
	var up: Callable = func(ticks: int) -> String: return span(ceili(float(ticks) / step) * step)
	return CROP_RIPE_IN.format({"time": up.call(ripe)}) + (CROP_WATER_FOR.format({"time": up.call(wet)}) if wet >= 0 and wet < ripe else "")


## A remark's words with their numbers and names.
## `own`: the class of who hears it ("": not known, the first).
static func villager_line(text: String, own: String = "") -> String:
	var f: Dictionary = facts()
	f["own"] = class_name_of(own if not own.is_empty() else Config.CLASSES[0])
	return text.format(f)


static func tower_ask(id: StringName, r: VillagerTalk.Request) -> String:
	return TOWER_ASKS[id].format({"item": item(r.item), "n": r.count})


static func tower_share(r: VillagerTalk.Request, have: int) -> String:
	return (TOWER_HAND if have >= r.count else TOWER_WANTS).format({"item": item(r.item), "have": have, "n": r.count})


## The note once share `r` was given and `left` more are open.
static func tower_gave(r: VillagerTalk.Request, left: int) -> String:
	if left == 0:
		return TOWER_FULL
	return (TOWER_GAVE_MONEY if r.item == ItemDB.MONEY else TOWER_GAVE).format({"item": item(r.item), "n": r.count, "left": TOWER_LEFT[left]})


## In a session: `id`'s share was given by someone else, and `left` more are open.
static func tower_by_other(id: StringName, left: int) -> String:
	return TOWER_FULL if left == 0 else TOWER_BY_OTHER.format({"item": item(Belfry.ASKS[id]), "left": TOWER_LEFT[left]})


static func tower_dawn(stage: int, way: Vector2) -> String:
	return TOWER_DAWN[stage].format({"way": _compass(way)})


static func tower_count(e: VillagerTalk.Errand) -> String:
	var words: String = (TOWER_COUNT_MONEY if e.item == ItemDB.MONEY else TOWER_COUNT).format({"item": item(e.item), "have": mini(e.have, e.need), "n": e.need})
	return words + (ERRAND_WHOLE if e.have >= e.need else "")


static func tower_count_row(e: VillagerTalk.Errand) -> String:
	return HINT_TOWER_COUNT.format({"count": tower_count(e), "who": villager(e.who[0])})


static func tower_hint(who: StringName) -> String:
	return HINT_TOWER.format({"who": villager(who)})


## The thing a request names ("아무 돌", "아무 결정": any stone, any crystal does).
static func wanted(item_id: StringName) -> String:
	if Element.CRYSTALS.has(item_id):
		return ANY_CRYSTAL
	return stones() if Config.STONES.has(item_id) else item(item_id)


## `id` asking for `n` of `item_id` for `money` silver; for a crystal, with where `mark` stands (null: nowhere).
## `heard`: another one told him of `mark` today.
static func villager_ask(id: StringName, item_id: StringName, n: int, money: int, mark: DayMark.Spot = null, heard: bool = false) -> String:
	if mark != null and Element.CRYSTALS.has(item_id) and VILLAGER_MARKS.has(id):
		var trick_name: String = TRICKS[mark.kind][1 if mark.trick else 0]
		if mark.map == Config.MAP_DUNGEON2:
			return (VILLAGER_MARKS_BELOW_TOO if heard else VILLAGER_MARKS_BELOW)[id].format({"way": side(mark.way), "trick": josa(trick_name, "이라", "라"), "money": money})
		return (VILLAGER_MARKS_TOO if heard else VILLAGER_MARKS)[id].format({"way": side(mark.way), "trick": josa(trick_name, "을", "를"), "money": money})
	var asks: Dictionary = VILLAGER_ASKS.get(id, {})
	var text: String = asks.get(item_id, "")
	return text.format({"item": wanted(item_id), "n": n, "money": money})


## How the note on what `who` ask for begins (Hud.recount: one note for each thing), and the whole of it with `have` of the `need` things in the bag.
static func errand_of(who: Array[StringName]) -> String:
	var first: String = villager(who[0])
	if who.size() == 2:
		first = ERRAND_TWO.format({"one": josa(first, "과", "와"), "two": villager(who[1])})
	elif who.size() > 2:
		first = ERRAND_MORE.format({"one": first, "more": ERRAND_OTHERS[mini(who.size() - 3, ERRAND_OTHERS.size() - 1)]})
	return ERRAND.format({"who": first})


static func errand(who: Array[StringName], item_id: StringName, have: int, need: int) -> String:
	return errand_of(who) + wanted_of(item_id, have, need) + (ERRAND_WHOLE if have >= need else "")


## "회복 약초 3/5"
static func wanted_of(item_id: StringName, have: int, need: int) -> String:
	return ERRAND_COUNT.format({"item": wanted(item_id), "have": mini(have, need), "need": need})


## What they do in return for a request, in place of the thanks (VillageFavour). PROVISIONAL words, all of them; the weather's by Weather.Kind.
const FAVOUR_WATERED: String = "고맙습니다. 답례로 텃밭의 마른 밭 {n}칸에 물을 줘 두었어요."
const FAVOUR_NO_DRY: String = "고맙습니다. 물이라도 주려고 했는데 텃밭에 물 줄 데가 없네요."
const FAVOUR_UNSOWN: String = "고맙습니다. 텃밭에 뭘 심어 두시면 다음에는 물을 줘 둘게요."
const FAVOUR_WEATHER: Array[String] = [
	"고맙습니다. 바람을 보니 내일 아침은 맑겠습니다.",
	"고맙습니다. 내일 아침은 비가 오겠습니다. 밭에 물은 안 주셔도 돼요.",
	"고맙습니다. 내일 아침은 안개가 끼겠습니다. 버섯이 둥글게 돋기도 하는 날이지요.",
	"고맙습니다. 내일 아침은 바람이 세겠어요. 풍차가 신나게 돌겠네요.",
]
## Once his pinwheel stands (VillageTales): the morning after that.
const FAVOUR_WEATHER_AFTER: Array[String] = [
	"고맙습니다. 내일 날씨는 바람개비가 알려 줄 테고, 모레 아침은 맑겠습니다.",
	"고맙습니다. 내일 날씨는 바람개비가 알려 줄 테고, 모레 아침은 비가 오겠습니다.",
	"고맙습니다. 내일 날씨는 바람개비가 알려 줄 테고, 모레 아침은 안개가 끼겠습니다.",
	"고맙습니다. 내일 날씨는 바람개비가 알려 줄 테고, 모레 아침은 바람이 세겠습니다.",
]
const FAVOUR_SHRINE: String = "정말 고마워요. 손님들이 그러는데, 여기서 {way}에 이단 사당이 서 있대요."
const FAVOUR_NO_SHRINE: String = "정말 고마워요. 이제 서 있는 이단 사당이 없다고 손님들이 좋아해요."
const FAVOUR_IRON: String = "고맙습니다. 던전 계단에서 {way}에 철이 남아 있습니다."
const FAVOUR_COPPER: String = "고맙습니다. 던전 계단에서 {way}에 구리가 남아 있습니다."
const FAVOUR_NO_ORE: String = "고맙습니다. 던전 벽에는 이제 남은 구리가 없더군요."


static func favour_side(text: String, way: Vector2) -> String:
	return text.format({"way": _compass(way)})


## What `id` tells as its tale comes to favour number `at` (VillageTales; "": it has none).
static func villager_tale(id: StringName, at: int) -> String:
	var its: Dictionary = VILLAGER_TALES.get(id, {})
	return its.get(at, "")


## What the note says of a villager's `money` silver, with a tale's `gifts` (VillageTales.gifts) if there are any.
static func paid(money: int, gifts: Array = []) -> String:
	if gifts.is_empty():
		return VILLAGER_PAID.format({"money": money})
	var its: PackedStringArray = []
	for row: Array in gifts:
		var id: StringName = row[0]
		its.append("%s %d개" % [item(id), row[1]])
	return PAID_GIFT.format({"money": money, "items": ", ".join(its)})
