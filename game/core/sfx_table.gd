class_name SfxTable
extends RefCounted
## 2-3 (sound round 2, ● game-concept §13 R59): every sound event and its files. Where each file comes from: art/sfx/LICENSE.txt.
## PROVISIONAL, all of it: chosen by the clips' names and measurements, nobody has listened yet. To change one: `--sfx-tour` (core/sfx_tour.gd)
## shows the event's name; put another file of art/sfx in its row, or move its level.

## Row columns: how loud it shall be heard (dB, SfxLevels' measure, where it happens), how many of it at once, its weight (a full house gives
## way to the weightier: 0 small, 1 ordinary, 2 a warning or a turn of the fight that must be heard), its files (one at random), its name in
## the tour, and (optional) semitones off the files' own pitch.
enum Col { LEVEL, VOICES, WEIGHT, FILES, LABEL, SEMITONES }

const STRUCK: String = "impactPunch_medium_000,impactPunch_medium_001,impactPunch_medium_002,impactPunch_medium_003,impactPunch_medium_004"

const EVENTS: Dictionary[StringName, Array] = {
	# a body: walking, weapons, tools
	&"step_grass": [-40.0, 4, 0, "footstep_grass_000,footstep_grass_001,footstep_grass_002,footstep_grass_003,footstep_grass_004", "발걸음 (풀)"],
	&"step_stone": [-40.0, 4, 0, "footstep_concrete_000,footstep_concrete_001,footstep_concrete_002,footstep_concrete_003,footstep_concrete_004",
		"발걸음 (돌)"],
	&"step_wood": [-40.0, 4, 0, "impactWood_medium_000,impactWood_medium_001,impactWood_medium_002,impactWood_medium_003,impactWood_medium_004",
		"발걸음 (나무)", -3.0],
	&"near_miss": [-22.0, 2, 1, "tiny_whistle_whoosh_02", "공격을 아슬아슬하게 비킴", 5.0],
	&"dash": [-30.0, 3, 1, "cloth1,cloth2,cloth3,cloth4", "구르기"],
	&"sword": [-26.0, 3, 1, "swish_7,swish_9", "검 휘두르기: 내려베기 (길고 낮게)", -2.0],
	&"sword_side": [-26.0, 3, 1, "swish_3,swish_8", "검 휘두르기: 횡베기"],
	&"sword_thrust": [-26.0, 3, 1, "swish_1,swish_2", "검 휘두르기: 찌르기 (짧고 높게)", 4.0],
	&"swing": [-29.0, 3, 0, "swish_2,swish_4,swish_5,swish_6", "도구 헛손질"],
	&"pickaxe_swing": [-26.0, 3, 1, "swish_4,swish_5,swish_6,swish_8", "곡괭이 휘두르기", -5.0],
	&"bow_draw": [-33.0, 2, 0, "bow_creak", "활시위를 당김", 7.0],
	&"bow_draw_third": [-28.0, 1, 1, "bow_heavy", "활시위를 당김 (셋째 화살)"],
	&"bow": [-26.0, 3, 1, "pluck_001,pluck_002", "활 쏘기"],
	&"magic": [-26.0, 3, 1, "glass_001,glass_002,glass_003", "인도자: 빛 쏘기"],
	&"throw": [-28.0, 3, 1, "swish_4,swish_6", "병 던지기", -3.0],
	&"pickaxe": [-23.0, 3, 1, "impactMining_000,impactMining_001,impactMining_002,impactMining_003,impactMining_004", "곡괭이"],
	&"axe": [-23.0, 3, 1,
		"chop,impactWood_medium_000,impactWood_medium_001,impactWood_medium_002,impactWood_medium_003,impactWood_medium_004", "도끼"],
	&"hoe": [-27.0, 3, 1,
		"impactSoft_medium_000,impactSoft_medium_001,impactSoft_medium_002,impactSoft_medium_003,impactSoft_medium_004", "괭이"],
	&"sickle": [-25.0, 3, 1, "knifeSlice,knifeSlice2", "낫"],
	&"water": [-28.0, 2, 1, "tiny_water_pour_01", "물 주기"],
	&"drink": [-29.0, 2, 1, "swallow_01,swallow_04,swallow_05", "물약 마시기"],
	&"eat": [-27.0, 2, 1, "crea_eat_01,crea_eat_04", "먹기"],
	&"pour": [-27.0, 2, 1, "tiny_vial_glass_uncork_01", "성수 뿌리기"],
	&"channel": [-25.0, 2, 1, "magical_3", "성기사 정화 기도"],
	&"hit": [-21.0, 5, 1,
		STRUCK, "적이 맞음"],
	&"hit_second": [-21.0, 5, 1, STRUCK, "적이 맞음: 이어서 둘째 (다음이 셋째)", 4.0],
	&"hit_second_3": [-21.0, 5, 1, STRUCK, "적이 맞음: 이어서 둘째, 덜 높게 (안 쓰임)", 3.0],
	&"blow_iron": [-29.0, 1, 0, "wm_hammer_02", "때림: 철 무기 (맞는 소리 위에)", -8.0],
	&"blow_silver": [-29.0, 1, 0, "wm_metal_hit_04", "때림: 은 무기 (맞는 소리 위에)", 4.0],
	&"hurt": [-18.5, 3, 2, "impactPunch_heavy_000,impactPunch_heavy_001,impactPunch_heavy_002,impactPunch_heavy_003,impactPunch_heavy_004",
		"플레이어가 맞음"],
	&"mail_iron": [-25.0, 1, 0, "rsp_armor_light", "맞음: 철 갑옷이 막아 냄", -2.0],
	&"mail_hide": [-25.0, 1, 0, "rsp_cloth_heavy", "맞음: 희귀 갑옷이 막아 냄", -2.0],
	&"mail_silver": [-25.0, 1, 0, "rsp_chainmail1", "맞음: 은 갑옷이 막아 냄", 4.0],
	&"talent_held": [-24.0, 1, 1, "sign_held", "재능이 적을 멈춤"],
	&"death": [-19.5, 4, 1, "impactSoft_heavy_000,impactSoft_heavy_001,impactSoft_heavy_002,impactSoft_heavy_003,impactSoft_heavy_004", "쓰러짐"],
	&"revive": [-21.0, 2, 2, "cure7", "다시 일어남"],
	&"shot_wall": [-28.0, 3, 0, "wm_wood_hit_03,wm_wood_hit_04", "화살이 벽에 박힘"],
	&"blade_stone": [-29.0, 1, 0, "wm_metal_hit_04,wm_hammer_02", "아무도 못 맞힌 칼끝이 벽에 닿음", -2.0],
	&"light_wall": [-32.0, 2, 0, "glass_001,glass_002,glass_003", "인도자: 빛이 벽에 부서짐", 5.0],
	&"light_stops": [-34.0, 1, 0, "glass_001,glass_002,glass_003", "제단의 빛이 석궁의 화살이나 돌진을 막음", 2.0],
	# class skills
	# R85 (사람이 정함): taunt, the flagellant's charge and the priest's chant had human voices; now other sounds of art/sfx (no voice)
	&"taunt": [-20.0, 2, 1, "sfx1_metal_09", "성기사: 도발", 2.0],
	&"crush": [-19.0, 2, 1, "bfh1_hit_02,bfh1_hit_07", "성기사: 내려치기"],
	&"oath": [-20.0, 2, 1, "sfx1_gong_01", "성기사: 수호의 맹세"],
	&"slam": [-18.5, 2, 1, "explosionCrunch_000", "광부: 땅 울리기"],
	&"heavy": [-19.5, 2, 1, "wm_metal_slam_01,sfx1_metal_09", "광부: 내리찍기"],
	&"rocks_call": [-23.0, 2, 1, "quake", "광부: 낙석 예고"],
	&"rocks_land": [-18.0, 2, 1, "explosionCrunch_002", "광부: 낙석"],
	&"last_rock": [-17.0, 2, 1, "explosionCrunch_003", "광부: 대지 융기의 마지막 바위", -3.0],
	&"arrow_pierce": [-24.0, 2, 1, "tiny_whistle_whoosh_02", "궁수: 꿰뚫는 화살"],
	&"arrow_fan": [-24.0, 2, 1, "bow_fan", "궁수: 부채 사격"],
	&"rain_call": [-25.0, 2, 1, "tiny_arrow_feathers_01", "궁수: 화살비 예고"],
	&"rain_land": [-21.0, 3, 1, "wm_wood_falling_02,wm_wood_falling_04", "궁수: 화살비 떨어짐"],
	&"heal": [-23.0, 3, 1, "cure2,cure5", "인도자: 치유"],
	&"toll": [-19.0, 3, 1, "sfx1_bell_01", "인도자: 저녁 종", -10.0],
	&"holy_burst": [-20.0, 2, 1, "rpg_spell_01,rpg_spell_02", "인도자: 성광 폭발"],
	&"blessing": [-21.0, 2, 1, "health_restore", "인도자: 축복"],
	&"sweep": [-22.0, 2, 1, "swish_9,swish_3", "약초사: 휩쓸기", -5.0],
	&"mist": [-26.0, 2, 1, "sfx100v2_air_02", "약초사: 회복 안개", -4.0],
	&"forest": [-24.0, 2, 1, "wm_wood_hit_03", "약초사: 하룻밤 숲", -7.0],
	&"moon_caps": [-26.0, 2, 1, "rsp_bubble3", "약초사: 달버섯"],
	&"heal_pulse": [-31.0, 1, 0, "cure8", "축복, 안개 속에서 회복"],
	&"flask_break": [-23.0, 3, 1, "bfh1_glass_breaking_01,bfh1_glass_breaking_05", "약병 깨짐"],
	&"daze": [-24.0, 2, 1, "sfx1_bell_01", "적이 기절함", -7.0],
	# heretics and beasts: the warning, then the act
	&"foe_wakes": [-30.0, 1, 0, "tiny_soil_steps_01", "화면 밖의 적이 알아차림 (예고보다 작게)", -3.0],
	&"knife_ready": [-25.0, 2, 2, "tiny_knife_unsheathe_02,rsp_unsheathe2,rsp_unsheathe4", "단검 이단: 예고"],
	&"knife_swing": [-26.0, 3, 1, "swish_10,swish_11,swish_12", "단검 이단: 베기"],
	&"crossbow_wind": [-24.0, 2, 2, "winch", "석궁 이단: 감기 (예고)"],
	&"crossbow": [-22.0, 2, 1, "sfx1_shot_01", "석궁 이단: 발사"],
	&"bomb_light": [-23.0, 2, 2, "tiny_match_light_01", "화염병 이단: 불 붙임 (예고)"],
	&"bomb_throw": [-26.0, 2, 1, "swish_5,swish_8", "화염병 이단: 던짐", -3.0],
	&"fire_burst": [-19.5, 3, 1, "fire_staff_6,fire_staff_8", "화염병 이단: 불이 번짐"],
	&"fire_out": [-25.0, 3, 1, "sfx100v2_air_02", "불을 끔"],
	&"whip_ready": [-22.0, 2, 2, "rpg_chain_01,rpg_chain_02", "고행자: 예고 (사슬)"],
	&"whip_charge": [-20.0, 2, 1, "rsp_chainmail1", "고행자: 돌진", -3.0],
	&"priest_chant": [-21.0, 2, 2, "sfx100v2_air_01", "이단 사제: 읊조림 (예고)", -5.0],
	&"priest_cast": [-20.0, 2, 1, "dark_magic_02", "이단 사제: 술법"],
	&"dark_prayer": [-21.0, 1, 2, "dark_magic_02", "이단의 기도가 끝남 (예배 방, 행렬)", -8.0],
	&"runner_call": [-17.0, 1, 2, "sign_horn", "알리러 뛰는 이단: 뿔피리 (예고)"],
	&"shield_hit": [-22.0, 3, 1, "sfx1_metal_08,sfx1_metal_10", "보호막이 막음", -4.0],
	&"shield_break": [-20.0, 2, 1, "wm_wood_breaking_01,wm_wood_breaking_02", "보호막 깨짐"],
	&"hound_growl": [-22.0, 2, 2, "dog_growl,dog_snarl,dog_grumble", "타락한 개: 으르렁 (예고)"],
	&"hound_lunge": [-21.0, 2, 1, "bark_1,bark_2,bark_3", "타락한 개: 덤벼듦"],
	&"swell": [-20.0, 2, 2, "crea_burble_01,crea_burble_02", "부푼 자: 부풂 (예고)"],
	&"body_burst": [-17.0, 2, 2, "wet_splash_04,wet_slime_09", "부푼 자: 터짐"],
	&"pool_clean": [-25.0, 2, 1, "wet_splash_05", "오염 웅덩이 씻김"],
	&"root_ready": [-23.0, 2, 2, "wm_wood_squeak_01,wm_wood_squeak_02", "뿌리 아가리: 뒤틀림 (예고)"],
	&"spit": [-22.0, 2, 1, "crea_spit_01,crea_spit_02", "뿌리 아가리: 뱉기"],
	&"spit_hit": [-26.0, 2, 0, "wet_slime_13,wet_slime_16", "뱉은 것이 떨어짐"],
	&"root_dug": [-21.0, 2, 1, "shovel", "뿌리 아가리를 파냄"],
	&"snare": [-22.0, 2, 1, "sfx1_spring_06,sfx1_spring_08", "덫에 걸림"],
	&"tomb_open": [-18.0, 1, 2, "stone_door", "봉인된 무덤이 열림", -5.0],
	&"boss_called": [-23.0, 1, 1, "quake", "부른 보스가 제 방에 다시 섬", -5.0],
	# boss 1
	&"boss_wake": [-17.0, 1, 2, "rsp_giant2", "보스 1: 깨어남"],
	&"boss_warn_cleave": [-19.0, 1, 2, "tiny_metal_knife_scrape_03", "보스 1: 베기 예고"],
	&"boss_cleave": [-18.0, 1, 2, "swish_9,swish_7", "보스 1: 베기", -9.0],
	&"boss_warn_fire": [-18.0, 1, 2, "fire_staff_3", "보스 1: 불 예고"],
	&"boss_volley": [-19.0, 2, 1, "fire_staff_9,fire_staff_11", "보스 1: 불덩이"],
	&"boss_erupt": [-17.0, 3, 1, "fire_staff_1,fire_staff_16", "보스 1: 불기둥"],
	&"boss_hit": [-21.0, 4, 1, "impactPlate_heavy_000,impactPlate_heavy_001,impactPlate_heavy_002,impactPlate_heavy_003,impactPlate_heavy_004",
		"보스가 맞음"],
	&"boss_phase": [-16.0, 1, 2, "rsp_giant5", "보스 1: 2단계", -3.0],
	&"boss_death": [-15.5, 1, 2, "rsp_giant2", "보스 1: 죽음", -6.0],
	# boss 2
	&"saint_wake": [-17.0, 1, 2, "ghost_moan_05", "보스 2: 깨어남"],
	&"saint_warn_scatter": [-18.5, 1, 2, "rsp_shade11", "보스 2: 오염 흩뿌리기 예고"],
	&"saint_warn_cross": [-19.0, 1, 2, "sfx100v2_misc_12", "보스 2: 빛 십자가 예고", -5.0],
	&"saint_warn_slam": [-18.5, 1, 2, "rsp_shade8", "보스 2: 내려찍기 예고"],
	&"pool_land": [-21.0, 2, 1, "wet_slime_15,wet_slime_10", "보스 2: 웅덩이 떨어짐"],
	&"saint_light": [-17.5, 1, 2, "rsp_spell", "보스 2: 빛 십자가"],
	&"saint_slam": [-16.0, 1, 2, "explosionCrunch_001", "보스 2: 내려찍기"],
	&"root_rise": [-21.0, 2, 2, "tiny_wood_twigs_break_01,tiny_wood_twigs_break_02", "보스 2: 뿌리가 솟음", -4.0],
	&"ward_hit": [-22.0, 3, 1, "sfx1_metal_08,sfx1_metal_10", "보스 2: 웅덩이 위라 반감"],
	&"pillar_crack": [-20.0, 2, 2, "rpg_stones_03,rpg_stones_01", "기둥에 금이 감", -2.0],
	&"pillar_fall": [-18.0, 1, 2, "stone_door", "기둥이 기울어짐 (예고)"],
	&"pillar_land": [-15.5, 1, 2, "explosionCrunch_003", "기둥이 떨어짐"],
	&"swat": [-20.0, 2, 1, "sfx1_metal_10", "휘두른 무기가 날아오는 화살을 쳐 냄", 7.0],
	&"clink": [-26.0, 2, 1, "wm_metal_hit_04,wm_hammer_02", "기둥을 못 깨는 무기, 희귀 생물에 안 듣는 타격"],
	&"saint_phase": [-16.0, 1, 2, "rsp_shade9", "보스 2: 2단계", -3.0],
	&"saint_death": [-15.5, 1, 2, "ghost_moan_01", "보스 2: 죽음"],
	# the world
	&"door_open": [-24.0, 2, 1, "doorOpen_1,doorOpen_2", "문 열기"],
	&"door_close": [-24.0, 2, 1, "doorClose_1,doorClose_2", "문 닫기"],
	&"build_wood": [-23.0, 3, 1, "wm_wood_hammer_01,wm_wood_hammer_02,wm_wood_hit_07", "짓기 (나무)"],
	&"build_stone": [-23.0, 3, 1, "rpg_item_stone_01,bfh1_rock_falling_01", "짓기 (돌)"],
	&"demolish": [-23.0, 3, 1, "wm_wood_falling_01,wm_wood_falling_05,bfh1_falling_05", "허물기"],
	&"torch": [-26.0, 2, 1, "flame", "횃불 놓기"],
	&"tree_fall": [-19.0, 2, 1, "tree_fall", "나무가 쓰러짐"],
	&"rock_break": [-22.0, 2, 1, "rpg_stones_02,rpg_stones_03,bfh1_rock_breaking_01,bfh1_rock_breaking_02", "바위가 부서짐"],
	&"ore_break": [-21.0, 2, 1, "rpg_item_gem_04,rpg_item_gem_01", "광석이 떨어짐"],
	&"plant": [-28.0, 2, 1, "tiny_cloth_pouch_shake_01,tiny_cloth_pouch_shake_02", "씨 심기"],
	&"harvest": [-26.0, 2, 1, "rustle05,rustle09,rustle10,rustle15", "거두기"],
	&"purify": [-23.0, 2, 1, "cure1,cure3", "오염이 씻김"],
	&"shrine_hit": [-22.0, 3, 1, "rpg_stones_04", "이단 제단을 침"],
	&"shrine_break": [-18.0, 1, 2, "explosionCrunch_002", "이단 제단이 무너짐", 2.0],
	&"drop": [-30.0, 2, 0, "dropLeather", "물건이 바닥에 떨어짐", -3.0],
	&"stairs": [-27.0, 1, 1, "tiny_soil_steps_01", "다른 층으로"],
	&"nightfall": [-25.0, 1, 2, "sfx1_gong_01", "밤이 됨", -9.0],
	&"dawn": [-27.0, 1, 2, "bird", "날이 밝음"],
	&"birds_up": [-27.0, 1, 1, "cloth2,cloth4", "새 떼가 날아오름", 5.0],
	&"deer_run": [-24.0, 1, 1, "tiny_soil_steps_01", "사슴 떼가 함께 뜀", 4.0],
	&"stroke": [-27.0, 1, 1, "cure8", "함께 사는 생물을 쓰다듬음", 5.0],
	&"star_falls": [-25.0, 1, 2, "cure8", "별똥별이 지나감", 3.0],
	&"star_lands": [-19.0, 1, 2, "explosionCrunch_002", "별똥별이 떨어짐", -3.0],
	&"belfry": [-20.0, 2, 1, "sfx1_bell_01", "마을의 종: 해가 짐", -14.0],
	&"belfry_below": [-27.0, 2, 1, "sfx1_bell_01", "마을의 종: 던전에서 들림", -14.0],
	&"pilgrim": [-26.0, 1, 1, "sign_hand_bell", "순례자의 손종: 제단에 닿음, 떠남"],
	# the altar and the prayer
	&"prayer_start": [-21.0, 1, 2, "bell_ding3", "기도 시작", -5.0],
	&"prayer_turn": [-22.0, 1, 2, "bell_ding2", "내 차례"],
	&"lamp_lit": [-20.0, 4, 2, "sfx100v2_misc_12", "등불이 켜짐"],
	&"lamp_out": [-24.0, 2, 2, "sfx100v2_air_03", "등불이 꺼짐"],
	&"prayer_end": [-21.0, 1, 2, "magical_1", "기도가 끝남"],
	&"meditate": [-25.0, 2, 1, "magical_4", "묵상 시작"],
	&"meditated": [-23.0, 2, 1, "cure8", "묵상을 마침"],
	&"altar_lift": [-22.0, 1, 1, "tree_creak", "제단을 듦"],
	&"altar_set": [-20.0, 1, 1, "sfx1_slam_03", "제단을 내려놓음"],
	&"altar_raise": [-17.0, 1, 2, "earth_magic", "제단이 한 단계 오름"],
	&"seal_break": [-18.0, 1, 2, "glass_breaking", "먼 봉인이 깨짐", -5.0],
	# the bag, the panels, the stations
	&"pickup": [-29.0, 2, 0, "handleSmallLeather,handleSmallLeather2", "줍기"],
	&"coins": [-27.0, 2, 1, "handleCoins,handleCoins2", "사고팔기"],
	&"equip": [-25.0, 1, 1, "rsp_armor_light,rsp_chainmail1", "만든 무기 들기, 고른 스킬 끼우기, 부서진 갑옷 입기"],
	&"gear_low": [-23.0, 1, 2, "anvil", "장비가 곧 부서짐", -6.0],
	&"gear_break": [-19.0, 1, 2, "wm_metal_slam_01", "장비가 부서짐", 3.0],
	&"craft_hand": [-25.0, 2, 1, "rsp_cloth,rsp_cloth_heavy", "만들기: 손"],
	&"craft_wood": [-25.0, 2, 1, "tiny_handsaw", "만들기: 작업대"],
	&"craft_food": [-24.0, 2, 1, "rsp_bubble,rsp_bubble2,rsp_bubble3", "만들기: 요리", -7.0],
	&"craft_alchemy": [-24.0, 2, 1, "rsp_bubble,rsp_bubble2,rsp_bubble3", "만들기: 조제대"],
	&"simmer": [-31.0, 1, 0, "rsp_bubble2", "젓기: 가장 밝아짐", 5.0],
	&"stir": [-20.0, 1, 1, "rsp_bubble3", "젓기: 때가 맞음", -3.0],
	&"craft_anvil": [-23.0, 2, 1, "anvil", "만들기: 모루"],
	&"hammer_hit": [-18.0, 1, 1, "anvil", "망치질: 때가 맞음", 5.0],
	&"hammer_miss": [-26.0, 1, 1, "wm_hammer_02", "망치질: 빗나감", -5.0],
	&"gear_first": [-17.0, 1, 2, "bell_ding3", "첫 은 장비", -7.0],
	&"gear_third": [-17.0, 1, 2, "bell_ding3", "첫 셋째 장비: 둘째 종", -12.0],
	&"craft_relic": [-23.0, 2, 1, "bell_ding3", "만들기: 성물 제작대"],
	&"vow_kept": [-19.0, 1, 1, "sign_vow_kept", "다짐을 지킴"],
	&"vow_broken": [-22.0, 1, 1, "sign_vow_broken", "다짐이 깨짐"],
	&"chest_open": [-26.0, 1, 1, "creak2", "상자 열기"],
	&"chest_close": [-26.0, 1, 1, "tiny_drawer_close_01", "상자 닫기"],
	&"chest_move": [-29.0, 2, 0, "dropLeather", "상자에 넣고 꺼내기"],
	&"select": [-32.0, 2, 0, "switch_001,switch_002,switch_003", "칸 고르기, 단추"],
	&"open": [-30.0, 1, 1, "bookOpen", "창 열기"],
	&"close": [-30.0, 1, 1, "bookClose", "창 닫기"],
	&"note": [-24.0, 1, 1, "confirmation_001", "알림"],
	&"refuse": [-29.0, 1, 0, "bfh1_wood_hit_02", "안 됨"],
}
## The tour's headings: the first event of each group.
const GROUPS: Dictionary[StringName, String] = {
	&"step_grass": "몸과 도구", &"taunt": "직업 기술", &"foe_wakes": "이단과 타락한 것들", &"boss_wake": "보스 1 이단 지도자", &"saint_wake": "보스 2 타락한 성자",
	&"door_open": "세계", &"prayer_start": "제단과 기도", &"pickup": "가방, 창, 제작",
}
## Bells and chimes keep their note (no pitch wobble).
const TUNED: Array[StringName] = [
	&"lamp_lit", &"prayer_start", &"prayer_turn", &"prayer_end", &"nightfall", &"dawn", &"oath", &"craft_relic", &"blessing", &"saint_warn_cross", &"note",
	&"runner_call", &"pilgrim", &"belfry", &"belfry_below", &"vow_kept", &"vow_broken", &"hammer_hit", &"talent_held", &"stir", &"simmer",
]
## The least time between two of one event (msec) where it is more than Sfx.SAME_MOMENT_MS: a held key, a crowd, a row of circles, a zone
## that heals twice a second (heard every other time).
const GAP_MS: Dictionary[StringName, int] = {
	&"refuse": 380, &"foe_wakes": 1500, &"hound_growl": 160, &"knife_ready": 120, &"boss_erupt": 70, &"purify": 110, &"fire_out": 110, &"heal": 110, &"swell": 120, &"heal_pulse": 900,
	&"light_stops": 500, &"talent_held": 600, &"mail_iron": 160, &"mail_hide": 160, &"mail_silver": 160,
	&"ward_hit": 120, &"boss_volley": 90, &"craft_anvil": 260, &"craft_wood": 260, &"craft_food": 260, &"select": 60, &"note": 250,
}

