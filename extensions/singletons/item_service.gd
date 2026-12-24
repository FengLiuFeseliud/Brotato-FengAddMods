extends "res://singletons/item_service.gd"


const FENGLIU_MOD_ID = "FengAddMods"
const FENGLIU_EFFECTS_DIR = "res://mods-unpacked/FengLiu-FengAddMods/effects/"
const FENGLIU_STATS_DIR = "res://mods-unpacked/FengLiu-FengAddMods/content_data/stats/"
const FENGLIU_MOD_DIR = "res://mods-unpacked/FengLiu-FengAddMods/"
# 被拦截水果的 ConsumableData 上记录抽到的道具（meta key）
const FENGLIU_INTERCEPT_ITEM_META := "fengliu_intercept_consumable_item"

const FENGLIU_EXTRA_EFFECT_PROTOTYPES := [
	"res://mods-unpacked/FengLiu-FengAddMods/content_data/characters/creeper/creeper_exploding_effect.gd"
]

# 纯属性道具重随：最多追加多少次排除项（池子里全是纯属性道具时优雅降级）
const FENGLIU_STAT_ONLY_REROLL_MAX_ATTEMPTS := 10
# 主属性白名单补充：DLC 未启用时 Utils.get_primary_stat_keys() 拿不到这两项
const FENGLIU_PRIMARY_STAT_KEYS_FALLBACK := ["stat_curse", "stat_evolution"]

# 1.2.0 物品套组
const FENGLIU_ITEM_SET_ID = "fengliu_set"
const FENGLIU_UPDATE_TRES = "res://mods-unpacked/FengLiu-FengAddMods/content_data/item_set/fengliu_update.tres"
const FENGLIU_CONTENT_DIR = "res://mods-unpacked/FengLiu-FengAddMods/content_data/"
# 参与原生注册的子目录（其余目录只放子资源，不注册）
const FENGLIU_DYNAMIC_CONTENT_SUBDIRS := ["characters", "items", "weapons", "sets", "upgrades"]

# 独特标记套装：独武出现概率 1% 起、每波 +1%；另有图标/文字视觉
const FENGLIU_UNIQUE_CHANCE_PER_WAVE = 0.01
const FENGLIU_UNIQUE_MAX_CHANCE = 0.10
const FENGLIU_UNIQUE_OWNED_BONUS = 0.05
const FENGLIU_UNIQUE_OWNED_MAX_CHANCE = 0.15


# 图鉴 / 道具套组只显示 previous_upgrade == null 的武器；
# 这里只补「展示用前阶指针」，不写 upgrades_into ⇒ 商店升级 / 合成玩法不变
const FENGLIU_CODEX_HIDDEN_WEAPON_CHAIN := {
	"wood_pickaxe": "stone_pickaxe",
	"stone_pickaxe": "iron_pickaxe",
	"iron_pickaxe": "diamond_pickaxe"
}


const FENGLIU_UPGRADE_POOL_STATS := {
	"fengliu_icon_damage_upgrade": [
		"stat_melee_damage", "stat_ranged_damage", "stat_percent_damage", "stat_engineering", "stat_range", "stat_attack_speed", "stat_crit_chance", "stat_elemental_damage",
	],
	"fengliu_icon_hp_upgrade": [
		"stat_max_hp", "stat_hp_regeneration", "stat_lifesteal", "stat_armor", "stat_dodge", "stat_harvesting", "stat_speed", "stat_fengliu_shield", "stat_luck"
	]
}


# 拆分升级键的等级上限；两池 hash 相差 39199865，远大于该上限 ⇒ 反解无歧义
const FENGLIU_SPLIT_UPGRADE_LEVEL_MAX = 1000000


var effect_fengliu_can_all_drop_box = Keys.generate_hash("fengliu_can_all_drop_box")
var effect_fengliu_disguised_fruit = Keys.generate_hash("fengliu_disguised_fruit")
var effect_fengliu_guaranteed_shop_items = Keys.generate_hash("fengliu_guaranteed_shop_items")
var effect_fengliu_get_fixed_upgrade = Keys.generate_hash("fengliu_get_fixed_upgrade")
var effect_fengliu_up_upgrade_data_tier = Keys.generate_hash("fengliu_up_upgrade_data_tier")
var effect_fengliu_swap_enemie = Keys.generate_hash("fengliu_swap_enemie")
var effect_fengliu_can_rand_set_weapon = Keys.generate_hash("fengliu_can_rand_set_weapon")
var effect_fengliu_extra_wanted_item_tag = Keys.generate_hash("fengliu_extra_wanted_item_tag")
var effect_fengliu_extra_shop_item_chance = Keys.generate_hash("fengliu_extra_shop_item_chance")
var effect_fengliu_add_random_character_to_shop = Keys.generate_hash("fengliu_add_random_character_to_shop")
var effect_fengliu_reset_item_stat = Keys.generate_hash("fengliu_reset_item_stat")
var effect_fengliu_reroll_stat_only_item = Keys.generate_hash("fengliu_reroll_stat_only_item")
var effect_fengliu_remove_primary_stat_effects = Keys.generate_hash("fengliu_remove_primary_stat_effects")
var effect_fengliu_unique_weapon_twin = Keys.generate_hash("fengliu_unique_weapon_twin")


var fengliu_wanted_item_tag_chance_hash = Keys.generate_hash("fengliu_wanted_item_tag_chance")

var fengliu_unique_set_hash = Keys.generate_hash("set_fengliu_unique")
var _fengliu_unique_weapons: Array = []


var fengliu_damage_upgrade_hash = Keys.generate_hash("fengliu_icon_damage_upgrade")
var fengliu_hp_upgrade_hash = Keys.generate_hash("fengliu_icon_hp_upgrade")


var fengliu_upgrades_pools = {}


# 效果元数据缓存（原型初始值在效果原型登记时计算一次；内容初始值/异变黑名单在内容注册时扫描一次）
var _fengliu_effect_init_values: Dictionary = {}
var _fengliu_effect_metadata_ready: bool = false
var _fengliu_effect_content_metadata_built: bool = false
var _fengliu_effect_content_sources: Array = []
var _fengliu_effect_content_sources_ready: bool = false


# 需要重新随机的效果列表
var need_reroll_effect = [
	effect_fengliu_swap_enemie,
	effect_fengliu_get_fixed_upgrade,
    effect_fengliu_can_rand_set_weapon,
    effect_fengliu_extra_wanted_item_tag
]


# 全部升级项 id 哈希缓存
var _all_upgrade_ids = {}


# 全部道具标签
var fengliu_all_item_tags: Array = []


# 原生内容是否已注册
var _fengliu_content_registered := false


func _ready():
    for key in FENGLIU_UPGRADE_POOL_STATS.keys():
        var pool = []
        for stat_id in FENGLIU_UPGRADE_POOL_STATS[key]:
            pool.append(Keys.generate_hash(stat_id))

        fengliu_upgrades_pools[Keys.generate_hash(key)] = pool

    _fengliu_register_all_content()
    # 内容注册完后收集一次全部道具标签，供「所需标签」重随直接使用
    fengliu_rebuild_all_item_tags()


func _enter_tree() -> void:
	_fengliu_register_effect_prototypes()
	_fengliu_register_stats()


# 注册本 mod 的自定义属性资源
func _fengliu_register_stats() -> void:
	var dir := Directory.new()
	# 打不开目录时直接放弃
	if dir.open(FENGLIU_STATS_DIR) != OK:
		return
        
	# 逐个登记目录下的 .tres 属性资源（同名属性只登记一次）
	dir.list_dir_begin(true, true)
	var file_name := dir.get_next()
	while file_name.length() > 0:
		if not dir.current_is_dir() and file_name.get_extension() == "tres":
			var stat_resource = load(FENGLIU_STATS_DIR.plus_file(file_name))
			if stat_resource is StatData and not _fengliu_has_custom_stat(stat_resource.stat_name):
				# 属性哈希默认是 call_deferred 生成，这里立即补算
				stat_resource.generate_hashes()
				stats.push_back(stat_resource)
		file_name = dir.get_next()
	dir.list_dir_end()


# 把本模组 stats 目录的次要属性哈希同步给 RunData（RunData 就绪后调用）
func fengliu_sync_secondary_stat_hashs() -> void:
	for stat_resource in stats:
		if stat_resource == null or not (stat_resource is StatData):
			continue

		if not stat_resource.resource_path.begins_with(FENGLIU_STATS_DIR):
			continue

		if stat_resource.is_primary_stat:
			continue
			
		if not RunData.fengliu_secondary_stat_hashs.has(stat_resource.stat_hash):
			RunData.fengliu_secondary_stat_hashs.append(stat_resource.stat_hash)


# 判断自定义属性是否已登记
func _fengliu_has_custom_stat(stat_name: String) -> bool:
	for existing_stat in stats:
		if existing_stat is StatData and existing_stat.stat_name == stat_name:
			return true
	return false


# 注册本 mod 全部效果脚本为存档还原原型（必须早于 ContentLoader 触发的那次读档）
# 幂等：ResourceLoader 有缓存，同一路径拿到同一对象，has() 去重即可
func _fengliu_register_effect_prototypes() -> void:
	var registered := 0
	var skipped := 0

	# 逐个加载效果脚本，只有自带唯一 id 的具体效果才能被读档匹配
	for effect_path in _fengliu_collect_effect_script_paths(FENGLIU_EFFECTS_DIR):
		if _fengliu_try_register_effect_prototype(effect_path) > 0:
			registered += 1
		else:
			skipped += 1

	# 目录外（content_data 下）的效果脚本显式登记
	for effect_path in FENGLIU_EXTRA_EFFECT_PROTOTYPES:
		if _fengliu_try_register_effect_prototype(effect_path) > 0:
			registered += 1
		else:
			skipped += 1

	ModLoaderLog.info("Registered %d effect prototypes from %s (skipped %d)." % [registered, FENGLIU_EFFECTS_DIR, skipped], FENGLIU_MOD_ID)


# 尝试登记单个效果脚本为读档原型：返回 1 表示本次登记成功
func _fengliu_try_register_effect_prototype(effect_path: String) -> int:
	var effect_script = load(effect_path)
	if effect_script == null or not (effect_script is GDScript):
		ModLoaderLog.warning("Failed to load effect script: %s" % effect_path, FENGLIU_MOD_ID)
		return 0

	var effect_instance = effect_script.new()
	if not _fengliu_is_registerable_effect(effect_script, effect_instance):
		return 0

	if effects.has(effect_script):
		return 0

	effects.push_back(effect_script)
	_fengliu_cache_effect_prototype_init_value(effect_script, effect_instance)
	return 1


# 效果原型登记时算出初始值并缓存：只实例化一次，后续收集元数据不再重复实例化
func _fengliu_cache_effect_prototype_init_value(effect_script, prototype_instance = null) -> void:
	if prototype_instance == null:
		prototype_instance = effect_script.new()

	if not prototype_instance.has_method("fengliu_get_effect_init_value"):
		return

	var prototype_key: int = Keys.generate_hash(effect_script.get_id())
	if prototype_instance.has_method("fengliu_get_effect_slot_key"):
		var slot_key: String = str(prototype_instance.fengliu_get_effect_slot_key())
		if slot_key != "":
			prototype_key = Keys.generate_hash(slot_key)

	if prototype_key == Keys.empty_hash or _fengliu_effect_init_values.has(prototype_key):
		return

	_fengliu_effect_init_values[prototype_key] = prototype_instance.fengliu_get_effect_init_value()


