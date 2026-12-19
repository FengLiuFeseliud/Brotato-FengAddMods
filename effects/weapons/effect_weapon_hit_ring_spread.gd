tool
class_name WeaponHitRingSpreadEffect
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_null_effect.gd"


# ============================================================
# 效果：武器命中时在玩家位置触发环形扩散
#   用该武器命中敌人后，按 value（%）概率在攻击所属玩家命中瞬间
#   所在的位置生成一次 ring_spread_effect。环形扩散的材质、圈间隔、
#   寿命、总圈数、留空率、首圈半径、伤害/缩放/击退都由本效果资源上
#   的导出字段静态配置（参考 exploding_effect.gd）；圆环生成与计时由
#   WeaponService.spawn_ring_spread 负责，本效果不再引用控制场景。
#   运行时 custom_key：fengliu_weapon_hit_ring_spread
# ------------------------------------------------------------
# 效果值：
#   value               触发概率（%）
#   stats               材质 WeaponStats（伤害/缩放/击退等）；留空沿用武器基础面板
#   material_scene      材质场景；必填（不再提供默认材质场景）
#   ring_interval       向外的圈间隔（秒）
#   material_lifetime   单块材质寿命（秒）
#   total_rings         总圈数上限；0 = 不额外限制（配置 range_per_ring 时按实战范围换算）
#   range_per_ring      每多少点武器实战范围多扩散 1 圈；0 = 不按范围换算
#   gap_chance          每个槽位随机留空概率
#   start_radius        首圈半径；0 = 取材质宽
#   tracking_key_hash   伤害追踪 key；默认空（AOE 实际伤害另会计入来源武器的 dmg_dealt_last_wave）
# ============================================================

const RingSpreadEffectScript = preload("res://mods-unpacked/FengLiu-FengAddMods/effects/ring_spread/ring_spread_effect.gd")

# 伤害/暴击/缩放/击退都在这里配置（scaling_stats 即「属性缩放倍率」）
export (Resource) var stats = null
export (PackedScene) var material_scene = null
# 每向外扩一圈的间隔秒数（独立参数）
export (float, 0.05, 60.0, 0.01) var ring_interval = 0.7
# 单块材质生成后存在多少秒消失
export (float, 0.01, 60.0, 0.01) var material_lifetime = 0.5
# 总圈数上限；0 = 不额外限制（未配置 range_per_ring 时即无限圈）
export (int, 0, 9999, 1) var total_rings = 0
# 每多少点武器实战范围（current_stats，受道具/属性修改影响）多扩散 1 圈；0 = 不按范围换算
# 配置后总圈数 = max(1, floor(武器实战范围 / range_per_ring))，再受 total_rings 上限约束
export (float, 0.0, 9999.0, 1.0) var range_per_ring = 0.0
# 每个槽位随机留空的概率（0 必出，1 全留空但每圈仍保底 1 块）
export (float, 0.0, 1.0, 0.01) var gap_chance = 0.5
# 首圈半径；0 = 取材质场景宽度
export (float, 0.0, 9999.0, 1.0) var start_radius = 0.0
# 伤害追踪 key（统计伤害用）；默认空
export (int) var tracking_key_hash = Keys.empty_hash


static func get_id() -> String:
	return "fengliu_weapon_hit_ring_spread"


func get_args(_player_index: int) -> Array:
	# {0} 的百分号由 text.gd 的 keys_needing_percent 补
	return [str(int(clamp(value, 0, 100))), str(int(range_per_ring))]


func get_args_tool() -> Array:
	return [str(int(clamp(value, 0, 100))), str(int(range_per_ring))]


# 构建本次触发使用的环形扩散效果；用静态参数逐项填充，避免修改共享资源
func fengliu_build_ring_effect(weapon) -> Resource:
	var ring = RingSpreadEffectScript.new()
	if ring == null or not ring.has_method("spawn"):
		push_error("WeaponHitRingSpreadEffect: 默认 RingSpread 效果脚本缺少 spawn 方法")
		return null
	if material_scene == null:
		push_error("WeaponHitRingSpreadEffect: material_scene 必须配置，已不再使用默认材质场景")
		return null

	ring.set("stats", stats if stats != null else (weapon.stats if weapon != null else null))
	ring.set("material_scene", material_scene)
	ring.set("ring_interval", ring_interval)
	ring.set("material_lifetime", material_lifetime)
	ring.set("total_rings", _resolve_total_rings(weapon))
	ring.set("gap_chance", gap_chance)
	ring.set("start_radius", start_radius)
	ring.set("tracking_key_hash", tracking_key_hash)
	return ring


