extends "res://entities/structures/turret/turret.gd"


var effect_fengliu_turret_prioriy_attack_highest_hp = Keys.generate_hash("fengliu_turret_prioriy_attack_highest_hp")

var _hp_current_target = false


func fengliu_init_turret_effects() -> void:
	_hp_current_target = false

	if player_index < 0:
		return

	# 优先攻击最高血量
	if RunData.get_player_effect(effect_fengliu_turret_prioriy_attack_highest_hp, player_index).size() > 0:
		_hp_current_target = true


func _ready():
	._ready()
	fengliu_init_turret_effects()


# 查找血量最高的目标
func fengliu_get_highest_hp_target(targets: Array, from: Vector2, min_distance: float = 0) -> Array:
	var dist_to_target = 0
	var best_target = [null, 99999999]
	var max_hp = -1.0

	min_distance = min_distance * min_distance

	for target in targets:
		dist_to_target = target.global_position.distance_squared_to(from)
		if dist_to_target < min_distance:
			continue

		if target.max_stats.health > max_hp:
			max_hp = target.max_stats.health
			best_target = [target, dist_to_target]

	if best_target[0] != null:
		best_target[1] = sqrt(best_target[1])
		return best_target

	return best_target


# 优先攻击最高血量
func should_shoot() -> bool:
	if _hp_current_target:
		_current_target = fengliu_get_highest_hp_target(_targets_in_range, global_position, stats.min_range)
	return .should_shoot()


# 扩展设置炮塔数据：初始化优先攻击能力
func set_data(data: Resource) -> void :
	.set_data(data)
	fengliu_init_turret_effects()


# 中继器接口
func fengliu_set_relay_attack_speed(source: Object, percent: int) -> void:
	WeaponService.fengliu_set_relay_attack_speed(self, source, percent)


func fengliu_clear_relay_attack_speed(source: Object) -> void:
	WeaponService.fengliu_clear_relay_attack_speed(self, source)


func fengliu_get_relay_attack_speed_percent() -> int:
	return WeaponService.fengliu_get_relay_attack_speed_percent(self)


func fengliu_apply_relay_attack_speed_to_cooldown(base_cooldown: int) -> int:
	return WeaponService.fengliu_apply_relay_attack_speed_to_cooldown(self, base_cooldown)


# 覆盖：攻击间隔在原版口径（炮台攻速属性）之上再叠加中继器加成
func _get_max_cooldown() -> int:
	# 先取原版口径（炮台攻速属性已生效），再叠加中继器加成
	return fengliu_apply_relay_attack_speed_to_cooldown(._get_max_cooldown())
