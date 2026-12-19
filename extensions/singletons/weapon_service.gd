extends "res://singletons/weapon_service.gd"


# 火圈场景：爆炸落点留下的燃烧地带
const FENGLIU_FIRE_ZONE_SCENE_PATH = "res://mods-unpacked/FengLiu-FengAddMods/projectiles/fire_zones/fire_zone.tscn"

# 水洼场景：水球爆炸落点留下的水洼（雨事件也复用同一场景）
const FENGLIU_WATER_ZONE_SCENE_PATH = "res://mods-unpacked/FengLiu-FengAddMods/projectiles/water_zones/water_zone.tscn"

# 按路径 preload 效果脚本：玩家版游戏不注册本 mod 自定义 class_name，只能用脚本对象比较
const FENGLIU_FIRE_EFFECT_SCRIPT = preload("res://mods-unpacked/FengLiu-FengAddMods/effects/weapons/effect_fire_exploding.gd")
const FENGLIU_WATER_EFFECT_SCRIPT = preload("res://mods-unpacked/FengLiu-FengAddMods/effects/weapons/effect_water_exploding.gd")

var effect_fengliu_structure_add_range = Keys.generate_hash("fengliu_structure_add_range")

# 通用进化缩放：负系数只吃负进化，正系数只吃正进化
func sum_scaling_stat_values(p_scaling_stats: Array, player_index: int) -> float:
	var normal_stats: = []
	var evolution_coefficient: float = 0.0

	for scaling_stat in p_scaling_stats:
		assert (scaling_stat[0] is int)

		if Utils.is_fengliu_evolution_scaling_key(scaling_stat[0]):
			evolution_coefficient += float(scaling_stat[1])
		else:
			normal_stats.append(scaling_stat)

	var value: float = .sum_scaling_stat_values(normal_stats, player_index)

	if evolution_coefficient == 0.0 or player_index < 0:
		return value

	var evolution: float = Utils.get_stat(Keys.stat_evolution_hash, player_index)
	var magnitude: float = abs(evolution_coefficient)

	if evolution_coefficient < 0.0:
		value += max(0.0, - evolution) * magnitude
	else:
		value += max(0.0, evolution) * magnitude

	return value


# 通用进化缩放显示：+x/-x 在进化 0 时合并为一条 ±x%
func get_scaling_stats_icon_text(p_scaling_stats: Array, compared_scaling_stats: Array = []) -> String:
	var normal_stats: = []
	var normal_compared_stats: = []
	var special_entries: = []
	var special_compared_entries: = []

	for scaling_stat in p_scaling_stats:
		assert (scaling_stat[0] is int)

		if Utils.is_fengliu_evolution_scaling_key(scaling_stat[0]):
			special_entries.append(scaling_stat)
		else:
			normal_stats.append(scaling_stat)

	for scaling_stat in compared_scaling_stats:
		if not (scaling_stat is Array) or scaling_stat.size() < 2:
			continue

		assert (scaling_stat[0] is int)
		if Utils.is_fengliu_evolution_scaling_key(scaling_stat[0]):
			special_compared_entries.append(scaling_stat)
		else:
			normal_compared_stats.append(scaling_stat)

	var text: String = .get_scaling_stats_icon_text(normal_stats, normal_compared_stats)

	if special_entries.empty():
		return text

	var positive: float = 0.0
	var negative: float = 0.0

	for entry in special_entries:
		var value: float = float(entry[1])
		if value > 0.0:
			positive += value
		elif value < 0.0:
			negative += value

	if positive > 0.0 and negative < 0.0 and is_equal_approx(positive, abs(negative)):
		text += Utils.get_fengliu_evolution_pm_icon_text(positive)
	else:
		for entry in special_entries:
			var color_override: String = _get_fengliu_compare_color(entry, special_compared_entries)
			text += Utils.get_scaling_stat_icon_text(entry[0], float(entry[1]), true, color_override)

	return text


func _get_fengliu_compare_color(entry: Array, compared_entries: Array) -> String:
	var entry_key = entry[0]
	var entry_value: float = float(entry[1])

	for compared_entry in compared_entries:
		if compared_entry[0] == entry_key and entry_value > float(compared_entry[1]):
			return "#" + ProgressData.settings.color_positive

	return ""


