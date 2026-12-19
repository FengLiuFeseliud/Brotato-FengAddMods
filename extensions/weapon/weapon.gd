extends "res://weapons/weapon.gd"


# 命中削弱/裁切效果：运行时 meta 键
const META_WEAKEN_CLIP_STATE := "fengliu_weaken_clip_state"


var effect_fengliu_gain_random_killed_stat = Keys.generate_hash("fengliu_gain_random_killed_stat")
var effect_fengliu_weapon_killed_loot = Keys.generate_hash("fengliu_weapon_killed_loot")
var effect_fengliu_weapon_killed_health = Keys.generate_hash("fengliu_weapon_killed_health")
var effect_fengliu_weapon_killed_shield = Keys.generate_hash("fengliu_weapon_killed_shield")
var effect_fengliu_wpapon_killed_add_temp_stat = Keys.generate_hash("fengliu_wpapon_killed_add_temp_stat")
var effect_fengliu_weapon_hit_slow = Keys.generate_hash("fengliu_weapon_hit_slow")
var effect_fengliu_weapon_hit_weaken_clip = Keys.generate_hash("fengliu_weapon_hit_weaken_clip")
var effect_fengliu_weapon_hit_ring_spread = Keys.generate_hash("fengliu_weapon_hit_ring_spread")
var effect_fengliu_waepon_shop_empty_slot_add_damage = Keys.generate_hash("fengliu_waepon_shop_empty_slot_add_damage")
var effect_fengliu_use_shield_shoot = Keys.generate_hash("fengliu_use_shield_shoot")
var effect_fengliu_frozen_kill_projectile = Keys.generate_hash("fengliu_frozen_kill_projectile")
var effect_fengliu_weapon_stat_pool_upgrade = Keys.generate_hash("fengliu_weapon_stat_pool_upgrade")

# 属性池升级效果：双倍「果子回血」，直接复用果子的消耗品回血效果
const FENGLIU_BELOW_HP_HEAL_TIMES := 2
const FENGLIU_FRUIT_EFFECT_PATH := "res://items/consumables/fruit/fruit_effect.tres"

# 属性池升级效果：一次低血事件只允许一件武器的互斥锁（玩家 meta 键）
const FENGLIU_STAT_POOL_LATCH_META := "fengliu_stat_pool_break_latch"

# 属性池升级效果：正在消耗本武器（防重入）
var _fengliu_below_hp_breaking := false

# 冰冻击杀子弹的 stats 缓存（原版口径：属性刷新 / 新波开始时重建）
var _fengliu_frozen_kill_proj_stats = null
var _fengliu_frozen_kill_proj_stats_effect = null


var wave_gain = Keys.generate_hash("wave_gain")


# 随机生成动态值
static func fengliu_get_dynamic_value(stat_min_value: int, stat_max_value: int, stat_no_zero: bool) -> int:
	# 范围内随机取值
	var dynamic_value = int(floor(rand_range(stat_min_value, stat_max_value + 1)))
	# 为 0 时重新取值
	if dynamic_value == 0 and stat_no_zero:
		return fengliu_get_dynamic_value(stat_min_value, stat_max_value, stat_no_zero)
	return dynamic_value


func fengliu_get_player() -> Node:
	if _parent != null and _parent.has_method("fengliu_deduct_shield"):
		return _parent
	return null


# 杀敌获取随机属性
func fengliu_gain_random_killed_stat(effect: NullEffect) -> void:
	# 未达到击杀数则跳过
	if _enemies_killed_this_wave_count % effect.value != 0:
		return
	
	# 随机取值并添加属性
	var random_val = fengliu_get_dynamic_value(effect.stat_min_value, effect.stat_max_value, effect.stat_no_zero)
	RunData.add_stat(effect.stat_hash, random_val, player_index)
	emit_signal("tracked_value_updated", random_val)


