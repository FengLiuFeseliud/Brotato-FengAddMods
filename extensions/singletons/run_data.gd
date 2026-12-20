extends "res://singletons/run_data.gd"



# 回盾信号：任何来源要给玩家回盾时广播（value=回盾量，player_index=目标玩家）
signal fengliu_shield_regen(value, player_index)


# 狂热信号：任何来源要增加狂热时广播（value=增加量，player_index=目标玩家），由 main 统一结算
signal fengliu_fanatic_add(value, player_index)


# 武器套装效果脚本：只用于读取状态槽常量，不实例化
const WEAPON_SET_EFFECT_SCRIPT = preload("res://mods-unpacked/FengLiu-FengAddMods/effects/weapons/effect_weapon_set.gd")


# 缺失套组而被禁用的角色在悬停预览时抑制 add_item/remove_item（仅匹配同一角色引用）
var fengliu_character_preview_suppressed_item = null


const ALL_SECONDARY_STATS = [
	"consumable_heal",
	"xp_gain",
	"effect_pickup_range",
	"explosion_size",
	"explosion_damage",
	"effect_bouncing",
	"piercing_damage",
	"damage_against_bosses",
	"structure_attack_speed",
	"structure_range",
	"burning_cooldown_reduction",
	"burning_spread",
	"knockback",
	"chance_double_gold",
	"free_rerolls",
	"trees",
	"number_of_enemies",
	"accuracy",

	"hp_start_wave",
	"hp_start_next_wave",

	"fengliu_bullet_scale",
	"fengliu_tree_drop_double",
	"fengliu_rekindling",
	"fengliu_reduce_shield_damage",
	"fengliu_consumable_shield_regen",
	"fengliu_wanted_item_tag_chance",
	"fengliu_hit_shield_drop_consumable",
	"fengliu_puddle_size",
	"fengliu_overheal",
	"fengliu_ignore_knockback_resistance",
	"fengliu_freeze_chance",
	"fengliu_fanatic_duration",
	"fengliu_fanatic_chance",
]


const ALL_SECONDARY_ABS_DEBUFF_STATS = [
	"items_price",
	"reroll_price",
	
	"enemy_speed",
	"enemy_damage",
	"enemy_health"
]


const ALL_ITEM_DEBUFF = [
	"lose_hp_per_second",
	"no_heal",
	"extra_enemies_next_wave",
	"minimum_weapon_cooldowns",
	"hp_cap",
	"lock_current_weapons",
	"fengliu_shield_not_regen"
]


# 自定义属性
const FENGLIU_EXTRA_PRIMARY_STAT_KEYS = [
	"stat_fengliu_shield",
	"stat_fengliu_fanatic"
]


# 需要确保 gain_<属性> 槽位存在的原版属性（用于“修改倍率”效果）
const FENGLIU_EXTRA_STAT_GAIN_KEYS = [
	"fossil_count"
]


# 自定义次要属性
const FENGLIU_EXTRA_SECONDARY_STAT_KEYS = [
	"fengliu_bullet_scale",
	"fengliu_tree_drop_double",
	"fengliu_rekindling",
	"fengliu_reduce_shield_damage",
	"fengliu_consumable_shield_regen",
	"fengliu_wanted_item_tag_chance",
	"fengliu_hit_shield_drop_consumable",
	"fengliu_puddle_size",
	"fengliu_overheal",
	"fengliu_ignore_knockback_resistance",
	"fengliu_freeze_chance",
	"fengliu_fanatic_duration",
	"fengliu_fanatic_chance",
]


# 原版「树」系道具（item_tree / 隐者 / 探索者 / steve）被诅咒后，
# 原版会把整句文案换成 EFFECT_TREES_PLURAL（生成更大量的树木）；
# 这些 key 属于原版逻辑，还原时不得用普通版文案覆盖
const FENGLIU_VANILLA_TREES_TEXT_KEYS = [
	"effect_trees"
]


# 原版「穿透」效果被诅咒后，原版会把整句文案换成 EFFECT_PIERCING_PLURAL；
# 这些 key 属于原版逻辑，还原时不得用普通版文案覆盖
const FENGLIU_VANILLA_PIERCING_TEXT_KEYS = [
	"effect_piercing"
]


# 需要跳过诅咒的物品
const FENGLIU_CURSED_KEEP_VALUE_ITEM_IDS = [
	"item_plastic_candy_jar"
]


# 需要跳过诅咒的物品的哪些效果
const FENGLIU_CURSED_KEEP_VALUE_EFFECT_KEYS = [
	"extra_elite_next_wave_chance"
]


# 次要属性叠加台账
const FENGLIU_TEMP_LEDGER_KEY := "fengliu_secondary_ledger_temp"
const FENGLIU_LINKED_LEDGER_KEY := "fengliu_secondary_ledger_linked"


# 波次强度统计的存档键：单键打包快照 [滑动窗口, 强度基准, 本波强度, 高质量波次数]
const FENGLIU_WAVE_INTENSITY_STATE_KEY := "fengliu_wave_intensity_state"


const FENGLIU_EFFECT_SLOT_KEYS := [
	"fengliu_explode_on_shield_broken",
	"fengliu_not_moving_explosion",
	"fengliu_swap_enemie",
	"fengliu_get_fixed_upgrade",
	"fengliu_get_highest_stat_fixed_upgrade_data",
	"fengliu_no_hit_material",
	"fengliu_full_shield_stat_link",
	"fengliu_acid_puddle_reverse",
	"fengliu_below_hp",
	"fengliu_bomb_explosion"
]


# 各属性升级比例字典
var fengliu_stat_upgrade_ratios = {
	Keys.generate_hash("stat_max_hp"): 3,           # 最大生命
	Keys.generate_hash("stat_armor"): 1,            # 护甲
	Keys.generate_hash("stat_crit_chance"): 3,      # 暴击率
	Keys.generate_hash("stat_luck"): 5,             # 幸运
	Keys.generate_hash("stat_attack_speed"): 5,     # 攻击速度
	Keys.generate_hash("stat_elemental_damage"): 1, # 元素伤害
	Keys.generate_hash("stat_hp_regeneration"): 2,  # 生命回复
	Keys.generate_hash("stat_lifesteal"): 1,        # 吸血
	Keys.generate_hash("stat_melee_damage"): 2,     # 近战伤害
	Keys.generate_hash("stat_percent_damage"): 5,   # 百分比伤害
	Keys.generate_hash("stat_dodge"): 3,            # 闪避
	Keys.generate_hash("stat_engineering"): 2,      # 工程学
	Keys.generate_hash("stat_range"): 15,           # 射程
	Keys.generate_hash("stat_ranged_damage"): 1,    # 远程伤害
	Keys.generate_hash("stat_speed"): 3,            # 移动速度
	Keys.generate_hash("stat_harvesting"): 5,       # 收获
	Keys.generate_hash("stat_fengliu_shield"): 2        
}


var effect_fengliu_add_stat_after_change = Keys.generate_hash("fengliu_add_stat_after_change")
var effect_fengliu_shop_item_count = Keys.generate_hash("fengliu_shop_item_count")
var effect_fengliu_stats_stop = Keys.generate_hash("fengliu_stats_stop")
var effect_fengliu_apply_item_not_add = Keys.generate_hash("fengliu_stat_not_add")
var effect_fengliu_item_merge = Keys.generate_hash("fengliu_item_merge")
var effect_fengliu_random_curse = Keys.generate_hash("fengliu_random_curse")
var effect_fengliu_wave_elites_spawn = Keys.generate_hash("fengliu_wave_elites_spawn")
var effect_fengliu_apply_item_not_add_all_debuff = Keys.generate_hash("fengliu_apply_item_not_add_all_debuff")
var effect_fengliu_temporary_stats_stop = Keys.generate_hash("fengliu_temporary_stats_stop")
var effect_fengliu_swap_enemie = Keys.generate_hash("fengliu_swap_enemie")
var effect_fengliu_get_fixed_upgrade = Keys.generate_hash("fengliu_get_fixed_upgrade")
var effect_fengliu_can_rand_set_weapon = Keys.generate_hash("fengliu_can_rand_set_weapon")
var effect_fengliu_extra_wanted_item_tag = Keys.generate_hash("fengliu_extra_wanted_item_tag")
var effect_fengliu_reset_item_stat = Keys.generate_hash("fengliu_reset_item_stat")


var fengliu_shop_character_key_hash = Keys.generate_hash("fengliu_shop_character")
var fengliu_stat_per_character_key_hash = Keys.generate_hash("fengliu_stat_per_character")


var fengliu_need_reroll_effect = [
	effect_fengliu_swap_enemie,
	effect_fengliu_get_fixed_upgrade,
	effect_fengliu_can_rand_set_weapon,
	effect_fengliu_extra_wanted_item_tag
]


var fengliu_item_forecast = Keys.generate_hash("item_forecast") # 天气预报道具哈希
var fengliu_item_directed_training = Keys.generate_hash("item_directed_training") # 定向训练道具哈希
var fengliu_item_clown_fish = Keys.generate_hash("item_clown_fish") # 小丑鱼道具哈希
var fengliu_item_mysterious_potion = Keys.generate_hash("item_mysterious_potion") # 神秘药瓶道具哈希


var fengliu_item_auto_open_box_hash = Keys.generate_hash("item_auto_open_box") # 自动化箱子道具哈希
var fengliu_crate_gobbler_hash = Keys.generate_hash("crate_gobbler") # 箱子吞吞怪追踪哈希
var fengliu_item_kebab_hash = Keys.generate_hash("item_kebab")
var fengliu_item_gacha_hash = Keys.generate_hash("item_gacha") # 抽卡道具追踪哈希
var fengliu_item_plastic_fruit_basket_hash = Keys.generate_hash("item_plastic_fruit_basket")
var fengliu_item_plastic_candy_jar_hash = Keys.generate_hash("item_plastic_candy_jar")
var fengliu_item_titration_solution_hash = Keys.generate_hash("item_titration_solution")
var fengliu_item_stairs_hash = Keys.generate_hash("item_stairs") # 台阶道具追踪哈希