# 扩展构造物属性初始化（叠加全体玩家的射程加成）
func init_structure_stats(from_stats: RangedWeaponStats, player_index: int, args: WeaponServiceInitStatsArgs = _init_stats_args_service) -> RangedWeaponStats:
	var new_stats = .init_structure_stats(from_stats, player_index, args)

	# 累加全体玩家持有的“构造物射程”加成
	var bonus = 0
	for _p in RunData.get_player_count():
		var effects = RunData.get_player_effect(effect_fengliu_structure_add_range, _p)
		if effects.size() > 0:
			bonus += Utils.get_stat(effects[0][0], _p)

	# 有射程加成则叠加到最大射程
	if bonus > 0:
		new_stats.max_range = max(MIN_RANGE, new_stats.max_range + bonus)

	return new_stats


# 扩展爆炸：带火圈的爆炸效果会在爆点留下一片只点燃敌人的火
func explode(effect: ExplodingEffect, args: WeaponServiceExplodeArgs) -> Node:
	var instance = .explode(effect, args)

	# 只有「爆炸 + 火圈」效果才留火
	if effect.get_script() == FENGLIU_FIRE_EFFECT_SCRIPT:
		fengliu_spawn_fire_zone(effect, args, instance)
	# 只有「爆炸 + 水洼」效果才留水洼
	if effect.get_script() == FENGLIU_WATER_EFFECT_SCRIPT:
		fengliu_spawn_water_zone(effect, args, instance)

	return instance


# 在爆点生成火圈：半径按爆炸实际半径换算，点燃数据沿用本次爆炸的燃烧数据
func fengliu_spawn_fire_zone(effect, args: WeaponServiceExplodeArgs, explosion: Node) -> void :
	var main = Utils.get_scene_node()
	if main == null or not main.has_method("add_explosion"):
		return

	var fire_zone_scene = load(FENGLIU_FIRE_ZONE_SCENE_PATH)
	if fire_zone_scene == null:
		return

	# 爆炸实际半径 = 爆炸碰撞形状半径 × 爆炸实例缩放（已含「爆炸范围」属性）
	var explosion_radius: float = 147.34
	if is_instance_valid(explosion) and explosion.has_method("set_area"):
		var hitbox = explosion.get_node_or_null("Hitbox")
		if hitbox != null and hitbox._collision.shape is CircleShape2D:
			explosion_radius = hitbox._collision.shape.radius * explosion.scale.x

	var fire_zone = fire_zone_scene.instance()
	# 挂在 Main 下、紧跟地面 TileMap：位于地面之上、所有单位与特效之前（角色与敌人压在火圈之上）
	main.add_child(fire_zone)
	var ground = main.get_node_or_null("TileMap")
	if ground != null:
		main.move_child(fire_zone, ground.get_index() + 1)
	fire_zone.global_position = args.pos
	fire_zone.init_fire(args.burning_data, args.from_player_index, explosion_radius * effect.fire_scale, effect.fire_duration, effect.fire_tick_interval, effect.fire_particle_count)


# 在爆点生成水洼：半径按爆炸实际半径换算，潮湿时长与刷新间隔取效果值
func fengliu_spawn_water_zone(effect, args: WeaponServiceExplodeArgs, explosion: Node) -> void :
	var main = Utils.get_scene_node()
	if main == null:
		return

	var water_zone_scene = load(FENGLIU_WATER_ZONE_SCENE_PATH)
	if water_zone_scene == null:
		return

	# 爆炸实际半径 = 爆炸碰撞形状半径 × 爆炸实例缩放（已含「爆炸范围」属性）
	var explosion_radius: float = 147.34
	if is_instance_valid(explosion) and explosion.has_method("set_area"):
		var hitbox = explosion.get_node_or_null("Hitbox")
		if hitbox != null and hitbox._collision.shape is CircleShape2D:
			explosion_radius = hitbox._collision.shape.radius * explosion.scale.x

	var water_zone = water_zone_scene.instance()
	# 形状必须在入树前设置，否则物理区不会按新半径注册
	water_zone.init_water(
		explosion_radius * effect.puddle_scale,
		effect.puddle_duration,
		effect.wet_duration,
		effect.wet_tick_interval,
		null,
		ProgressData.settings.explosion_opacity)

	# 挂在 Main 下、紧跟地面 TileMap：位于地面之上、所有单位与特效之前
	main.add_child(water_zone)
	var ground = main.get_node_or_null("TileMap")
	if ground != null:
		main.move_child(water_zone, ground.get_index() + 1)
	water_zone.global_position = args.pos