# 记录本 mod 内容来源，供效果元数据预扫描（只扫本 mod 的道具与角色）
func _fengliu_set_effect_content_sources(sources: Array) -> void:
	_fengliu_effect_content_sources = sources
	_fengliu_effect_content_sources_ready = true


# 收集效果元数据：内容注册时已预计算，这里只做缓存检查与兜底扫描
func fengliu_collect_effect_metadata() -> void :
	if _fengliu_effect_metadata_ready:
		return

	if not _fengliu_effect_content_sources_ready:
		return

	if _fengliu_effect_content_metadata_built:
		_fengliu_effect_metadata_ready = true
		return

	_fengliu_scan_effect_content_metadata()


# 扫描本 mod 内容效果实例：按 custom_key（无则 key）登记初始值与异变复制黑名单
func _fengliu_scan_effect_content_metadata() -> void:
	var mutation_dlc = get_dlc_data_by_id("primal_dread")

	if mutation_dlc == null:
		return

	var blacklist: Array = mutation_dlc.mutation_copy_blacklist
	var blacklist_set := {}
	for existing_key in blacklist:
		blacklist_set[existing_key] = true

	var mod_effect_count: int = 0

	for source in _fengliu_effect_content_sources:
		if source == null or source.effects == null:
			continue

		for effect in source.effects:
			if effect == null or not (effect is Effect):
				continue

			var key: int = effect.key_hash

			if effect.custom_key != "":
				key = Keys.generate_hash(effect.custom_key)

			if key == Keys.empty_hash:
				continue

			if effect.has_method("fengliu_get_effect_init_value"):
				_fengliu_effect_init_values[key] = effect.fengliu_get_effect_init_value()
				mod_effect_count += 1

			if not effect.has_method("fengliu_can_be_copied_by_mutation"):
				continue

			# 声明可复制：清掉黑名单里可能残留的同名条目，与当前声明保持一致
			if effect.fengliu_can_be_copied_by_mutation():
				if blacklist_set.has(key):
					blacklist_set.erase(key)
					var blacklist_index: int = blacklist.find(key)
					if blacklist_index != -1:
						blacklist.remove(blacklist_index)
					
				continue

			if not blacklist_set.has(key):
				blacklist_set[key] = true
				blacklist.push_back(key)

	# 只有真正扫到内容效果才视为登记完成，避免内容未注册时提前锁定
	if mod_effect_count > 0:
		_fengliu_effect_content_metadata_built = true
		_fengliu_effect_metadata_ready = true


# 把各效果声明的初始值直接补进 effects
func fengliu_apply_effect_init_values(effects_dict: Dictionary) -> void :
	fengliu_collect_effect_metadata()

	for key in _fengliu_effect_init_values:
		if effects_dict.has(key):
			continue

		var init_value = _fengliu_effect_init_values[key]
		effects_dict[key] = init_value.duplicate() if init_value is Array or init_value is Dictionary else init_value


# 单键查询初始值（仅供 get_player_effect 兜底；未登记返回 []）
func fengliu_get_effect_init_value(key: int):
	fengliu_collect_effect_metadata()

	if not _fengliu_effect_init_values.has(key):
		return []

	var init_value = _fengliu_effect_init_values[key]
	return init_value.duplicate() if init_value is Array or init_value is Dictionary else init_value


# 是否登记为原型：是效果类，且自带唯一 id（基类与仍继承 id 的脚本一律跳过）
func _fengliu_is_registerable_effect(effect_script, effect_instance = null) -> bool:
	# 复用调用方已创建的实例（基类也会通过，靠 id 判定再剔除）
	if effect_instance == null:
		effect_instance = effect_script.new()
	if not (effect_instance is Effect):
		return false

	# 取基类脚本，与自身 id 不同即视为自带唯一 id
	var base_script = effect_script.get_base_script()
	if base_script == null:
		return false

	return effect_script.get_id() != base_script.get_id()


# 递归收集效果脚本路径（排序，保证注册顺序稳定可复现）
func _fengliu_collect_effect_script_paths(dir_path: String) -> Array:
	var script_paths := []

	# 打不开目录时记错误并返回空列表
	var dir := Directory.new()
	if dir.open(dir_path) != OK:
		ModLoaderLog.error("Failed to open effects directory: %s" % dir_path, FENGLIU_MOD_ID)
		return script_paths

	# 递归子目录并排序，保证注册顺序稳定可复现
	dir.list_dir_begin(true, true)
	var file_name := dir.get_next()
	while file_name != "":
		var full_path := dir_path.plus_file(file_name)
		if dir.current_is_dir():
			script_paths.append_array(_fengliu_collect_effect_script_paths(full_path))
		elif file_name.get_extension() == "gd":
			script_paths.push_back(full_path)
		file_name = dir.get_next()
	dir.list_dir_end()

	script_paths.sort()
	return script_paths


func invalidate_items_cache() -> void :
	.invalidate_items_cache()
	fengliu_rebuild_all_item_tags()


func fengliu_rebuild_all_item_tags() -> void :
	fengliu_all_item_tags.clear()
	var seen := {}

	for item_data in get_items():
		if item_data == null or item_data.tags == null:
			continue

		for item_tag in item_data.tags:
			if item_tag == "" or seen.has(item_tag):
				continue

			seen[item_tag] = true
			fengliu_all_item_tags.push_back(item_tag)


# 计算动态概率
static func fengliu_get_dynamic_chance(init_chance: int, add_chance: int = 0, stat_count: int = 0) -> float:
	# 基础概率 + 属性数 * 每点加成
	var dynamic_chance = init_chance + (stat_count * (add_chance / 100.0))
	# 上限 100
	if dynamic_chance > 100:
		return 100.0 / 100
		
	return dynamic_chance / 100


# 扩展：拦截水果类消耗品生成（改图标并记录抽到的道具）
func get_consumable_for_tier(tier = Tier.COMMON) -> ConsumableData:
	var consumable = .get_consumable_for_tier(tier)
	return fengliu_intercept_consumable(consumable)


# 只拦截水果：普通水果/毒水果/机甲水果/变异水果/异变果；箱子与机甲零件不拦截
func fengliu_is_fruit_consumable(consumable_data: Resource) -> bool:
	if consumable_data == null:
		return false

	var id_hash: int = consumable_data.my_id_hash
	return (
		id_hash == Keys.consumable_fruit_hash
		or id_hash == Keys.consumable_poisoned_fruit_hash
		or id_hash == Keys.consumable_meca_fruit_hash
		or id_hash == Keys.consumable_mutant_fruit_hash
		or id_hash == Keys.consumable_mutation_fruit_hash
	)


# 查找持有拦截效果的玩家（优先 preferred_player_index）
func fengliu_get_intercept_consumable_player(preferred_player_index: int = -1) -> int:
	if preferred_player_index >= 0 and preferred_player_index < RunData.get_player_count():
		if RunData.get_player_effect(effect_fengliu_disguised_fruit, preferred_player_index).size() > 0:
			return preferred_player_index

	for player_index in RunData.get_player_count():
		if RunData.get_player_effect(effect_fengliu_disguised_fruit, player_index).size() > 0:
			return player_index

	return -1


# 玩家当前拦截概率（多件叠加，上限 100%）
func fengliu_get_intercept_consumable_chance(player_index: int) -> int:
	var total = 0
	for entry in RunData.get_player_effect(effect_fengliu_disguised_fruit, player_index):
		total += int(entry[1])

	return int(min(total, 100))


# 用 _get_rand_item_for_wave 抽取一个随机道具
func fengliu_roll_intercept_consumable_item(player_index: int):
	var owned_items: Array = RunData.get_player_items(player_index)

	for locked_item in RunData.get_player_locked_shop_items(player_index):
		if locked_item[0] is ItemData:
			owned_items.push_back(locked_item[0])

	var args = ItemService.GetRandItemForWaveArgs.new()
	args.owned_and_shop_items = owned_items
	return _get_rand_item_for_wave(RunData.current_wave, player_index, TierData.ITEMS, args)


# 尝试拦截一个水果消耗品：成功时改图标并在 meta 里记录抽到的道具
func fengliu_intercept_consumable(consumable_data, preferred_player_index: int = -1):
	if consumable_data == null or not fengliu_is_fruit_consumable(consumable_data):
		return consumable_data

	if consumable_data.has_meta(FENGLIU_INTERCEPT_ITEM_META):
		return consumable_data

	var player_index: int = fengliu_get_intercept_consumable_player(preferred_player_index)
	if player_index < 0:
		return consumable_data

	var chance: int = fengliu_get_intercept_consumable_chance(player_index)
	if chance <= 0:
		return consumable_data

	if not Utils.get_chance_success(chance / 100.0):
		return consumable_data

	var item_data = fengliu_roll_intercept_consumable_item(player_index)
	if item_data == null:
		return consumable_data

	var item_icon = item_data.get_icon()
	if item_icon != null:
		consumable_data.icon = item_icon

	consumable_data.set_meta(FENGLIU_INTERCEPT_ITEM_META, item_data)
	return consumable_data


# 扩展掉落传说箱子
func get_consumable_to_drop(unit: Unit, item_chance: float) -> ConsumableData:
    var consumable = .get_consumable_to_drop(unit, item_chance)
    if consumable == null:
        return consumable

    # 原本就是箱子则直接返回
    if consumable.my_id_hash == Keys.consumable_item_box_hash or consumable.my_id_hash == Keys.consumable_legendary_item_box_hash:
        return consumable
    
    var effect = null
    var player_index = 0
    # 查找持有掉箱效果的玩家
    for _player_index in RunData.get_player_count():
        var effects = RunData.get_player_effect(effect_fengliu_can_all_drop_box, _player_index)
        if effects.size() == 0:
            continue
            
        player_index = _player_index
        effect = effects[0]
        break

    if effect == null:
        return consumable

    var tier = Tier.UNCOMMON
    var stat_count = 0
    if effect[1] != 0:
        stat_count = RunData.get_stat(effect[0], player_index)

    # 概率升级为传说箱子
    if Utils.get_chance_success(fengliu_get_dynamic_chance(effect[2], effect[1], stat_count)):
        tier = Tier.LEGENDARY
    
    return get_consumable_for_tier(tier)


# 自定义保证商店道具
func fengliu_guaranteed_shop_items(effect: Array, wave: int, player_index: int, args: ItemServiceGetShopItemsArgs) -> Array:
    # 临时把自定义保证道具合并进基础 guaranteed_shop_items
    var base_guaranteed = RunData.get_player_effect(Keys.guaranteed_shop_items_hash, player_index)
    var appended = 0
    for entry in effect:
        var item_hash = entry[0]
        var item_data = fengliu_get_shop_extra_item(item_hash)
        if item_data == null:
            continue

        # 只看同名道具：replaced_by 的失效版（max_nb 常为 -1）不占原道具上限，
        # 否则「失效的定向训练」会让正版永远不再保底
        if item_data.max_nb != -1 and fengliu_count_same_items(item_hash, args.owned_and_shop_items) >= item_data.max_nb:
            continue

        base_guaranteed.append([item_hash, 1])
        appended += 1

    var result = .get_player_shop_items(wave, player_index, args)

    for i in appended:
        base_guaranteed.pop_back()

    return result


