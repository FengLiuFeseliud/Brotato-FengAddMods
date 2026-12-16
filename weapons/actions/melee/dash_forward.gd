extends "res://mods-unpacked/FengLiu-FengAddMods/weapons/actions/melee/melee_action.gd"


# ============================================================
# 通用近战动作：攻击冲刺
#   普通攻击发出后，持有者朝本次攻击方向冲刺一段距离。
#   玩家与影子 Boss 共用同一套逻辑：先找到真正持有武器的物理实体
#   （影子武器挂在 ShadowWeaponsProxy 下，_parent 只是接口代理）。
#   .tres 配置 trigger_count = 0（常驻激活），动作在物理帧推进位移；
#   位移用持有者的 test_motion 检测，受墙、洞、石头（中立单位）阻挡。
# ------------------------------------------------------------
# 可配置参数：
#   dash_distance  每次冲刺的距离（像素）
#   dash_duration  每次冲刺的持续时间（秒）
# ============================================================

export(float) var dash_distance = 160.0
export(float) var dash_duration = 0.15

var _fengliu_dash_left := 0.0
var _fengliu_dash_direction := Vector2.RIGHT
var _fengliu_dashing := false


func get_args(_player_index: int = -1) -> Array:
	return [str(int(round(dash_distance)))]


func _declare_caps() -> int:
	return CAP_AFTER_SHOOT | CAP_PASSIVE_PHYSICS


func _on_passive_after_shoot() -> void:
	if _fengliu_weapon == null or not is_instance_valid(_fengliu_weapon):
		return
	if dash_distance <= 0.0 or dash_duration <= 0.0:
		return

	_fengliu_dash_direction = Vector2.RIGHT.rotated(_fengliu_weapon.global_rotation)
	_fengliu_dash_left = dash_distance
	_fengliu_dashing = true


func _on_passive_physics_process(delta: float) -> void:
	if not _fengliu_dashing:
		return

	var holder = _fengliu_get_player()
	if holder == null or not is_instance_valid(holder) or ("dead" in holder and holder.dead):
		_fengliu_dashing = false
		return

	if delta <= 0.0:
		return

	var speed: float = dash_distance / dash_duration
	var step: float = min(_fengliu_dash_left, speed * delta)
	if step <= 0.0:
		_fengliu_dashing = false
		return

	var motion: Vector2 = _fengliu_dash_direction * step
	var result := Physics2DTestMotionResult.new()
	var saved_mask: int = holder.collision_mask
	holder.collision_mask = saved_mask | Utils.NEUTRAL_BIT | Utils.OBSTACLES_BIT
	var collided: bool = holder.test_motion(motion, true, 0.08, result)
	holder.collision_mask = saved_mask

	var moved: Vector2 = result.motion
	holder.global_position += moved
	if holder.has_method("_on_moved"):
		holder._on_moved(moved)

	_fengliu_dash_left -= moved.length()
	if collided or _fengliu_dash_left <= 0.0001:
		_fengliu_dashing = false


func _fengliu_get_player():
	if _fengliu_weapon == null or not is_instance_valid(_fengliu_weapon):
		return null

	# 影子 Boss 的武器带所有者标记，直接取影子本体
	if _fengliu_weapon.has_meta("fengliu_shadow_owner"):
		var shadow_owner = _fengliu_weapon.get_meta("fengliu_shadow_owner")
		if _fengliu_is_dash_holder(shadow_owner):
			return shadow_owner

	# 普通武器：_parent 就是玩家
	var holder = null
	if _fengliu_weapon.has_method("fengliu_get_player"):
		holder = _fengliu_weapon.fengliu_get_player()
	else:
		holder = _fengliu_weapon.get("_parent")
	if _fengliu_is_dash_holder(holder):
		return holder

	# 兜底：沿武器祖先链找最近的物理持有者
	var node = _fengliu_weapon.get_parent()
	while node != null:
		if _fengliu_is_dash_holder(node):
			return node
		node = node.get_parent()
	return null


func _fengliu_is_dash_holder(node) -> bool:
	return node != null and is_instance_valid(node) and node.has_method("test_motion")
