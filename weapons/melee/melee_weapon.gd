extends "res://weapons/melee/melee_weapon.gd"



# ============================================================
# 通用近战武器类
#   场景根节点使用本脚本，通过 actions 数组传入动作资源（.tres）。
#   每个动作自带触发次数、重复规则与参数；本类只负责调度。
#   动作能力由 action.gd 的 _declare_caps() 声明，初始化时缓存到并行数组。
#   动作可影响：是否禁止普通攻击、是否计入攻击次数、攻击类型、动画速度与冷却；
#   还可强制无目标/移动中开火，并锁定触发瞬间的武器朝向。
#   trigger_count <= 0 的动作在初始化时直接常驻激活。
# ============================================================

# 与 action.gd 的 CAP_* 保持同值（宿主侧单独定义，避免依赖实例常量访问）
const CAP_BLOCK_SHOOT := 1
const CAP_COUNT_AS_ATTACK := 2
const CAP_TAKEOVER_PHYSICS := 4
const CAP_TAKEOVER_PROCESS := 8
const CAP_FORCE_SHOOT := 16
const CAP_LOCK_ROTATION := 32
const CAP_ATTACK_TYPE := 64
const CAP_ANIM_SPEED := 128
const CAP_COOLDOWN := 256
const CAP_HIT := 512
const CAP_PASSIVE_PHYSICS := 1024
const CAP_AFTER_SHOOT := 2048
const CAP_STATS_INIT := 4096
const CAP_AIM_SYNC := 65536
const CAP_SHOOT_HOOKS := 131072

export(Array, Resource) var actions = []

# 动作实例与初始化时算好的触发参数（并行数组，避免字典键访问）
var _fengliu_actions := []
var _fengliu_first_counts := []
var _fengliu_intervals := []
var _fengliu_caps := []
var _fengliu_fired := []
var _fengliu_last_triggers := []

var _fengliu_active_actions := []
var _fengliu_active_caps := []
var _fengliu_caps_mask := 0

# 按能力位预分桶，供未激活也要跑的钩子使用
var _fengliu_hit_actions := []
var _fengliu_passive_actions := []
var _fengliu_after_shoot_actions := []
var _fengliu_stats_init_actions := []

var _fengliu_normal_attack_count := 0
var _fengliu_attack_type_overridden := false
var _fengliu_attack_range_override := 0


func _ready() -> void:
	._ready()
	_fengliu_init_actions()


func init_stats(at_wave_begin: bool = true) -> void:
	.init_stats(at_wave_begin)
	_fengliu_notify_stats_initialized()


func _fengliu_notify_stats_initialized() -> void:
	for action in _fengliu_stats_init_actions:
		action.fengliu_on_weapon_stats_initialized()


func _fengliu_init_actions() -> void:
	for action_resource in actions:
		if action_resource == null or not (action_resource is Resource):
			continue

		if not action_resource.has_method("fengliu_is_melee_action"):
			push_warning("actions contains a non-melee action: %s" % str(action_resource))
			continue

		# 每把武器使用独立的动作实例，避免多把武器共享计时与状态
		var action = action_resource.duplicate()
		if action == null:
			continue
		action.fengliu_setup(self)

		# 动作能力由 action.gd 的 _declare_caps() 决定，初始化时缓存
		var caps: int = action.fengliu_get_caps()

		_fengliu_actions.push_back(action)
		_fengliu_first_counts.push_back(action.fengliu_get_trigger_count())
		_fengliu_intervals.push_back(action.fengliu_get_trigger_interval())
		_fengliu_caps.push_back(caps)
		_fengliu_fired.push_back(false)
		_fengliu_last_triggers.push_back(-1)

		if (caps & CAP_HIT) != 0:
			_fengliu_hit_actions.push_back(action)
		if (caps & CAP_PASSIVE_PHYSICS) != 0:
			_fengliu_passive_actions.push_back(action)
		if (caps & CAP_AFTER_SHOOT) != 0:
			_fengliu_after_shoot_actions.push_back(action)
		if (caps & CAP_STATS_INIT) != 0:
			_fengliu_stats_init_actions.push_back(action)

	_fengliu_start_always_active_actions()