# 统计「同名」道具数量：不把 replaced_by 的失效版算进来
#（失效版 max_nb 常为 -1，用 origin 聚合会把原道具的 max_nb 永久占满）
func fengliu_count_same_items(item_hash: int, from_items: Array) -> int:
    var count := 0
    for item in from_items:
        if item != null and item.my_id_hash == item_hash:
            count += 1
    return count


# 目标道具是否已达 max_nb 上限（只看同名，失效版不占原道具上限）
func fengliu_shop_slot_reached_limit(item_hash: int, owned_and_shop_items: Array, result: Array) -> bool:
    var item = fengliu_get_shop_extra_item(item_hash)
    if item == null or item.max_nb == -1:
        return false

    var count = fengliu_count_same_items(item_hash, owned_and_shop_items)
    for entry in result:
        if entry[0] != null and entry[0].my_id_hash == item_hash:
            count += 1

    return count >= item.max_nb


# 取商店额外商品数据
func fengliu_get_shop_extra_item(item_hash: int) -> ItemParentData:
    var item = ItemService.get_element(get_items(), item_hash)
    if item != null:
        return item as ItemParentData

    var character = ItemService.get_element(get_characters(), item_hash)
    return character as ItemParentData


# 商店结果里是否已包含指定 id
func fengliu_shop_result_has_hash(result: Array, item_hash: int) -> bool:
    for entry in result:
        if entry.size() > 0 and entry[0] != null and entry[0].my_id_hash == item_hash:
            return true

    return false


# 随机取一角色
func fengliu_get_rand_shop_character(player_index: int, result: Array) -> ItemParentData:
    var current_character = RunData.get_player_character(player_index)
    var candidates = []
    for character in get_characters():
    
        if current_character != null and character.my_id_hash == current_character.my_id_hash:
            continue

        if fengliu_shop_result_has_hash(result, character.my_id_hash):
            continue

        candidates.push_back(character)

    return Utils.get_rand_element(candidates)


# 角色入店：把 [角色哈希, 概率, 初始价] 插到额外商品列表最前（概率由外层循环统一判定）
func fengliu_prepend_random_character(extra_effects: Array, player_index: int, result: Array) -> Array:
    var prepend_effects = RunData.get_player_effect(effect_fengliu_add_random_character_to_shop, player_index)
    if prepend_effects.size() == 0:
        return extra_effects

    var new_effects = extra_effects.duplicate()
    for effect in prepend_effects:
        var character = fengliu_get_rand_shop_character(player_index, result)
        if character == null:
            continue

        # 概率交给外层统一判定；第 3 项 = 商店初始价（0/缺省用角色自身 value）
        var shop_price = int(effect[2]) if effect.size() > 2 else 0
        new_effects.push_front([character.my_id_hash, effect[1], shop_price])

    return new_effects


# 道具属性改写
func fengliu_reset_item_stat(item, effect, force_duplicate: bool = true) -> ItemParentData:
    if item == null or item.effects == null or effect == null or effect.size() < 2:
        return item

    var new_item = item.duplicate() if force_duplicate else null
    var effects_copied := false
    for item_effect_index in item.effects.size():
        var item_effect = item.effects[item_effect_index]
        if item_effect == null or item_effect.key_hash != effect[0]:
            continue

        # 首次命中才准备副本，后续命中复用同一份副本
        if new_item == null:
            new_item = item.duplicate()
        if not effects_copied:
            new_item.effects = item.effects.duplicate()
            effects_copied = true

        var new_item_effect = item_effect.duplicate()
        new_item_effect.key_hash = effect[1]
        new_item_effect.key = Keys.hash_to_string.get(effect[1], new_item_effect.key)
        new_item.effects[item_effect_index] = new_item_effect

    return new_item if new_item != null else item


# 扩展商店道具
func get_player_shop_items(wave: int, player_index: int, args: ItemServiceGetShopItemsArgs) -> Array:
    var custom_guaranteed = RunData.get_player_effect(effect_fengliu_guaranteed_shop_items, player_index)

    var result
    if custom_guaranteed.size() > 0:
        result = fengliu_guaranteed_shop_items(custom_guaranteed, wave, player_index, args)
    else:
        result = .get_player_shop_items(wave, player_index, args)
    
    var extra_shop_item_chance_effects = RunData.get_player_effect(effect_fengliu_extra_shop_item_chance, player_index)
    extra_shop_item_chance_effects = fengliu_prepend_random_character(extra_shop_item_chance_effects, player_index, result)

    var guaranteed_count = custom_guaranteed.size() + RunData.get_player_effect(Keys.guaranteed_shop_items_hash, player_index).size()
    var extra_shop_item_index = 0
    if guaranteed_count >= result.size():
        extra_shop_item_index = 3
    else:
        extra_shop_item_index = guaranteed_count

    for effect in extra_shop_item_chance_effects:
        if not Utils.get_chance_success(effect[1] / 100.0):
            continue

        if extra_shop_item_index >= result.size():
            break

        if fengliu_shop_slot_reached_limit(effect[0], args.owned_and_shop_items, result):
            continue

        var item_data = fengliu_get_shop_extra_item(effect[0]).duplicate()
        # 额外商品可带初始价（覆盖角色/道具自身 value）
        if effect.size() > 2 and int(effect[2]) > 0:
            item_data.value = int(effect[2])
        result[extra_shop_item_index] = [item_data, wave]
        extra_shop_item_index += 1

    # 删除主属性效果：补上原版保证出售槽与 mod 额外商店槽
    fengliu_remove_primary_stat_effects_from_shop(result, player_index)

    return result


# 判断效果是否需要重新随机预报
func _fengliu_effect_needs_reroll(effect) -> bool:
    # 未生成哈希时按 custom_key 补算
    if effect.custom_key_hash == Keys.empty_hash and effect.custom_key != "":
        effect.custom_key_hash = Keys.generate_hash(effect.custom_key)
    # 是否属于需要重随的效果
    return effect.custom_key_hash in need_reroll_effect


# 判断是否重复武器（同家族低品阶 / 已满阶不可升级视为重复）
func fengliu_is_duplicate_weapon(weapon, unique_weapon_ids: Dictionary) -> bool:
    # 同家族低品阶、或已满阶不可升级的同名武器视为重复
    for owned_weapon in unique_weapon_ids.values():
        if weapon.weapon_id_hash == owned_weapon.weapon_id_hash and weapon.tier < owned_weapon.tier:
            return true
        if weapon.my_id_hash == owned_weapon.my_id_hash and owned_weapon.upgrades_into == null:
            return true

    return false


# 收集目标套装武器候选（排除本波已出现、禁用品、数量超限与类型禁用）
func fengliu_get_set_weapon_candidates(set_hash: int, player_index: int, item_tier: int, args: GetRandItemForWaveArgs) -> Array:
    # 独特套装武器已被移出普通武器池，改从独武列表取候选
    if set_hash == fengliu_unique_set_hash:
        return _fengliu_get_unique_set_weapon_candidates(player_index, item_tier, args)

    # 本波商店已出现/已锁定的物品，避免同波重复
    var excluded_ids = []
    for shop_item in args.excluded_items:
        excluded_ids.append(shop_item[0].my_id_hash)

    var banned_items = RunData.players_data[player_index].banned_items
    var player_character = RunData.get_player_character(player_index)
    var limited_items = get_limited_items(args.owned_and_shop_items)

    var no_melee_weapons: bool = RunData.get_player_effect_bool(Keys.no_melee_weapons_hash, player_index)
    var no_ranged_weapons: bool = RunData.get_player_effect_bool(Keys.no_ranged_weapons_hash, player_index)
    var no_duplicate_weapons: bool = RunData.get_player_effect_bool(Keys.no_duplicate_weapons_hash, player_index)
    var no_structures: bool = RunData.get_player_effect(Keys.remove_shop_items_hash, player_index).has(Keys.structure_hash)
    var unique_weapon_ids: Dictionary = RunData.get_unique_weapon_ids(player_index)

    var candidates = []
    for weapon in get_pool(item_tier, TierData.WEAPONS):
        # 必须是目标套装
        if not fengliu_weapon_in_set_hashs(weapon, set_hash):
            continue

        # 本波已出现
        if excluded_ids.has(weapon.my_id_hash):
            continue

        # 玩家禁用品（哈希或字符串 id）
        if banned_items.has(weapon.my_id_hash) or banned_items.has(weapon.my_id):
            continue

        # 角色禁用品
        if player_character.banned_items.has(weapon.my_id):
            continue

        # 数量上限
        if limited_items.has(weapon.my_id_hash):
            var limit_entry: Array = limited_items[weapon.my_id_hash]
            if limit_entry.size() > 1 and limit_entry[0] is ItemData and limit_entry[1] >= limit_entry[0].max_nb:
                continue

        # 无近战 / 无远程 / 无构筑物
        if no_melee_weapons and weapon.type == WeaponType.MELEE:
            continue
        if no_ranged_weapons and weapon.type == WeaponType.RANGED:
            continue
        if no_structures and EntityService.is_weapon_spawning_structure(weapon):
            continue

        # 禁重复武器（与基类相同判定）
        if no_duplicate_weapons and fengliu_is_duplicate_weapon(weapon, unique_weapon_ids):
            continue

        candidates.append(weapon)

    return candidates


# 独特套装武器候选
func _fengliu_get_unique_set_weapon_candidates(player_index: int, item_tier: int, args: GetRandItemForWaveArgs) -> Array:
    var candidates: Array = _fengliu_get_unique_weapon_candidates(0, player_index, args, item_tier)

    # 独武也走概率抽：已持有家族 +5%（上限 15%），其他家族基础概率（上限 10%）
    if candidates.empty() or _fengliu_player_has_goldfish(player_index):
        return []

    var owned_candidates: Array = []
    var other_candidates: Array = []

    for weapon in candidates:
        if RunData.fengliu_get_owned_unique_weapon(weapon, player_index) != null:
            owned_candidates.append(weapon)
        else:
            other_candidates.append(weapon)
    var base_chance: float = _fengliu_get_unique_chance(max(1, RunData.current_wave))
    if not owned_candidates.empty():
        var owned_chance: float = min(FENGLIU_UNIQUE_OWNED_MAX_CHANCE, base_chance + FENGLIU_UNIQUE_OWNED_BONUS)
        if Utils.get_chance_success(owned_chance):
            return [Utils.get_rand_element(owned_candidates)]

    if not other_candidates.empty() and Utils.get_chance_success(base_chance):
        return [Utils.get_rand_element(other_candidates)]

    # 概率未命中：返回空，由调用方退回道具
    return []


# 随机取一把目标套装武器（无有效套装或候选时返回 null）
# item_tier_override >= 0 时按调用方给的品阶取（商店按该格已抽到的品阶），否则按波次推算
func fengliu_get_rand_set_weapon(set_hash: int, wave: int, player_index: int, args: GetRandItemForWaveArgs, item_tier_override: int = -1) -> ItemParentData:
    # 无效套装直接返回，由调用方回退原版随机
    if set_hash == Keys.empty_hash:
        return null

    var item_tier = item_tier_override
    if item_tier < 0:
        item_tier = get_tier_from_wave(wave, player_index, args.increase_tier)
        if args.fixed_tier != -1:
            item_tier = args.fixed_tier

    var min_weapon_tier: int = RunData.get_player_effect(Keys.min_weapon_tier_hash, player_index)
    var max_weapon_tier: int = RunData.get_player_effect(Keys.max_weapon_tier_hash, player_index)
    item_tier = clamp(item_tier, min_weapon_tier, max_weapon_tier)

    var candidates = fengliu_get_set_weapon_candidates(set_hash, player_index, item_tier, args)
    if candidates.size() == 0:
        return null

    return apply_item_effect_modifications(Utils.get_rand_element(candidates), player_index)