var stat_after_change_wave_value_count = {}
var all_secondary_stats_hashs = []
var all_secondary_abs_debuff_stats_hashs = []
var all_item_debuff_hashs = []
var _fengliu_extra_stat_hashs: Array = []
# 狂热传送期间暂存的原始区域与背景，供存档与波末还原来用
var fengliu_fanatic_run_zone: int = -1
var fengliu_fanatic_run_background = null
var _wave_total_hp_to_durations = [1.0, 1.0, 1.0]


var _wave_intensity = 0
var _current_wave_intensity = 0
var _high_wave_count = 0
var _restart_wave = false

# 满盾联动：待同步/已排队的玩家，复制多瓶瓶装水时合并成一次同步
var _fengliu_pending_full_shield_link: Dictionary = {}
var _fengliu_full_shield_link_flush_scheduled: Dictionary = {}
# 批量窗口：联动重算期间对盾的 add_stat/remove_stat 不再逐个排满盾联动，由窗口所有者在结束时统一排一次
var _fengliu_full_shield_link_batch_depth: Dictionary = {}


# 武器套装效果：按 set_key 记录运行时实例，最后一个持有者被移除后仍能撤销
var weapon_set_effect_registry: Dictionary = {}
var _weapon_set_refreshing_players: Dictionary = {}


# 原版 init_effects() 的默认值缓存（缺槽时按原版默认类型补齐）
var _fengliu_default_effect_values: Dictionary = {}


# 波次结束移除的道具列表
var wave_end_remove_items = [
	fengliu_item_forecast,
	fengliu_item_directed_training,
	fengliu_item_clown_fish,
	fengliu_item_mysterious_potion,
]


var wave_end_can_box_use_items = [
	fengliu_item_directed_training,
	fengliu_item_clown_fish
]


# 扩展初始化哈希列表
func _enter_tree() -> void:
	# 预登记追踪键：道具一入手，伤害表就有对应的行可累加
	init_tracked_items[Keys.generate_hash("item_balloon")] = 0
	init_tracked_items[Keys.generate_hash("item_plastic_bag")] = 0
	init_tracked_items[Keys.generate_hash("item_shield_generator")] = 0
	init_tracked_items[Keys.generate_hash("item_sentry_tower")] = 0
	init_tracked_items[Keys.generate_hash("item_mysterious_potion")] = 0


func _ready() -> void :
	# 本 mod 主属性受各自开关控制：关闭时不进入随机主属性池
	for stat_id in FENGLIU_EXTRA_PRIMARY_STAT_KEYS:
		if _fengliu_primary_stat_enabled(stat_id):
			primary_stats_list.append(Keys.generate_hash(stat_id))

	# 生成次要属性哈希
	for secondary_stat in ALL_SECONDARY_STATS:
		all_secondary_stats_hashs.append(Keys.generate_hash(secondary_stat))

	# 生成道具负面效果哈希
	for item_debuff in ALL_ITEM_DEBUFF:
		all_item_debuff_hashs.append(Keys.generate_hash(item_debuff))

	# 生成绝对值负面属性哈希
	for item_debuff in ALL_SECONDARY_ABS_DEBUFF_STATS:
		all_secondary_abs_debuff_stats_hashs.append(Keys.generate_hash(item_debuff))
	if not ProgressData.is_connected("item_sets_changed", self, "_fengliu_on_item_sets_changed"):
		ProgressData.connect("item_sets_changed", self, "_fengliu_on_item_sets_changed")


# UI 切开关后处理在场玩家的已有值：只补/撤本 mod 的基础值
func _fengliu_on_item_sets_changed() -> void :
	for player_data in players_data:
		if player_data is PlayerRunData:
			player_data.fengliu_apply_dlc_stat_toggle_change()
			
	_fengliu_sync_extra_primary_stats()


# 本 mod 主属性开关：更新未关且对应属性子开关开启
func _fengliu_primary_stat_enabled(stat_id: String) -> bool:
	if ProgressData == null or not ProgressData.has_item_set("fengliu"):
		return false

	match stat_id:
		"stat_fengliu_shield":
			return ProgressData.is_dlc_stat_selected("fengliu_shield")
		"stat_fengliu_fanatic":
			return ProgressData.is_dlc_stat_selected("fengliu_fanatic")

	return true


# 让随机主属性池跟随本 mod 主属性开关增删
func _fengliu_sync_extra_primary_stats() -> void:
	for stat_id in FENGLIU_EXTRA_PRIMARY_STAT_KEYS:
		var stat_hash: int = Keys.generate_hash(stat_id)
		if _fengliu_primary_stat_enabled(stat_id):
			if not primary_stats_list.has(stat_hash):
				primary_stats_list.append(stat_hash)
				
		elif primary_stats_list.has(stat_hash):
			primary_stats_list.erase(stat_hash)


# 扩展读取玩家效果字典：保证本 mod 次要属性的槽位存在（新开档 / 读档）
func get_player_effects(player_index: int) -> Dictionary:
	var effects = .get_player_effects(player_index)
	# 假玩家与越界索引不处理，保持原版行为
	if player_index == DUMMY_PLAYER_INDEX or player_index >= players_data.size():
		return effects

	fengliu_ensure_extra_stat_slots(player_index)
	return effects


# 扩展重建玩家数据：effects 被重建后补回次要属性槽位
func reset_players_data_stats_and_effects() -> void :
	.reset_players_data_stats_and_effects()
	# 重建后补回本 mod 次要属性槽位
	fengliu_ensure_extra_stat_slots()
	# 重建后按开关状态补回基础盾值 / 狂热基础值（详见 extensions/singletons/player_run_data.gd）
	for player_data in players_data:
		if player_data is PlayerRunData:
			player_data.fengliu_apply_dlc_stat_base()
			player_data.fengliu_apply_effect_init_values()

	# 效果字典被重建：武器套装状态重新判定并补回 active_effects
	for player_index in range(players_data.size()):
		refresh_weapon_set_effects(player_index)


# 台账键哈希（is_linked_layer 区分层：true = StatLink 层，false = TempStats 层）
func fengliu_secondary_ledger_key_hash(is_linked_layer: bool = false) -> int:
	return Keys.generate_hash(FENGLIU_LINKED_LEDGER_KEY if is_linked_layer else FENGLIU_TEMP_LEDGER_KEY)


# 扩展读档：读档前把 JSON 浮点归一化为 int，其余交给原逻辑
func resume_from_state(state: Dictionary) -> void :
	# 必须在原版读档前完成（原版末段会立刻重算 LinkedStats）
	fengliu_normalize_state_effects(state)

	if state.has(FENGLIU_WAVE_INTENSITY_STATE_KEY):
		fengliu_restore_wave_intensity_state(state)
	.resume_from_state(state)


	# 读档后按恢复出来的武器列表重判武器套装（不会重复叠加：状态随存档恢复）
	for player_index in get_player_count():
		# 旧存档可能缺少后来新增的效果键，这里按当前内容声明补齐（只补缺键，不覆盖已有值）
		var player_data = players_data[player_index]
		if player_data is PlayerRunData:
			player_data.fengliu_apply_effect_init_values()
		refresh_weapon_set_effects(player_index)


# 读档前把 effects 里的数字归一化为 int
func fengliu_normalize_state_effects(state: Dictionary) -> void :
	# 没有玩家数据（空档）直接跳过
	if not state.has("players_data"):
		return
	for player_data in state.players_data:
		if player_data == null or not player_data is PlayerRunData:
			continue
		player_data.effects = fengliu_normalize_effect_values(player_data.effects)


# 递归归一化效果容器：数字转 int（整值浮点），数组递归，其余原样
func fengliu_normalize_effect_values(value):
	# 整值浮点转 int；非整值保留原样（避免丢精度）
	if value is float:
		return int(value) if value == int(value) else value
	# 字典与数组递归处理（stat_links 这类嵌套数组里的哈希/数值都要求 int）
	if value is Dictionary:
		var normalized := {}
		for key in value.keys():
			normalized[key] = fengliu_normalize_effect_values(value[key])
		return normalized
	if value is Array:
		var normalized_array := []
		for element in value:
			normalized_array.push_back(fengliu_normalize_effect_values(element))
		return normalized_array
	return value


# 扩展新局 / 重开：effects 全新重建
func reset(restart: bool = false) -> void :
	# 清空上一局的波次强度统计，避免新局误判高质量波次 / _high_wave_count 跨局累加
	fengliu_reset_wave_intensity_tracking()
	.reset(restart)

	if ProgressData.has_method("fengliu_ensure_line_space_zone_progress"):
		ProgressData.call("fengliu_ensure_line_space_zone_progress")


# 通用台账读取（is_linked_layer 区分层）
func fengliu_read_secondary_ledger(player_index: int, is_linked_layer: bool) -> Dictionary:
	var effects: Dictionary = get_player_effects(player_index)
	var ledger_hash: int = fengliu_secondary_ledger_key_hash(is_linked_layer)
	var ledger := {}
	# 无台账键 / 结构不符都视为空台账
	if not effects.has(ledger_hash):
		return ledger
	var raw = effects[ledger_hash]
	if not raw is Array:
		return ledger
	# 逐条归一化（读档后键与值可能是字符串/浮点）
	for entry in raw:
		if entry is Array and entry.size() >= 2:
			ledger[int(entry[0])] = int(entry[1])
	return ledger


# 读取某玩家的 StatLink 层台账（{stat_hash: amount}）
func fengliu_secondary_link_ledger(player_index: int) -> Dictionary:
	return fengliu_read_secondary_ledger(player_index, true)


# 读取某玩家的 TempStats 层台账（诊断用；波内临时量，原版会自行回收）
func fengliu_secondary_temp_ledger(player_index: int) -> Dictionary:
	return fengliu_read_secondary_ledger(player_index, false)


# 补齐树木型次要属性槽位（幂等，只补缺失的键；player_index 为 -1 时处理全部玩家）
func fengliu_ensure_extra_stat_slots(player_index: int = - 1) -> void :
	_fengliu_init_extra_stat_hashs()

	for index in players_data.size():
		# 指定玩家时跳过其他玩家
		if player_index != - 1 and index != player_index:
			continue
		var player_data = players_data[index]
		if player_data == null:
			continue

		for stat_hsh in _fengliu_extra_stat_hashs:
			if not player_data.effects.has(stat_hsh):
				player_data.effects[stat_hsh] = 0