# 计算波次增益击杀阈值
func fengliu_wave_gain(effect: NullEffect) -> int:
	# 基础值 + 波次 * 每波增长
	var kill_count_value = effect.value + RunData.current_wave * effect.gain_value
	# 超过上限取上限
	return int(effect.cap_value if kill_count_value > effect.cap_value else kill_count_value)


# 生成一个消耗品
func fengliu_spawn_consumable(spawn_pos: Vector2) -> void:
	var main = get_tree().current_scene

	# 从对象池取消耗品
	var consumable = main.get_node_from_pool(main._consumable_pool_id, main._consumables_container)
	# 池中没有则新建
	if consumable == null:
	    consumable = main.consumable_scene.instance()
	    main._consumables_container.call_deferred("add_child", consumable)
	    var _error = consumable.connect("picked_up", main, "on_consumable_picked_up")
	    yield(consumable, "ready") 
	
	var consumable_data = ItemService.get_consumable_for_tier(Tier.UNCOMMON)
	consumable.already_picked_up = false
	consumable.consumable_data = consumable_data
	consumable.set_texture(consumable_data.icon)
    
	var dist = rand_range(200, 500) 
	var push_back_destination = ZoneService.get_rand_pos_in_area(spawn_pos, dist, 0)
	# 随机方向掉落
	consumable.drop(spawn_pos, 0, push_back_destination)
	
	main._consumables.push_back(consumable)
	emit_signal("tracked_value_updated", 1)


# 杀敌掉落箱子
func fengliu_weapon_killed_loot(effect: NullEffect, spawn_pos: Vector2) -> void:
	var kill_count_value = fengliu_wave_gain(effect)
	# 未达到击杀数则跳过
	if _enemies_killed_this_wave_count % kill_count_value != 0:
		return

	# 生成箱子
	fengliu_spawn_consumable(spawn_pos)


# 杀敌回复生命
func fengliu_weapon_killed_health(effect) -> void:
	# 计算触发概率（基础概率 + 属性倍率）
	var chance = effect.value + Utils.get_stat(effect.key_hash, player_index) * (effect.gain_value / 100.0)
	# 概率未命中则跳过
	if not Utils.get_chance_success(chance / 100.0):
		return
	
	# 计算回复量（基础值 + 属性倍率）
	var health = effect.health_value + int(Utils.get_stat(effect.health_gain_stat_hash, player_index) * (effect.health_gain_value / 100.0))
	# 对全部玩家回复生命
	for i in RunData.get_player_count():
		RunData.emit_signal("healing_effect", health, i, Keys.empty_hash)


# 杀敌回复护盾（直接回盾，不加护盾上限）
func fengliu_weapon_killed_shield(effect) -> void:
	# 计算触发概率（基础概率 + 元素倍率），上限 100%
	var chance = effect.value
	if effect.key_hash != Keys.empty_hash:
		chance += Utils.get_stat(effect.key_hash, player_index) * (effect.gain_value / 100.0)
	# 概率未命中则跳过
	if not Utils.get_chance_success(clamp(chance / 100.0, 0.0, 1.0)):
		return

	# 计算回盾量（基础值 + 属性倍率）；未配置倍率属性时只取基础值
	var shield = effect.shield_value
	if effect.shield_gain_stat_hash != Keys.empty_hash and effect.shield_gain_value != 0:
		shield += int(Utils.get_stat(effect.shield_gain_stat_hash, player_index) * (effect.shield_gain_value / 100.0))
	# 0 或负不回
	if shield <= 0:
		return

	# 对全部玩家回复护盾（概率只掷一次，与武器击杀回血同口径）
	for i in RunData.get_player_count():
		RunData.emit_signal("fengliu_shield_regen", shield, i)


# 杀敌添加临时属性
func fengliu_wpapon_killed_add_temp_stat(effect) -> void:
	# 计算触发概率（基础概率 + 属性倍率）
	var chance = effect.value + Utils.get_stat(effect.gain_stat_hash, player_index) * (effect.gain_value / 100.0)
	# 概率未命中则跳过
	if not Utils.get_chance_success(chance / 100.0):
		return

	TempStats.add_stat(effect.key_hash, effect.stat_nb, player_index)