# 判断武器是否属于目标套装
func fengliu_weapon_in_set_hashs(weapon, set_hash: int) -> bool:
    if set_hash == Keys.empty_hash or weapon.sets == null:
        return false

    # 任一所属套装匹配即为目标套装
    for set_item in weapon.sets:
        if set_item != null and set_item.my_id_hash == set_hash:
            return true

    return false


# 商店刷新后处理：把非目标套装的武器替换为目标套装武器（取不到则保留原物）
func fengliu_roll_set_weapon_in_shop(shop_items: Array, locked_count: int, wave: int, player_index: int, owned_and_shop_items: Array, increase_tier: int = 0) -> int:
    var replaced = 0
    var effects = RunData.get_player_effect(effect_fengliu_can_rand_set_weapon, player_index)
    if effects.size() <= 0:
        return replaced

    var set_hash = effects[0][0]
    for index in range(shop_items.size()):
        # 玩家手动锁定的道具保持原样
        if index < locked_count:
            continue

        var shop_entry = shop_items[index]
        if not (shop_entry is Array) or shop_entry.size() == 0:
            continue

        var item = shop_entry[0]
        # 只处理武器格，道具格保持原样
        if item == null or not (item is WeaponData):
            continue

        # 已是目标套装武器则不处理
        if fengliu_weapon_in_set_hashs(item, set_hash):
            continue

        var args = GetRandItemForWaveArgs.new()
        args.excluded_items = shop_items
        args.owned_and_shop_items = owned_and_shop_items
        args.increase_tier = increase_tier

        # 维护原品阶：商店这一格抽到什么品阶，就换同品阶的套装武器
        var new_weapon = fengliu_get_rand_set_weapon(set_hash, wave, player_index, args, item.tier)
        # 没有可出的套装武器时退回道具，避免商店继续卖被限制的武器
        if new_weapon == null:
            var fallback_item = fengliu_get_rand_item_for_wave(wave, player_index, TierData.ITEMS, args)
            if fallback_item == null:
                continue

            new_weapon = apply_item_effect_modifications(fallback_item, player_index)

        shop_entry[0] = new_weapon
        replaced += 1

    return replaced


# 取一件原始道具（先走原版池；玩家需要 wanted tag 时改走 mod 的池）
func _fengliu_pick_rand_item_for_wave(wave: int, player_index: int, type: int, args: GetRandItemForWaveArgs) -> ItemParentData:
	# 独武优先：按 1% + 每波 1% 的概率尝试
	var unique_item = _fengliu_try_unique_weapon(wave, player_index, type, args)
	if unique_item != null:
		return unique_item

	var effects = RunData.get_player_effects(player_index)
	var item = ._get_rand_item_for_wave(wave, player_index, type, args)

	# 需要 wanted tag 时改走 mod 的池
	if effects[fengliu_wanted_item_tag_chance_hash] > 0:
		item = fengliu_get_rand_item_for_wave(wave, player_index, type, args)
	elif load("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_extra_wanted_item_tag.gd").fengliu_has_extra_wanted_item_tags(player_index):
		item = fengliu_get_rand_item_for_wave(wave, player_index, type, args)

	return item


# 整件道具的效果是否全部只是加减属性
func fengliu_item_effects_all_stat_only(item) -> bool:
	# 无效果道具不参与重随（本来就不含属性效果）
	if item == null or item.effects == null or item.effects.size() == 0:
		return false

	for item_effect in item.effects:
		if not fengliu_is_stat_only_effect(item_effect):
			return false

	return true


# 是否主属性键：Utils 主属性列表 + DLC 未启用时的兜底
func fengliu_is_primary_stat_key(key_hash: int) -> bool:
	if key_hash in Utils.get_primary_stat_keys():
		return true

	for stat_key in FENGLIU_PRIMARY_STAT_KEYS_FALLBACK:
		if key_hash == Keys.generate_hash(stat_key):
			return true

	return false


# 单条效果是否只是加减属性：原版基类 Effect + 无 custom_key + key 是主属性键
func fengliu_is_stat_only_effect(item_effect) -> bool:
	if item_effect == null or item_effect.custom_key != "":
		return false

	# 只认原版基类脚本
	var effect_script = item_effect.get_script()
	if effect_script == null or effect_script.resource_path != "res://items/global/effect.gd":
		return false

	# 只有主属性算“纯属性”；次要属性（拾取范围 / 爆炸 / 敌人属性 / 道具价格等）保留在商店池里
	return fengliu_is_primary_stat_key(item_effect.key_hash)


# 复制一份并删除“只加主属性”的效果；没有可删项时返回原对象（不动商店池模板）
func fengliu_remove_primary_stat_effects(item: ItemParentData) -> ItemParentData:
	if item == null or item.effects == null or item.effects.size() == 0:
		return item

	var kept := []
	for item_effect in item.effects:
		if fengliu_is_stat_only_effect(item_effect):
			continue
		kept.push_back(item_effect)

	# 没有可删项则保持原对象，避免无谓复制与 identity 变化
	if kept.size() == item.effects.size():
		return item

	var new_item = item.duplicate()
	new_item.effects = kept
	return new_item


# 商店结果后处理：仅道具；排除角色 / 升级项 / 消耗品（三者都继承 ItemData）
func fengliu_remove_primary_stat_effects_from_shop(result: Array, player_index: int) -> void:
	if RunData.get_player_effect(effect_fengliu_remove_primary_stat_effects, player_index).size() == 0:
		return

	for index in result.size():
		var entry = result[index]
		if entry == null or entry.size() < 2 or entry[0] == null:
			continue

		var item = entry[0]
		if not (item is ItemData) or item is CharacterData or item is UpgradeData or item is ConsumableData:
			continue

		result[index] = [fengliu_remove_primary_stat_effects(item), entry[1]]


# 重新随机一件非纯属性道具；池子耗尽时返回最后一次结果，避免死循环
func fengliu_reroll_stat_only_item(wave: int, player_index: int, type: int, args: GetRandItemForWaveArgs, first_item) -> ItemParentData:
	# 复制调用方参数，把被拒道具追加进排除列表（不改调用方的 args）
	var reroll_args = GetRandItemForWaveArgs.new()
	reroll_args.excluded_items = args.excluded_items.duplicate()
	reroll_args.owned_and_shop_items = args.owned_and_shop_items
	reroll_args.fixed_tier = args.fixed_tier
	reroll_args.increase_tier = args.increase_tier
	reroll_args.forced_shop_tag = args.forced_shop_tag
	reroll_args.shared_tags = args.shared_tags.duplicate()
	reroll_args.skip_item_effect_modifications = args.skip_item_effect_modifications
	reroll_args.excluded_items.push_back([first_item, wave])

	var item = first_item
	for _attempt in range(FENGLIU_STAT_ONLY_REROLL_MAX_ATTEMPTS):
		item = _fengliu_pick_rand_item_for_wave(wave, player_index, type, reroll_args)
		if item == null:
			return null

		if not fengliu_item_effects_all_stat_only(item):
			return item

		if fengliu_excluded_has_item(reroll_args.excluded_items, item):
			return item

		reroll_args.excluded_items.push_back([item, wave])

	return item


# 排除列表里是否已有同 my_id 的候选
func fengliu_excluded_has_item(excluded_items: Array, item) -> bool:
	# 逐个比对排除项的 my_id
	for shop_entry in excluded_items:
		if shop_entry is Array and shop_entry.size() > 0 and shop_entry[0] != null and shop_entry[0].my_id_hash == item.my_id_hash:
			return true
	return false


# 扩展随机道具
func _get_rand_item_for_wave(wave: int, player_index: int, type: int, args: GetRandItemForWaveArgs) -> ItemParentData:
    var item = _fengliu_pick_rand_item_for_wave(wave, player_index, type, args)
    
    if item == null:
        return item

    if item.effects == null:
        return item

    # 纯属性道具重随 整件道具只有加减属性效果时换一件（
    if type == TierData.ITEMS and RunData.get_player_effect(effect_fengliu_reroll_stat_only_item, player_index).size() > 0 and fengliu_item_effects_all_stat_only(item):
        item = fengliu_reroll_stat_only_item(wave, player_index, type, args, item)
        if item == null or item.effects == null:
            return item

    # 先扫描是否存在需要重新随机预报的效果
    var has_reroll_effect = false
    for effect in item.effects:
        if _fengliu_effect_needs_reroll(effect):
            has_reroll_effect = true
            break

    # 复制 item，并逐个复制需要重随的效果，避免污染商店池里的模板资源
    var new_item = item.duplicate()
    if has_reroll_effect:
        var new_effects = []
        for effect in new_item.effects:
            if _fengliu_effect_needs_reroll(effect):
                effect = effect.duplicate()
                effect.fengliu_roll_effect(player_index)
            new_effects.append(effect)

        new_item.effects = new_effects

    var effects = RunData.get_player_effect(effect_fengliu_reset_item_stat, player_index)
    if effects.size() > 0:
        for effect in effects:
            new_item = ItemService.fengliu_reset_item_stat(new_item, effect)

    # 删除主属性效果：商店 / 箱子 / 掉落等所有道具生成入口统一在这里处理（武器不走）
    if type == TierData.ITEMS and RunData.get_player_effect(effect_fengliu_remove_primary_stat_effects, player_index).size() > 0:
        new_item = fengliu_remove_primary_stat_effects(new_item)

    return new_item


# 获取所有升级项 id 哈希
func fengliu_get_all_upgrade_id_hashs() -> Array:
    # 已缓存则直接返回
    if _all_upgrade_ids.size() != 0:
        return _all_upgrade_ids.values()

    # 遍历所有品阶收集升级项
    for tier in range(_tiers_data.size()):
        for upgrade in _tiers_data[tier][TierData.UPGRADES]:
            # 缓存升级项 id 与哈希
            _all_upgrade_ids[upgrade.upgrade_id] = upgrade.upgrade_id_hash
    return _all_upgrade_ids.values()


# 获取指定品阶的升级项池（只读副本）
func fengliu_get_tier_upgrade_pool(tier: int) -> Array:
    if tier < 0 or tier >= _tiers_data.size():
        return []
    return _tiers_data[tier][TierData.UPGRADES].duplicate()


# 获取指定品阶与 id 的升级数据
func fengliu_get_upgrade_data(tier: int, player_index: int, upgrade_id_hash: int) -> UpgradeData:
    var upgrade_data = null
    # 在对应品阶池中查找指定升级项
    var pool: Array = _tiers_data[tier][TierData.UPGRADES]
    for upgrade in pool:
        if upgrade.upgrade_id_hash != upgrade_id_hash:
            continue
        upgrade_data = upgrade
        break

    # 未找到则随机取一个
    if upgrade_data == null:
        upgrade_data = Utils.get_rand_element(pool)
    
    # 读取升级效果倍率
    var level_upgrades_modifications = RunData.get_player_effect(Keys.level_upgrades_modifications_hash, player_index)
    # 无倍率则直接返回
    if level_upgrades_modifications == 0:
        return upgrade_data

    var new_effects = []
    # 复制升级项并按倍率放大效果值
    upgrade_data = upgrade_data.duplicate()
    for effect in upgrade_data.effects:
        var new_effect = effect.duplicate()
        new_effect.value = int(effect.value * (1.0 + level_upgrades_modifications / 100.0))
        new_effects.push_back(new_effect)

    upgrade_data.effects = new_effects
    return upgrade_data