# 懒生成需补齐的效果键哈希列表
func _fengliu_init_extra_stat_hashs() -> void :
	# 已生成则直接复用
	if not _fengliu_extra_stat_hashs.empty():
		return

	for stat_key in FENGLIU_EXTRA_SECONDARY_STAT_KEYS:
		_fengliu_extra_stat_hashs.append(Keys.generate_hash(stat_key))

	# 自定义主要属性的修改键
	for stat_key in FENGLIU_EXTRA_PRIMARY_STAT_KEYS:
		_fengliu_extra_stat_hashs.append(Keys.generate_hash("gain_" + stat_key))

	# 原版属性做“修改倍率”时，原版 init_effects 未预建对应的 gain_ 槽位
	for stat_key in FENGLIU_EXTRA_STAT_GAIN_KEYS:
		_fengliu_extra_stat_hashs.append(Keys.generate_hash("gain_" + stat_key))


# 扩展追踪效果初始化
func init_tracked_effects() -> Dictionary:
	var tracked = .init_tracked_effects()
	# 初始化追踪
	tracked[fengliu_item_auto_open_box_hash] = 0
	tracked[fengliu_crate_gobbler_hash] = 0
	# 追踪键须与道具 id 哈希一致，否则道具描述读不到计数
	tracked[fengliu_item_kebab_hash] = 0
	tracked[fengliu_item_gacha_hash] = 0
	tracked[fengliu_item_plastic_fruit_basket_hash] = 0
	tracked[fengliu_item_plastic_candy_jar_hash] = 0
	tracked[fengliu_item_titration_solution_hash] = 0
	tracked[fengliu_item_stairs_hash] = 0
	return tracked


# 获取高质量波次计数
func fengliu_get_high_wave_count() -> int:
	return _high_wave_count


# 判断是否为高质量波次（当前强度 ≥ 前三波平均强度的 2 倍）
func fengliu_is_high_wave_intensity() -> bool:
	if _wave_intensity <= 0:
		return false
	return (_current_wave_intensity / _wave_intensity) >= 2


# 获取当前波次每秒平均血量
func fengliu_get_wave_total_hp_to_duration() -> float:
	return _current_wave_intensity


# 清空波次强度统计
func fengliu_reset_wave_intensity_tracking() -> void :
	_wave_total_hp_to_durations = [1.0, 1.0, 1.0]
	_wave_intensity = 0
	_current_wave_intensity = 0
	_high_wave_count = 0
	_restart_wave = false


func fengliu_write_wave_intensity_state(state: Dictionary) -> void :
	state[FENGLIU_WAVE_INTENSITY_STATE_KEY] = [
		_wave_total_hp_to_durations.duplicate(),
		_wave_intensity,
		_current_wave_intensity,
		_high_wave_count,
	]


# 从存档恢复波次强度统计
func fengliu_restore_wave_intensity_state(state: Dictionary) -> void :
	var snapshot = state.get(FENGLIU_WAVE_INTENSITY_STATE_KEY, null)
	if not snapshot is Array or snapshot.size() < 4:
		return
	_wave_total_hp_to_durations = fengliu_normalize_wave_durations(snapshot[0])
	_wave_intensity = float(snapshot[1])
	_current_wave_intensity = float(snapshot[2])
	_high_wave_count = int(snapshot[3])


func fengliu_normalize_wave_durations(value) -> Array:
	var parsed := []
	if value is Array:
		for entry in value:
			parsed.push_back(float(entry))
	while parsed.size() > 3:
		parsed.remove(0)
	while parsed.size() < 3:
		parsed.push_front(1.0)
	return parsed


# 生成波次精英
func fengliu_wave_elites_spawn(player_data) -> void :
	# 随机取一只精英
	var new_elite_id = ItemService.get_random_elite_id_hash_from_zone(current_zone)
	# 加入下一波额外敌人
	player_data.effects[Keys.extra_enemies_next_wave_hash].append(["res://zones/common/elite/group_elite.tres", 1, new_elite_id])


# 获取玩家持有道具数量
func fengliu_get_item_count(item_hash: int, player_index: int) -> int:
	var count = 0
    
	# 统计指定道具数量
	for item in RunData.get_player_items(player_index):
		if item.my_id_hash == item_hash:
			count += 1
            
	return count


# 合并武器
func fengliu_merge_weapon(weapon_hash: int, player_index: int) -> bool:
	# 获取目标武器
	var merge_weapon = ItemService.get_element(ItemService.weapons, weapon_hash)
	if merge_weapon == null:
		return false
		
	var effects = RunData.get_player_effects(player_index)
	var weapons = RunData.get_player_weapons(player_index)

	# 槽位未满直接添加
	if weapons.size() < effects[Keys.weapon_slot_hash]:
		RunData.add_weapon(merge_weapon, player_index)
		return true

	# 槽满则升级同款武器
	for weapon in weapons:
		if weapon.weapon_id != merge_weapon.weapon_id:
			continue

		if weapon.tier >= merge_weapon.tier:
			continue
		
		RunData.remove_weapon(weapon, player_index)
		RunData.add_weapon(merge_weapon, player_index)
		return true

	return false


# 尝试合并道具
func fengliu_try_item_merge(item_merge_effect: Array, player_index: int) -> void:
	# 材料不足则跳过
	if fengliu_get_item_count(item_merge_effect[0], player_index) < item_merge_effect[1]:
		return
	
	# 第二种材料不足则跳过
	if item_merge_effect[3] != 0 and fengliu_get_item_count(item_merge_effect[2], player_index) < item_merge_effect[3]:
		return

	var item = ItemService.get_element(ItemService.items, item_merge_effect[4])
	if item == null and not fengliu_merge_weapon(item_merge_effect[4], player_index):
		return
	
	# 生成目标道具
	if item != null:
		for _index in range(item_merge_effect[5]):
			RunData.add_item(item, player_index)

	# 扣除材料
	for _index in range(item_merge_effect[1]):
		RunData.remove_item(ItemService.get_element(ItemService.items, item_merge_effect[0]), player_index)

	for _index in range(item_merge_effect[3]):
		RunData.remove_item(ItemService.get_element(ItemService.items, item_merge_effect[2]), player_index)


# 诅咒一个道具
func fengliu_curse_item(curse_item_effect: Array, player_index: int) -> bool:
	
	var dlc = ItemService.get_dlc_data_by_id("abyssal_terrors")
	if dlc == null:
		return false

	# 找一个可诅咒的道具
	for item in get_player_items(player_index):
		if item.is_cursed or item.my_id_hash in curse_item_effect[3] or item.get_category() == Category.CHARACTER:
			continue
		
		# 诅咒并替换
		var new_curse_item = dlc.curse_item(item, player_index, true)
		remove_item(item, player_index)
		add_item(new_curse_item, player_index)
		return true
	
	return false


# 诅咒一把武器
func fengliu_curse_weapon(curse_item_effect: Array, player_index: int) -> bool:
	
	var dlc = ItemService.get_dlc_data_by_id("abyssal_terrors")
	if dlc == null:
		return false
		
	# 找一把可诅咒的武器
	for weapon in get_player_weapons(player_index):
		if weapon.is_cursed or weapon.my_id_hash in curse_item_effect[3]:
			continue
		
		# 诅咒并替换
		var new_curse_weapon = dlc.curse_item(weapon, player_index, true)
		remove_weapon(weapon, player_index)
		add_weapon(new_curse_weapon, player_index)
		return true
	
	return false

	
# 自动诅咒道具或武器
func fengliu_auto_curse(curse_item_effect: Array, player_index: int) -> void:
	# 无 DLC 或材料不足则跳过
	if not ProgressData.is_dlc_available_and_active("abyssal_terrors") or fengliu_get_item_count(curse_item_effect[0], player_index) < curse_item_effect[1]:
		return
		
	# 等级不足则跳过
	if get_player_level(player_index) < curse_item_effect[2]:
		return

	# 随机先诅咒道具或武器
	if Utils.get_chance_success(0.5):
		if not fengliu_curse_item(curse_item_effect, player_index):
			if not fengliu_curse_weapon(curse_item_effect, player_index):
				return
	else:
		if not fengliu_curse_weapon(curse_item_effect, player_index):
			if not fengliu_curse_item(curse_item_effect, player_index):
				return
	
	# 扣除材料道具
	for _index in range(curse_item_effect[1]):
		var curse_need_item = get_player_item(curse_item_effect[0], player_index)
		if curse_need_item == null:
			break
		remove_item(curse_need_item, player_index)
	
	var player_data = players_data[player_index]
	# 扣等级与经验
	player_data.current_level -= curse_item_effect[2]
	player_data.current_xp = max(0, player_data.current_xp - get_next_level_xp_needed(player_index))
	# 递归继续诅咒
	fengliu_auto_curse(curse_item_effect, player_index)


# 计算当前波次每秒平均生命值
func fengliu_calc_wave_total_hp_to_duration() -> float:
	# 获取本波数据
	var wave_data = ZoneService.get_wave_data(current_zone, current_wave)
	var total := 0

	# 遍历所有刷怪组
	for group in wave_data.groups_data:
		# 遍历组内刷怪单位
		for unit_data in group.wave_units_data:
			# 只统计敌人与 Boss
			if unit_data.type != EntityType.ENEMY and unit_data.type != EntityType.BOSS:
				continue

			# 无场景则跳过
			if unit_data.unit_scene == null:
				continue

			# 实例化敌人场景读取其基础属性
			var scene_inst = unit_data.unit_scene.instance()
			var stats = scene_inst.stats
			if stats == null:
				scene_inst.free()
				continue

			var base_hp = stats.get_base_health(current_wave)
			# 最终生命值
			var final_hp = EntityService.get_final_enemy_health(base_hp)

			# 期望生成数量 = 平均数量 * 生成概率
			var avg_count = (unit_data.min_number + unit_data.max_number) / 2.0 * unit_data.spawn_chance

			# 累加该单位的生命值贡献
			total += int(final_hp * avg_count)

			# 立即释放临时实例
			scene_inst.free()

	# 返回每秒平均生命值 = 总生命值 / 波次时长
	return total / float(max(1, wave_data.wave_duration))