# 中继器攻速：数据挂在构筑物实例的 meta 上，避免依赖 Structure 扩展是否进入继承链
const FENGLIU_RELAY_META_KEY = "fengliu_relay_attack_speed_sources"


# 中继器：登记一座中继器给出的攻速加成
func fengliu_set_relay_attack_speed(structure: Object, source: Object, percent: int) -> void:
	var sources: Dictionary = structure.get_meta(FENGLIU_RELAY_META_KEY, {})
	sources[source] = percent
	structure.set_meta(FENGLIU_RELAY_META_KEY, sources)


# 中继器：撤销一座中继器给出的加成（构筑物离开区域时调用）
func fengliu_clear_relay_attack_speed(structure: Object, source: Object) -> void:
	if not structure.has_meta(FENGLIU_RELAY_META_KEY):
		return
	var sources: Dictionary = structure.get_meta(FENGLIU_RELAY_META_KEY)
	sources.erase(source)
	structure.set_meta(FENGLIU_RELAY_META_KEY, sources)


# 当前累计的中继器攻速加成（%）；顺手剔除已释放的来源（中继器被摧毁无需回调）
func fengliu_get_relay_attack_speed_percent(structure: Object) -> int:
	if not structure.has_meta(FENGLIU_RELAY_META_KEY):
		return 0

	var sources: Dictionary = structure.get_meta(FENGLIU_RELAY_META_KEY)
	var total: int = 0
	for source in sources.keys():
		if not is_instance_valid(source):
			sources.erase(source)
			continue
		total += int(sources[source])

	return total


# 把中继器加成叠加到一个攻击间隔上（0 加成时原样返回）
func fengliu_apply_relay_attack_speed_to_cooldown(structure: Object, base_cooldown: int) -> int:
	var percent: int = fengliu_get_relay_attack_speed_percent(structure)
	if percent == 0:
		return base_cooldown

	return apply_attack_speed_mod_to_cooldown(base_cooldown, percent / 100.0)


# 影子 Boss 武器发出的子弹换到敌方投射物层(16)：影子在武器实例上打了
# fengliu_shadow_weapon meta，这里按来源武器决定层，覆盖投射物回池复用时的层还原
func spawn_projectile(
	pos: Vector2,
	weapon_stats: RangedWeaponStats,
	direction: float,
	from: Node,
	args: WeaponServiceSpawnProjectileArgs
) -> Node:
	var projectile = .spawn_projectile(pos, weapon_stats, direction, from, args)
	if projectile == null:
		return projectile

	var is_shadow_weapon: bool = from != null and is_instance_valid(from) and from.has_meta("fengliu_shadow_weapon")
	if not is_shadow_weapon:
		return projectile

	# 延迟生成的子弹此时还没入树(_hitbox 尚未 ready)，等入树后再设置
	if projectile.is_inside_tree():
		projectile.set_collision_layer(Utils.ENEMY_PROJECTILES_BIT)
	else:
		projectile.call_deferred("set_collision_layer", Utils.ENEMY_PROJECTILES_BIT)

	return projectile

# 环形扩散材质对象池：按材质场景路径复用已到期材质，避免每次触发重复 instance/free
var _fengliu_ring_spread_material_pools: Dictionary = {}


# 生成一次环形扩散 AOE：材质场景必填，返回由内部类实现的控制器节点
# stats 会复制一份快照，调用方之后修改原 stats 不影响本次 AOE
func spawn_ring_spread(center: Vector2, stats: WeaponStats, player_index: int, from: Object, material_scene: PackedScene, ring_interval: float, material_lifetime: float, total_rings: int, gap_chance: float, start_radius: float, tracking_key_hash: int = Keys.empty_hash, parent: Node = null) -> Node2D:
	return _fengliu_spawn_ring_spread(center, stats, player_index, from, material_scene, ring_interval, material_lifetime, total_rings, gap_chance, start_radius, tracking_key_hash, parent, true)


