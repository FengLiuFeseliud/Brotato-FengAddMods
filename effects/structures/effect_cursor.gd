class_name CursorStructureEffect
extends StructureEffect


# ============================================================
# 效果：光标（构筑物）
#   生成「光标」：无目标时回到玩家身边旋转；有目标时每轮动态分配最近/最远
#   角色（至少一只找最近、一只找最远，其余交替），追到目标位置后框出
#   stats.max_range 边长的区域：近目标从下往上拉框，远目标从上往下拉框；
#   框选与等待总时长由 stats.cooldown 决定（受构筑物攻速影响）后，对区域内
#   所有敌人与中立生物造成普通伤害，并有概率触发原版秒杀；移动速度为玩家
#   移动速度的 1.5 倍。
#   被诅咒时由本类 fengliu_apply_curse 按诅咒强度放大区域范围（stats.max_range）
#   与攻速（缩短 stats.cooldown）。
#   运行时 effect id：fengliu_cursor
# 效果值：
#   value                生成数量
#   one_shot_chance      每次命中触发原版秒杀的概率（百分比）
# ============================================================

# 每次命中触发原版秒杀的概率（百分比）
export(int) var one_shot_chance: = 5

var _init_stats_args_cursor: = WeaponServiceInitStatsArgs.new()


static func get_id() -> String:
	return "fengliu_cursor"


# 诅咒放大（钩子，由 RunData.fengliu_normalize_cursed_effects 调用）：
# 范围与攻速按 (1 + 诅咒强度) 提升；以未诅咒原型为基准绝对赋值，重复调用不叠加
func fengliu_apply_curse(base_effect: Resource, curse_factor: float) -> void:
	# 只处理与未诅咒原型同一脚本的效果，避免误改别的效果
	if base_effect == null or base_effect.get_script() != get_script():
		return

	var factor: float = 1.0 + curse_factor
	var new_stats = stats.duplicate()
	new_stats.max_range = int(ceil(base_effect.stats.max_range * factor))
	new_stats.cooldown = WeaponService.apply_attack_speed_mod_to_cooldown(int(base_effect.stats.cooldown), curse_factor)
	stats = new_stats


func get_args(player_index: int) -> Array:
	_init_stats_args_cursor.effects = effects
	var init_stats = WeaponService.init_structure_stats(stats, player_index, _init_stats_args_cursor)

	# 只算玩家身上的构筑物攻速；中继器加成挂在每座构筑物实例上，不进道具说明
	var total_ticks: int = WeaponService.apply_structure_attack_speed_effects(int(stats.cooldown), player_index)
	var total_seconds: float = max(2.0, float(total_ticks)) / 60.0
	var area_size: int = int(init_stats.max_range)
	# 伤害与倍率按炮台口径：取结算玩家加成后的伤害和完整倍率图标文本
	var damage_display: int = int(init_stats.damage)
	var scaling_stats_text: String = WeaponService.get_scaling_stats_icon_text(init_stats.scaling_stats)

	return [
		str(value),
		str(area_size),
		str(round(total_seconds * 100.0) / 100.0),
		str(damage_display),
		scaling_stats_text,
		str(int(one_shot_chance))
	]


func serialize() -> Dictionary:
	var serialized = .serialize()
	serialized.one_shot_chance = one_shot_chance
	return serialized


func deserialize_and_merge(serialized: Dictionary) -> void:
	.deserialize_and_merge(serialized)
	one_shot_chance = int(serialized.get("one_shot_chance", one_shot_chance))