# 获取固定升级数据（按等级定品阶）
func fengliu_get_fixed_upgrade_data(level: int, player_index: int, upgrade_id_hash: int) -> UpgradeData:
    var tier = get_tier_from_wave(level, player_index)

    # 原版的特殊等级规则
    if level == 5:
        tier = Tier.UNCOMMON
    elif level == 10 or level == 15 or level == 20:
        tier = Tier.RARE
    elif level % 5 == 0:
        tier = Tier.LEGENDARY

    return fengliu_get_upgrade_data(tier, player_index, upgrade_id_hash)


# 按属性获取升级项 id 哈希
func fengliu_get_upgrade_data_id_hash_by_stat(stat_hash: int) -> int:
    # 查找含指定属性的升级项
    var pool: Array = _tiers_data[0][TierData.UPGRADES]
    for upgrade in pool:
        for effect in upgrade.effects:
            if effect.key_hash == stat_hash:
                return upgrade.upgrade_id_hash

    # 未找到则随机返回一个
    return Utils.get_rand_element(pool).upgrade_id_hash


# 获取固定升级项数组
func fengliu_get_fixed_upgrade(level: int, effect, player_index: int) -> Array:
    var all_fixed_upgrade = []
    # 逐个取出固定升级项的数据
    for upgrade_id_hash in effect.all_fixed_upgrade_id_hashs:
        all_fixed_upgrade.append(fengliu_get_fixed_upgrade_data(level, player_index, upgrade_id_hash))

    return all_fixed_upgrade


# 提升升级项品阶
func fengliu_up_upgrade_data_tier(effect: Array, upgrades: Array, player_index: int) -> Array:
    var gain_value = 0
    # 有倍率属性则按属性计算额外概率
    if effect[0] != Keys.empty_hash:
        var stat_value = 0
        if effect[0] == Keys.stat_levels_hash:
            stat_value = RunData.get_player_level(player_index)
        else:
            stat_value = RunData.get_stat(effect[0], player_index)
        gain_value = stat_value * (effect[3] / 100.0) / 100.0
        
    # 概率未命中则保持原升级项
    var chance = effect[2] / 100.0 + gain_value
    if not Utils.get_chance_success(chance):
        return upgrades

    # 逐个提升升级项品阶
    var new_upgrades = []
    for upgrade in upgrades:
        # 已达最高品阶不再升阶
        if upgrade.tier >= 3:
            new_upgrades.append(upgrade)
            continue

        # 提升 effect[1] 个品阶并封顶最高品阶
        var new_tier = upgrade.tier + effect[1]
        if new_tier > 3:
            new_tier = 3

        new_upgrades.append(fengliu_get_upgrade_data(new_tier, player_index, upgrade.upgrade_id_hash))

    return new_upgrades


# 反解池 hash + 该次升级等级命中返回 [池 hash, 等级]，否则空数组
func _fengliu_get_split_upgrade_context(value: int) -> Array:
	# 两池 hash 相差 39199865，逐一判断偏移量即可唯一反解出池子与等级
	var damage_level = value - fengliu_damage_upgrade_hash
	if damage_level >= 1 and damage_level <= FENGLIU_SPLIT_UPGRADE_LEVEL_MAX:
		return [fengliu_damage_upgrade_hash, damage_level]

	var hp_level = value - fengliu_hp_upgrade_hash
	if hp_level >= 1 and hp_level <= FENGLIU_SPLIT_UPGRADE_LEVEL_MAX:
		return [fengliu_hp_upgrade_hash, hp_level]

	return []


func _fengliu_get_upgrades_pool(pool_id_hash: int, level: int, player_index: int) -> Array:
    var upgrades_ids = []
    var build_pool = []
    var banned_upgrades = RunData.get_player_character(player_index).banned_upgrades

    for stat_id_hash in fengliu_upgrades_pools[pool_id_hash]:
        var upgrade_id = fengliu_get_upgrade_data_id_hash_by_stat(stat_id_hash)
        if not Keys.hash_to_string[upgrade_id] in banned_upgrades:
            build_pool.append(upgrade_id)

    while true:
        if upgrades_ids.size() >= 4:
            break
        
        var upgrade_id = Utils.get_rand_element(build_pool)
        if upgrade_id in upgrades_ids and build_pool.size() > 4:
            continue
        
        upgrades_ids.append(upgrade_id)

    var upgrades = []
    for id_hash in upgrades_ids:
        upgrades.append(fengliu_get_fixed_upgrade_data(level, player_index, id_hash))

    return upgrades


# 扩展生成升级项
func get_upgrades(level: int, number: int, old_upgrades: Array, player_index: int) -> Array:
    var is_fengliu_upgrades_pool = false
    var pool_id_hash = level
    var upgrade_level = level
    if level in fengliu_upgrades_pools:
        is_fengliu_upgrades_pool = true
        upgrade_level = RunData.get_player_level(player_index)
    else:
        # 拆分升级键 = 池 hash + 该次升级等级，先反解出池子与真实等级
        var split_context = _fengliu_get_split_upgrade_context(level)
        if split_context.size() > 0:
            is_fengliu_upgrades_pool = true
            pool_id_hash = split_context[0]
            upgrade_level = split_context[1]
    
    var upgrades = []
    if not is_fengliu_upgrades_pool:
        upgrades = .get_upgrades(level, number, old_upgrades, player_index)
        
    # 有固定升级项效果则替换升级项
    var effects = RunData.get_player_effect(effect_fengliu_get_fixed_upgrade, player_index)
    if effects.size() > 0 and effects[0].all_fixed_upgrade_id_hashs.size() >= 4:
        if is_fengliu_upgrades_pool:
            level = upgrade_level

        upgrades = fengliu_get_fixed_upgrade(level, effects[0], player_index)

    if is_fengliu_upgrades_pool and effects.size() <= 0:
        upgrades = _fengliu_get_upgrades_pool(pool_id_hash, upgrade_level, player_index)

    # 应用升级项品阶提升效果
    for effect in RunData.get_player_effect(effect_fengliu_up_upgrade_data_tier, player_index):
        upgrades = fengliu_up_upgrade_data_tier(effect, upgrades, player_index)
    
    effects = RunData.get_player_effect(effect_fengliu_reset_item_stat, player_index)
    if effects.size() > 0:
        for effect in effects:
            for index in upgrades.size():
                upgrades[index] = ItemService.fengliu_reset_item_stat(upgrades[index], effect)

    return upgrades


# 扩展道具效果修正：商店/掉落随机生成"被诅咒"的道具或武器后，
# 若为水壶则立即还原其收获产树效果，避免被诅咒改成"另一个效果"并放大 value
func apply_item_effect_modifications(item: ItemParentData, player_index: int) -> ItemParentData:
    # 先走原版的道具效果修正
    var new_item = .apply_item_effect_modifications(item, player_index)
    RunData.fengliu_normalize_cursed_effect(new_item)
    return new_item


# 该套装是否为「独特」标记套装
func fengliu_is_unique_set(set_data) -> bool:
	if set_data == null:
		return false

	# 哈希未生成时退回字符串比对，避免时序问题
	if set_data.my_id_hash == fengliu_unique_set_hash:
		return true

	return set_data.my_id_hash == fengliu_unique_set_hash


# 武器是否属于「独特」套装
func fengliu_is_unique_weapon(item) -> bool:
	if not (item is WeaponData) or item.sets == null:
		return false

	# 任一所属套装命中即视为独特武器
	for weapon_set in item.sets:
		if fengliu_is_unique_set(weapon_set):
			return true

	return false


# 独武同家族同品阶持有上限：默认 1 把；生效中的效果直接把上限抬到 value
func fengliu_get_unique_weapon_max_copies(player_index: int) -> int:
	# 预览 / 图鉴没有玩家数据时按默认上限处理
	if player_index < 0 or player_index >= RunData.players_data.size():
		return 1

	var max_copies := 1
	var effect_entries = RunData.get_player_effect(effect_fengliu_unique_weapon_twin, player_index)
	if effect_entries is Array:
		for entry in effect_entries:
			if entry is Array and entry.size() >= 2:
				var entry_value := int(entry[1])
				if entry_value > max_copies:
					max_copies = entry_value

	return max_copies


