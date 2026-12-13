extends Reference


# ============================================================
# 通用动作调度器
#   供远程武器、建造者炮塔、蓝鲸共用。
#   只管理动作实例、普通攻击计数、触发条件与激活动作生命周期；
#   不生成子弹、不播动画、不处理投射物命中，宿主通过公开方法读数。
#   动作能力来自 action.gd 的 _declare_caps()，激活/结束时增量并入 _caps_mask。
# ------------------------------------------------------------
# 宿主要求：
#   - 动作资源实现 fengliu_is_ranged_action() 与 fengliu_setup(host)
#   - 普通攻击后调用 register_normal_attack()
#   - 合适时机调用 check_triggers() / update(delta)
# ============================================================

const PROJECTILE_ACTION_SNAPSHOT_META := "fengliu_action_snapshot"

# 能力位，与 action.gd 同值
const CAP_BLOCK_SHOOT := 1
const CAP_COUNT_AS_ATTACK := 2
const CAP_TAKEOVER_PHYSICS := 4
const CAP_TAKEOVER_PROCESS := 8
const CAP_ANIM_SPEED := 128
const CAP_COOLDOWN := 256
const CAP_TAKEOVER_SHOOT := 8192
const CAP_ALWAYS_ACTIVE := 32768

# 动作实例与预计算的触发参数（并行数组，按下标访问）
var _actions: Array = []
var _first_counts: Array = []
var _intervals: Array = []
var _repeats: Array = []
var _fired: Array = []
var _last_triggers: Array = []
var _caps: Array = []

var _active_actions: Array = []
var _active_caps: Array = []
var _caps_mask: int = 0

var _normal_attack_count: int = 0


# 清空状态并建立动作实例；trigger_count <= 0 的动作立即常驻激活
func setup(host, action_resources) -> void:
	reset()
	if action_resources == null or not (action_resources is Array):
		return

	for action_resource in action_resources:
		if action_resource == null or not is_instance_valid(action_resource):
			continue
		if not action_resource.has_method("fengliu_is_ranged_action"):
			continue

		# 每个宿主使用独立动作实例，避免共享计时与状态
		var action = action_resource.duplicate()
		if action == null:
			continue

		action.fengliu_setup(host)

		var caps: int = action.fengliu_get_caps()

		_actions.push_back(action)
		_first_counts.push_back(action.fengliu_get_trigger_count())
		_intervals.push_back(action.fengliu_get_trigger_interval())
		_repeats.push_back(action.fengliu_should_repeat())
		_fired.push_back(false)
		_last_triggers.push_back(-1)
		_caps.push_back(caps)

	_start_always_active_actions()


# 结束所有激活动作并清空数组
func reset() -> void:
	for action in _active_actions:
		if action != null and is_instance_valid(action):
			action.fengliu_finish()

	_active_actions.clear()
	_active_caps.clear()
	_caps_mask = 0
	_actions.clear()
	_first_counts.clear()
	_intervals.clear()
	_repeats.clear()
	_fired.clear()
	_last_triggers.clear()
	_caps.clear()
	_normal_attack_count = 0


# 激活所有触发次数为 0 的动作
func _start_always_active_actions() -> void:
	for i in range(_actions.size()):
		if _first_counts[i] > 0:
			continue

		_activate(i)


# 激活一个动作：入激活列表并并入能力掩码
func _activate(index: int) -> void:
	var action = _actions[index]
	if action == null or not is_instance_valid(action):
		return

	_active_actions.push_back(action)
	_active_caps.push_back(_caps[index])
	_caps_mask = _caps_mask | _caps[index]
	action.fengliu_start()


# 移出激活列表并重算掩码
func _deactivate(index_in_active: int) -> void:
	_active_actions.remove(index_in_active)
	_active_caps.remove(index_in_active)
	_recompute_mask()


# 按激活动作的能力重新合并掩码
func _recompute_mask() -> void:
	var mask: int = 0
	for caps in _active_caps:
		mask = mask | caps
	_caps_mask = mask


# 记录一次普通攻击
func register_normal_attack() -> void:
	_normal_attack_count += 1


# 当前普通攻击计数
func get_normal_attack_count() -> int:
	return _normal_attack_count


# 按首次触发次数与 trigger_interval 决定是否激活动作
func check_triggers() -> void:
	if _normal_attack_count <= 0:
		return

	for i in range(_actions.size()):
		var first_count: int = _first_counts[i]
		if first_count <= 0:
			continue
		if _fired[i] and not _repeats[i]:
			continue
		if _normal_attack_count < first_count:
			continue

		var interval: int = _intervals[i]
		if interval <= 0:
			interval = first_count
		if (_normal_attack_count - first_count) % interval != 0:
			continue
		if _last_triggers[i] == _normal_attack_count:
			continue

		var action = _actions[i]
		if action == null or not is_instance_valid(action):
			continue
		if action in _active_actions:
			continue
		if not action.fengliu_can_start():
			continue

		_last_triggers[i] = _normal_attack_count
		if not _repeats[i]:
			_fired[i] = true

		_activate(i)