# 获取玩家最高主属性的 stat_hash
func fengliu_get_highest_stat_hash(player_index: int) -> int:
	var highest_stat = Keys.empty_hash
	var highest_value = null
	# 遍历主属性找出最高者
	for stat_hash in primary_stats_list:
		var value = get_stat(stat_hash, player_index)
		if highest_value == null or value > highest_value:
			highest_value = value
			highest_stat = stat_hash
	return highest_stat


# 从玩家当前武器所属套装中随机取一个（无武器或无套装时返回 null）
func fengliu_get_player_random_weapon_set(player_index: int) -> SetData:
	# 汇总当前武器上出现过的所有套装（套装 ID 作键去重）
	var sets = {}
	for weapon in get_player_weapons(player_index):
		for set in weapon.sets:
			sets[set] = 0
	
	# 玩家没有武器或武器不属于任何套装时返回 null
	if sets.empty():
		return null
		
	return Utils.get_rand_element(sets.keys())


# 是否持有该效果
func fengliu_shop_character_is_enabled(player_index: int) -> bool:
	for element in RunData.get_player_effects(player_index).get(fengliu_shop_character_key_hash, []):
		if element is Array and element.size() == 2 and not (element[0] is Array):
			return true
	return false


func fengliu_shop_character_state(player_index: int, create: bool = true) -> Array:
	var effects_dict = RunData.get_player_effects(player_index)
	if not effects_dict.has(fengliu_shop_character_key_hash):
		if not create:
			return []
		effects_dict[fengliu_shop_character_key_hash] = []

	var effect_list = effects_dict[fengliu_shop_character_key_hash]
	for element in effect_list:
		if element is Array and element.size() == 3 and element[0] is Array:
			element[1] = int(element[1])
			element[2] = int(element[2])
			return element

	if not create:
		return []

	var state = [[], Keys.empty_hash, Keys.empty_hash]
	effect_list.push_back(state)
	return state


# 商店买到的角色：入背包并显示，但不应用效果（复制一份，避免污染 ItemService.characters 共享资源）
func fengliu_add_pending_shop_character(character: ItemParentData, player_index: int) -> void :
	if character == null:
		return

	var state = fengliu_shop_character_state(player_index)
	# 购买时就把原角色记下来（此刻 current_character 还不是商店角色，最可靠）
	if state[1] == Keys.empty_hash and state[2] == Keys.empty_hash:
		var current_character = RunData.get_player_character(player_index)
		if current_character != null:
			state[2] = current_character.my_id_hash

	var copy = character.duplicate()
	copy.effects = copy.effects.duplicate()
	copy.effects.append(fengliu_make_pending_notice())

	# 复刻原版 add_item 的入库，跳过 apply_item_effects 与 add_item_displayed（外观只在生效时才挂）
	players_data[player_index].items.push_back(copy)
	_update_item_caches(copy, player_index)
	update_item_related_effects(player_index)
	# 重算内部的盾 add_stat 不再逐条重排满盾联动，窗口结束统一排一次
	fengliu_begin_full_shield_link_batch(player_index)
	LinkedStats.reset_player(player_index)
	fengliu_end_full_shield_link_batch(player_index)
	add_item_to_item_count(copy)

	state[0].push_back([copy.my_id_hash])
	fengliu_stat_per_character_sync(player_index)


# 「还没有生效」提示效果（只用于道具描述，从未被 apply）
func fengliu_make_pending_notice():
	var notice = load("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_pending_notice.gd").new()
	notice.text_key = "EFFECT_PENDING_NOT_ACTIVE"
	notice.custom_key = "fengliu_pending_notice"
	return notice


# 该道具是否带「还没有生效」提示
func fengliu_item_has_pending_notice(item: ItemParentData) -> bool:
	if not (item is ItemData):
		return false

	for effect in item.effects:
		if effect is Effect and effect.custom_key == "fengliu_pending_notice":
			return true
	return false


# 摘掉「还没有生效」提示
func fengliu_remove_pending_notice(item: ItemParentData) -> void :
	if not (item is ItemData):
		return

	var kept = []
	for effect in item.effects:
		if effect is Effect and effect.custom_key == "fengliu_pending_notice":
			continue
		kept.push_back(effect)
	item.effects = kept


# 按 id 哈希取角色资源
func fengliu_get_shop_character(character_hash: int) -> CharacterData:
	if character_hash == Keys.empty_hash:
		return null

	return ItemService.get_element(ItemService.characters, character_hash) as CharacterData


# 在背包里找待生效的商店角色（优先带提示；提示丢失时退回同 id 的第一条，原角色除外）
func fengliu_find_pending_character_item(player_index: int, character_hash: int) -> ItemData:
	var state = fengliu_shop_character_state(player_index, false)
	var base_hash = int(state[2]) if state.size() > 2 else Keys.empty_hash
	var fallback = null

	for item in RunData.get_player_items(player_index):
		if not (item is CharacterData) or item.my_id_hash != character_hash:
			continue
		# 原角色本身不参与待生效识别
		if item.my_id_hash == base_hash:
			continue

		if fengliu_item_has_pending_notice(item):
			return item
		if fallback == null:
			fallback = item

	return fallback


# 在背包里找已生效的商店角色
func fengliu_find_applied_character_item(player_index: int, character_hash: int) -> ItemData:
	for item in RunData.get_player_items(player_index):
		if item is CharacterData and item.my_id_hash == character_hash and not fengliu_item_has_pending_notice(item):
			return item
	return null


# 只把 current_character 还原成原角色（不动背包与效果）
func fengliu_restore_shop_character_base(player_index: int) -> void :
	var state = fengliu_shop_character_state(player_index, false)
	if state.size() == 0 or state[2] == Keys.empty_hash:
		return

	var base_character = fengliu_get_shop_character(state[2])
	if base_character != null:
		players_data[player_index].current_character = base_character


# 状态自愈：修掉「current_character 卡在商店角色、但生效标记为空」等不一致
func fengliu_shop_character_repair(player_index: int) -> void :
	var state = fengliu_shop_character_state(player_index, false)
	if state.size() == 0:
		return

	# 生效标记指向的商店角色若已不在背包，视为已失去
	if state[1] != Keys.empty_hash and fengliu_find_applied_character_item(player_index, int(state[1])) == null:
		state[1] = Keys.empty_hash

	if state[1] != Keys.empty_hash:
		return

	var current_character = RunData.get_player_character(player_index)
	if current_character == null:
		fengliu_restore_shop_character_base(player_index)
		return

	if current_character.my_id_hash == int(state[2]):
		return

	# 当前角色是背包里的商店角色（而非原角色本人）时，还原原角色
	if fengliu_find_applied_character_item(player_index, current_character.my_id_hash) != null:
		fengliu_restore_shop_character_base(player_index)


# 移除待生效角色：只摘背包条目，不撤销效果（其效果从未应用）
func fengliu_remove_pending_character_item(player_index: int, item: ItemData) -> void :
	if item == null:
		return

	players_data[player_index].items.erase(item)
	_update_item_caches(item, player_index)
	update_item_related_effects(player_index)
	# 重算内部的盾 add_stat 不再逐条重排满盾联动，窗口结束统一排一次
	fengliu_begin_full_shield_link_batch(player_index)
	LinkedStats.reset_player(player_index)
	fengliu_end_full_shield_link_batch(player_index)
	fengliu_stat_per_character_sync(player_index)


# 激活队首的待生效角色：摘提示 + 设为当前角色 + 应用效果
func fengliu_activate_pending_shop_character(player_index: int) -> bool:
	var state = fengliu_shop_character_state(player_index, false)
	if state.size() == 0:
		return false

	var pending = state[0]
	if state[1] != Keys.empty_hash or pending.size() == 0:
		return false

	var character_hash = int(pending[0][0])
	var item = fengliu_find_pending_character_item(player_index, character_hash)
	pending.pop_front()
	if item == null:
		return false

	# 首次应用前记录原角色
	if state[2] == Keys.empty_hash:
		var current_character = RunData.get_player_character(player_index)
		if current_character != null:
			state[2] = current_character.my_id_hash

	# 原角色效果保持不动，商店角色作为第二份效果叠加
	# 改写后同步替换背包里的那一件，否则 remove_item 时 unapply 对不上 key
	var rewritten = fengliu_apply_reset_stats_to_item(item, player_index)
	if rewritten != item:
		var owned_items = players_data[player_index].items
		var owned_index = owned_items.find(item)
		if owned_index >= 0:
			owned_items[owned_index] = rewritten
		item = rewritten
	fengliu_remove_pending_notice(item)
	state[1] = character_hash
	players_data[player_index].current_character = item
	RunData.apply_item_effects(item, player_index)
	add_item_displayed(item, player_index)
	update_item_related_effects(player_index)
	return true


# 仅当没有生效商店角色时，激活队首
func fengliu_apply_shop_character_at_wave_start(player_index: int) -> void :
	fengliu_activate_pending_shop_character(player_index)


# 受击结算：移除生效的商店角色；有替补则顶替，否则 current_character 指回原角色
func fengliu_rotate_shop_character(player_index: int) -> void :
	# 先自愈（修掉 current_character 与生效标记不一致）
	fengliu_shop_character_repair(player_index)

	var state = fengliu_shop_character_state(player_index, false)
	if state.size() == 0 or state[1] == Keys.empty_hash:
		return

	# 只摘掉商店角色这件道具：原角色的道具与效果保持不动
	var applied_item = fengliu_find_applied_character_item(player_index, state[1])
	state[1] = Keys.empty_hash
	if applied_item != null:
		RunData.remove_item(applied_item, player_index)

	# 有替补则顶替
	if fengliu_activate_pending_shop_character(player_index):
		return

	# 无替补：current_character 指回原角色
	fengliu_restore_shop_character_base(player_index)