# 命中减速敌人
func fengliu_weapon_hit_slow(thing_hit: Node, effect) -> void:
	# 无法减速的目标则跳过
	if not is_instance_valid(thing_hit) or not thing_hit.has_method("add_decaying_speed"):
		return
	
	# 计算减速值（基础值 + 属性倍率）并施加
	var slow_value = effect.value + int(Utils.get_stat(effect.key_hash, player_index) * (effect.gain_value / 100.0))
	thing_hit.add_decaying_speed(-slow_value)


# 刀叉命中链路：每只敌人只建一次状态对象，命中时只做“有变化”的写入
class FengliuWeakenClipState:
	# 用普通 Array：Pool*Array 是值类型，`state.names.append(...)` 改的是临时副本，写不回去
	var names: = []
	var bases: = []
	var int_flags: = []
	var applied: = []
	var stats_ready := false
	var sprite: Sprite = null
	var sprite_ready := false
	var base_offset := Vector2.ZERO
	var base_region_enabled := false
	var base_region_rect := Rect2()
	var base_visible := true
	var texture_width := 0.0
	var texture_height := 0.0
	var collisions: Array = []
	var collisions_collected := false
	var last_visible_px := -1
	var last_collision_ratio := -1.0
	var last_stat_ratio := -1.0
	var last_stat_min_ratio := -1.0
	var last_stat_exclude_health := false


# 命中削弱并裁切（刀叉）：按敌人剩余血量百分比削弱全属性、裁切材质并同步缩小碰撞
func fengliu_weapon_hit_weaken_clip(thing_hit: Node, effect) -> void:
	if not is_instance_valid(thing_hit):
		return
	if not effect.weaken_stats and not effect.clip_sprite:
		return

	# 此时伤害已结算，血量即为命中后的剩余值
	var ratio: float = fengliu_get_enemy_health_ratio(thing_hit)
	if ratio <= 0.0:
		return

	if effect.weaken_stats:
		fengliu_weaken_enemy_stats(thing_hit, ratio, effect.exclude_health, effect.min_visible_ratio)

	if effect.clip_sprite:
		fengliu_clip_enemy_sprite(thing_hit, 1.0 - ratio, effect.max_clip_ratio, effect.min_visible_ratio)


# 取（或创建）该敌人在刀叉命中链路上的状态对象，只做一次 meta 查询
func _fengliu_get_weaken_clip_state(thing_hit: Node) -> FengliuWeakenClipState:
	var state = thing_hit.get_meta(META_WEAKEN_CLIP_STATE) if thing_hit.has_meta(META_WEAKEN_CLIP_STATE) else null
	if state is FengliuWeakenClipState:
		return state

	state = FengliuWeakenClipState.new()
	thing_hit.set_meta(META_WEAKEN_CLIP_STATE, state)
	return state


# 敌人剩余血量百分比（0~1；无法读取时返回 -1）
func fengliu_get_enemy_health_ratio(thing_hit: Node) -> float:
	var current_stats = thing_hit.get("current_stats")
	var max_stats = thing_hit.get("max_stats")
	if current_stats == null or max_stats == null:
		return -1.0

	var max_health: float = float(max_stats.health)
	if max_health <= 0.0:
		return -1.0

	return clamp(float(current_stats.health) / max_health, 0.0, 1.0)


