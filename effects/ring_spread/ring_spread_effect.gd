extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：环形扩散（独立 spawn 的 AOE）
#   WeaponStats 经 WeaponService.init_base_stats 叠加玩家伤害/暴击/
#   暴击伤害/攻速/击退等属性后，交给材质 Hitbox 结算。
#   圆环生成、逐帧计时、材质寿命与清理由 WeaponService.spawn_ring_spread 负责，
# ============================================================

# 伤害/暴击/缩放/击退都在这里配置（scaling_stats 即「属性缩放倍率」）
export (Resource) var stats = null
# 材质场景；必填（不再提供默认材质场景），根节点需带 init_material 方法
export (PackedScene) var material_scene = null
# 每向外扩一圈的间隔秒数（独立参数）
export (float, 0.05, 60.0, 0.01) var ring_interval = 0.7
# 单块材质生成后存在多少秒消失
export (float, 0.01, 60.0, 0.01) var material_lifetime = 0.5
# 总圈数；0 = 无限圈
export (int, 0, 9999, 1) var total_rings = 0
# 每个槽位随机留空的概率（0 必出，1 全留空但每圈仍保底 1 块）
export (float, 0.0, 1.0, 0.01) var gap_chance = 0.5
# 首圈半径；0 = 取材质场景宽度
export (float, 0.0, 9999.0, 1.0) var start_radius = 0.0
# 伤害追踪 key（统计伤害用）；默认空
export (int) var tracking_key_hash = Keys.empty_hash


# 找不到玩家节点时的兜底来源：保证 hitbox.from.player_index 有效，
# 敌人死亡/金币/伤害追踪等玩家归属逻辑照常工作
class RingSpreadSource extends Reference:
	var player_index: int = - 1

	func _init(p_player_index: int = - 1) -> void :
		player_index = p_player_index


static func get_id() -> String:
	return "fengliu_ring_spread"


# 取叠加玩家属性后的最终 WeaponStats
func get_scaled_stats(player_index: int) -> WeaponStats:
	var base_stats: WeaponStats = stats as WeaponStats
	if base_stats == null:
		base_stats = WeaponStats.new()
	return WeaponService.init_base_stats(base_stats, player_index)


# 生成一次环形扩散。
# center: 固定中点；player_index: 属性所属玩家；from: 攻击来源（武器/玩家节点，
# 可空；空时自动取该玩家节点）；parent: 挂载父节点，空则挂到 Main。
# 返回由 WeaponService 生成的管理节点，调用方可自行保存/释放。
func spawn(center: Vector2, player_index: int = 0, from: Object = null, parent: Node = null) -> Node2D:
	if player_index < 0 or player_index >= RunData.get_player_count():
		push_error("RingSpreadEffect.spawn: player_index 越界：%s" % str(player_index))
		return null

	var scene_material: PackedScene = material_scene
	if scene_material == null:
		push_error("RingSpreadEffect.spawn: material_scene 未配置（不再使用默认材质场景）")
		return null

	var holder: Node = parent
	if not is_instance_valid(holder):
		holder = Utils.get_scene_node()
	if holder == null:
		push_error("RingSpreadEffect.spawn: 找不到挂载父节点（Main）")
		return null

	# 攻击来源：优先用调用方传入（武器/玩家），否则找玩家节点，最后用带 player_index 的兜底对象
	var source: Object = from
	if source == null:
		source = _get_player_node(player_index)
	if source == null:
		source = RingSpreadSource.new(player_index)

	# 触发瞬间快照属性，后续玩家属性变化不影响已生成的这一轮 AOE；
	# final_stats 为本次新建对象，直接交给 WeaponService 接管，免去重复复制
	var final_stats: WeaponStats = get_scaled_stats(player_index)
	return WeaponService.fengliu_spawn_ring_spread_owned(center, final_stats, player_index, source, scene_material, ring_interval, material_lifetime, total_rings, gap_chance, start_radius, tracking_key_hash, holder)


# 从 EntitySpawner._players 里取玩家节点（玩家未加入 "players" 组）
func _get_player_node(player_index: int) -> Node:
	var main = Utils.get_scene_node()
	if main == null:
		return null
	var spawner = main.get("_entity_spawner")
	if spawner == null:
		return null
	var players = spawner.get("_players")
	if players is Array and player_index >= 0 and player_index < players.size():
		var player = players[player_index]
		if is_instance_valid(player) and player is Node:
			return player
	return null


# 运行时 new 出来的 WeaponStats 没有 resource_path，基类自定义字段持久化只能存空路径；
# 这里单独按 WeaponStats.serialize() 存完整数值，读档时还原。
func serialize() -> Dictionary:
	var serialized: Dictionary = .serialize()
	if stats is WeaponStats:
		serialized["fengliu_ring_spread_stats"] = stats.serialize()
	return serialized


func deserialize_and_merge(serialized: Dictionary) -> void :
	.deserialize_and_merge(serialized)
	if serialized.has("fengliu_ring_spread_stats"):
		if not (stats is WeaponStats):
			stats = WeaponStats.new()
		stats.deserialize_and_merge(serialized["fengliu_ring_spread_stats"])