func _fengliu_start_always_active_actions() -> void:
	for i in range(_fengliu_actions.size()):
		if _fengliu_first_counts[i] > 0:
			continue

		_fengliu_activate(i)


# 激活动作：入激活列表并增量更新能力掩码
func _fengliu_activate(index: int) -> void:
	var action = _fengliu_actions[index]
	if action == null or not is_instance_valid(action):
		return
	if action in _fengliu_active_actions:
		return

	# 先加入激活列表，动作启动时读取的冷却/倍率才会包含自己
	_fengliu_active_actions.push_back(action)
	_fengliu_active_caps.push_back(_fengliu_caps[index])
	_fengliu_caps_mask = _fengliu_caps_mask | _fengliu_caps[index]
	action.fengliu_start()


func _fengliu_deactivate(index_in_active: int) -> void:
	_fengliu_active_actions.remove(index_in_active)
	_fengliu_active_caps.remove(index_in_active)
	_fengliu_recompute_mask()


func _fengliu_recompute_mask() -> void:
	var mask: int = 0
	for caps in _fengliu_active_caps:
		mask = mask | caps
	_fengliu_caps_mask = mask


func _physics_process(delta: float) -> void:
	if _fengliu_should_stop_actions():
		_fengliu_stop_all_actions()
		._physics_process(delta)
		return

	# 只有存在激活动作时才进这两个分支
	if not _fengliu_active_actions.empty():
		_fengliu_update_actions(delta)

	if not _fengliu_passive_actions.empty():
		_fengliu_update_passive_actions(delta)

	if (_fengliu_caps_mask & CAP_TAKEOVER_PHYSICS) != 0 and _fengliu_any_action_takes_over_physics():
		_fengliu_sync_attack_type_override()
		return

	._physics_process(delta)

	if not _fengliu_active_actions.empty():
		if (_fengliu_caps_mask & CAP_AIM_SYNC) != 0:
			_fengliu_sync_action_aim_targets()
		if (_fengliu_caps_mask & CAP_LOCK_ROTATION) != 0:
			_fengliu_apply_rotation_lock()

	_fengliu_check_action_triggers()


func _process(delta: float) -> void:
	._process(delta)

	if (_fengliu_caps_mask & CAP_TAKEOVER_PROCESS) == 0:
		return

	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_take_over_process():
			action.fengliu_process(delta)


func _fengliu_should_stop_actions() -> bool:
	if weapon_pos < 0:
		return true

	if _parent == null or not is_instance_valid(_parent):
		return true

	if "dead" in _parent and _parent.dead:
		return true

	return false


func _fengliu_update_actions(delta: float) -> void:
	var i: int = _fengliu_active_actions.size() - 1
	while i >= 0:
		var action = _fengliu_active_actions[i]
		if action == null or not is_instance_valid(action):
			_fengliu_deactivate(i)
			i -= 1
			continue

		action.fengliu_update(delta)
		if action.fengliu_is_finished():
			action.fengliu_finish()
			_fengliu_deactivate(i)
		i -= 1

	_fengliu_sync_attack_type_override()


func _fengliu_stop_all_actions() -> void:
	var i: int = _fengliu_active_actions.size() - 1
	while i >= 0:
		var action = _fengliu_active_actions[i]
		if action == null or not is_instance_valid(action):
			_fengliu_deactivate(i)
			i -= 1
			continue

		# trigger_count <= 0 表示常驻激活，停止武器时保留
		if action.fengliu_get_trigger_count() <= 0:
			i -= 1
			continue

		action.fengliu_finish()
		_fengliu_deactivate(i)
		i -= 1

	_fengliu_sync_attack_type_override()


