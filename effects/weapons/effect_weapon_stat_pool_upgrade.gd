class_name WeaponStatPoolUpgrade
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_null_effect.gd"


# ============================================================
# 武器效果数据：属性池升级（触发逻辑在 weapon/weapon.gd，参考砖块）
#   装备时不发放任何属性；
#   生命比例 <= hp_threshold_pct 时由 weapon.gd 触发消耗：
#   回复双倍消耗品治疗量、永久发放 stat_pool 对应品阶的升级项，并让武器破碎。
# ------------------------------------------------------------
#   value            品阶 0=I / 1=II / 2=III / 3=IV；.tres 统一留 0，
#                    武器注册/初始化时按武器 tier 写入（诅咒加成后再叠加，钳 0~3）
#   hp_threshold_pct 触发阈值（生命百分比 0~100）
#   stat_pool        属性池：属性 id 或 fengliu 升级池 id
#   custom_key       填 fengliu_weapon_stat_pool_upgrade，weapon.gd 按此哈希匹配
#   effect_sign      建议 3（NEUTRAL），品阶颜色由 get_args 控制
# ============================================================

const MIN_UPGRADE_TIER := 0
const MAX_UPGRADE_TIER := 3

# 属性池：属性 id 或 fengliu 升级池 id，直接在 .tres 里编辑
export(Array, String) var stat_pool = []

# 血量阈值（百分比，0~100，达到或低于即触发）
export(float, 0.0, 100.0) var hp_threshold_pct := 50.0

# 运行态：已被武器消耗（消耗后属性永久，防重复发放）
var _fengliu_consumed := false


static func get_id() -> String:
	return "fengliu_weapon_stat_pool_upgrade"


# 装备时不做任何事：属性只在消耗时发放
func apply(player_index: int) -> void:
	.apply(player_index)


# 卸下时不做任何事：未消耗的没有属性可收回，已消耗的是永久奖励
func unapply(player_index: int) -> void:
	.unapply(player_index)


# 由 weapon.gd 在低于血量时调用：此刻才永久发放本阶属性
func fengliu_consume(player_index: int) -> void:
	if _fengliu_consumed:
		return

	_fengliu_consumed = true
	_fengliu_grant_upgrades(player_index)


# 当前品阶（value 传入，钳到 0~3）
func get_upgrade_tier() -> int:
	return int(clamp(value, MIN_UPGRADE_TIER, MAX_UPGRADE_TIER))


# 诅咒放大品阶：原版诅咒按 abs(value) 乘倍（_boost_effect_value_positively），
# value=0 永远乘不出品阶，这里按诅咒系数直接抬档（0 档诅咒后至少 1 档）。
func fengliu_apply_curse(base_effect: Resource, curse_factor: float) -> void:
	var base_tier := 0
	if base_effect != null:
		base_tier = clamp(int(base_effect.value), 0, 3)

	value = clamp(base_tier + int(ceil(curse_factor * 2.0)), 0, 3)


func get_args(_player_index: int) -> Array:
	# {0} = 触发阈值 x（text.gd 的 % 由 fengliu_keys_needing_percent 补）
	# {1} = 品阶罗马数字（带绿色，和汉堡一致）
	# {2} = 本阶属性池的属性名（蓝色文本用）
	return [
		str(int(clamp(hp_threshold_pct, 0, 100))),
		"[color=lime]%s[/color]" % _fengliu_get_tier_roman(),
		_fengliu_get_stat_pool_names()
	]


# 属性池显示名（按池顺序拼接，蓝/紫/红文本共用）
func _fengliu_get_stat_pool_names() -> String:
	var names := []
	for entry in stat_pool:
		var stat_name := str(entry).strip_edges()
		if stat_name == "":
			continue
		names.push_back(tr(stat_name.to_upper()))

	return PoolStringArray(names).join(" ")


func get_args_tool() -> Array:
	return get_args(0)


# 品阶显示：0 在原版 get_tier_number 里是空串，这里补成 I（与汉堡一致）
func _fengliu_get_tier_roman() -> String:
	var upgrade_tier := get_upgrade_tier()
	if upgrade_tier == 0:
		return "I"

	return ItemService.get_tier_number(upgrade_tier)


# 属性池 → 属性哈希集合（池 id 会展开成池内全部属性）
func _fengliu_get_allowed_stat_hashes() -> Dictionary:
	var allowed := {}

	for entry in stat_pool:
		var stat_name := str(entry).strip_edges()
		if stat_name == "":
			continue

		# 先按  升级池 id 解析，命中则展开
		var pool_stats: Array = ItemService.fengliu_upgrades_pools.get(Keys.generate_hash(stat_name), [])
		if not pool_stats.empty():
			for stat_hash in pool_stats:
				allowed[stat_hash] = true
			continue

		allowed[Keys.generate_hash(stat_name)] = true

	return allowed


func _fengliu_upgrade_in_pool(upgrade, allowed_stats: Dictionary) -> bool:
	if upgrade.effects == null:
		return false

	for upgrade_effect in upgrade.effects:
		if upgrade_effect != null and allowed_stats.has(upgrade_effect.key_hash):
			return true

	return false


func _fengliu_grant_upgrades(player_index: int) -> void:
	var allowed_stats := _fengliu_get_allowed_stat_hashes()
	if allowed_stats.empty():
		return

	var tier := get_upgrade_tier()
	for upgrade in ItemService.fengliu_get_tier_upgrade_pool(tier):
		if upgrade == null or not _fengliu_upgrade_in_pool(upgrade, allowed_stats):
			continue

		var upgrade_data = ItemService.fengliu_get_upgrade_data(tier, player_index, upgrade.upgrade_id_hash)
		upgrade_data = RunData.fengliu_apply_reset_stats_to_item(upgrade_data.duplicate(), player_index)
		RunData.apply_item_effects(upgrade_data, player_index)

	_fengliu_mark_player_stats_dirty(player_index)


# 属性变化后标记脏数据，交给原版 RunData._physics_process -> stats_updated -> main 刷新
func _fengliu_mark_player_stats_dirty(player_index: int) -> void:
	if player_index < 0 or player_index >= RunData._are_player_stats_dirty.size():
		return

	RunData._are_player_stats_dirty[player_index] = true