## Where in its file a sound begins (sec) that has something else before what it is for. A sickle's two files first scrape softly and cut 0.16 and 0.27 s later, long after the
## blade came down.
const FROM: Dictionary[String, float] = {"knifeSlice": 0.21, "knifeSlice2": 0.22}

static var _split: Dictionary[StringName, PackedStringArray] = {}


## Where `file` is played from (sec): past the silence at its start.
static func starts(file: String) -> float:
	var m: Vector4 = SfxLevels.OF.get(file, Vector4.ZERO)
	return FROM.get(file, m.z)


static func level(ev: StringName) -> float:
	return EVENTS[ev][Col.LEVEL]


static func voices(ev: StringName) -> int:
	return EVENTS[ev][Col.VOICES]


static func weight(ev: StringName) -> int:
	return EVENTS[ev][Col.WEIGHT]


static func files(ev: StringName) -> PackedStringArray:
	if not _split.has(ev):
		var joined: String = EVENTS[ev][Col.FILES]
		_split[ev] = joined.split(",")
	return _split[ev]


static func label(ev: StringName) -> String:
	return EVENTS[ev][Col.LABEL]


static func semitones(ev: StringName) -> float:
	var row: Array = EVENTS[ev]
	return row[Col.SEMITONES] if row.size() > Col.SEMITONES else 0.0


static func gap_ms(ev: StringName) -> int:
	return GAP_MS.get(ev, Sfx.SAME_MOMENT_MS)


## How much louder (dB) `file` is played for `ev`: its level less the file's own loudness, its peak never over Sfx.PEAK_MAX_DB.
static func gain_db(ev: StringName, file: String) -> float:
	var m: Vector4 = SfxLevels.OF.get(file, Vector4.ZERO)
	return minf(level(ev) - m.x, Sfx.PEAK_MAX_DB - m.y)
