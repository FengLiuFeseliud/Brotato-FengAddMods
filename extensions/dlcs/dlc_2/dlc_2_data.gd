extends "res://dlcs/dlc_2/dlc_2_data.gd"


const FENGLIU_MECA_STAT_SET_ID := "fengliu"


const FENGLIU_SATURATING_CHANCE_KEYS = [
	"fengliu_freeze_chance", 
	"fengliu_fanatic_chance", 
	"stat_fengliu_fanatic",
	"fengliu_reduce_shield_damage",
	"fengliu_overheal"
]


#  mod 属性机械属性分类
var fengliu_meca_stats: Dictionary = {
	"stat_fengliu_shield": MecaStatCategory.DEFENSE
}


func _init() -> void:
	._init()
	for key in FENGLIU_SATURATING_CHANCE_KEYS:
		var h = Keys.generate_hash(key)
		if mutation_saturating_chance_keys.has(h):
			continue

		mutation_saturating_chance_keys.append(h)


func _get_allowed_meca_stats(player_index: int) -> Dictionary:
	_fengliu_refresh_meca_stats()
	return ._get_allowed_meca_stats(player_index)


func _fengliu_refresh_meca_stats() -> void:
	var has_set: bool = ProgressData.has_item_set(FENGLIU_MECA_STAT_SET_ID)

	for stat_name in fengliu_meca_stats:
		var category: int = fengliu_meca_stats[stat_name]
		var stat_hash: int = Keys.generate_hash(stat_name)
		var stats: Array = meca_stat_categories.get(category, []).duplicate()
		var has_stat: bool = stats.has(stat_hash)

		if has_set and not has_stat:
			stats.append(stat_hash)
			meca_stat_categories[category] = stats
		elif not has_set and has_stat:
			stats.erase(stat_hash)
			meca_stat_categories[category] = stats


# 覆盖：带 ModItemData.cannot_be_copied_by_mutation 标记的道具不参与异变复制
func copy_effect_for_tumor(item_data: ItemParentData, player_index: int) -> Effect:
	if item_data.get("cannot_be_copied_by_mutation") == true:
		return null

	return .copy_effect_for_tumor(item_data, player_index)


# 覆盖：常规异变（mutant_item）走 _get_copy_candidates 收集复制候选；
# 先取父级结果（兼容其它 mod），再剔除带 cannot_be_copied_by_mutation 标记道具的效果。
func _get_copy_candidates(mutated_item: ItemParentData, player_index: int) -> Array:
	var candidates: Array = ._get_copy_candidates(mutated_item, player_index)
	if candidates.empty():
		return candidates

	var blocked: Dictionary = {}
	if mutated_item != null and mutated_item.get("cannot_be_copied_by_mutation") == true:
		for effect in mutated_item.effects:
			blocked[effect] = true
			
	for item in RunData.get_player_items(player_index):
		if item != null and item != mutated_item and item.get("cannot_be_copied_by_mutation") == true:
			for effect in item.effects:
				blocked[effect] = true

	if blocked.empty():
		return candidates

	var filtered: Array = []
	for effect in candidates:
		if not blocked.has(effect):
			filtered.append(effect)

	return filtered


# 本 mod 的 key-less 效果以 custom_key 作为唯一键：判定前临时借用 custom_key 的 hash，
# 使其能走完原版判定链（脚本声明 / 文本 / 正负号 / 上限 / 黑名单），原版 key-less 效果不受影响
func can_effect_be_copied_by_mutation(effect: Effect, player_index: int = - 1) -> bool:
	if effect != null and effect.key_hash == Keys.empty_hash and effect.custom_key != "" and effect.has_method("fengliu_can_be_copied_by_mutation"):
		var original_key_hash: int = effect.key_hash
		effect.key_hash = Keys.generate_hash(effect.custom_key)

		var result: bool = .can_effect_be_copied_by_mutation(effect, player_index)

		effect.key_hash = original_key_hash
		return result

	return .can_effect_be_copied_by_mutation(effect, player_index)


# 复制缩放：先走原版，再让效果返回值覆盖最终 value（无 bool、无副作用）
func _scale_copied_effect(effect: Effect, player_index: int) -> void:
	if effect == null:
		return

	var original_value: int = effect.value
	._scale_copied_effect(effect, player_index)

	if effect.has_method("fengliu_custom_mutation_scale"):
		effect.value = int(effect.call("fengliu_custom_mutation_scale", original_value, effect.value, player_index, self))