# 统计玩家已持有某把独武（按 weapon_id + 品阶）的副本数
func fengliu_count_unique_weapon_copies(weapon, player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.players_data.size():
		return 0

	var count := 0
	for owned_weapon in RunData.get_player_weapons_ref(player_index):
		if owned_weapon == null:
			continue
		if owned_weapon.weapon_id == weapon.weapon_id and owned_weapon.tier == weapon.tier:
			count += 1

	return count


# 取得物品配置的全部物品集需求：兼容单数 required_item_set 与复数 required_item_sets
func fengliu_get_required_item_sets(item) -> Array:
	var required_item_sets: Array = []
	if item == null:
		return required_item_sets

	var required_item_set = item.get("required_item_set")
	if required_item_set != null and str(required_item_set) != "":
		required_item_sets.push_back(str(required_item_set))

	var plural_required_item_sets = item.get("required_item_sets")
	if plural_required_item_sets is Array:
		for required_item_set_id in plural_required_item_sets:
			if required_item_set_id == null:
				continue
			var required_item_set_string := str(required_item_set_id)
			if required_item_set_string != "" and not required_item_sets.has(required_item_set_string):
				required_item_sets.push_back(required_item_set_string)

	return required_item_sets


# 取得物品配置的全部 DLC 属性需求：兼容单数 required_dlc_stat 与复数 required_dlc_stats
func fengliu_get_required_dlc_stats(item) -> Array:
	var required_dlc_stats: Array = []
	if item == null:
		return required_dlc_stats

	var required_dlc_stat = item.get("required_dlc_stat")
	if required_dlc_stat != null and str(required_dlc_stat) != "":
		required_dlc_stats.push_back(str(required_dlc_stat))

	var plural_required_dlc_stats = item.get("required_dlc_stats")
	if plural_required_dlc_stats is Array:
		for required_dlc_stat_id in plural_required_dlc_stats:
			if required_dlc_stat_id == null:
				continue
			var required_dlc_stat_string := str(required_dlc_stat_id)
			if required_dlc_stat_string != "" and not required_dlc_stats.has(required_dlc_stat_string):
				required_dlc_stats.push_back(required_dlc_stat_string)

	return required_dlc_stats


# 按 id 返回 update_data_list 中的 UpdateData；找不到返回 null
func fengliu_get_update_data_by_id(update_id: String) -> UpdateData:
	for update_data in update_data_list:
		if update_data != null and update_data.id == update_id:
			return update_data
	return null


# 返回第一个未满足的物品集需求对应更新数据；全部满足或找不到套组数据时返回 null
func fengliu_get_disabled_required_update(item) -> UpdateData:
	for required_item_set in fengliu_get_required_item_sets(item):
		if ProgressData.has_item_set(required_item_set):
			continue
		var update_data_for_set = fengliu_get_update_data_by_id(required_item_set)
		if update_data_for_set != null:
			return update_data_for_set
	return null


# 返回第一个“未激活且找不到对应 UpdateData”的物品集需求 id；没有则返回空串
# 与原版一致：DLC 未拥有但 UpdateData 仍在列表中时不算缺失，由激活套组提示流程处理
func fengliu_get_missing_required_item_set(item) -> String:
	for required_item_set in fengliu_get_required_item_sets(item):
		if ProgressData.has_item_set(required_item_set):
			continue
		if fengliu_get_update_data_by_id(required_item_set) == null:
			return required_item_set
	return ""


# 需求的套组或 DLC 属性对应 UpdateData 当前不可用（如 DLC 未拥有）时返回 true
func fengliu_has_unavailable_dlc_requirement(item) -> bool:
	for required_item_set in fengliu_get_required_item_sets(item):
		var update_data_for_set = fengliu_get_update_data_by_id(required_item_set)
		if update_data_for_set != null and not ProgressData.is_update_data_available(update_data_for_set):
			return true

	for required_dlc_stat in fengliu_get_required_dlc_stats(item):
		var update_id: String = ProgressData.fengliu_get_dlc_stat_update_id(required_dlc_stat)
		if update_id == "":
			continue
		var update_data_for_dlc_stat = fengliu_get_update_data_by_id(update_id)
		if update_data_for_dlc_stat == null or not ProgressData.is_update_data_available(update_data_for_dlc_stat):
			return true
	return false


# 缺失套组时的锁定面板文本；角色/武器分别使用对应文案
func fengliu_get_missing_required_item_set_text(item, required_item_set: String) -> String:
	var text_key := ""
	if item is CharacterData:
		text_key = "ITEM_SET_SUBSCRIBE_REQUIRED_FOR_CHARACTER"
	elif item is WeaponData:
		text_key = "ITEM_SET_SUBSCRIBE_REQUIRED_FOR_WEAPON"
	else:
		return ""
	return Text.text(text_key, [tr(("item_set_need_name_" + required_item_set).to_upper())])


# 返回第一个未满足的 DLC 属性需求；全部满足返回空串
func fengliu_get_disabled_required_dlc_stat(item) -> String:
	for required_dlc_stat in fengliu_get_required_dlc_stats(item):
		if not ProgressData.active_dlc_stats.has(required_dlc_stat):
			return required_dlc_stat
	return ""


# 是否有未满足的物品集（含套组数据缺失）或 DLC 属性需求
func fengliu_has_unmet_requirement(item) -> bool:
	return fengliu_get_disabled_required_update(item) != null or fengliu_get_missing_required_item_set(item) != "" or fengliu_get_disabled_required_dlc_stat(item) != ""


# 角色选择界面使用：支持 character 的 required_item_sets
func get_disabled_required_update(character: CharacterData) -> UpdateData:
	return fengliu_get_disabled_required_update(character)


# 道具/武器/角色统一使用：支持 required_dlc_stats
func get_disabled_required_dlc_stat(item: ItemParentData) -> String:
	return fengliu_get_disabled_required_dlc_stat(item)


# 把独武从普通品阶池剔除，并按物品集/DLC 属性需求过滤各池
func init_unlocked_pool() -> void:
    .init_unlocked_pool()

    _fengliu_unique_weapons.clear()
    for tier_data in _tiers_data:
        # 道具：移除需求未满足的
        var item_pool: Array = tier_data[TierData.ITEMS]
        for k in range(item_pool.size() - 1, -1, -1):
            var item = item_pool[k]
            if not fengliu_has_unmet_requirement(item):
                continue
            item_pool.remove(k)
            tier_data[TierData.ALL_ITEMS].erase(item)

        var pool: Array = tier_data[TierData.WEAPONS]

        # 倒序删除，避免边遍历边改下标
        for i in range(pool.size() - 1, -1, -1):
            var weapon = pool[i]
            if fengliu_has_unmet_requirement(weapon):
                pool.remove(i)
                tier_data[TierData.ALL_ITEMS].erase(weapon)
                continue
            if not fengliu_is_unique_weapon(weapon):
                continue

            _fengliu_unique_weapons.append(weapon)
            pool.remove(i)
            tier_data[TierData.ALL_ITEMS].erase(weapon)

        # 升级与道具统一按需求过滤：基类只处理单数 required_item_set，这里补齐复数需求
        var upgrade_pool: Array = tier_data[TierData.UPGRADES]
        for j in range(upgrade_pool.size() - 1, -1, -1):
            var upgrade = upgrade_pool[j]
            if fengliu_has_unmet_requirement(upgrade):
                upgrade_pool.remove(j)


# 独武出现概率：第 1~15 波 1%→10%，15 波后 10%
func _fengliu_get_unique_chance(wave: int) -> float:
    # 第 1~15 波按二次曲线从 1% 升到 10%，15 波后不再上升
    var t = clamp((float(wave) - 1.0) / 14.0, 0.0, 1.0)
    var chance = 0.01 + 0.012222 * t + 0.077778 * t * t
    return min(FENGLIU_UNIQUE_MAX_CHANCE, chance)


# 玩家是否持有金鱼（或其 reroll 升阶效果）
func _fengliu_player_has_goldfish(player_index: int) -> bool:
    if RunData.get_player_effect(Keys.increase_tier_on_reroll_hash, player_index).size() > 0:
        return true

    for item in RunData.get_player_items_ref(player_index):
        if item != null and item.my_id_hash == Keys.item_goldfish_hash:
            return true

    return false


# 独武抽取：命中返回武器，否则返回 null 交给普通池
func _fengliu_try_unique_weapon(wave: int, player_index: int, type: int, args: GetRandItemForWaveArgs) -> ItemParentData:
    if type != TierData.WEAPONS or _fengliu_unique_weapons.empty():
        return null

    # 持有金鱼时跳过整次独武判定
    if _fengliu_player_has_goldfish(player_index):
        return null

    var candidates: Array = _fengliu_get_unique_weapon_candidates(wave, player_index, args)
    if candidates.empty():
        return null

    # 按家族拆分：已持有家族 / 其他家族
    var owned_candidates: Array = []
    var other_candidates: Array = []
    for weapon in candidates:
        if RunData.fengliu_get_owned_unique_weapon(weapon, player_index) != null:
            owned_candidates.append(weapon)
        else:
            other_candidates.append(weapon)

    var base_chance: float = _fengliu_get_unique_chance(wave)

    # 只有已持有家族可以 +5%，上限 15%
    if not owned_candidates.empty():
        var owned_chance: float = min(FENGLIU_UNIQUE_OWNED_MAX_CHANCE, base_chance + FENGLIU_UNIQUE_OWNED_BONUS)
        if Utils.get_chance_success(owned_chance):
            return apply_item_effect_modifications(Utils.get_rand_element(owned_candidates), player_index)

    # 其他家族仍按基础概率，上限 10%
    if not other_candidates.empty() and Utils.get_chance_success(base_chance):
        return apply_item_effect_modifications(Utils.get_rand_element(other_candidates), player_index)

    return null


# 玩家把可装备武器锁在哪个套装（fengliu_can_rand_set_weapon）；未锁定返回 Keys.empty_hash
func _fengliu_get_locked_weapon_set_hash(player_index: int) -> int:
    var effects = RunData.get_player_effect(effect_fengliu_can_rand_set_weapon, player_index)
    if effects.size() == 0:
        return Keys.empty_hash

    return effects[0][0]


# 独特武器候选：没持有该家族时按当前品阶出，已持有该家族时锁定同品阶
# item_tier_override >= 0 时直接采用调用方算好的品阶（商店/掉落已经算过，避免按波次重算）
func _fengliu_get_unique_weapon_candidates(wave: int, player_index: int, args: GetRandItemForWaveArgs, item_tier_override: int = -1) -> Array:
    var candidates: Array = []
    var banned_items: Array = RunData.players_data[player_index].banned_items
    var player_character = RunData.get_player_character(player_index)
    var no_melee_weapons: bool = RunData.get_player_effect_bool(Keys.no_melee_weapons_hash, player_index)
    var no_ranged_weapons: bool = RunData.get_player_effect_bool(Keys.no_ranged_weapons_hash, player_index)
    var no_duplicate_weapons: bool = RunData.get_player_effect_bool(Keys.no_duplicate_weapons_hash, player_index)
    var no_structures: bool = RunData.get_player_effect(Keys.remove_shop_items_hash, player_index).has(Keys.structure_hash)
    var unique_weapon_ids: Dictionary = RunData.get_unique_weapon_ids(player_index)
    var min_weapon_tier: int = RunData.get_player_effect(Keys.min_weapon_tier_hash, player_index)
    var max_weapon_tier: int = RunData.get_player_effect(Keys.max_weapon_tier_hash, player_index)
    var excluded_items: Array = args.excluded_items + RunData.get_player_locked_shop_items(player_index)

    var item_tier: int = item_tier_override
    if item_tier < 0:
        item_tier = get_tier_from_wave(wave, player_index, args.increase_tier)
        if args.fixed_tier != -1:
            item_tier = args.fixed_tier
    item_tier = clamp(item_tier, min_weapon_tier, max_weapon_tier)

    # 同阶可持有副本数（默认 1，持有「双生遗物」时为 2）
    var unique_max_copies: int = fengliu_get_unique_weapon_max_copies(player_index)

    for weapon in _fengliu_unique_weapons:
        if weapon == null:
            continue
        if weapon.tier < min_weapon_tier or weapon.tier > max_weapon_tier:
            continue

        # 同族有多把时按其中最低的品阶出，先把低阶补齐再考虑高阶
        var owned_lowest_tier: int = RunData.fengliu_get_owned_unique_weapon_lowest_tier(weapon, player_index)
        if owned_lowest_tier >= 0:
            # 最低阶已经到顶且该品阶副本已满，才不再刷出这个家族
            if owned_lowest_tier >= Tier.LEGENDARY and fengliu_count_unique_weapon_copies(weapon, player_index) >= unique_max_copies:
                continue
            # 同家族只允许与最低持有品阶相同的武器
            if weapon.tier != owned_lowest_tier:
                continue
        elif weapon.tier != item_tier:
            continue

        if no_melee_weapons and weapon.type == WeaponType.MELEE:
            continue
        if no_ranged_weapons and weapon.type == WeaponType.RANGED:
            continue
        if no_structures and EntityService.is_weapon_spawning_structure(weapon):
            continue
        if _fengliu_is_unique_weapon_banned(weapon, banned_items):
            continue
        if player_character.banned_items.has(weapon.my_id):
            continue
        if _fengliu_is_unique_weapon_excluded(weapon, excluded_items):
            continue
        if no_duplicate_weapons and fengliu_is_duplicate_weapon(weapon, unique_weapon_ids):
            continue

        candidates.append(weapon)

    return candidates


# 禁用名单同时支持 my_id / weapon_id 及其哈希
func _fengliu_is_unique_weapon_banned(weapon, banned_items: Array) -> bool:
    return banned_items.has(weapon.my_id) or banned_items.has(weapon.my_id_hash) or banned_items.has(weapon.weapon_id) or banned_items.has(weapon.weapon_id_hash)


# 已锁定 / 本轮已排除的同家族武器不再重复出现
func _fengliu_is_unique_weapon_excluded(weapon, excluded_items: Array) -> bool:
    for entry in excluded_items:
        if entry is Array and entry.size() > 0 and entry[0] is WeaponData and entry[0].weapon_id == weapon.weapon_id:
            return true

    return false


# mod 魔改 _get_rand_item_for_wave 使其可以实现更复杂的操作
func fengliu_get_rand_item_for_wave(wave: int, player_index: int, type: int, args: GetRandItemForWaveArgs) -> ItemParentData:
	var player_character = RunData.get_player_character(player_index)
	var rand_wanted = randf()
	var item_tier = get_tier_from_wave(wave, player_index, args.increase_tier)

	if args.fixed_tier != - 1:
		item_tier = args.fixed_tier

	if type == TierData.WEAPONS:
		var min_weapon_tier = RunData.get_player_effect(Keys.min_weapon_tier_hash, player_index)
		var max_weapon_tier = RunData.get_player_effect(Keys.max_weapon_tier_hash, player_index)
		item_tier = clamp(item_tier, min_weapon_tier, max_weapon_tier)

		# 武器被锁定在指定套装时（fengliu_can_rand_set_weapon），箱子/掉落/商店的随机武器只出该套装的武器
		var locked_set_hash: int = _fengliu_get_locked_weapon_set_hash(player_index)
		if locked_set_hash != Keys.empty_hash:
			var locked_candidates: Array = fengliu_get_set_weapon_candidates(locked_set_hash, player_index, item_tier, args)
			if not locked_candidates.empty():
				return apply_item_effect_modifications(Utils.get_rand_element(locked_candidates), player_index)

			# 取不到候选（套装无可用武器、本波已出现、数量超限或独武概率未命中）时退回道具，避免掉出无法装备的武器
			var locked_fallback_item = fengliu_get_rand_item_for_wave(wave, player_index, TierData.ITEMS, args)
			if locked_fallback_item != null:
				return locked_fallback_item

	var banned_items = RunData.players_data[player_index].banned_items
	var pool = get_pool(item_tier, type)
	var backup_pool = get_pool(item_tier, type)
	var items_to_remove = []

	if banned_items.size() > 0:
		for item_id in banned_items:
			if item_id is String:
				var item_id_hash = Keys.generate_hash(item_id)
				pool = remove_element_by_id(pool, item_id_hash)
				backup_pool = remove_element_by_id(backup_pool, item_id_hash)
			else:
				pool = remove_element_by_id(pool, item_id)
				backup_pool = remove_element_by_id(backup_pool, item_id)
	
	for shop_item in args.excluded_items:
		pool = remove_element_by_id_with_item(pool, shop_item[0])
		backup_pool = remove_element_by_id_with_item(pool, shop_item[0])

	if type == TierData.WEAPONS:
		var bonus_chance_same_weapon_set = max(0, (MAX_WAVE_ONE_WEAPON_GUARANTEED + 1 - RunData.current_wave) * (BONUS_CHANCE_SAME_WEAPON_SET / MAX_WAVE_ONE_WEAPON_GUARANTEED))
		var chance_same_weapon_set = CHANCE_SAME_WEAPON_SET + bonus_chance_same_weapon_set
		var bonus_chance_same_weapon = max(0, (MAX_WAVE_ONE_WEAPON_GUARANTEED + 1 - RunData.current_wave) * (BONUS_CHANCE_SAME_WEAPON / MAX_WAVE_ONE_WEAPON_GUARANTEED))
		var chance_same_weapon = CHANCE_SAME_WEAPON + bonus_chance_same_weapon

		var no_melee_weapons: bool = RunData.get_player_effect_bool(Keys.no_melee_weapons_hash, player_index)
		var no_ranged_weapons: bool = RunData.get_player_effect_bool(Keys.no_ranged_weapons_hash, player_index)
		var no_duplicate_weapons: bool = RunData.get_player_effect_bool(Keys.no_duplicate_weapons_hash, player_index)
		var no_structures: bool = RunData.get_player_effect(Keys.remove_shop_items_hash, player_index).has(Keys.structure_hash)

		var player_sets: Array = RunData.get_player_sets(player_index)
		var unique_weapon_ids: Dictionary = RunData.get_unique_weapon_ids(player_index)

		for item in pool:
			if no_melee_weapons and item.type == WeaponType.MELEE:
				backup_pool = remove_element_by_id_with_item(backup_pool, item)
				items_to_remove.push_back(item)
				continue

			if no_ranged_weapons and item.type == WeaponType.RANGED:
				backup_pool = remove_element_by_id_with_item(backup_pool, item)
				items_to_remove.push_back(item)
				continue

			if no_duplicate_weapons:
				for weapon in unique_weapon_ids.values():
					
					if item.weapon_id_hash == weapon.weapon_id_hash and item.tier < weapon.tier:
						backup_pool = remove_element_by_id_with_item(backup_pool, item)
						items_to_remove.push_back(item)
						break

					
					elif item.my_id_hash == weapon.my_id_hash and weapon.upgrades_into == null:
						backup_pool = remove_element_by_id_with_item(backup_pool, item)
						items_to_remove.push_back(item)
						break

			if no_structures and EntityService.is_weapon_spawning_structure(item):
				backup_pool = remove_element_by_id_with_item(backup_pool, item)
				items_to_remove.append(item)

			if rand_wanted < chance_same_weapon:
				if not item.weapon_id in unique_weapon_ids:
					items_to_remove.push_back(item)
					continue

			elif rand_wanted < chance_same_weapon_set:
				var remove: = true
				for set in item.sets:
					if set.my_id_hash in player_sets:
						remove = false
				if remove:
					items_to_remove.push_back(item)
					continue

	elif type == TierData.ITEMS:
		var wanted_item_tag_chance = CHANCE_WANTED_ITEM_TAG
		if RunData.get_player_effects(player_index).has(Keys.stat_boosted_wanted_item_tag_hash) and RunData.get_player_effect_bool(Keys.stat_boosted_wanted_item_tag_hash, player_index):
			wanted_item_tag_chance = BOOSTED_WANTED_ITEM_TAG

        # 修改道具 tags 
		wanted_item_tag_chance += RunData.get_player_effect(fengliu_wanted_item_tag_chance_hash, player_index) / 100.0
		# 汇总当前所需标签：吊牌 + 每波随机 + 角色自带
		var wanted_tags: Array = load("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_extra_wanted_item_tag.gd").fengliu_get_wanted_item_tags(player_index)

		if Utils.get_chance_success(wanted_item_tag_chance) and wanted_tags.size() > 0:
			for item in pool:
				var has_wanted_tag = false

				for tag in item.tags:
					if wanted_tags.has(tag):
						has_wanted_tag = true
						break

				if not has_wanted_tag:
					items_to_remove.push_back(item)

		if args.forced_shop_tag != null:
			for item in pool:
				if not items_to_remove.has(item) and not item.tags.has(args.forced_shop_tag):
					items_to_remove.push_back(item)

		var remove_item_tags: Array = RunData.get_player_effect(Keys.remove_shop_items_hash, player_index)

		for tag_to_remove in remove_item_tags:
			for item in pool:
				if Keys.hash_to_string[tag_to_remove] in item.tags:
					items_to_remove.append(item)

		if RunData.current_wave < RunData.nb_of_waves:
			if player_character.banned_item_groups.size() > 0:
				for banned_item_group in player_character.banned_item_groups:

					if not banned_item_group in item_groups:
						print(str(banned_item_group) + " does not exist in ItemService.item_groups")
						continue

					for item in pool:
						
						
						if item_groups[banned_item_group].has(item.my_id):
							items_to_remove.append(item)

			if player_character.banned_items.size() > 0:
				for item in pool:
					
					
					if player_character.banned_items.has(item.my_id):
						items_to_remove.append(item)
		else:
			
			for item in pool:
				if banned_items_for_endless.has(item.my_id_hash):
					items_to_remove.append(item)

	var limited_items = get_limited_items(args.owned_and_shop_items)

	for key in limited_items:
		if limited_items[key][1] >= limited_items[key][0].max_nb:
			backup_pool = remove_element_by_id_with_item(backup_pool, limited_items[key][0])
			items_to_remove.push_back(limited_items[key][0])

	for item in items_to_remove:
		pool = remove_element_by_id_with_item(pool, item)

	var elt

	if pool.size() == 0:
		if backup_pool.size() > 0:
			elt = Utils.get_rand_element(backup_pool)
		else:
			elt = Utils.get_rand_element(_tiers_data[item_tier][type])
	else:
		elt = Utils.get_rand_element(pool)
		if elt.my_id_hash == Keys.item_axolotl_hash and randf() < 0.5:
			elt = Utils.get_rand_element(pool)

	if DebugService.force_item_in_shop != "" and randf() < 0.5:
		elt = get_element(get_items(), Keys.generate_hash(DebugService.force_item_in_shop))
		if elt == null:
			elt = get_element(get_weapons(), Keys.generate_hash(DebugService.force_item_in_shop))

	
	if elt.my_id_hash == Keys.item_axolotl_hash and elt.effects.size() > 0 and "stats_swapped" in elt.effects[0]:
		elt.effects[0].stats_swapped = []

	return apply_item_effect_modifications(elt, player_index)


func get_stat(stat_hash: int) -> StatData:
	var stat := .get_stat(stat_hash)
	if stat != null:
		return stat

	# 按物品套组注册表补查
	for update_data in update_data_list:
		if update_data == null or update_data.item_set == null:
			continue
		for set_stat in update_data.item_set.stats:
			if set_stat != null and set_stat.stat_hash == stat_hash:
				return set_stat

	return null


# 覆盖: 原版 init_elites_spawn 在难度 ≥ 4 时一次连抽 3 只精英，且每抽一只就从该池里移除一条；
func get_elites_from_zone(zone_id: int) -> Array:
	var zone_elites: Array = .get_elites_from_zone(zone_id)

	# 空池保持原样（调用方本就按「本区域没有精英」处理），只补齐 1~2 条的情况
	if zone_elites.size() == 0 or zone_elites.size() >= 3:
		return zone_elites

	var padded: Array = zone_elites.duplicate()
	while padded.size() < 3:
		padded.push_back(zone_elites[padded.size() % zone_elites.size()])

	return padded


func _fengliu_register_all_content() -> void:
	# 只注册一次
	if _fengliu_content_registered:
		return
        
	_fengliu_content_registered = true

	# 按目录分类收集，目录结构本身就是分类依据
	var content := {
		"characters": [],
		"items": [],
		"weapons": [],
		"sets": [],
		"upgrades": [],
	}

	for sub_dir_name in FENGLIU_DYNAMIC_CONTENT_SUBDIRS:
		_fengliu_collect_content_dir(FENGLIU_CONTENT_DIR + sub_dir_name, content)

	sets.append_array(content["sets"])
	upgrades.append_array(content["upgrades"])

	# 物品套组：角色 / 道具 / 武器 / 自定义属性
	var item_set := ItemSetData.new()
	item_set.my_id = FENGLIU_ITEM_SET_ID
	item_set.items = content["items"]
	item_set.weapons = content["weapons"]
	item_set.characters = content["characters"]
	item_set.stats = _fengliu_collect_mod_resources(stats)

	var update_data = load(FENGLIU_UPDATE_TRES)
	if update_data == null or not (update_data is UpdateData):
		ModLoaderLog.error("UpdateData tres missing or invalid: %s" % FENGLIU_UPDATE_TRES, FENGLIU_MOD_ID)
		return

	update_data.item_set = item_set
	update_data_list.push_back(update_data)

	# 内容注册完成后预计算效果元数据：后续收集直接命中缓存
	_fengliu_set_effect_content_sources(content["items"] + content["characters"])
	fengliu_collect_effect_metadata()

	# 激活套组 → 重建聚合缓存 → 读档前登记效果槽位 → 读档 → 补解锁 → 重建池
	ProgressData.refresh_active_update_data()
	invalidate_items_cache()
	invalidate_weapons_cache()

	for weapon in get_weapons():
		if weapon.upgrades_into != null:
			weapon.upgrades_into.previous_upgrade = weapon

	invalidate_characters_cache()
	_fengliu_hide_weapons_from_codex()
	# 套组注册后才进入 active_update_data，这里补一次 stat keys（vanilla 的 reset 在注册之前）
	Utils.reset_stat_keys()
	_fengliu_ensure_effect_slot_keys()
	ProgressData.load_game_file()
	_fengliu_finalize_content_pools()

	ModLoaderLog.info("Registered native content: characters=%d items=%d weapons=%d sets=%d upgrades=%d stats=%d."
		% [item_set.characters.size(), item_set.items.size(), item_set.weapons.size(),
			content["sets"].size(), content["upgrades"].size(), item_set.stats.size()], FENGLIU_MOD_ID)


func _fengliu_finalize_content_pools() -> void:
	ProgressData.refresh_active_update_data()
	invalidate_items_cache()
	invalidate_weapons_cache()
	invalidate_characters_cache()
	_fengliu_hide_weapons_from_codex()
	ProgressData.add_unlocked_by_default()
	init_unlocked_pool()


# 让指定武器家族在图鉴/道具套组里只保留最低阶（幂等；已有真实升级链的武器不动）
func _fengliu_hide_weapons_from_codex() -> void:
	var weapons_by_id := {}
	for weapon in get_weapons():
		if weapon != null:
			weapons_by_id[weapon.my_id] = weapon

	for base_id in FENGLIU_CODEX_HIDDEN_WEAPON_CHAIN:
		var base_weapon = weapons_by_id.get(base_id)
		var next_weapon = weapons_by_id.get(FENGLIU_CODEX_HIDDEN_WEAPON_CHAIN[base_id])
		if base_weapon == null or next_weapon == null:
			continue
		# 已有真实升级链（或已挂前阶）则不动
		if next_weapon.previous_upgrade != null or next_weapon.upgrades_into != null:
			continue
		next_weapon.previous_upgrade = base_weapon


# 图鉴 / 物品套组统一隐藏判定：由 ModItemData.hide_in_codex 标记
func fengliu_is_hidden_in_codex(item) -> bool:
	if item == null:
		return false

	return item.get("hide_in_codex") == true


# 图鉴 / 物品套组统一隐藏判定：hide_in_codex、找不到套组数据，或需求所属 DLC 不可用
func fengliu_is_hidden_from_codex_and_item_sets(item) -> bool:
	if fengliu_is_hidden_in_codex(item):
		return true
	if fengliu_get_missing_required_item_set(item) != "":
		return true
	return fengliu_has_unavailable_dlc_requirement(item)


# 读档前登记效果实例槽位（mod_main 已登记一次，这里幂等兜底，与本函数的读档顺序无关）
func _fengliu_ensure_effect_slot_keys() -> void:
	var mod_node = get_node_or_null("/root/ModLoader/FengLiu-FengAddMods")
	if mod_node != null and mod_node.has_method("_fengliu_register_effect_slot_keys"):
		mod_node._fengliu_register_effect_slot_keys()


# 递归收集目录里的 .tres，目录打不开只记错误、不中断其它目录
func _fengliu_collect_content_dir(dir_path: String, content: Dictionary) -> void:
	var dir := Directory.new()
	if dir.open(dir_path) != OK:
		ModLoaderLog.error("Failed to open content directory: %s" % dir_path, FENGLIU_MOD_ID)
		return

	# 先收齐条目名再排序，避免注册顺序随文件系统枚举顺序变化
	var entry_names := []
	var is_dir_by_name := {}
	dir.list_dir_begin(true, true)
	var file_name := dir.get_next()

	while file_name != "":
		entry_names.push_back(file_name)
		is_dir_by_name[file_name] = dir.current_is_dir()
		file_name = dir.get_next()

	dir.list_dir_end()
	entry_names.sort()

	# 子目录继续递归，.tres 交给分类函数，其余文件忽略
	for entry_name in entry_names:
		var full_path := dir_path.plus_file(entry_name)

		if is_dir_by_name[entry_name]:
			_fengliu_collect_content_dir(full_path, content)

		elif entry_name.get_extension() == "tres":
			_fengliu_collect_content_file(full_path, content)


func _fengliu_collect_content_file(file_path: String, content: Dictionary) -> void:
	var data = load(file_path)
	if data == null:
		ModLoaderLog.warning("Failed to load content resource: %s" % file_path, FENGLIU_MOD_ID)
		return

	if data is CharacterData:
		content["characters"].push_back(data)
	elif data is WeaponData:
		# 属性池升级效果：.tres 的 value 统一留 0，品阶按武器 tier 补齐（tooltip 罗马数字 / 发放升级项）
		_fengliu_sync_stat_pool_effect_tier(data)
		content["weapons"].push_back(data)
	elif data is SetData:
		content["sets"].push_back(data)
	elif data is UpgradeData:
		content["upgrades"].push_back(data)
	elif data is ConsumableData:
		return
	elif data is ItemData:
		content["items"].push_back(data)


# 属性池升级效果：品阶跟随武器 tier（tres 写 0；诅咒等外部加成的 value 在复制后另行叠加）
func _fengliu_sync_stat_pool_effect_tier(weapon) -> void:
	if weapon == null or weapon.effects == null:
		return

	var weapon_tier := int(clamp(weapon.tier, 0, 3))
	for effect in weapon.effects:
		# 用 custom_key 比对：tres 刚加载时 custom_key_hash 还是空哈希
		if effect != null and str(effect.custom_key) == "fengliu_weapon_stat_pool_upgrade":
			effect.value = weapon_tier


# 只收集本 mod 目录下的资源，避免把原版内容重复塞进套组
func _fengliu_collect_mod_resources(pool: Array) -> Array:
	var result := []
	for element in pool:
		if element == null:
			continue
		if element.resource_path.begins_with(FENGLIU_MOD_DIR):
			result.push_back(element)
	return result


var fengliu_shop_item_count_hash = Keys.generate_hash("fengliu_shop_item_count")
var fengliu_shop_items_count_price_hash = Keys.generate_hash("fengliu_shop_items_count_price")


# 按「商店道具数量」效果裁剪商店数据（只处理纯数据，UI 同步由调用方负责）
func fengliu_trim_shop_item_count(items_data: Array, player_index: int) -> Array:
	var effects = RunData.get_player_effect(fengliu_shop_item_count_hash, player_index)
	
	# 无效果则不处理
	if effects.size() == 0:
		return items_data

	var effect = effects[0]
	var item_count: int = effect[1]

	# effect[3] 非 0 表示动态数量（effect[2]~effect[3] 区间，effect[4] 是否避开 0）
	if effect[3] != 0:
		item_count = NB_SHOP_ITEMS - fengliu_get_dynamic_value(effect[2], effect[3], effect[4])

	var locked_size := 0
	if player_index < RunData.locked_shop_items.size():
		locked_size = RunData.locked_shop_items[player_index].size()

	var final_count: int = item_count
	# 锁定格多于效果数量：优先保留锁定格，最多铺满
	if locked_size > final_count:
		if locked_size >= NB_SHOP_ITEMS:
			final_count = NB_SHOP_ITEMS
		else:
			final_count = min(NB_SHOP_ITEMS, locked_size + final_count)

	if final_count >= items_data.size():
		return items_data

	var trimmed := []

	for index in range(max(0, final_count)):
		trimmed.push_back(items_data[index])

	return trimmed


# 按缺少的格子加价（幂等：格子数量没变就不重复加）
func fengliu_apply_shop_item_count_price(items_data: Array, player_index: int) -> void :
	var effects = RunData.get_player_effects(player_index)
	var count_effects = RunData.get_player_effect(fengliu_shop_item_count_hash, player_index)

	# 无效果则不处理
	if count_effects.size() == 0:
		return

	var base_price: int = count_effects[0][5]

	# 未开启加价则不处理
	if base_price == 0:
		return

	if not effects.has(fengliu_shop_items_count_price_hash):
		effects[fengliu_shop_items_count_price_hash] = 0

	var prev_price: int = effects[fengliu_shop_items_count_price_hash]
	var new_price: int = base_price * (NB_SHOP_ITEMS - items_data.size())
	# 数量没变化则保持原样，避免重复刷新时叠加
	if new_price == prev_price:
		return

	effects[Keys.items_price_hash] = effects[Keys.items_price_hash] + abs(prev_price) + new_price
	effects[fengliu_shop_items_count_price_hash] = new_price


# 商店刷新重随：预报类效果 + 套装武器替换
func fengliu_roll_shop_rerolls(items_data: Array, player_index: int) -> void :
	for entry_index in items_data.size():
		var entry = items_data[entry_index]
		if entry == null or entry[0] == null:
			continue
		var item = entry[0]
		if item.effects == null:
			continue

		var new_effects = null
		for effect_index in item.effects.size():
			var effect = item.effects[effect_index]
			if effect == null:
				continue
			# 未生成哈希时按 custom_key 补算
			if effect.custom_key_hash == Keys.empty_hash and effect.custom_key != "":
				effect.custom_key_hash = Keys.generate_hash(effect.custom_key)
			if not _fengliu_effect_needs_reroll(effect):
				continue
			if not effect.has_method("fengliu_roll_effect"):
				continue
				
			# 惰性复制：只复制确实需要重随的效果
			if new_effects == null:
				new_effects = item.effects.duplicate()
			var rolled_effect = effect.duplicate()
			rolled_effect.fengliu_roll_effect(player_index)
			new_effects[effect_index] = rolled_effect

		if new_effects != null:
			var new_item = item.duplicate()
			new_item.effects = new_effects
			items_data[entry_index] = [new_item, entry[1]]

	fengliu_roll_set_weapon_in_shop_data(items_data, player_index)


# 商店刷新重随：把非目标套装的武器替换为目标套装武器（纯数据版）
func fengliu_roll_set_weapon_in_shop_data(items_data: Array, player_index: int) -> void :
	var effects = RunData.get_player_effect(effect_fengliu_can_rand_set_weapon, player_index)
	# 无该效果则不处理
	if effects.size() == 0:
		return

	var locked_size := 0
	if player_index < RunData.locked_shop_items.size():
		locked_size = RunData.locked_shop_items[player_index].size()

	# 商店刷新带来的品阶提升
	var increase_tier := 0
	for increase_tier_effect in RunData.get_player_effect(Keys.increase_tier_on_reroll_hash, player_index):
		increase_tier = increase_tier_effect[1]
		break

	# 商店内道具 + 玩家已拥有道具，用于原版数量上限判定
	var owned_and_shop_items: Array = RunData.get_player_items(player_index).duplicate()
	for entry in items_data:
		if entry != null and entry[0] is ItemData:
			owned_and_shop_items.push_back(entry[0])

	fengliu_roll_set_weapon_in_shop(items_data, locked_size, RunData.current_wave, player_index, owned_and_shop_items, increase_tier)


# 随机生成动态值（数量效果用）
static func fengliu_get_dynamic_value(stat_min_value: int, stat_max_value: int, stat_no_zero: bool) -> int:
	var dynamic_value = int(floor(rand_range(stat_min_value, stat_max_value + 1)))
	# 为 0 时重新取值
	if dynamic_value == 0 and stat_no_zero:
		return fengliu_get_dynamic_value(stat_min_value, stat_max_value, stat_no_zero)
	return dynamic_value



