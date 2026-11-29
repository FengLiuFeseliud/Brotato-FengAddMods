extends Enemy

# 战斗机：地面休息 2 秒 -> 起飞 -> 在玩家头顶连续扫射 3 秒 -> 下降 -> 休息 2 秒。
# 空中阶段由本脚本直接把近战武器里的锁定清掉，落地再放回；不改武器脚本。
# 机体不再用 _draw 绘制：贴图按普通敌人格式在 fighter_jet.tscn 的 Sprite 上引用。
# 子弹使用敌人通用的圆形子弹，靠高频率连续发射形成长串。

enum State { REST, TAKEOFF, ATTACK, LAND }

const FORMATION_GROUP = "fighter_jet_squad"

export (float) var rest_duration = 5.0
export (float) var takeoff_duration = 1.2
export (float) var fire_duration = 2.0
export (float) var landing_duration = 0.9
export (float) var fire_interval = 0.1
export (int) var bullet_speed = 320
export (float) var hover_height = 260.0
# 悬停时希望机体贴图顶部出现的屏幕高度（1080p 下 170 = 波次计时器下沿 146 下方约 24px）。
# 实际会按摄像机缩放和贴图高度换算成世界高度，保证整个机体都在计时器下方。
export (float) var hover_screen_y = 170.0
# 下落时落点与玩家的水平距离，避免从玩家头顶垂直落下。
export (float) var landing_distance = 450.0
export (float) var spread = 0.025
# 起飞阶段的目标速度：必须追上玩家，追上后才开始计算起飞时间。
export (float) var takeoff_speed = 900.0
# 悬停/下降阶段的移动速度，避免玩家跑动时战斗机掉队。
export (float) var combat_speed = 450.0
# 判定“已到达目标点”的距离，高速移动时留一点余量。
export (float) var arrival_radius = 18.0
# 多架战斗机左右排队时的横向间距。
export (float) var formation_spacing = 120.0

# 贴图默认朝右；如果你的图朝上/朝下/朝左，用这个角度偏移校正
# （朝上填 PI / 2，朝下填 -PI / 2，朝左填 PI）。
export (float) var sprite_rotation_offset = 0.0
# 炮口相对机体中心的偏移，默认在机头右侧；会跟随 Sprite 旋转。
export (Vector2) var muzzle_offset = Vector2(30, 0)

var _state = State.REST
var _state_timer = 0.0
var _phase_elapsed = 0.0
var _fire_timer = 0.0
var _shots_fired = 0
var _flight_target = Vector2.ZERO
var _takeoff_arrived = false
var _formation_slot = 0
var _saved_bonus_speed = 0.0


func _ready() -> void :
	# Unit / Enemy 的 _ready 会先于本脚本自动执行，这里只做战斗机自己的初始化。
	_state = State.REST
	_state_timer = rest_duration
	_flight_target = global_position
	$Animation/Sprite.rotation = sprite_rotation_offset
	add_to_group(FORMATION_GROUP)
	_assign_formation_slot()


func _physics_process(delta: float) -> void :
	# 注意：Godot 3 会自动调用父类 _physics_process，这里不能再手动调用，
	# 否则 Enemy 的目标刷新与 Unit 的移动会各跑两遍。
	if dead:
		return

	# 起飞阶段先追到玩家头顶，抵达之后才开始计算起飞时间。
	if _state != State.TAKEOFF or _takeoff_arrived:
		_state_timer = max(_state_timer - delta, 0.0)

	match _state:
		State.REST:
			if _state_timer <= 0.0:
				_begin_takeoff()
		State.TAKEOFF:
			_update_hover_target()
			if not _takeoff_arrived:
				if global_position.distance_to(_flight_target) <= arrival_radius:
					_takeoff_arrived = true
					_state_timer = takeoff_duration
			elif _state_timer <= 0.0:
				_begin_attack()
		State.ATTACK:
			_update_hover_target()
			_fire_timer -= delta
			if _fire_timer <= 0.0:
				_fire()
				_fire_timer = fire_interval
			if _state_timer <= 0.0:
				_begin_landing()
		State.LAND:
			_phase_elapsed += delta
			# 落点在开始下落时锁定，避免边落边追玩家导致绕圈。
			# 落地阶段同理：到达落点再休息，最多多等 1.5 秒。
			var reached_landing = _state_timer <= 0.0 and global_position.distance_to(_flight_target) <= 12.0
			if reached_landing or _phase_elapsed >= landing_duration + 1.5:
				_begin_rest()

	_update_sprite_rotation(delta)
	_fengliu_update_melee_targeting()


func _update_sprite_rotation(delta: float) -> void :
	var sprite = $Animation/Sprite
	var desired = sprite_rotation_offset
	if _state != State.REST:
		if is_instance_valid(current_target):
			desired = (current_target.global_position - global_position).angle() + sprite_rotation_offset
		elif _current_movement.length_squared() > 64.0:
			desired = _current_movement.angle() + sprite_rotation_offset
	sprite.rotation = _fengliu_turn_toward(sprite.rotation, desired, delta * 8.0)


