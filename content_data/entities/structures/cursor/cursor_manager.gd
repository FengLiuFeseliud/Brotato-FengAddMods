extends Node


# ============================================================
# 光标集中管理器
#   每帧统一推进所有光标，搜索/分配目标只在扫描节拍执行一次：
#   - 共享环绕角一次计算，每只光标只做 O(1) 取角
#   - 目标列表一次校验、一次排序，所有空闲光标共用
#   - 目标占用由活动光标状态推导，不再读写目标 meta
#   - 框选结束后的区域击杀在同一帧统一结算
# ============================================================

const MANAGER_GROUP: = "fengliu_cursor_managers"
# 光标移动速度 = 玩家当前移动速度 × 该倍率
const CURSOR_SPEED_MULTIPLIER: = 1.5
# 玩家对象没有 get_move_speed 时的兜底移动速度（像素/秒）
const CURSOR_FALLBACK_SPEED: = 250.0
# 无目标时绕玩家旋转速度
const ORBIT_SPEED: = 1.6
# 目标扫描间隔（秒）
const TARGET_SCAN_INTERVAL: = 0.1
# 每轮动态分配的目标角色
const TARGET_ROLE_NEAR: = 0
const TARGET_ROLE_FAR: = 1

var _cursors: Array = []
var _scan_timer: float = 0.0
var _pending_area_kills: Array = []


func _enter_tree() -> void:
	add_to_group(MANAGER_GROUP)
	set_physics_process(false)


func register_cursor(cursor) -> void:
	if cursor == null or _cursors.has(cursor):
		return
	_cursors.append(cursor)
	_scan_timer = 0.0
	set_physics_process(true)


func unregister_cursor(cursor) -> void:
	_cursors.erase(cursor)
	for index in range(_pending_area_kills.size() - 1, -1, -1):
		if _pending_area_kills[index][0] == cursor:
			_pending_area_kills.remove(index)
	if _cursors.empty():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var main = Utils.get_scene_node()
	var players: Array = []
	var spawner = null
	if main != null:
		if "_players" in main:
			players = main._players
		if "_entity_spawner" in main:
			spawner = main._entity_spawner

	_scan_timer -= delta
	var count: int = _cursors.size()
	var angle_step: float = TAU / float(max(1, count))
	var base_angle: float = fposmod(float(Time.get_ticks_msec()) / 1000.0 * ORBIT_SPEED, TAU)
	var player_cache: Dictionary = {}
	for index in range(count):
		var cursor = _cursors[index]
		if not is_instance_valid(cursor) or cursor.dead:
			continue

		var player = null
		var move_speed: float = CURSOR_FALLBACK_SPEED
		var player_index: int = cursor.player_index
		if player_index >= 0 and player_index < players.size():
			if not player_cache.has(player_index):
				var candidate = players[player_index]
				if is_instance_valid(candidate) and not candidate.dead:
					player = candidate
					var speed: float = CURSOR_FALLBACK_SPEED
					if candidate.has_method("get_move_speed"):
						speed = max(0.0, float(candidate.get_move_speed())) * CURSOR_SPEED_MULTIPLIER
					player_cache[player_index] = [player, speed]
				else:
					player_cache[player_index] = [null, CURSOR_FALLBACK_SPEED]
			var cached: Array = player_cache[player_index]
			player = cached[0]
			move_speed = cached[1]

		var orbit_angle: float = fposmod(base_angle + angle_step * float(index), TAU)
		cursor._manager_tick(delta, player, move_speed, orbit_angle)

	_process_area_kills(spawner)
	if _scan_timer <= 0.0:
		_scan_timer = TARGET_SCAN_INTERVAL
		_assign_targets(players, spawner)


func _process_area_kills(spawner) -> void:
	if _pending_area_kills.empty():
		return
	if spawner == null:
		_pending_area_kills.clear()
		return

	var targets: Array = []
	targets.append_array(spawner.get_all_enemies(false))
	targets.append_array(spawner.neutrals)
	for pending in _pending_area_kills:
		var cursor = pending[0]
		var rect: Rect2 = pending[1]
		if not is_instance_valid(cursor):
			continue
		for target in targets:
			if is_valid_target(target) and _is_inside_rect(rect, target.global_position):
				cursor._hit_target(target)
	_pending_area_kills.clear()


func queue_area_kill(cursor, rect: Rect2) -> void:
	_pending_area_kills.append([cursor, rect])


func _is_inside_rect(rect: Rect2, point: Vector2) -> bool:
	var rect_end: Vector2 = rect.position + rect.size
	return (
		point.x >= rect.position.x and point.x <= rect_end.x
		and point.y >= rect.position.y and point.y <= rect_end.y
	)