func _fengliu_check_action_triggers() -> void:
	if _fengliu_normal_attack_count <= 0:
		return

	if _is_shooting:
		return

	if weapon_pos < 0:
		return

	if _parent == null or not is_instance_valid(_parent):
		return

	if "dead" in _parent and _parent.dead:
		return

	for i in range(_fengliu_actions.size()):
		var first_count: int = _fengliu_first_counts[i]
		if first_count <= 0:
			continue
		if _fengliu_fired[i] and not _fengliu_actions[i].fengliu_should_repeat():
			continue
		if _fengliu_normal_attack_count < first_count:
			continue

		var interval: int = _fengliu_intervals[i]
		if interval <= 0:
			interval = first_count
		if (_fengliu_normal_attack_count - first_count) % interval != 0:
			continue
		if _fengliu_last_triggers[i] == _fengliu_normal_attack_count:
			continue

		var action = _fengliu_actions[i]
		if action == null or not is_instance_valid(action):
			continue
		if action in _fengliu_active_actions:
			continue
		if not action.fengliu_can_start():
			continue

		_fengliu_last_triggers[i] = _fengliu_normal_attack_count
		if not action.fengliu_should_repeat():
			_fengliu_fired[i] = true

		_fengliu_activate(i)

	_fengliu_sync_attack_type_override()


func on_weapon_hit_something(thing_hit: Node, damage_dealt: int, hitbox: Hitbox) -> void:
	.on_weapon_hit_something(thing_hit, damage_dealt, hitbox)

	if hitbox != _hitbox:
		return

	if _fengliu_active_actions.empty() or _fengliu_hit_actions.empty():
		return

	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and action in _fengliu_hit_actions:
			action.fengliu_on_hit(thing_hit, damage_dealt)


func should_shoot() -> bool:
	if (_fengliu_caps_mask & CAP_BLOCK_SHOOT) != 0 and _fengliu_any_action_blocks_shoot():
		return false

	if (_fengliu_caps_mask & CAP_FORCE_SHOOT) != 0 and _fengliu_any_action_forces_shoot():
		if _is_shooting:
			return false

		if weapon_pos < 0:
			return false

		if _parent == null or not is_instance_valid(_parent):
			return false

		if "cleaning_up" in _parent and _parent.cleaning_up:
			return false

		return _current_cooldown <= 0

	if _fengliu_attack_range_override <= 0 or current_stats == null:
		return .should_shoot()

	var original_max_range: int = current_stats.max_range
	current_stats.max_range = _fengliu_attack_range_override
	var result: bool = .should_shoot()
	current_stats.max_range = original_max_range
	return result


func shoot() -> void:
	if (_fengliu_caps_mask & CAP_BLOCK_SHOOT) != 0 and _fengliu_any_action_blocks_shoot():
		return

	_fengliu_sync_attack_type_override()
	if _fengliu_should_count_attack():
		_fengliu_normal_attack_count += 1

	var animation_multiplier: float = _fengliu_get_animation_speed_multiplier()
	var saved_animation_speed: float = current_stats.animation_speed
	if not is_equal_approx(animation_multiplier, 1.0):
		current_stats.animation_speed = saved_animation_speed * animation_multiplier

	if (_fengliu_caps_mask & CAP_SHOOT_HOOKS) != 0:
		for action in _fengliu_active_actions:
			if action != null and is_instance_valid(action):
				action.fengliu_on_before_shoot()

	.shoot()
	_fengliu_apply_rotation_lock()

	if (_fengliu_caps_mask & CAP_SHOOT_HOOKS) != 0:
		for action in _fengliu_active_actions:
			if action != null and is_instance_valid(action):
				action.fengliu_on_after_shoot()

	if not _fengliu_after_shoot_actions.empty():
		_fengliu_call_passive_after_shoot()

	current_stats.animation_speed = saved_animation_speed


func get_next_cooldown(at_wave_begin: bool = false) -> float:
	var cooldown: float = .get_next_cooldown(at_wave_begin)
	if at_wave_begin or _fengliu_active_actions.empty():
		return cooldown

	if (_fengliu_caps_mask & CAP_COOLDOWN) == 0:
		return cooldown

	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action):
			cooldown = action.fengliu_modify_cooldown(cooldown)

	return max(1.0, cooldown)


func _fengliu_any_action_blocks_shoot() -> bool:
	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_block_shoot():
			return true
	return false


func _fengliu_any_action_forces_shoot() -> bool:
	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_force_shoot():
			return true

	return false