# 失去该效果时清场：移除全部待生效角色 + 撤销生效角色 + 还原 current_character
func fengliu_shop_character_clear(player_index: int) -> void :
	var state = fengliu_shop_character_state(player_index, false)
	if state.size() == 0:
		return

	for pending in state[0]:
		fengliu_remove_pending_character_item(player_index, fengliu_find_pending_character_item(player_index, int(pending[0])))
	state[0].clear()

	fengliu_rotate_shop_character(player_index)
	state[1] = Keys.empty_hash
	# state[2]（原角色）保留：便于后续还原与自愈


# 扩展通关结算：先把 current_character 还原成原角色，避免进度/挑战记到商店角色
func apply_run_won() -> void :
	for player_index in get_player_count():
		fengliu_restore_shop_character_base(player_index)
	.apply_run_won()


# 扩展结束结算：同样先还原
func apply_end_run() -> void :
	for player_index in get_player_count():
		fengliu_restore_shop_character_base(player_index)
	.apply_end_run()


# 统计背包里持有的角色数量（含原角色与未生效的商店角色）
func fengliu_count_owned_characters(player_index: int) -> int:
	var count = 0
	for item in RunData.get_player_items(player_index):
		if item is CharacterData:
			count += 1
	return count


# 同步「每持有一个角色 +N 属性」：按持有数差给目标属性加减
func fengliu_stat_per_character_sync(player_index: int) -> void :
	var effect_list = RunData.get_player_effects(player_index).get(fengliu_stat_per_character_key_hash, [])
	if effect_list.size() == 0:
		return

	var character_count = fengliu_count_owned_characters(player_index)
	for effect in effect_list:
		if effect.size() < 2:
			continue

		var applied_count = int(effect[2]) if effect.size() > 2 else 0
		if applied_count == character_count:
			continue

		RunData.add_stat(int(effect[0]), int(effect[1]) * (character_count - applied_count), player_index)
		effect[2] = character_count


# 扩展波次开始
func on_wave_start(timer: WaveTimer) -> void :
	for player_index in get_player_count():
		if fengliu_shop_character_is_enabled(player_index):
			fengliu_shop_character_repair(player_index)
			fengliu_apply_shop_character_at_wave_start(player_index)

		fengliu_stat_per_character_sync(player_index)
	
	# 清除波次上限
	for value_keys in stat_after_change_wave_value_count.keys():
		stat_after_change_wave_value_count[value_keys] = 0

	.on_wave_start(timer)

	# 锁定格道具被诅咒后同步还原效果（原 base_shop._on_tree_exited 的职责）
	fengliu_normalize_locked_shop_items()

	for player_index in players_data.size():
		var player_data = players_data[player_index]
		# 注入精英
		if player_data.effects.has(effect_fengliu_wave_elites_spawn) and player_data.effects[effect_fengliu_wave_elites_spawn].size() > 0:
			fengliu_wave_elites_spawn(player_data)

		# 清空上一波追加的随机所需标签
		load("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_random_extra_wanted_item_tag.gd").fengliu_clear_random_wanted_item_tags(player_index)

	# 精英/敌众波次或重开波次时不更新强度统计
	if is_elite_wave(EliteType.ELITE) or is_elite_wave(EliteType.HORDE) or _restart_wave:
		return

	# 计算本波每秒平均血量
	_current_wave_intensity = fengliu_calc_wave_total_hp_to_duration()
	
	# 累加前三波每秒平均血量
	var _wave_intensity_count = 0.0
	for _wave_total_hp_to_duration in _wave_total_hp_to_durations:
		_wave_intensity_count += _wave_total_hp_to_duration
	
	# 记录前三波平均强度，供高质量波次判断使用
	_wave_intensity = _wave_intensity_count / 3
	# 滑动窗口：移除最旧、加入最新，保留最近三波
	_wave_total_hp_to_durations.remove(0)
	_wave_total_hp_to_durations.append(_current_wave_intensity)

	if fengliu_is_high_wave_intensity() or is_elite_wave(EliteType.ELITE) or is_elite_wave(EliteType.HORDE):
		_high_wave_count += 1


# 扩展波次结束
func on_wave_end() -> void :
	.on_wave_end()

	# 逐个玩家处理
	for player_index in players_data.size():
		var player_data = players_data[player_index]
		# 处理道具合并
		if player_data.effects[effect_fengliu_item_merge].size() > 0:
			for item_merge_effect in player_data.effects[effect_fengliu_item_merge]:
				fengliu_try_item_merge(item_merge_effect, player_index)

		# 处理自动诅咒
		if player_data.effects[effect_fengliu_random_curse].size() > 0:
			fengliu_auto_curse(player_data.effects[effect_fengliu_random_curse][0], player_index)

		# 重新抽取每波随机所需标签
		load("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_random_extra_wanted_item_tag.gd").fengliu_roll_random_wanted_item_tags(player_index)

	_restart_wave = false


# 添加箱子获取道具 复制出独立实例并标记来源
func fengliu_add_item_from_box(item_data, player_index: int) -> void:
	# 仅支持来源标记（ModItemData）的道具区分来源
	if item_data.get("is_box_get") != null:
		item_data = item_data.duplicate()
		item_data.is_box_get = true

	add_item(item_data, player_index)


# 进入商店后：移除波次结束失效的道具（跳过从箱子获取的道具）
func fengliu_remove_shop_items() -> void:
	for player_index in get_player_count():
		for wave_end_remove_item in wave_end_remove_items:
			# 逐个移除可失效实例，箱子获取的道具保留
			var guard: int = 0
			while true and guard < 4096:
				var item_data = _fengliu_get_wave_end_remove_item_to_remove(wave_end_remove_item, player_index)
				if item_data == null:
					break

				remove_item(item_data, player_index)
				guard += 1


# 查找待移除的波次结束道具（跳过标记为箱子来源的实例）
func _fengliu_get_wave_end_remove_item_to_remove(item_hash: int, player_index: int):
	# 遍历玩家道具，跳过箱子来源的实例
	for player_item in players_data[player_index].items:
		if player_item.my_id_hash != item_hash:
			continue

		if player_item.get("is_box_get") == true and not item_hash in wave_end_can_box_use_items:
			continue

		return player_item

	return null


# 统一添加效果哈希
func get_player_effect(key: int, player_index: int):
	var effects = .get_player_effects(player_index)

	# 缺键时按「原版默认槽 → mod 属性 → mod 效果槽声明值」补默认值
	if not effects.has(key):
		if _fengliu_default_effect_values.empty():
			_fengliu_default_effect_values = PlayerRunData.init_effects()

		if _fengliu_default_effect_values.has(key):
			var default_value = _fengliu_default_effect_values[key]
			effects[key] = default_value.duplicate() if default_value is Array or default_value is Dictionary else default_value
		elif Utils.is_stat_key(key):
			effects[key] = 0
		else:
			effects[key] = ItemService.fengliu_get_effect_init_value(key)

	return .get_player_effect(key, player_index)


func get_stat_gain(stat_hash: int, player_index: int) -> float:
	var gain = .get_stat_gain(stat_hash, player_index)
	var temp_gain = TempStats.fengliu_get_temp_gain(stat_hash, player_index)
	if temp_gain == 0.0:
		return gain

	return gain + temp_gain / 100.0


func handle_explode_effect(key: int, position: Vector2, player_index: int, use_second_args: = false) -> void :
	var effects: Dictionary = get_player_effects(player_index)
	# 槽位不存在时原版会越界，这里直接跳过
	if not effects.has(key):
		return

	var effect = effects[key]

	if not effect is Array:
		return

	if effect.size() == 0:
		return

	# 倒序剔除垃圾值，只保留真正的爆炸效果实例
	for index in range(effect.size() - 1, -1, -1):
		if not effect[index] is Effect:
			effect.remove(index)

	# 清完没有可用的爆炸效果则无事可做
	if effect.size() == 0:
		return

	.handle_explode_effect(key, position, player_index, use_second_args)


# 添加倍率修改
func fengliu_add_gain_stat(effect: Array, add_value: int, player_index: int):
	# 累加增益值
	get_player_effects(player_index)[effect[0]] += add_value
	

# 计算是否达到计数，达到则返回计算值
func fengliu_calculate_add_value(effect: Array, value: int, player_index: int, effect_index: int) -> int:
	# 取计数阈值
	var scaled = effect[3]
	# 无计数则返回 0
	if scaled == 0:
		return 0
	
	# 计数为 1 直接按倍率返回
	if scaled == 1:
		return effect[1] * (value * RunData.get_stat_gain(effect[2], player_index))
	
	# 生成余数记录哈希
	var remainder_hash = Keys.generate_hash("add_stat_after_change_remainder_" + Keys.hash_to_string[effect[2]])
	var effects = get_player_effects(player_index)
	# 初始化余数记录
	if not effects.has(remainder_hash):
		effects[remainder_hash] = {}
	
	var remainder_counts = effects[remainder_hash]
	var remainder_key = str(effect[0]) + "_" + str(effect[2]) + "_" + str(effect_index)
	
	# 默认余数为 0
	var remainder = 0
	# 有上次余数则读取
	if remainder_counts.has(remainder_key):
		remainder = remainder_counts[remainder_key]
	
	# 累加本次值到余数
	var old_remainder = remainder + value * RunData.get_stat_gain(effect[2], player_index)
	# 计算触发次数
	var trigger_count = int(old_remainder / scaled)
	
	# 更新剩余余数
	remainder = old_remainder - (trigger_count * scaled)
	remainder_counts[remainder_key] = remainder
	get_player_effects(player_index)[remainder_hash] = remainder_counts
	# 返回触发次数 × 每次值
	return trigger_count * effect[1]


# 属性变化后追加属性
func fengliu_add_stat_after_change(effects: Array, stat_hsh: int, value: int, player_index: int) -> void:
	# 遍历追加效果
	for index in range(effects.size()):
		var effect = effects[index]
		# 非目标属性则跳过
		if stat_hsh != effect[2]:
			continue
		
		var add_value = fengliu_calculate_add_value(effect, value, player_index, index)
		if add_value == 0:
			continue
			
		# 应用每波转换上限
		add_value = fengliu_stat_after_change_wave_count(effect, add_value, player_index)
		if add_value == 0:
			continue

		# 按增益或直接添加
		if effect[-1]:
			fengliu_add_gain_stat(effect, add_value, player_index)
			continue
		
		add_stat(effect[0], add_value, player_index)