# 按武器实战范围（current_stats，受玩家道具/属性修改影响）换算总圈数；
# range_per_ring=0 时沿用静态 total_rings。
# 只限制圈数，不按圈半径是否超出武器范围做限制。
func _resolve_total_rings(weapon) -> int:
	var resolved: int = total_rings
	if range_per_ring <= 0.0:
		return resolved

	var weapon_range: float = 0.0
	if weapon != null:
		var current_stats = weapon.get("current_stats")
		var base_stats = weapon.get("stats")
		if current_stats is WeaponStats:
			weapon_range = float(current_stats.max_range)
		elif base_stats is WeaponStats:
			weapon_range = float(base_stats.max_range)
		elif stats is WeaponStats:
			weapon_range = float(stats.max_range)
	elif stats is WeaponStats:
		weapon_range = float(stats.max_range)
	var range_rings: int = max(1, int(floor(max(0.0, weapon_range) / range_per_ring)))
	if resolved > 0:
		return int(min(resolved, range_rings))
	return range_rings


# 命中热路径：直接用效果字段生成环形扩散，不再每次新建 RingSpreadEffect 资源；
# from 为空时回退到旧的对象路径（保留玩家节点兜底来源逻辑）
func fengliu_spawn_ring_spread_from_weapon(center: Vector2, p_player_index: int, from: Object, weapon, resolved_total_rings: int = -1, parent: Node = null) -> Node2D:
	if p_player_index < 0 or p_player_index >= RunData.get_player_count():
		push_error("RingSpreadEffect.spawn: player_index 越界：%s" % str(p_player_index))
		return null
	if material_scene == null:
		push_error("WeaponHitRingSpreadEffect: material_scene 必须配置，已不再使用默认材质场景")
		return null

	if from == null:
		var ring = fengliu_build_ring_effect(weapon)
		if ring == null:
			return null
		if resolved_total_rings >= 0:
			ring.set("total_rings", resolved_total_rings)
		return ring.spawn(center, p_player_index, from, parent)

	var base_stats: WeaponStats = stats as WeaponStats
	if base_stats == null and weapon != null:
		var weapon_stats = weapon.get("stats")
		if weapon_stats is WeaponStats:
			base_stats = weapon_stats
	if base_stats == null:
		base_stats = WeaponStats.new()

	# 触发瞬间快照并叠加玩家属性，之后玩家属性变化不影响本次 AOE
	var final_stats: WeaponStats = WeaponService.init_base_stats(base_stats, p_player_index)
	var final_total_rings: int = resolved_total_rings if resolved_total_rings >= 0 else _resolve_total_rings(weapon)
	return WeaponService.fengliu_spawn_ring_spread_owned(center, final_stats, p_player_index, from, material_scene, ring_interval, material_lifetime, final_total_rings, gap_chance, start_radius, tracking_key_hash, parent, weapon)


# 与 exploding_effect.gd 对齐：把静态参数一并写入效果序列化结果；
# 运行时 new 出来的 WeaponStats 没有 resource_path，额外存完整数值。
func serialize() -> Dictionary:
	var serialized = .serialize()
	serialized["material_scene"] = material_scene.resource_path if material_scene != null else ""
	serialized["stats"] = stats.resource_path if stats != null else ""
	serialized["ring_interval"] = ring_interval
	serialized["material_lifetime"] = material_lifetime
	serialized["total_rings"] = total_rings
	serialized["range_per_ring"] = range_per_ring
	serialized["gap_chance"] = gap_chance
	serialized["start_radius"] = start_radius
	serialized["tracking_key_hash"] = tracking_key_hash
	if stats is WeaponStats:
		serialized["fengliu_weapon_hit_ring_spread_stats"] = stats.serialize()
	return serialized


func deserialize_and_merge(serialized: Dictionary) -> void:
	.deserialize_and_merge(serialized)

	if serialized.has("material_scene"):
		material_scene = _load_scene(serialized["material_scene"])
	if serialized.has("stats"):
		var stats_path = serialized["stats"]
		if stats_path is String and stats_path != "" and ResourceLoader.exists(stats_path):
			stats = load(stats_path)
		else:
			stats = null
	if serialized.has("ring_interval"):
		ring_interval = float(serialized["ring_interval"])
	if serialized.has("material_lifetime"):
		material_lifetime = float(serialized["material_lifetime"])
	if serialized.has("total_rings"):
		total_rings = int(serialized["total_rings"])
	if serialized.has("range_per_ring"):
		range_per_ring = float(serialized["range_per_ring"])
	if serialized.has("gap_chance"):
		gap_chance = float(serialized["gap_chance"])
	if serialized.has("start_radius"):
		start_radius = float(serialized["start_radius"])
	if serialized.has("tracking_key_hash"):
		tracking_key_hash = int(serialized["tracking_key_hash"])
	if serialized.has("fengliu_weapon_hit_ring_spread_stats"):
		var saved_stats = serialized["fengliu_weapon_hit_ring_spread_stats"]
		if saved_stats is Dictionary:
			if not (stats is WeaponStats):
				stats = WeaponStats.new()
			stats.deserialize_and_merge(saved_stats)


func _load_scene(path) -> PackedScene:
	if path is String and path != "" and ResourceLoader.exists(path):
		return load(path) as PackedScene
	return null