# 全属性按剩余血量百分比下降：首次快照属性名与基础值，之后只写和上次不同的值（整数属性取整后相同即跳过）
func fengliu_weaken_enemy_stats(thing_hit: Node, ratio: float, exclude_health: bool, min_ratio: float) -> void:
	var stats = thing_hit.get("current_stats")
	if stats == null:
		return

	var state := _fengliu_get_weaken_clip_state(thing_hit)
	if not state.stats_ready:
		_fengliu_snapshot_enemy_stats(state, stats, exclude_health)

	var final_ratio: float = clamp(ratio, min_ratio, 1.0)
	# 百分比量化到千分位：同一百分点内重复命中直接跳过整段属性写入
	var quantized_ratio: float = stepify(final_ratio, 0.001)
	if state.last_stat_ratio == quantized_ratio and state.last_stat_exclude_health == exclude_health:
		return
	state.last_stat_ratio = quantized_ratio
	state.last_stat_exclude_health = exclude_health

	var names := state.names
	var bases := state.bases
	var int_flags := state.int_flags
	var applied := state.applied

	for i in range(names.size()):
		var base_value: float = bases[i]
		if int_flags[i] == 1:
			var scaled_int: int = int(round(base_value * final_ratio))
			# 正值属性保持至少 1，避免除零 / 冷却归零之类异常
			if base_value > 0.0 and scaled_int <= 0:
				scaled_int = 1
			if applied[i] == float(scaled_int):
				continue
			applied[i] = float(scaled_int)
			stats.set(names[i], scaled_int)
		else:
			var scaled: float = base_value * final_ratio
			if applied[i] == scaled:
				continue
			applied[i] = scaled
			stats.set(names[i], scaled)


# 首次命中快照：可缩放的数值属性（排除 health / 可选排除 max_health），基础值取当前值
func _fengliu_snapshot_enemy_stats(state: FengliuWeakenClipState, stats: Object, exclude_health: bool) -> void:
	for property in stats.get_property_list():
		var property_name: String = property.name
		if property_name.begins_with("_"):
			continue
		if property_name == "health":
			continue
		if exclude_health and property_name == "max_health":
			continue

		var value = stats.get(property_name)
		if value == null:
			continue

		# 用运行时值类型判定：脚本变量的声名类型在 get_property_list() 里可能是 TYPE_NIL
		var value_type: int = typeof(value)
		if value_type != TYPE_INT and value_type != TYPE_REAL:
			continue

		state.names.append(property_name)
		state.bases.append(float(value))
		state.int_flags.append(1 if value_type == TYPE_INT else 0)
		# 首轮一定写入，用 INF 占位避免和 0 撞值
		state.applied.append(INF)

	state.stats_ready = true


# 敌人材质从上到下裁切：可见高度 = 原始高度 × 当前血量百分比，最低保留 min_visible_ratio；按整像素去重
func fengliu_clip_enemy_sprite(thing_hit: Node, cut_ratio: float, max_clip_ratio: float, min_visible_ratio: float) -> void:
	var state := _fengliu_get_weaken_clip_state(thing_hit)
	if not state.sprite_ready:
		if not _fengliu_snapshot_enemy_sprite(state, thing_hit):
			return

	var cut_limit: float = clamp(1.0 - min_visible_ratio, 0.0, max_clip_ratio)
	var total_cut: float = clamp(cut_ratio, 0.0, cut_limit)
	var visible_px: int = int(round(state.texture_height * (1.0 - total_cut)))
	if visible_px == state.last_visible_px:
		return

	state.last_visible_px = visible_px

	if visible_px <= 1:
		state.sprite.visible = false
		return

	state.sprite.visible = true
	state.sprite.region_enabled = true
	state.sprite.region_rect = Rect2(
		Vector2(0.0, state.texture_height - float(visible_px)),
		Vector2(state.texture_width, float(visible_px))
	)
	# 保持底边不动：裁掉顶部后整体下移半个裁切高度
	var offset_y: float = (state.texture_height - float(visible_px)) * 0.5
	state.sprite.offset = state.base_offset + Vector2(0.0, offset_y)

	# 碰撞按千分位量化：像素高度没进一步变化时不再改物理形状
	var ratio_px: float = clamp(float(visible_px) / state.texture_height, min_visible_ratio, 1.0)
	var quantized_ratio: float = float(int(round(ratio_px * 1000.0))) / 1000.0
	if quantized_ratio == state.last_collision_ratio:
		return
	state.last_collision_ratio = quantized_ratio
	fengliu_shrink_enemy_collisions(thing_hit, state, quantized_ratio, offset_y)