# 记录要移除的属性值
func fengliu_remove_stat_set(stat_hsh: int, value: int, player_index: int) -> void :
	var effects = get_player_effects(player_index)
	# 生成移除记录哈希
	var remove_stat_hash = Keys.generate_hash("remove_" + Keys.hash_to_string[stat_hsh])

	var remove_stat = 0
	if effects.has(remove_stat_hash) and effects[remove_stat_hash].size() > 0:
		remove_stat = effects[remove_stat_hash][0]
	
	# 累加需要移除的值
	get_player_effects(player_index)[remove_stat_hash] = [remove_stat + value]


# 属性减少时处理移除与追加
func fengliu_check_stat(stat_hsh: int, value: int, player_index: int) -> void :
	# 增加则无需处理
	if value >= 0:
		return 
	
	# 记录移除值
	fengliu_remove_stat_set(stat_hsh, int(abs(value)), player_index)
	var effects = RunData.get_player_effect(effect_fengliu_add_stat_after_change, player_index)
	if effects.size() == 0:
		return 
	
	# 触发后续追加
	fengliu_add_stat_after_change(effects, stat_hsh, int(abs(value)), player_index)
	return 
	

# 统计本波属性变化计数
func fengliu_stat_after_change_wave_count(stat_effect: Array, value: int, player_index: int):
	# 遍历追加效果
	for effect in RunData.get_player_effect(effect_fengliu_add_stat_after_change, player_index):
		var max_wave_count = effect[4]
		
		var stat_hsh = stat_effect[0]
		if effect[0] != stat_hsh or max_wave_count == 0:
			continue
		
		if not stat_after_change_wave_value_count.has(stat_hsh):
			stat_after_change_wave_value_count[stat_hsh] = 0
		
		# 已达本波上限
		if stat_after_change_wave_value_count[stat_hsh] >= max_wave_count:
			return 0
		
		# 累加本波计数
		stat_after_change_wave_value_count[stat_hsh] += value
		if stat_after_change_wave_value_count[stat_hsh] <= max_wave_count:
			return value
		
		return value - (stat_after_change_wave_value_count[stat_hsh] - max_wave_count)
	
	return value


# 扩展添加属性
func add_stat(stat_hsh: int, value: int, player_index: int) -> void :
	# 变化检查后调用原逻辑
	fengliu_check_stat(stat_hsh, value, player_index)
	.add_stat(stat_hsh, value, player_index)

	# 护盾上限变化
	if stat_hsh == Keys.generate_hash("stat_fengliu_shield"):
		fengliu_request_full_shield_link(player_index)


# 扩展移除属性
func remove_stat(stat_hsh: int, value: int, player_index: int) -> void :
	# 变化检查后调用原逻辑
	fengliu_check_stat(stat_hsh, -value, player_index)
	.remove_stat(stat_hsh, value, player_index)
	# 护盾上限变化
	if stat_hsh == Keys.generate_hash("stat_fengliu_shield"):
		fengliu_request_full_shield_link(player_index)


# 属性代付：读取当前可用于代付的属性数量（灵石走卡皮巴拉货币）
func fengliu_stats_stop_amount(stat_hsh: int, player_index: int) -> int:
	if stat_hsh == Keys.generate_hash("capybara_cultivation_currency"):
		if has_method("capybara_get_cultivation_currency"):
			return int(call("capybara_get_cultivation_currency", player_index))
		return 0
	return int(get_stat(stat_hsh, player_index))


# 属性代付：扣除指定数量的属性（灵石走卡皮巴拉货币）
func fengliu_stats_stop_remove(stat_hsh: int, amount: int, player_index: int) -> void:
	if stat_hsh == Keys.generate_hash("capybara_cultivation_currency"):
		if has_method("capybara_add_cultivation_currency"):
			call("capybara_add_cultivation_currency", -amount, player_index)
		return
	remove_stat(stat_hsh, amount, player_index)


# 属性代付：读取图标（灵石使用卡皮巴拉灵石图标）
func fengliu_stats_stop_icon(stat_hsh: int) -> Resource:
	if stat_hsh == Keys.generate_hash("capybara_cultivation_currency"):
		var settings_path = "res://mods-unpacked/Dbear-Capybara/contents/zones/saint_world_zone/stats/cultivation_settings.tres"
		if ResourceLoader.exists(settings_path):
			var settings = load(settings_path)
			if settings != null and settings.cultivation_currency_icon != null:
				return settings.cultivation_currency_icon
		return null
	return ItemService.get_stat_icon(stat_hsh)


# 按属性价值比例把属性换算为材料（基础 60 材料）
func fengliu_get_stat_ratios_from_price(stats_hash: int) -> int:
	return int(60 / fengliu_stat_upgrade_ratios[stats_hash])


# 扩展获取货币
func get_player_currency(player_index: int) -> int:
	var temporary_stats_stop_count = get_player_effect(effect_fengliu_temporary_stats_stop, player_index) 
	if temporary_stats_stop_count > 0:
		var stat_hash = fengliu_get_highest_stat_hash(player_index)
		return int(get_stat(stat_hash, player_index) * fengliu_get_stat_ratios_from_price(stat_hash))

	# 无代付效果走原逻辑
	var effects = get_player_effect(effect_fengliu_stats_stop, player_index)
	if effects.size() == 0:
		return .get_player_currency(player_index)

	var effect = effects[0]
	# 按属性值折算货币（灵石等自定义货币走代付适配）
	return fengliu_stats_stop_amount(effect[0], player_index) * effect[1]


# 扩展移除货币
func remove_currency(value: int, player_index: int) -> void :
	var temporary_stats_stop_count = get_player_effect(effect_fengliu_temporary_stats_stop, player_index) 
	if temporary_stats_stop_count > 0:
		var stat_hash = fengliu_get_highest_stat_hash(player_index)
		remove_stat(stat_hash, int(ceil(value / float(fengliu_get_stat_ratios_from_price(stat_hash)))), player_index)
		return
		
	# 无代付效果走原逻辑
	var effects = get_player_effect(effect_fengliu_stats_stop, player_index)
	if effects.size() == 0:
		.remove_currency(value, player_index)
		return
	
	# 免费则跳过扣除
	if effects[0][2]:
		.remove_currency(0, player_index)
		return

	# 按属性值扣除（灵石等自定义货币走代付适配）
	fengliu_stats_stop_remove(effects[0][0], int(ceil(value / float(effects[0][1]))), player_index)


# 移除道具负面效果
func fengliu_remove_item_debuff(effects: Array) -> void:
	# 倒序移除道具负面效果
	for index in range(effects.size() - 1, -1, -1):
		var effect = effects[index]
		var effect_key_hash = effect.key_hash

		if effect_key_hash in all_item_debuff_hashs:
			effects.remove(index)

	
# 反转效果数值正负
func fengliu_reversal_effect_value(new_effect, abs_value: bool) -> Array:
	var modified_effect = new_effect.duplicate()
	# 效果属性反转
	if abs_value and modified_effect.value < 0:
		modified_effect.value = abs(new_effect.value)

	if not abs_value and modified_effect.value > 0:
		modified_effect.value = -modified_effect.value

	return modified_effect


# 移除或反转次要属性效果
func fengliu_remove_all_secondary_stats(new_effects: Array, reversal: bool = true) -> void:
	# 倒序遍历次要属性
	for index in range(new_effects.size() - 1, -1, -1):
		var effect = new_effects[index]
		var effect_key_hash = effect.key_hash

		# 非次要属性则跳过
		if not effect_key_hash in all_secondary_stats_hashs and not effect_key_hash in all_secondary_abs_debuff_stats_hashs:
			continue

		var effect_value = effect.value
		# 绝对值负面属性（敌人血量/速度/伤害）
		if effect_key_hash in all_secondary_abs_debuff_stats_hashs:
			# 负值正常保留
			if effect_value < 0:
				continue

			# 不移除则反转
			if not reversal:
				new_effects.remove(index)
			else:
				new_effects[index] = fengliu_reversal_effect_value(effect, false)
			continue

		# 普通次要属性负值处理
		if effect_value < 0:
			if not reversal:
				new_effects.remove(index)
			else:
				new_effects[index] = fengliu_reversal_effect_value(effect, true)


# 移除或反转主要属性负面
func fengliu_remove_all_stats(new_effects: Array, reversal: bool = false) -> void:
	# 倒序遍历主要属性
	for index in range(new_effects.size() - 1, -1, -1):
		var effect = new_effects[index]
		var effect_value = effect.value

		# 非主要属性或正值则跳过
		if not "stat_" in effect.key or effect_value > 0:
			continue

		if not reversal:
			new_effects.remove(index)
			continue

		new_effects[index] = fengliu_reversal_effect_value(effect, true)


# 移除道具全部负面效果
func fengliu_remove_all_item_debuff_effects(effects: Array):
	# 移除道具负面
	fengliu_remove_item_debuff(effects)
	# 移除次要属性负面
	fengliu_remove_all_secondary_stats(effects)
	# 移除主要属性负面
	fengliu_remove_all_stats(effects)


# 入包前把「最大生命 → 护盾」的改写落到道具本体：
# 保证 apply 与 unapply 用的是同一个 key，避免 stat_links 留下删不掉的孤儿条目
func fengliu_apply_reset_stats_to_item(item, player_index: int):
	if item == null or item is ConsumableData or item.effects == null:
		return item

	var mappings = RunData.get_player_effect(effect_fengliu_reset_item_stat, player_index)
	if mappings.empty():
		return item

	for mapping in mappings:
		item = ItemService.fengliu_reset_item_stat(item, mapping, false)

	return item