func update_target() -> void :
	# 战斗机只追玩家，不追宠物：否则会停在宠物头顶，和“在玩家头上扫射”不符。
	var nearest_player = null
	var min_dist_squared: int = Utils.LARGE_NUMBER

	for player in players_ref:
		if not is_instance_valid(player) or player.dead:
			continue
		var dist_squared = global_position.distance_squared_to(player.global_position)
		if dist_squared < min_dist_squared:
			min_dist_squared = dist_squared
			nearest_player = player

	if nearest_player != null and nearest_player != current_target:
		if is_instance_valid(current_target) and current_target.is_connected("died", self, "_on_target_died"):
			current_target.disconnect("died", self, "_on_target_died")
		current_target = nearest_player

	if is_instance_valid(current_target) and not current_target.is_connected("died", self, "_on_target_died"):
		var _error_died = current_target.connect("died", self, "_on_target_died")

	for effect_behavior in effect_behaviors.get_children():
		effect_behavior.update_target()


func get_flight_target_position():
	if _state == State.REST:
		return null
	return _flight_target


func get_flight_movement() -> Vector2:
	if _state == State.REST:
		return Vector2.ZERO
	var to_target: Vector2 = _flight_target - global_position
	if to_target.length_squared() <= 144.0:
		return Vector2.ZERO
	return to_target.normalized()


func _begin_takeoff() -> void :
	_state = State.TAKEOFF
	# 起飞计时先置 0，等真正到达目标点后再设为 takeoff_duration。
	_state_timer = 0.0
	_takeoff_arrived = false
	_phase_elapsed = 0.0
	_fire_timer = 0.0
	_saved_bonus_speed = bonus_speed
	_fengliu_set_air_speed(takeoff_speed)
	_update_hover_target()


func _begin_attack() -> void :
	_state = State.ATTACK
	_state_timer = fire_duration
	_takeoff_arrived = false
	_fire_timer = 0.0
	_shots_fired = 0
	_fengliu_set_air_speed(combat_speed)


func _begin_landing() -> void :
	_state = State.LAND
	_state_timer = landing_duration
	_phase_elapsed = 0.0
	_update_landing_target()
	_fengliu_set_air_speed(combat_speed)


func _begin_rest() -> void :
	_state = State.REST
	_state_timer = rest_duration
	_takeoff_arrived = false
	_fengliu_restore_speed()


func _update_hover_target() -> void :
	var aim_position: Vector2 = _fengliu_get_aim_position()
	var formation_offset: Vector2 = _fengliu_get_formation_offset()
	var air_height: float = hover_height
	var canvas_scale: float = get_viewport().get_canvas_transform().get_scale().y
	if canvas_scale > 0.0:
		var sprite = $Animation/Sprite
		var half_height: float = 60.0
		if sprite.texture != null:
			half_height = sprite.texture.get_height() * abs(sprite.scale.y) * canvas_scale * 0.5
		var target_screen_center: float = hover_screen_y + half_height
		air_height = max(0.0, (Utils.project_height * 0.5 - target_screen_center) / canvas_scale)
	_flight_target = _fengliu_clamp_to_zone(aim_position + formation_offset + Vector2(0, - air_height))


func _update_landing_target() -> void :
	var aim_position: Vector2 = _fengliu_get_aim_position()
	# 下落时向玩家侧面落，避免从玩家正上方垂直穿过玩家。
	var away: Vector2 = global_position - aim_position
	away.y = 0.0
	var side: float = 0.0
	var horizontal_distance: float = abs(away.x)
	if horizontal_distance < 1.0:
		# 正上方时没有水平方向，按编队槽位固定选一侧。
		side = - 1.0 if _formation_slot % 2 == 0 else 1.0
		horizontal_distance = 0.0
	else:
		side = sign(away.x)
	# 至少离开 landing_distance，且比当前水平位置再远一点；
	# 这样不会从玩家头顶垂直落下，也不会落回玩家身上。
	var target_distance: float = max(landing_distance, horizontal_distance + landing_distance)
	var landing_position: Vector2 = aim_position + Vector2(side * target_distance, 0.0)
	_flight_target = _fengliu_clamp_to_zone(landing_position)


func _fengliu_get_aim_position() -> Vector2:
	if is_instance_valid(current_target):
		return current_target.global_position
	return global_position + Vector2(0, hover_height)


# 多架战斗机以玩家正上方为中心左右排队；只有一架时居中。
func _fengliu_get_formation_offset() -> Vector2:
	var tree = get_tree()
	if tree == null:
		return Vector2.ZERO
	var jets = []
	for node in tree.get_nodes_in_group(FORMATION_GROUP):
		if not is_instance_valid(node) or node == self:
			continue
		if "dead" in node and node.dead:
			continue
		# 地面休息的战斗机不占空中射击位置。
		if "_state" in node and int(node._state) == State.REST:
			continue
		if "_formation_slot" in node:
			jets.append(node)
	if _state != State.REST:
		jets.append(self)
	if jets.size() <= 1:
		return Vector2.ZERO
	jets.sort_custom(self, "_fengliu_sort_formation")
	var index: int = jets.find(self)
	if index < 0:
		return Vector2.ZERO
	var center_index: float = (jets.size() - 1) / 2.0
	return Vector2((index - center_index) * formation_spacing, 0)