# 首次裁切前快照材质原始状态（帧动画贴图不处理，避免破坏逐帧切换）
func _fengliu_snapshot_enemy_sprite(state: FengliuWeakenClipState, thing_hit: Node) -> bool:
	var sprite = thing_hit.get("sprite")
	if not (sprite is Sprite):
		return false

	var texture: Texture = sprite.texture
	if texture == null:
		return false
	if sprite.hframes > 1 or sprite.vframes > 1:
		return false

	var texture_size: Vector2 = texture.get_size()
	if texture_size.y <= 0.0:
		return false

	state.sprite = sprite
	state.texture_width = texture_size.x
	state.texture_height = texture_size.y
	state.base_offset = sprite.offset
	state.base_region_enabled = sprite.region_enabled
	state.base_region_rect = sprite.region_rect
	state.base_visible = sprite.visible
	state.sprite_ready = true
	return true


# 敌人碰撞随材质只压高度（宽度保持原样）：节点纵向缩放，位置跟随可见区域下移
func fengliu_shrink_enemy_collisions(thing_hit: Node, state: FengliuWeakenClipState, visible_ratio: float, shift_y: float) -> void:
	if not state.collisions_collected:
		_fengliu_collect_collision_shapes(thing_hit, state.collisions)
		state.collisions_collected = true

	var ratio: float = clamp(visible_ratio, 0.0, 1.0)

	for entry in state.collisions:
		var collision_node = entry[0]
		if not is_instance_valid(collision_node):
			continue

		# 只压高度：位置整体下移到可见区域中心，横向宽度保持不变
		var base_position: Vector2 = entry[1]
		collision_node.position = base_position + Vector2(0.0, shift_y)
		var base_scale: Vector2 = entry[2]
		collision_node.scale = Vector2(base_scale.x, base_scale.y * ratio)


# 收集敌人身上所有碰撞形状（含 Hurtbox），快照原始位置与缩放；形状本身不改，避免影响共享资源
func _fengliu_collect_collision_shapes(root: Node, entries: Array) -> void:
	for child in root.get_children():
		if child is CollisionShape2D and child.shape != null:
			entries.append([child, child.position, child.scale])
		elif child.get_child_count() > 0:
			_fengliu_collect_collision_shapes(child, entries)

			
# 扩展武器属性初始化（计入商店空位增伤）
func init_stats(at_wave_begin: bool = true) -> void :
	# 累加各效果提供的增伤
	var add_damage = 0

	for effect in effects:
		# 属性池升级效果：.tres 的 value 留 0，品阶跟随武器 tier（诅咒等外部加成的 value 更大时取较大者）
		if effect != null and effect.custom_key_hash == effect_fengliu_weapon_stat_pool_upgrade:
			var weapon_tier := int(clamp(tier, 0, 3))
			if int(effect.value) < weapon_tier:
				effect.value = weapon_tier

		if effect.custom_key_hash == effect_fengliu_waepon_shop_empty_slot_add_damage:
			add_damage += effect.get_add_damage(player_index)

	# 拿不到商店数据时按 0 处理
	if add_damage < 0:
		add_damage = 0

	# 临时并入基础伤害，让父类结算的缩放属性也作用于这份增伤
	stats.damage += add_damage
	.init_stats(at_wave_begin)
	stats.damage -= add_damage

	# 属性刷新 / 新波开始：清空冰冻击杀子弹 stats 缓存（同原版 on_stats_updated 口径）
	_fengliu_frozen_kill_proj_stats = null
	_fengliu_frozen_kill_proj_stats_effect = null

	# 属性池升级效果：刷新时先补一次阈值检查
	_fengliu_below_hp_check()