# 内部热路径：stats 是刚 init_base_stats 出来、无人共用的快照，直接接管，不再 duplicate
# p_damage_tracking_weapon：可选来源武器，材质命中时把实际伤害计入该武器统计
func fengliu_spawn_ring_spread_owned(center: Vector2, stats: WeaponStats, player_index: int, from: Object, material_scene: PackedScene, ring_interval: float, material_lifetime: float, total_rings: int, gap_chance: float, start_radius: float, tracking_key_hash: int = Keys.empty_hash, parent: Node = null, p_damage_tracking_weapon: Object = null) -> Node2D:
	return _fengliu_spawn_ring_spread(center, stats, player_index, from, material_scene, ring_interval, material_lifetime, total_rings, gap_chance, start_radius, tracking_key_hash, parent, false, p_damage_tracking_weapon)


func _fengliu_spawn_ring_spread(center: Vector2, stats: WeaponStats, player_index: int, from: Object, material_scene: PackedScene, ring_interval: float, material_lifetime: float, total_rings: int, gap_chance: float, start_radius: float, tracking_key_hash: int, parent: Node, p_duplicate_stats: bool, p_damage_tracking_weapon: Object = null) -> Node2D:
	if material_scene == null:
		push_error("WeaponService.spawn_ring_spread: material_scene 必须配置")
		return null

	var holder: Node = parent
	if not is_instance_valid(holder):
		holder = Utils.get_scene_node()
	if holder == null:
		push_error("WeaponService.spawn_ring_spread: 找不到挂载父节点（Main）")
		return null

	var pool_key: String = material_scene.resource_path
	if pool_key == "":
		pool_key = "#" + str(material_scene.get_instance_id())
	var material_pool = _fengliu_ring_spread_material_pools.get(pool_key)
	if material_pool == null:
		material_pool = []
		_fengliu_ring_spread_material_pools[pool_key] = material_pool

	var controller = FengliuRingSpreadController.new()
	controller.init_ring(center, stats, player_index, from, material_scene, ring_interval, material_lifetime, total_rings, gap_chance, start_radius, tracking_key_hash, p_duplicate_stats, material_pool)
	controller.set_damage_tracking_weapon(p_damage_tracking_weapon)
	holder.add_child(controller)
	controller.global_position = center
	return controller