# 当前激活动作的能力掩码
func get_active_caps_mask() -> int:
	return _caps_mask


# 是否有激活动作声明了该能力
func has_cap(cap: int) -> bool:
	return (_caps_mask & cap) != 0


# 可接管开火的动作列表
func get_takeover_actions() -> Array:
	var result: Array = []
	if not has_cap(CAP_TAKEOVER_SHOOT):
		return result

	for i in range(_active_actions.size()):
		var action = _active_actions[i]
		if action == null or not is_instance_valid(action):
			continue
		if action.fengliu_should_take_over_shoot():
			result.push_back(action)
	return result


# 第一个可接管开火的动作
func get_takeover_action():
	if not has_cap(CAP_TAKEOVER_SHOOT):
		return null

	for action in _active_actions:
		if action == null or not is_instance_valid(action):
			continue
		if action.fengliu_should_take_over_shoot():
			return action
	return null


# 接管开火完成：结束该动作并移出激活列表
func finish_takeover(action) -> void:
	if action == null or not is_instance_valid(action):
		return

	action.fengliu_finish()
	var index: int = _active_actions.find(action)
	if index >= 0:
		_deactivate(index)


# 当前是否有动作禁止普通攻击
func should_block_shoot() -> bool:
	if not has_cap(CAP_BLOCK_SHOOT):
		return false

	for action in _active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_block_shoot():
			return true
	return false


# 本次攻击是否计入触发次数
func should_count_attack() -> bool:
	if not has_cap(CAP_COUNT_AS_ATTACK):
		return true

	for action in _active_actions:
		if action != null and is_instance_valid(action) and not action.fengliu_should_count_as_attack():
			return false
	return true


# 叠加动画速度倍率
func get_animation_speed_multiplier() -> float:
	if not has_cap(CAP_ANIM_SPEED):
		return 1.0

	var multiplier: float = 1.0
	for action in _active_actions:
		if action != null and is_instance_valid(action):
			multiplier *= max(0.01, action.fengliu_get_animation_speed_multiplier())
	return max(0.01, multiplier)


# 叠加冷却修正
func modify_cooldown(base_cooldown: float) -> float:
	if not has_cap(CAP_COOLDOWN):
		return base_cooldown

	var cooldown: float = base_cooldown
	for action in _active_actions:
		if action != null and is_instance_valid(action):
			cooldown = action.fengliu_modify_cooldown(cooldown)
	return cooldown


# 是否有动作接管武器物理帧
func any_action_takes_over_physics() -> bool:
	if not has_cap(CAP_TAKEOVER_PHYSICS):
		return false

	for action in _active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_take_over_physics():
			return true
	return false


# 是否有动作接管武器空闲帧
func any_action_takes_over_process() -> bool:
	if not has_cap(CAP_TAKEOVER_PROCESS):
		return false

	for action in _active_actions:
		if action != null and is_instance_valid(action) and action.fengliu_should_take_over_process():
			return true
	return false


# 停止触发动作；常驻动作默认保留
func stop_all(keep_always_active: bool = true) -> void:
	var i: int = _active_actions.size() - 1
	while i >= 0:
		var action = _active_actions[i]
		if action == null or not is_instance_valid(action):
			_deactivate(i)
			i -= 1
			continue

		if keep_always_active and (_active_caps[i] & CAP_ALWAYS_ACTIVE) != 0:
			i -= 1
			continue

		action.fengliu_finish()
		_deactivate(i)
		i -= 1


# 把发射时的激活动作快照存到投射物上
func store_actions_on_projectile(projectile, actions: Array) -> void:
	if projectile == null or not is_instance_valid(projectile):
		return
	projectile.set_meta(PROJECTILE_ACTION_SNAPSHOT_META, actions.duplicate())


# 读回投射物上的动作快照
func get_actions_from_projectile(projectile) -> Array:
	if projectile == null or not is_instance_valid(projectile):
		return []
	if not projectile.has_meta(PROJECTILE_ACTION_SNAPSHOT_META):
		return []

	var actions = projectile.get_meta(PROJECTILE_ACTION_SNAPSHOT_META)
	return actions if actions is Array else []


# 每帧更新激活动作，结束后自动移出
func update(delta: float) -> void:
	if _active_actions.empty():
		return

	var i: int = _active_actions.size() - 1
	while i >= 0:
		var action = _active_actions[i]
		if action == null or not is_instance_valid(action):
			_deactivate(i)
			i -= 1
			continue

		action.fengliu_update(delta)
		if action.fengliu_is_finished():
			action.fengliu_finish()
			_deactivate(i)
		i -= 1


# 当前激活动作副本
func get_active_actions() -> Array:
	return _active_actions.duplicate()