# 属性池升级效果：沿用原版武器每帧 tick 做血量检查，不额外连 player 信号
func _physics_process(delta: float) -> void:
	._physics_process(delta)
	_fengliu_below_hp_check()


func _fengliu_below_hp_check() -> void:
	if _fengliu_below_hp_breaking:
		return

	var effect = _fengliu_get_stat_pool_effect()
	if effect == null:
		return

	var player = fengliu_get_player()
	if player == null:
		return

	var max_health = int(player.max_stats.health)
	if max_health <= 0:
		return

	var health_percent = float(player.current_stats.health) / max_health * 100.0

	# 一次低血事件只允许一件武器触发：所有候选武器都回到阈值以上才解锁
	if player.has_meta(FENGLIU_STAT_POOL_LATCH_META):
		if _fengliu_has_low_stat_pool_weapon(health_percent):
			return
			
		player.remove_meta(FENGLIU_STAT_POOL_LATCH_META)

	if health_percent > float(effect.hp_threshold_pct):
		return

	# 多件同时低于阈值时高阶优先，同阶取槽位靠前者
	if not _fengliu_is_highest_stat_pool_weapon(effect, health_percent):
		return

	player.set_meta(FENGLIU_STAT_POOL_LATCH_META, true)
	_fengliu_below_hp_consume(effect, player)


# 是否还有武器带着该效果、且生命仍在其阈值以下（互斥锁的解锁条件）
func _fengliu_has_low_stat_pool_weapon(health_percent: float) -> bool:
	var player = fengliu_get_player()
	if player == null:
		return false

	var weapons = player.get("current_weapons")
	if not (weapons is Array):
		return false

	for other in weapons:
		if other == null or not (other is Weapon):
			continue

		var other_effect = other._fengliu_get_stat_pool_effect()
		if other_effect == null:
			continue

		if health_percent <= float(other_effect.hp_threshold_pct):
			return true

	return false


# 本武器是否是当前低血候选里阶数最高的一件（同阶比槽位）
func _fengliu_is_highest_stat_pool_weapon(effect, health_percent: float) -> bool:
	var player = fengliu_get_player()
	if player == null:
		return true

	var weapons = player.get("current_weapons")
	if not (weapons is Array):
		return true

	for other in weapons:
		if other == null or other == self or not (other is Weapon):
			continue

		var other_effect = other._fengliu_get_stat_pool_effect()
		if other_effect == null:
			continue

		# 只比较同样已低于自身阈值的武器
		if health_percent > float(other_effect.hp_threshold_pct):
			continue

		if int(other.tier) > int(tier):
			return false

		if int(other.tier) == int(tier) and _fengliu_is_earlier_weapon(other):
			return false

	return true


func _fengliu_is_earlier_weapon(other) -> bool:
	if other.weapon_pos >= 0 and weapon_pos >= 0:
		return other.weapon_pos < weapon_pos

	return other.get_index() < get_index()


# 消耗：此刻才永久发放本阶属性，回血，再从武器栏移除（不走碎裂流程）
func _fengliu_below_hp_consume(effect, player) -> void:
	_fengliu_below_hp_breaking = true

	# 属性在消耗时发放；effect 内部有 _fengliu_consumed 防重复
	if effect != null and effect.has_method("fengliu_consume"):
		effect.fengliu_consume(player_index)

	# 消耗音效：音效本身定义在效果的 consumed_sound 上
	if effect != null and effect.has_method("fengliu_play_consumed_sound"):
		effect.fengliu_play_consumed_sound(global_position)

	_fengliu_below_hp_heal()

	# 消耗不是碎裂：直接卸下武器，不触发 wanted_to_break
	call_deferred("_fengliu_below_hp_remove_weapon_deferred")


