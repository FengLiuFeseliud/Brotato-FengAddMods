extends Node2D


# ============================================================
# 效果：环形扩散的单个材质块
#   - 按材质场景贴图原生像素尺寸显示（不缩放、不旋转；圆心左侧由控制器水平镜像）
#   - 触碰敌人时按 WeaponStats 结算伤害/暴击/缩放，口径走原版武器属性叠加
#   - 每次进入判定范围都结算伤害
#   - 命中时若攻击所属者有击退，把击退方向修正为从 AOE 中点向外
#   - 生成后 lifetime 秒自动消失；由控制器管理寿命时可被对象池复用
#   - 命中造成的实际伤害按来源武器口径计入武器伤害统计（dmg_dealt_last_wave）
#   用法：由 WeaponService 的环形扩散逻辑实例化并调用 init_material
# ============================================================

var _center: Vector2 = Vector2.ZERO
var _lifetime: float = 0.5
var _radial_direction: Vector2 = Vector2.RIGHT
var _hitbox: Hitbox = null
var _sprite: Sprite = null
var _knockback_amount: float = 0.0
var _age: float = 0.0
var _initialized: bool = false
var _controller_managed_lifetime: bool = false
var _damage_tracking_weapon = null


# 材质场景尺寸：返回 Sprite 贴图/区域的原始宽高（不乘缩放）
func get_material_size() -> Vector2:
	var sprite: Sprite = get_node_or_null("Sprite") as Sprite
	if sprite != null and sprite.texture != null:
		if sprite.region_enabled:
			return Vector2(sprite.region_rect.size.x, sprite.region_rect.size.y)
		return Vector2(
			float(sprite.texture.get_width()),
			float(sprite.texture.get_height())
		)
	return Vector2(96.0, 128.0)


# 初始化材质：中点、寿命、朝外方向、已叠加玩家属性的武器属性、攻击来源
func init_material(p_center: Vector2, p_lifetime: float, p_direction: Vector2, p_stats: WeaponStats, p_from: Object, p_tracking_key_hash: int = Keys.empty_hash) -> void :
	var stats: WeaponStats = p_stats
	if stats == null:
		stats = WeaponStats.new()
	var hitbox_args: Hitbox.HitboxArgs = Hitbox.HitboxArgs.new()
	hitbox_args.set_from_weapon_stats(stats)
	init_material_with_args(p_center, p_lifetime, p_direction, stats, p_from, p_tracking_key_hash, hitbox_args)


# 控制器已构建共享 HitboxArgs 时走这里，避免每块材质重复分配
func init_material_with_args(p_center: Vector2, p_lifetime: float, p_direction: Vector2, p_stats: WeaponStats, p_from: Object, p_tracking_key_hash: int, hitbox_args: Hitbox.HitboxArgs) -> void :
	_initialized = true
	_center = p_center
	_lifetime = max(0.01, p_lifetime)
	_radial_direction = p_direction.normalized() if p_direction.length_squared() > 0.0 else Vector2.RIGHT
	_age = 0.0

	_hitbox = get_node_or_null("Hitbox") as Hitbox
	var stats: WeaponStats = p_stats
	if stats == null:
		stats = WeaponStats.new()
	if _hitbox == null:
		push_error("RingSpreadMaterial: 场景缺少 Hitbox 节点（Area2D + overlap/hitbox.gd）")
	else:
		_hitbox.from = p_from
		_hitbox.damage_tracking_key_hash = p_tracking_key_hash

		if hitbox_args == null:
			hitbox_args = Hitbox.HitboxArgs.new()
			hitbox_args.set_from_weapon_stats(stats)
		_hitbox.set_damage(int(round(float(stats.damage))), hitbox_args)

		_knockback_amount = stats.knockback
		if _knockback_amount > 0.0:
			_hitbox.set_knockback(_radial_direction, _knockback_amount, stats.knockback_piercing)
		else:
			_hitbox.set_knockback(Vector2.ZERO, 0.0, stats.knockback_piercing)

		if not _hitbox.is_connected("hit_something", self, "_on_Hitbox_hit_something"):
			var connect_error: int = _hitbox.connect("hit_something", self, "_on_Hitbox_hit_something")
			if connect_error != OK:
				push_error("RingSpreadMaterial: 连接 Hitbox.hit_something 失败，错误码 %s" % str(connect_error))

	_apply_visibility()
	if is_inside_tree() and not _controller_managed_lifetime:
		set_process(true)