# 为一个扫描节拍内所有空闲光标分配目标；目标占用由活动光标的状态推导
func _assign_targets(players: Array, spawner) -> void:
	if spawner == null:
		return

	var idle_cursors: Array = []
	var claimed: Dictionary = {}
	var near_count: int = 0
	var far_count: int = 0
	var alive_count: int = 0
	for cursor in _cursors:
		if not is_instance_valid(cursor) or cursor.dead:
			continue
		alive_count += 1
		if cursor._is_idle():
			idle_cursors.append(cursor)
			continue
		var role: int = cursor._get_active_target_role()
		if role == TARGET_ROLE_NEAR:
			near_count += 1
		elif role == TARGET_ROLE_FAR:
			far_count += 1
		var active_target = cursor._get_target()
		if active_target != null and is_instance_valid(active_target):
			var active_id: int = active_target.get_instance_id()
			claimed[active_id] = int(claimed.get(active_id, 0)) + 1
	if idle_cursors.empty():
		return

	var other_alive_count: int = alive_count - 1
	var contexts: Dictionary = {}
	for cursor in idle_cursors:
		var role: int
		if other_alive_count == 0:
			role = cursor._get_solo_next_role()
		elif near_count == 0:
			role = TARGET_ROLE_NEAR
		elif far_count == 0:
			role = TARGET_ROLE_FAR
		elif near_count <= far_count:
			role = TARGET_ROLE_NEAR
		else:
			role = TARGET_ROLE_FAR

		var player_index: int = cursor.player_index
		if not contexts.has(player_index):
			contexts[player_index] = _build_target_context(players, spawner, player_index)
		var context = contexts[player_index]
		if context == null:
			continue

		var target = _take_target_for_role(context, claimed, role)
		if target == null:
			continue
		cursor._start_approach(target, role)
		var target_id: int = target.get_instance_id()
		claimed[target_id] = int(claimed.get(target_id, 0)) + 1
		if role == TARGET_ROLE_NEAR:
			near_count += 1
		else:
			far_count += 1


func _build_target_context(players: Array, spawner, player_index: int):
	if player_index < 0 or player_index >= players.size():
		return null
	var player = players[player_index]
	if not is_instance_valid(player) or player.dead:
		return null
	var origin: Vector2 = player.global_position
	var enemies: Array = _build_target_entries(spawner.get_all_enemies(false), origin)
	var neutrals: Array = _build_target_entries(spawner.neutrals, origin)
	return {
		"enemies": enemies,
		"neutrals": neutrals,
		"enemies_near": 0,
		"enemies_far": enemies.size() - 1,
		"neutrals_near": 0,
		"neutrals_far": neutrals.size() - 1
	}


func _build_target_entries(targets: Array, origin: Vector2) -> Array:
	var entries: Array = []
	for target in targets:
		if not is_valid_target(target):
			continue
		entries.append([target, origin.distance_squared_to(target.global_position)])
	entries.sort_custom(self, "_sort_target_entries")
	return entries


func _sort_target_entries(a: Array, b: Array) -> bool:
	return a[1] < b[1]


func _take_target_for_role(context: Dictionary, claimed: Dictionary, role: int):
	var target = _take_unclaimed_target(context, "enemies", role, claimed)
	if target != null:
		return target
	target = _take_unclaimed_target(context, "neutrals", role, claimed)
	if target != null:
		return target
	target = _take_fallback_target(context, "enemies", role)
	if target != null:
		return target
	return _take_fallback_target(context, "neutrals", role)


func _take_unclaimed_target(context: Dictionary, key: String, role: int, claimed: Dictionary):
	var entries: Array = context[key]
	var pointer_key: String = key + ("_near" if role == TARGET_ROLE_NEAR else "_far")
	var index: int = context[pointer_key]
	var step: int = 1 if role == TARGET_ROLE_NEAR else -1
	while index >= 0 and index < entries.size():
		var target = entries[index][0]
		if is_instance_valid(target) and not claimed.has(target.get_instance_id()):
			context[pointer_key] = index + step
			return target
		index += step
	context[pointer_key] = index
	return null


func _take_fallback_target(context: Dictionary, key: String, role: int):
	var entries: Array = context[key]
	if entries.empty():
		return null
	var index: int = 0 if role == TARGET_ROLE_NEAR else entries.size() - 1
	var target = entries[index][0]
	if is_instance_valid(target):
		return target
	return null


func is_valid_target(target) -> bool:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return false
	if not (target is Enemy or target is Neutral):
		return false
	if target.dead or target._pending_die:
		return false
	if target is Enemy and target.get_charmed_by_player_index() >= 0:
		return false
	return true