# ============================================================
# 环形扩散控制器（从原 ring_spread_controller.gd 迁入 WeaponService）
#   - 中点固定为生成位置，不跟随玩家
#   - 以材质场景贴图原始宽度为半径步长向外扩圈；每 ring_interval 秒一圈
#   - 同圈相邻材质按未旋转的轴对齐矩形做不重叠槽位计算（可能额外留空）
#   - 圆心左侧材质水平镜像显示，右侧保持原样
#   - 每块材质寿命 material_lifetime 秒；内圈消失后仍继续向外生成
#   - total_rings = 0 表示无限圈；有限圈时等最后一块材质消失后自毁
# ============================================================
class FengliuRingSpreadController extends Node2D:
	const MATERIAL_FALLBACK_SIZE = Vector2(96.0, 128.0)
	const MATERIAL_SIZE_META: String = "_fengliu_ring_spread_material_size"
	const MATERIAL_POOL_LIMIT: int = 64

	var _center: Vector2 = Vector2.ZERO
	var _stats: WeaponStats = null
	var _player_index: int = 0
	var _from: Object = null
	var _material_scene: PackedScene = null
	var _ring_interval: float = 0.7
	var _material_lifetime: float = 0.5
	var _total_rings: int = 0
	var _gap_chance: float = 0.5
	var _tracking_key_hash: int = 0
	var _damage_tracking_weapon = null

	var _material_size: Vector2 = Vector2(96.0, 128.0)
	var _radius_step: float = 96.0
	var _first_radius: float = 96.0

	var _rings_spawned: int = 0
	var _spawn_elapsed: float = 0.0
	var _next_ring_time: float = 0.0
	var _finished_spawning: bool = false
	var _initialized: bool = false
	var _hitbox_args: Hitbox.HitboxArgs = null
	var _material_pool = null
	var _expiry_groups: Array = []

	# 初始化：中点、已叠加玩家属性的属性快照、玩家索引、攻击来源、材质场景、
	# 每圈间隔、材质寿命、总圈数（0=无限）、空格概率、首圈半径（0=取材质宽）、伤害追踪 key
	func init_ring(p_center: Vector2, p_stats: WeaponStats, p_player_index: int, p_from: Object, p_material_scene: PackedScene, p_ring_interval: float, p_material_lifetime: float, p_total_rings: int, p_gap_chance: float, p_start_radius: float, p_tracking_key_hash: int, p_duplicate_stats: bool = true, p_material_pool = null) -> void :
		_initialized = true
		_center = p_center
		if p_stats != null:
			if p_duplicate_stats:
				_stats = p_stats.duplicate() as WeaponStats
			else:
				_stats = p_stats
		else:
			_stats = WeaponStats.new()
		# 同一控制器内所有材质共享一份 HitboxArgs 与属性快照
		_hitbox_args = Hitbox.HitboxArgs.new()
		_hitbox_args.set_from_weapon_stats(_stats)
		_material_pool = p_material_pool
		_expiry_groups = []
		_player_index = p_player_index
		_from = p_from
		_ring_interval = max(0.05, p_ring_interval)
		_material_lifetime = max(0.01, p_material_lifetime)
		_total_rings = max(0, p_total_rings)
		_gap_chance = clamp(p_gap_chance, 0.0, 1.0)
		_tracking_key_hash = p_tracking_key_hash

		_material_scene = p_material_scene
		_material_size = _resolve_material_size()
		_radius_step = max(1.0, _material_size.x)
		# 首圈半径：未指定时取材质宽；无论怎么配都保证矩形内边不越过圆心
		var min_radius: float = max(_material_size.x * 0.5, _material_size.y * 0.5)
		if p_start_radius <= 0.0:
			_first_radius = _radius_step
		else:
			_first_radius = max(p_start_radius, min_radius)

		_rings_spawned = 0
		_spawn_elapsed = 0.0
		_next_ring_time = 0.0
		_finished_spawning = false

	# 记录需要计入伤害统计的来源武器（材质命中回调时使用）
	func set_damage_tracking_weapon(p_weapon: Object) -> void :
		_damage_tracking_weapon = p_weapon

	func _ready() -> void :
		if not _initialized:
			push_error("WeaponService.fengliu_ring_spread: 入树前需要先调用 init_ring(...)")
			queue_free()
			return
		# 以传入位置为固定中点
		global_position = _center
		# 第 0 圈立即生成
		_spawn_ring()
		if _total_rings > 0 and _rings_spawned >= _total_rings:
			_finished_spawning = true
		else:
			_next_ring_time = _ring_interval

	func _process(delta: float) -> void :
		if not _initialized:
			return

		_spawn_elapsed += delta
		_release_expired_materials()

		if not _finished_spawning:
			while _spawn_elapsed >= _next_ring_time:
				_spawn_ring()
				_next_ring_time += _ring_interval
				if _total_rings > 0 and _rings_spawned >= _total_rings:
					_finished_spawning = true
					break

		# 所有材质到期移除后（子节点清空）再销毁控制器
		if _finished_spawning and get_child_count() <= 0:
			queue_free()

	# 生成下一圈：按不重叠槽位随机留空后放置材质
	func _spawn_ring() -> void :
		if _material_scene == null:
			return
		if _total_rings > 0 and _rings_spawned >= _total_rings:
			return

		var radius: float = _first_radius + float(_rings_spawned) * _radius_step
		var slots: int = _get_slot_count(radius)
		var base_angle: float = rand_range(0.0, TAU)
		var chosen_angles: Array = []
		for slot_index in range(slots):
			if _gap_chance > 0.0 and randf() < _gap_chance:
				continue
			chosen_angles.push_back(base_angle + TAU * float(slot_index) / float(slots))

		# 全部被随机概率留空时也至少放一块，保证这一圈真的存在
		if chosen_angles.empty():
			var forced_slot: int = randi() % slots
			chosen_angles.push_back(base_angle + TAU * float(forced_slot) / float(slots))

		var ring_materials: Array = []
		for angle in chosen_angles:
			var material = _spawn_material(radius, angle)
			if material != null and material.has_method("use_controller_lifetime"):
				material.use_controller_lifetime()
				ring_materials.push_back(material)
		if not ring_materials.empty():
			_expiry_groups.push_back([_spawn_elapsed + _material_lifetime, ring_materials])

		_rings_spawned += 1

	# 材质不旋转时按轴对齐矩形计算最大槽位数：
	# 矩形宽 w、高 h，中心距圆心 r 时，只要相邻槽位中心距 >= 对角线 sqrt(w²+h²)，
	# 轴对齐矩形就必不重叠；槽位数 = floor(TAU / (2 * asin(sqrt(w²+h²) / (2r))))。
	func _get_slot_count(radius: float) -> int:
		var half_diagonal: float = sqrt(_material_size.x * _material_size.x + _material_size.y * _material_size.y) * 0.5
		if radius <= half_diagonal:
			return 1
		var angular_half_width: float = asin(half_diagonal / radius)
		# 留一点浮点余量，避免刚好相切时被误算成不重叠
		var slots: int = int(floor((TAU - 0.0001) / (2.0 * angular_half_width)))
		if slots < 1:
			return 1
		return slots

	func _spawn_material(radius: float, angle: float) -> Node2D:
		var material: Node2D = null
		if _material_pool != null:
			while not _material_pool.empty():
				var pooled = _material_pool.pop_back()
				if is_instance_valid(pooled) and pooled is Node2D:
					material = pooled
					break
		if material == null:
			var instance = _material_scene.instance()
			if instance == null:
				return null
			if not (instance is Node2D):
				push_error("WeaponService.fengliu_ring_spread: material_scene 根节点必须是带 init_material 方法的 Node2D")
				instance.free()
				return null
			material = instance as Node2D
		if not material.has_method("init_material"):
			push_error("WeaponService.fengliu_ring_spread: material_scene 根节点必须是带 init_material 方法的 Node2D")
			material.free()
			return null

		var direction: Vector2 = Vector2(cos(angle), sin(angle))
		material.position = direction * radius
		material.rotation = 0.0
		material.scale = Vector2.ONE
		if direction.x < 0.0:
			# 圆心左侧的材质水平镜像，右侧保持原样
			material.scale.x = -1.0

		if _hitbox_args != null and material.has_method("init_material_with_args"):
			material.init_material_with_args(_center, _material_lifetime, direction, _stats, _from, _tracking_key_hash, _hitbox_args)
		else:
			material.init_material(_center, _material_lifetime, direction, _stats, _from, _tracking_key_hash)
		if _damage_tracking_weapon != null and material.has_method("set_damage_tracking_weapon"):
			material.set_damage_tracking_weapon(_damage_tracking_weapon)
		add_child(material)
		return material

	# 读取材质场景的贴图原始尺寸：优先调用根节点 get_material_size()，否则读名为 Sprite 的子节点；
	# 结果按 PackedScene 缓存，避免每次触发控制器都实例化探针
	func _resolve_material_size() -> Vector2 :
		if _material_scene == null:
			return MATERIAL_FALLBACK_SIZE
		if _material_scene.has_meta(MATERIAL_SIZE_META):
			var cached = _material_scene.get_meta(MATERIAL_SIZE_META)
			if cached is Vector2:
				return cached
		var probe = _material_scene.instance()
		if probe == null:
			return MATERIAL_FALLBACK_SIZE
		var size: Vector2 = MATERIAL_FALLBACK_SIZE
		if probe.has_method("get_material_size"):
			size = probe.get_material_size()
		else:
			var sprite = probe.get_node_or_null("Sprite")
			if sprite is Sprite and sprite.texture != null:
				size = Vector2(float(sprite.texture.get_width()), float(sprite.texture.get_height()))
		if size.x <= 0.0 or size.y <= 0.0:
			size = MATERIAL_FALLBACK_SIZE
		probe.free()
		_material_scene.set_meta(MATERIAL_SIZE_META, size)
		return size

	# 到期材质的回收：归还对象池（重置后复用），池满或无 reset 方法的材质直接释放
	func _release_expired_materials() -> void:
		while not _expiry_groups.empty() and _spawn_elapsed >= float(_expiry_groups[0][0]):
			var group = _expiry_groups.pop_front()
			var materials: Array = group[1]
			for material in materials:
				_release_material(material)

	func _release_material(material) -> void:
		if not is_instance_valid(material):
			return
		if material.get_parent() == self:
			remove_child(material)
		if _material_pool != null and _material_pool.size() < MATERIAL_POOL_LIMIT and material.has_method("prepare_for_pool"):
			material.prepare_for_pool()
			_material_pool.push_back(material)
		else:
			material.queue_free()