# 回血完全复用果子的消耗品回血效果（含果子自带基础值、治疗量属性、百分比与持续回血）
func _fengliu_below_hp_heal() -> void:
	if not ResourceLoader.exists(FENGLIU_FRUIT_EFFECT_PATH):
		return

	var fruit_effect = load(FENGLIU_FRUIT_EFFECT_PATH)
	if fruit_effect == null or not fruit_effect.has_method("apply"):
		return

	# 双倍果子回血：同一份效果结算两次，余数由原版 consumable_heal_remainder 自然累积
	var effect = fruit_effect.duplicate()
	for _i in FENGLIU_BELOW_HP_HEAL_TIMES:
		effect.apply(player_index)


# 消耗后移除武器：由玩家接口卸下（不进入碎裂：不发 wanted_to_break、无碎裂音、不掉金币）
func _fengliu_below_hp_remove_weapon_deferred() -> void:
	if not is_inside_tree():
		return

	var player = fengliu_get_player()
	if player != null and player.has_method("fengliu_remove_consumed_weapon"):
		player.fengliu_remove_consumed_weapon(self)
		return

	queue_free()


func _fengliu_get_stat_pool_effect():
	for effect in effects:
		if effect != null and effect.custom_key_hash == effect_fengliu_weapon_stat_pool_upgrade:
			return effect

	return null


# 扩展武器命中处理（命中触发减速）
func on_weapon_hit_something(thing_hit: Node, damage_dealt: int, hitbox: Hitbox) -> void :
	.on_weapon_hit_something(thing_hit, damage_dealt, hitbox)
	
	# 找出本武器的命中效果并施加
	for effect in effects:
		if effect.custom_key_hash == effect_fengliu_weapon_hit_weaken_clip:
			# 命中后按剩余血量百分比削弱敌人全属性并裁切敌人材质
			fengliu_weapon_hit_weaken_clip(thing_hit, effect)
			continue

		if effect.custom_key_hash == effect_fengliu_weapon_hit_ring_spread:
			# 命中后按概率在攻击所属玩家当前位置触发环形扩散
			fengliu_weapon_hit_ring_spread(effect)
			continue

		if effect.custom_key_hash == effect_fengliu_weapon_hit_slow:
			fengliu_weapon_hit_slow(thing_hit, effect)
			break


# 命中时按概率在攻击所属玩家当前位置触发环形扩散
func fengliu_weapon_hit_ring_spread(effect) -> void:
	if not is_instance_valid(_parent):
		return

	# 概率（%）命中判定
	if not Utils.get_chance_success(clamp(float(effect.value) / 100.0, 0.0, 1.0)):
		return

	if effect.get("material_scene") == null:
		push_error("WeaponHitRingSpreadEffect: material_scene 必须配置，已不再使用默认材质场景")
		return

	# 命中瞬间确定总圈数，延迟生成时沿用同一结果
	var total_rings: int = -1
	if effect.has_method("_resolve_total_rings"):
		total_rings = effect._resolve_total_rings(self)

	# 命中回调发生在物理查询刷新期间，延迟到空闲帧生成材质碰撞体
	call_deferred("_fengliu_spawn_ring_spread", effect, _parent.global_position, player_index, _parent, total_rings)


# 空闲帧里生成本次环形扩散（ring 作为参数保活到延迟调用执行）；
# 新效果直接生成，旧的对象参数保留 spawn 回退
func _fengliu_spawn_ring_spread(ring, center: Vector2, p_player_index: int, source, p_total_rings: int = -1) -> void:
	if ring == null:
		return
	if ring.has_method("fengliu_spawn_ring_spread_from_weapon"):
		ring.fengliu_spawn_ring_spread_from_weapon(center, p_player_index, source, self, p_total_rings)
		return
	if ring.has_method("spawn"):
		ring.spawn(center, p_player_index, source)


func fengliu_track_damage_dealt(damage_dealt: int) -> void:
	if damage_dealt <= 0 or not is_instance_valid(_parent):
		return
	if damage_tracking_key_hash == Keys.empty_hash:
		if weapon_pos >= 0:
			RunData.add_weapon_dmg_dealt(weapon_pos, damage_dealt, _parent.player_index)
	else:
		RunData.add_tracked_value(_parent.player_index, damage_tracking_key_hash, damage_dealt)