# 扩展应用道具效果
func apply_item_effects(item_data: ItemParentData, player_index: int) -> void :
	# 备份原效果
	var old_effects = item_data.effects.duplicate()
	var new_effects = item_data.effects.duplicate()

	# 固定修改效果
	for effect in RunData.get_player_effect(effect_fengliu_apply_item_not_add, player_index):
		# 移除主要属性负面
		if effect[3]:
			fengliu_remove_all_stats(new_effects, effect[2])

		# 移除次要属性负面
		if effect[4]:
			fengliu_remove_all_secondary_stats(new_effects, effect[2])

		# 移除道具负面
		if effect[5]:
			fengliu_remove_item_debuff(new_effects)

		# 无指定效果则跳过
		if effect[0] == Keys.empty_hash:
			continue

		# 匹配指定效果
		for index in range(new_effects.size() - 1, -1, -1):
			var item_effect = new_effects[index]
			if effect[0] != item_effect.key_hash:
				continue

			if not effect[2]:
				# 删除效果
				new_effects.remove(index)
				continue
			
			# 效果属性反转
			new_effects[index] = fengliu_reversal_effect_value(item_effect, effect[1] > 0)
			continue

	# 概率删除全部负面效果
	var effects = RunData.get_player_effect(effect_fengliu_apply_item_not_add_all_debuff, player_index)
	if effects.size() > 0 and not effects[0][1] and Utils.get_chance_success(effects[0][0] / 100.0):
		fengliu_remove_all_item_debuff_effects(new_effects)
	
	# 应用修改后效果
	item_data.effects = new_effects
	.apply_item_effects(item_data, player_index)
	# 还原效果
	item_data.effects = old_effects


# 扩展道具/武器相关结算：武器列表变化后重判武器套装条件
func update_item_related_effects(player_index: int) -> void :
	.update_item_related_effects(player_index)
	refresh_weapon_set_effects(player_index)


# 重判玩家的全部武器套装效果：先把当前持有者注册进运行时表，再逐套刷新
func refresh_weapon_set_effects(player_index: int) -> void:
	if player_index < 0 or player_index >= players_data.size() or player_index == DUMMY_PLAYER_INDEX:
		return
	if _weapon_set_refreshing_players.has(player_index):
		return

	_weapon_set_refreshing_players[player_index] = true

	var seen_keys := {}
	for effect in _get_weapon_set_holder_effects(player_index):
		if effect == null or not effect.has_method("weapon_set_refresh"):
			continue

		var key_hash: int = Keys.generate_hash(effect.get_set_key())
		weapon_set_effect_registry[key_hash] = effect
		if seen_keys.has(key_hash):
			continue

		seen_keys[key_hash] = true
		effect.weapon_set_refresh(player_index)

	# 最后一个持有者已被移除（例如清空武器）时，用注册表里的同配置实例撤销
	var state = get_player_effects(player_index).get(Keys.generate_hash(WEAPON_SET_EFFECT_SCRIPT.STATE_SLOT_KEY), {})
	if state is Dictionary:
		for state_key in state.keys():
			var key_hash: int = int(state_key)
			if int(state[state_key]) == 0 or seen_keys.has(key_hash):
				continue

			var effect = weapon_set_effect_registry.get(key_hash)
			if effect != null and is_instance_valid(effect):
				effect.weapon_set_refresh(player_index)

	_weapon_set_refreshing_players.erase(player_index)


# 收集玩家当前可能携带武器套装效果的实例：武器 / 道具（含角色）/ 当前角色 / 套装效果
func _get_weapon_set_holder_effects(player_index: int) -> Array:
	var result := []
	var player_data = players_data[player_index]
	if player_data == null:
		return result

	_append_weapon_set_holder_effects(result, player_data.weapons)
	_append_weapon_set_holder_effects(result, player_data.items)
	_append_weapon_set_holder_effects(result, [player_data.current_character])

	for entry in player_data.active_set_effects:
		if entry is Array and entry.size() > 1 and entry[1] != null:
			result.push_back(entry[1])

	return result


func _append_weapon_set_holder_effects(result: Array, holders: Array) -> void:
	for holder in holders:
		if holder == null or holder.effects == null:
			continue
		result.append_array(holder.effects)


# 扩展重置波次状态
func reset_to_start_wave_state() -> void :
	# 标记本次为波次重开，再走原版重置
	_restart_wave = true
	.reset_to_start_wave_state()

# 还原文案被原版诅咒替换的效果（只还原 mod 自己带复合/自定义描述的效果，
# 原版「树 / 穿透」类道具保留原版诅咒文案，见 FENGLIU_VANILLA_*_TEXT_KEYS）
func fengliu_normalize_cursed_effect(item_data: ItemParentData) -> void:
	if item_data == null:
		return

	if not item_data.is_cursed:
		return

	# 取未诅咒的原始数据作为文案基准
	var base_data = ItemService.get_element(ItemService.weapons if item_data is WeaponData else ItemService.items, item_data.my_id_hash)
	if base_data == null:
		return

	# 效果自身声明的诅咒放大（效果类实现 fengliu_apply_curse 即生效）
	fengliu_normalize_cursed_effects(item_data, base_data)

	# 参照原版糖果袋：这些效果被诅咒后数值保持不变
	fengliu_restore_cursed_keep_values(item_data, base_data)

	# 原版诅咒会把部分 key 的整句文案换成 *plural（树 / 穿透）；
	# 只还原 mod 自己带复合/自定义描述的同类效果，原版道具保留原版诅咒文案
	var restore_keys: Array = [
		[Keys.trees_hash, FENGLIU_VANILLA_TREES_TEXT_KEYS],
		[Keys.piercing_hash, FENGLIU_VANILLA_PIERCING_TEXT_KEYS]
	]
	for restore_key in restore_keys:
		var key_hash: int = restore_key[0]
		var vanilla_text_keys: Array = restore_key[1]

		# 找出原版对应效果的文案键（同一 key 取第一条）
		var base_text_key: String = ""
		for base_effect in base_data.effects:
			if base_effect.key_hash != key_hash or base_effect.text_key == "":
				continue

			base_text_key = base_effect.text_key
			break

		if base_text_key == "" or base_text_key.to_lower() in vanilla_text_keys:
			continue

		# 还原为未被诅咒的文案
		for effect in item_data.effects:
			if effect.key_hash != key_hash:
				continue

			effect.text_key = base_text_key


# 通用诅咒放大自己实现
func fengliu_normalize_cursed_effects(item_data: ItemParentData, base_data: ItemParentData) -> void:
	for i in item_data.effects.size():
		var effect = item_data.effects[i]
		if not effect.has_method("fengliu_apply_curse"):
			continue

		if i >= base_data.effects.size():
			continue

		var base_effect = base_data.effects[i]
		if not base_effect.has_method("fengliu_apply_curse"):
			continue

		# 放大规则由效果决定
		effect.fengliu_apply_curse(base_effect, item_data.curse_factor)


# 诅咒保持数值
func fengliu_restore_cursed_keep_values(item_data: ItemParentData, base_data: ItemParentData) -> void:
	if not (item_data.my_id in FENGLIU_CURSED_KEEP_VALUE_ITEM_IDS):
		return

	for effect in item_data.effects:
		if not (effect.key in FENGLIU_CURSED_KEEP_VALUE_EFFECT_KEYS):
			continue

		# 同一 key 取未诅咒原型的第一条数值
		for base_effect in base_data.effects:
			if base_effect.key != effect.key:
				continue

			effect.value = base_effect.value
			break


# 扩展添加道具：诅咒水壶入库前先还原树效果
func add_item(item: ItemData, player_index: int, is_selection: bool = false) -> void:
	# 缺失套组禁用角色的悬停预览只显示提示，不做实际入库与效果结算
	if fengliu_character_preview_suppressed_item != null and item == fengliu_character_preview_suppressed_item:
		return
	# 入库前先还原被诅咒水壶的收获产树效果
	fengliu_normalize_cursed_effect(item)
	# 入库前把「最大生命 → 护盾」改写落到道具本体（背包对象 = apply 对象）
	item = fengliu_apply_reset_stats_to_item(item, player_index)
	.add_item(item, player_index, is_selection)
	# 满盾联动：道具变化后重新判定（延迟合并，避免复制多瓶瓶装水时递归）
	fengliu_request_full_shield_link(player_index)
	# 持有角色数可能变化：「每持有一个角色加属性」重新结算
	fengliu_stat_per_character_sync(player_index)


# 扩展添加武器：诅咒水壶入库前先还原树效果
func add_weapon(weapon: WeaponData, player_index: int, is_selection: bool = false) -> WeaponData:
    # 入库前先还原被诅咒水壶的收获产树效果
    fengliu_normalize_cursed_effect(weapon)
    # 入库前把「最大生命 → 护盾」改写落到武器本体（背包对象 = apply 对象）
    weapon = fengliu_apply_reset_stats_to_item(weapon, player_index)
    return .add_weapon(weapon, player_index, is_selection)


# 已持有同家族同品阶独武时，商店购买强制走合成（即使有空槽）
func has_weapon_slot_available(shop_weapon: WeaponData, player_index: int) -> bool:
    if _fengliu_should_force_unique_combine(shop_weapon, player_index):
        return false

    return .has_weapon_slot_available(shop_weapon, player_index)


# 是否应强制合成：同家族同品阶独武已达持有上限（默认 1 把）
func _fengliu_should_force_unique_combine(shop_weapon: WeaponData, player_index: int) -> bool:
    if not ItemService.fengliu_is_unique_weapon(shop_weapon):
        return false

    var max_copies: int = ItemService.fengliu_get_unique_weapon_max_copies(player_index)
    var owned_copies: int = ItemService.fengliu_count_unique_weapon_copies(shop_weapon, player_index)
    return owned_copies >= max_copies


# 查找玩家已拥有的同家族独特武器中最低的品阶（一把都没有时返回 -1）
func fengliu_get_owned_unique_weapon_lowest_tier(weapon: WeaponData, player_index: int) -> int:
    if not ItemService.fengliu_is_unique_weapon(weapon):
        return -1

    var lowest_tier := -1
    for owned_weapon in get_player_weapons_ref(player_index):
        if owned_weapon == null:
            continue
        if owned_weapon.weapon_id != weapon.weapon_id:
            continue
        if lowest_tier < 0 or owned_weapon.tier < lowest_tier:
            lowest_tier = owned_weapon.tier

    return lowest_tier