# 控制器统一管理寿命时，停用材质自身的 _process（可复用节点也能直接重置）
func use_controller_lifetime() -> void :
	_controller_managed_lifetime = true
	set_process(false)


# 绑定伤害归属的武器；之后命中时把实际伤害计入该武器统计
func set_damage_tracking_weapon(p_weapon: Object) -> void :
	_damage_tracking_weapon = p_weapon


# 归还对象池前清理引用与变换，便于下次直接复用
func prepare_for_pool() -> void :
	_controller_managed_lifetime = false
	_initialized = false
	_age = 0.0
	_center = Vector2.ZERO
	_radial_direction = Vector2.RIGHT
	_knockback_amount = 0.0
	_damage_tracking_weapon = null
	if _hitbox != null:
		_hitbox.from = null
		_hitbox.damage_tracking_key_hash = Keys.empty_hash
		_hitbox.ignored_objects.clear()
		_hitbox.effects.clear()
		_hitbox.scaling_stats = []
		_hitbox.burning_data = null
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2.ONE
	set_process(false)


func _ready() -> void :
	# 控制器在入树前调用 init_material 时会自行刷新透明度；独立挂载且未初始化时保持原行为
	if not _initialized:
		_apply_visibility()
	# 未初始化前不空转寿命计时；若 init_material 在入树后调用会重新开启
	set_process(_initialized and not _controller_managed_lifetime)


# 材质透明度跟随游戏设置里的特效透明度（ProgressData.settings.explosion_opacity）
func _apply_visibility() -> void :
	if _sprite == null:
		_sprite = get_node_or_null("Sprite") as Sprite
	if _sprite != null:
		_sprite.modulate.a = ProgressData.settings.explosion_opacity


func _process(delta: float) -> void :
	if _controller_managed_lifetime:
		return
	_age += delta
	if _age >= _lifetime:
		set_process(false)
		queue_free()


# Hitbox 命中回调：伤害/暴击/击退仍走原版链路；这里把实际伤害计入来源武器统计，并修正击退方向为径向
func _on_Hitbox_hit_something(thing_hit: Node, damage_dealt: int) -> void :
	if damage_dealt > 0 and is_instance_valid(_damage_tracking_weapon) and _damage_tracking_weapon.has_method("fengliu_track_damage_dealt"):
		_damage_tracking_weapon.fengliu_track_damage_dealt(damage_dealt)

	if _knockback_amount <= 0.0 or not is_instance_valid(thing_hit):
		return

	var outward: Vector2 = thing_hit.global_position - _center
	if outward.length_squared() <= 0.000001:
		outward = _radial_direction
	else:
		outward = outward.normalized()

	# 存活敌人：unit.take_damage 已算好 knockback_vector，这里只改方向、保留长度
	var current_knockback = thing_hit.get("knockback_vector")
	if typeof(current_knockback) == TYPE_VECTOR2 and current_knockback.length_squared() > 0.0:
		thing_hit.set("knockback_vector", outward * current_knockback.length())

	# 这次命中导致死亡时：die 被 call_deferred 排队，die() 会用 _die_args_unit.knockback_vector
	# 覆盖击退向量，所以死亡击退也必须一起改成径向
	var current_health = thing_hit.get("health")
	if current_health != null and current_health <= 0:
		var die_args = thing_hit.get("_die_args_unit")
		if die_args != null:
			var die_knockback = die_args.knockback_vector
			if typeof(die_knockback) == TYPE_VECTOR2 and die_knockback.length_squared() > 0.0:
				die_args.knockback_vector = outward * die_knockback.length()