func _fengliu_sort_formation(a, b) -> bool:
	return int(a._formation_slot) < int(b._formation_slot)


func _assign_formation_slot() -> void :
	var used_slots = {}
	var tree = get_tree()
	if tree == null:
		_formation_slot = 0
		return
	for node in tree.get_nodes_in_group(FORMATION_GROUP):
		if node == self or not is_instance_valid(node):
			continue
		if "dead" in node and node.dead:
			continue
		if "_formation_slot" in node:
			used_slots[int(node._formation_slot)] = true
	var slot := 0
	while used_slots.has(slot):
		slot += 1
	_formation_slot = slot


func _fengliu_set_air_speed(desired_total: float) -> void :
	var base_speed: float = current_stats.speed + _saved_bonus_speed
	bonus_speed = _saved_bonus_speed + max(0.0, desired_total - base_speed)


func _fengliu_restore_speed() -> void :
	bonus_speed = _saved_bonus_speed


# 空中时把本机从所有近战武器的目标列表里摘掉；落地后重新放回。
# 只操作近战武器，远程武器完全不受影响，也不改武器脚本。
func _fengliu_update_melee_targeting() -> void :
	var should_block: bool = _state != State.REST
	for player in players_ref:
		if not is_instance_valid(player):
			continue
		for weapon in player.current_weapons:
			if not is_instance_valid(weapon):
				continue
			if not (weapon.current_stats is MeleeWeaponStats):
				continue
			if should_block:
				if weapon._targets_in_range.has(self) or (weapon._current_target.size() > 0 and weapon._current_target[0] == self):
					weapon._on_Range_body_exited(self)
			elif not weapon._targets_in_range.has(self) and _fengliu_is_in_weapon_range(weapon):
				weapon._on_Range_body_entered(self)


func _fengliu_is_in_weapon_range(weapon) -> bool:
	if not (weapon is Node2D):
		return false
	if weapon._range_shape == null or weapon._range_shape.shape == null:
		return false
	if not (weapon._range_shape.shape is CircleShape2D):
		return false
	var radius: float = weapon._range_shape.shape.radius
	return global_position.distance_squared_to(weapon.global_position) <= radius * radius


func _fengliu_clamp_to_zone(target_position: Vector2) -> Vector2:
	return Vector2(
		clamp(target_position.x, _min_pos.x, _max_pos.x),
		clamp(target_position.y, _min_pos.y, _max_pos.y)
	)


func _fengliu_turn_toward(from_angle: float, to_angle: float, weight: float) -> float:
	var difference: float = wrapf(to_angle - from_angle, - PI, PI)
	return wrapf(from_angle + difference * clamp(weight, 0.0, 1.0), - PI, PI)


func _fire() -> void :
	if not is_instance_valid(current_target) or not is_instance_valid(_attack_behavior):
		return

	var sprite = $Animation/Sprite
	var muzzle: Vector2 = global_position + muzzle_offset.rotated(sprite.rotation)
	var side := - 1.0 if _shots_fired % 2 == 0 else 1.0
	muzzle += Vector2(side * 6.0, 0).rotated(sprite.rotation)

	var aim_position: Vector2 = current_target.global_position
	var shot_angle: float = (aim_position - muzzle).angle() + rand_range( - spread, spread)

	_attack_behavior.spawn_projectile(shot_angle, muzzle, bullet_speed)
	_shots_fired += 1


func take_damage(value: int, args: TakeDamageArgs) -> Array:
	# 空中阶段只屏蔽近战武器造成的伤害，远程子弹/爆炸仍然正常生效。
	# 近战武器命中时 Hitbox.from 指向武器本身；部分效果可能放在 args.from。
	if _state != State.REST and args != null:
		var source = null
		if args.hitbox != null:
			source = args.hitbox.from
		if not is_instance_valid(source):
			source = args.from
		if is_instance_valid(source):
			var source_stats = source.get("current_stats")
			if source is MeleeWeapon or source_stats is MeleeWeaponStats:
				return [0, 0, false]
	return .take_damage(value, args)


func die(args: Entity.DieArgs = Utils.default_die_args) -> void :
	remove_from_group(FORMATION_GROUP)
	.die(args)


func respawn() -> void :
	.respawn()
	_state = State.REST
	_state_timer = rest_duration
	_fire_timer = 0.0
	_shots_fired = 0
	_flight_target = global_position
	_takeoff_arrived = false
	_formation_slot = 0
	_saved_bonus_speed = 0.0
	bonus_speed = 0.0
	visible = true
	modulate = Color(1, 1, 1, 1)
	$Animation/Sprite.rotation = sprite_rotation_offset
	add_to_group(FORMATION_GROUP)
	_assign_formation_slot()
	_fengliu_update_melee_targeting()