# 查找玩家已拥有的同家族独特武器（取最高品阶）
func fengliu_get_owned_unique_weapon(weapon: WeaponData, player_index: int):
    if not ItemService.fengliu_is_unique_weapon(weapon):
        return null

    var highest_weapon = null
    for owned_weapon in get_player_weapons_ref(player_index):
        if owned_weapon.weapon_id != weapon.weapon_id:
            continue
        if highest_weapon == null or owned_weapon.tier > highest_weapon.tier:
            highest_weapon = owned_weapon

    return highest_weapon


# 满盾联动事件钩子：道具移除时通知玩家重新判定（不再每帧轮询）
# 1.2.0 起原版 remove_item 新增第 4 个参数 apply_replacement，签名必须一致
func remove_item(item: ItemData, player_index: int, by_id: bool = false, apply_replacement: bool = true) -> void :
	# 与 add_item 配对：被抑制的悬停预览不执行移除及后续结算
	if fengliu_character_preview_suppressed_item != null and item == fengliu_character_preview_suppressed_item:
		return
	.remove_item(item, player_index, by_id, apply_replacement)
	fengliu_request_full_shield_link(player_index)
	# 持有角色数可能变化：「每持有一个角色加属性」重新结算
	fengliu_stat_per_character_sync(player_index)


# 请求重算满盾联动
func fengliu_request_full_shield_link(player_index: int) -> void:
	if player_index < 0:
		return

	_fengliu_pending_full_shield_link[player_index] = true

	# 批量窗口内只记 pending，调度由 fengliu_end_full_shield_link_batch 统一发出
	if fengliu_is_full_shield_link_batched(player_index):
		return

	# 已排队则不重复 call_deferred，等当前帧末尾统一 flush
	if _fengliu_full_shield_link_flush_scheduled.has(player_index):
		return

	_fengliu_full_shield_link_flush_scheduled[player_index] = true
	call_deferred("_fengliu_flush_full_shield_link", player_index)


# 进入批量窗口：窗口内对盾的属性变更只记 pending，不逐条重排（可嵌套）
func fengliu_begin_full_shield_link_batch(player_index: int) -> void:
	if player_index < 0:
		return
	_fengliu_full_shield_link_batch_depth[player_index] = int(_fengliu_full_shield_link_batch_depth.get(player_index, 0)) + 1


# 退出批量窗口：最外层退出时补排一次，保证窗口内的改动最终仍会判定
func fengliu_end_full_shield_link_batch(player_index: int) -> void:
	if player_index < 0:
		return

	var depth: int = int(_fengliu_full_shield_link_batch_depth.get(player_index, 0)) - 1
	if depth > 0:
		_fengliu_full_shield_link_batch_depth[player_index] = depth
		return

	_fengliu_full_shield_link_batch_depth.erase(player_index)

	# 窗口内确实被压住过请求才补排
	if _fengliu_pending_full_shield_link.has(player_index):
		fengliu_request_full_shield_link(player_index)


# 当前是否处在批量窗口内（联动重算时用，避免 add_stat(盾) 再排一次满盾联动）
func fengliu_is_full_shield_link_batched(player_index: int) -> bool:
	return _fengliu_full_shield_link_batch_depth.has(player_index)


# 本轮是否已经有待执行的满盾联动请求（重算结束后据此决定要不要补排）
func fengliu_has_pending_full_shield_link(player_index: int) -> bool:
	return _fengliu_pending_full_shield_link.has(player_index)


# 帧末统一执行
func _fengliu_flush_full_shield_link(player_index: int) -> void:
	_fengliu_full_shield_link_flush_scheduled.erase(player_index)

	if not _fengliu_pending_full_shield_link.has(player_index):
		return

	# 联动正在重算：不丢弃请求，顺延到下一帧（重算结束前盾上限还会继续变化）
	if LinkedStats.has_method("fengliu_is_resetting") and LinkedStats.fengliu_is_resetting(player_index):
		if not _fengliu_full_shield_link_flush_scheduled.has(player_index):
			_fengliu_full_shield_link_flush_scheduled[player_index] = true
			call_deferred("_fengliu_flush_full_shield_link", player_index)
		return

	_fengliu_pending_full_shield_link.erase(player_index)
	fengliu_notify_full_shield_link(player_index)


# 通知玩家重新判定满盾联动（按 player_index 取 Main._players）
func fengliu_notify_full_shield_link(player_index: int) -> void :
	var main = Utils.get_scene_node()
	if main == null or player_index < 0:
		return
	var players = main.get("_players")
	if players == null or player_index >= players.size():
		return
	var player = players[player_index]
	if player != null and player.has_method("fengliu_sync_full_shield_stat_link"):
		player.fengliu_sync_full_shield_stat_link()


# 以物换物：可作为货币的已有道具（排除 meca、角色，和会给出本效果的道具，避免自己消耗自己）
func fengliu_get_barter_candidates(player_index: int) -> Array:
	var candidates := []

	for owned_item in get_player_items(player_index):
		if owned_item == null or owned_item.is_meca or owned_item.get_category() == Category.CHARACTER:
			continue

		var grants_barter := false
		for owned_effect in owned_item.effects:
			if owned_effect != null and owned_effect.custom_key == "fengliu_barter_purchases":
				grants_barter = true
				break

		if not grants_barter:
			candidates.push_back(owned_item)

	return candidates


# 波次开始：锁定格道具被「诅咒锁定道具」逻辑诅咒后，同步还原其效果
# （原 base_shop.gd 扩展 _on_tree_exited 里的逻辑；正式版该扩展装不上，改到这里）
func fengliu_normalize_locked_shop_items() -> void :
	for player_index in get_player_count():
		if player_index >= locked_shop_items.size():
			continue

		var locked_items: Array = locked_shop_items[player_index]
		for locked_item in locked_items:
			if locked_item is Array and locked_item.size() > 0 and locked_item[0] != null:
				fengliu_normalize_cursed_effect(locked_item[0])


# 覆盖: 进入区域时把背景收敛回区域自持的列表；本区域强制用自己的背景
func reset_background() -> void :
	if ProgressData.has_method("fengliu_restore_zone_own_backgrounds"):
		ProgressData.call("fengliu_restore_zone_own_backgrounds", "reset background")

	.reset_background()

	var resolved_zone = null
	if ProgressData.has_method("fengliu_resolve_zone"):
		resolved_zone = ProgressData.call("fengliu_resolve_zone", current_zone)

	var zone_name: String = "<none>"
	var pool_size: int = 0
	if resolved_zone != null:
		zone_name = str(resolved_zone.name)
		if resolved_zone.default_backgrounds != null:
			pool_size = resolved_zone.default_backgrounds.size()

	var own_zone = null
	if ProgressData.has_method("fengliu_get_line_space_zone"):
		own_zone = ProgressData.call("fengliu_get_line_space_zone")

	if own_zone != null and resolved_zone == own_zone and ProgressData.has_method("fengliu_get_line_space_own_background"):
		var own_background = ProgressData.call("fengliu_get_line_space_own_background")
		if own_background != null:
			current_background = own_background


# ============================================================
# 通用区域事件：动态注册 / 区块预排期
# ============================================================

func fengliu_get_zone_event_service():
	var mod_main = get_node_or_null("/root/ModLoader/FengLiu-FengAddMods")
	if mod_main == null:
		return null
	return mod_main.get("zone_event_service")


func init_events_nightmare(base_wave: int = 10) -> void:
	.init_events_nightmare(base_wave)
	_fengliu_schedule_zone_events(base_wave)


func _fengliu_schedule_zone_events(base_wave: int) -> void:
	var service = fengliu_get_zone_event_service()
	if service == null:
		return

	# 优先解析动态重排后的当前区域
	var zone = null
	if ProgressData.has_method("fengliu_resolve_zone"):
		zone = ProgressData.call("fengliu_resolve_zone", RunData.current_zone)
	if zone == null:
		zone = ZoneService.get_zone_data(RunData.current_zone)
	if zone == null:
		return

	service.schedule_events_for_base_wave(zone, base_wave, RunData.current_difficulty)


func reset_events_nightmare() -> void:
	.reset_events_nightmare()

	var service = fengliu_get_zone_event_service()
	if service != null:
		service.reset_run_counts()


# 查找玩家当前肿瘤（自定义复制完成后的返回值）
func fengliu_find_tumor(player_index: int, dlc_data) -> ItemParentData:
	for item in players_data[player_index].items:
		if dlc_data.is_tumor(item):
			return item
			
	return null


# 覆写：效果声明自定义复制（返回 true）时由效果脚本接管，否则走原版
func _add_mutation_to_tumor(copied_effect: Effect, player_index: int, dlc_data) -> ItemParentData:
	if copied_effect != null and copied_effect.has_method("fengliu_custom_mutation_copy") and bool(copied_effect.call("fengliu_custom_mutation_copy", player_index, dlc_data)):
		return fengliu_find_tumor(player_index, dlc_data)

	return ._add_mutation_to_tumor(copied_effect, player_index, dlc_data)


# 覆盖：狂热传送期间存档仍写进入传送门前的区域与背景
func get_state() -> Dictionary:
	var state: Dictionary = .get_state()
	if fengliu_fanatic_run_zone >= 0:
		state["current_zone"] = fengliu_fanatic_run_zone
		state["current_background"] = fengliu_fanatic_run_background
	return state


# 线条空间只登记了一个影子 Boss：固定只刷它。
# 原版双 Boss 效果会对 zones 里只有 1 个 Boss 的区域第二次取随机值 -> 空数组崩溃。
func get_bosses_to_spawn(double_boss: bool) -> Array:
	if fengliu_is_line_space_zone():
		return ["boss_fengliu_shadow"]
	return .get_bosses_to_spawn(double_boss)


func fengliu_is_line_space_zone() -> bool:
	if not ZoneService.has_method("fengliu_get_line_space_zone_id"):
		return false
	return int(current_zone) == int(ZoneService.call("fengliu_get_line_space_zone_id"))