# 扩展杀敌处理
func on_killed_something(_thing_killed: Node, hitbox: Hitbox) -> void :
	.on_killed_something(_thing_killed, hitbox)

	# 遍历武器效果
	for effect in effects:
		if effect.custom_key_hash == effect_fengliu_gain_random_killed_stat:
			# 杀敌获取随机值主要属性
			fengliu_gain_random_killed_stat(effect)
			continue

		if effect.custom_key_hash == effect_fengliu_weapon_killed_loot:
			# 杀敌获取箱子
			fengliu_weapon_killed_loot(effect, _thing_killed.global_position)
			continue

		if effect.custom_key_hash == effect_fengliu_weapon_killed_health:
			# 杀敌回复生命
			fengliu_weapon_killed_health(effect)
			continue

		if effect.custom_key_hash == effect_fengliu_weapon_killed_shield:
			# 杀敌回复护盾
			fengliu_weapon_killed_shield(effect)
			continue

		# 杀敌添加临时属性
		if effect.custom_key_hash == effect_fengliu_wpapon_killed_add_temp_stat:
			fengliu_wpapon_killed_add_temp_stat(effect)
			continue

		if effect.custom_key_hash == effect_fengliu_frozen_kill_projectile:
			# 击杀冰冻敌人后发射子弹
			fengliu_fire_projectiles_on_frozen_kill(effect, _thing_killed)
			continue


# 击杀被冰冻的敌人：从尸体位置发射效果配置的子弹（stats 按原版口径缓存复用）
func fengliu_fire_projectiles_on_frozen_kill(effect, killed) -> void:
	if not is_instance_valid(killed) or effect.weapon_stats == null:
		return

	# 只有击杀瞬间仍处于冰冻状态的目标才触发
	if killed.get("_fengliu_is_frozen") != true:
		return

	# 首次使用或效果变化时初始化，之后复用缓存
	if _fengliu_frozen_kill_proj_stats == null or _fengliu_frozen_kill_proj_stats_effect != effect:
		_fengliu_frozen_kill_proj_stats = WeaponService.init_ranged_stats(effect.weapon_stats, player_index, true)
		_fengliu_frozen_kill_proj_stats_effect = effect

	var main = Utils.get_scene_node()
	var spawner = null
	if main != null and "_entity_spawner" in main:
		spawner = main._entity_spawner

	var spawn_args = WeaponServiceSpawnProjectileArgs.new()
	spawn_args.from_player_index = player_index
	spawn_args.damage_tracking_key_hash = damage_tracking_key_hash

	for _i in max(1, int(effect.value)):
		WeaponService.manage_special_spawn_projectile(
			killed,
			_fengliu_frozen_kill_proj_stats,
			rand_range( - PI, PI),
			effect.auto_target_enemy,
			spawner,
			self,
			spawn_args
		)


func should_shoot() -> bool:
	var can_should_shoot = .should_shoot()
	var use_shield_shoot = RunData.get_player_effect(effect_fengliu_use_shield_shoot, player_index).size() > 0

	if not use_shield_shoot:
		return can_should_shoot

	if not can_should_shoot:
		return false

	var player = fengliu_get_player()
	if player == null:
		return true

	return player.fengliu_shield > 0


func shoot() -> void :
	if not RunData.get_player_effect(effect_fengliu_use_shield_shoot, player_index).size() > 0:
		.shoot()
		return

	var player = fengliu_get_player()
	if player == null:
		.shoot()
		return
	
	if stats is RangedWeaponStats:
		player.fengliu_deduct_shield(stats.nb_projectiles)
	else:
		player.fengliu_deduct_shield(1)

	player.fengliu_restart_shield_regen_delay()
	.shoot()