func _fengliu_apply_rotation_lock() -> void:
	if (_fengliu_caps_mask & CAP_LOCK_ROTATION) == 0:
		return

	for action in _fengliu_active_actions:
		if action == null or not is_instance_valid(action):
			continue

		if not action.fengliu_should_lock_rotation():
			continue

		rotation = action.fengliu_get_locked_rotation()
		return


func _fengliu_sync_action_aim_targets() -> void:
	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action):
			action.fengliu_sync_aim_target()


func fengliu_get_aim_target():
	if _targets_in_range.size() == 0 or current_stats == null:
		return null

	var nearest = Utils.get_nearest_no_max(_targets_in_range, global_position, current_stats.min_range)
	if nearest.size() == 0:
		return null

	var target = nearest[0]
	if target == null or not is_instance_valid(target):
		return null

	return target


func fengliu_get_target_direction(target) -> float:
	if target == null or not is_instance_valid(target):
		return rotation

	return (Utils.get_target_position(target, global_position) - global_position).angle()


func _fengliu_update_passive_actions(delta: float) -> void:
	for action in _fengliu_passive_actions:
		if action != null and is_instance_valid(action):
			action.fengliu_on_passive_physics_process(delta)


func _fengliu_call_passive_after_shoot() -> void:
	for action in _fengliu_after_shoot_actions:
		if action != null and is_instance_valid(action):
			action.fengliu_on_passive_after_shoot()


# 供被动动作覆盖索敌/开火判定；面板与挥击保持原射程
func fengliu_set_attack_range_override(value: int) -> void:
	_fengliu_attack_range_override = value

	if _range_shape == null or not (_range_shape.shape is CircleShape2D):
		return

	var target_radius: float = float(value) + DETECTION_RANGE
	if is_equal_approx(_range_shape.shape.radius, target_radius):
		return

	var shape = _range_shape.shape.duplicate()
	shape.radius = target_radius
	_range_shape.shape = shape


func _fengliu_any_action_takes_over_physics() -> bool:
	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_take_over_physics():
			return true
	return false


func _fengliu_any_action_takes_over_process() -> bool:
	if (_fengliu_caps_mask & CAP_TAKEOVER_PROCESS) == 0:
		return false

	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_take_over_process():
			return true
	return false


func _fengliu_should_count_attack() -> bool:
	if (_fengliu_caps_mask & CAP_COUNT_AS_ATTACK) == 0:
		return true

	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action) and not action.fengliu_should_count_as_attack():
			return false
	return true


func _fengliu_get_animation_speed_multiplier() -> float:
	if (_fengliu_caps_mask & CAP_ANIM_SPEED) == 0:
		return 1.0

	var multiplier: float = 1.0
	for action in _fengliu_active_actions:
		if action != null and is_instance_valid(action):
			multiplier *= max(0.01, action.fengliu_get_animation_speed_multiplier())
	return max(0.01, multiplier)


func _fengliu_get_attack_type_override() -> int:
	if (_fengliu_caps_mask & CAP_ATTACK_TYPE) == 0:
		return -1

	var attack_type: int = -1
	for action in _fengliu_active_actions:
		if action == null or not is_instance_valid(action):
			continue
		var action_attack_type: int = action.fengliu_get_attack_type_override()
		if action_attack_type >= 0:
			attack_type = action_attack_type
	return attack_type


func _fengliu_sync_attack_type_override() -> void:
	if stats == null:
		return

	var attack_type: int = _fengliu_get_attack_type_override()
	if attack_type >= 0:
		next_attack_type = attack_type
		_fengliu_attack_type_overridden = true
	elif _fengliu_attack_type_overridden:
		next_attack_type = stats.attack_type
		_fengliu_attack_type_overridden = false


# 供动作调用：把当前冷却压缩到“考虑动作后的冷却”，让触发后的第一下尽快开始
func fengliu_shorten_current_cooldown() -> void:
	if _is_shooting:
		return
	_current_cooldown = min(_current_cooldown, get_next_cooldown())


func fengliu_get_player():
	return _parent


func fengliu_get_weapon_stats():
	return current_stats
