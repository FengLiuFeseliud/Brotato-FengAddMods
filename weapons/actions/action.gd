extends Resource


# ============================================================
# 通用武器动作基类
#   动作资源本身是 .tres，脚本挂在资源上；武器场景通过 actions 数组直接引用动作。
#   子类实现自己用得到的 _ 前缀核心钩子，并在 _declare_caps() 里声明能力位。
#   宿主按能力位决定调用哪些钩子，热路径只有整数与运算。
# ------------------------------------------------------------
# 可配置参数：
#   trigger_count            第几次攻击首次触发；<= 0 表示初始化即常驻激活
#   trigger_interval         首次触发后每隔多少次再次触发（repeat=true；常驻激活时无效）
#   repeat                   是否重复触发（false = 仅首次）
#   action_id                动作标识（调试/识别用）
#   action_name              动作翻译键
#   block_normal_shoot       激活时是否禁止普通攻击
#   count_as_normal_attack   激活时自身攻击是否计入触发次数
# ============================================================

# ---------------- 能力位掩码 ----------------
# 动作在 _declare_caps() 里返回这些位的组合；宿主只做整数与运算。
# 声明错了不会崩，只会让宿主少调用一次可选钩子，因此声明可以保守（多声明无害）。
const CAP_NONE := 0
const CAP_BLOCK_SHOOT := 1  # 激活时可能需要禁止普通攻击
const CAP_COUNT_AS_ATTACK := 2  # 激活时自身攻击可能不计入触发次数
const CAP_TAKEOVER_PHYSICS := 4  # 激活时可能接管武器物理帧
const CAP_TAKEOVER_PROCESS := 8  # 激活时可能接管武器空闲帧
const CAP_FORCE_SHOOT := 16  # 激活时可能强制开火
const CAP_LOCK_ROTATION := 32  # 激活时可能锁定朝向
const CAP_ATTACK_TYPE := 64  # 提供攻击类型覆写（戳刺/横扫）
const CAP_ANIM_SPEED := 128  # 修改动画速度倍率
const CAP_COOLDOWN := 256  # 修改武器冷却
const CAP_HIT := 512  # 需要本体命中回调
const CAP_PASSIVE_PHYSICS := 1024  # 未激活时也要每物理帧回调
const CAP_AFTER_SHOOT := 2048  # 未激活时也要在普通攻击后回调
const CAP_STATS_INIT := 4096  # 武器属性重建后要回调
const CAP_TAKEOVER_SHOOT := 8192  # 可能接管远程开火（远程动作）
const CAP_PROJECTILE := 16384  # 需要投射物发射/命中回调
# 由 trigger_count 推导，不由子类声明
const CAP_ALWAYS_ACTIVE := 32768

export(int) var trigger_count
export(int) var trigger_interval
export(bool) var repeat
export(String) var action_id
export(String) var action_name
export(bool) var block_normal_shoot
export(bool) var count_as_normal_attack

var _fengliu_weapon = null
var _fengliu_active := false
var _fengliu_caps := 0


# 供武器类用鸭子类型识别“这是一个武器动作”
func fengliu_is_action() -> bool:
	return true


# 子类覆写：声明本动作用到的能力位（见上方 CAP_* 常量）
func _declare_caps() -> int:
	return CAP_NONE


# 能力位掩码（setup 后有效）；宿主用它替代每帧布尔探针
func fengliu_get_caps() -> int:
	return _fengliu_caps


# 武器初始化时调用，把动作实例绑定到武器
func fengliu_setup(weapon) -> void:
	_fengliu_weapon = weapon
	_fengliu_active = false
	_fengliu_caps = _declare_caps()
	# 常驻位由基类按 trigger_count 追加，子类不声明
	if trigger_count <= 0:
		_fengliu_caps = _fengliu_caps | CAP_ALWAYS_ACTIVE
	_on_setup(weapon)


func fengliu_get_trigger_count() -> int:
	return trigger_count


func fengliu_get_trigger_interval() -> int:
	if trigger_interval <= 0:
		return trigger_count

	return trigger_interval


func get_args(_player_index: int = -1) -> Array:
	return [str(trigger_count)]


func fengliu_should_repeat() -> bool:
	return repeat


# ---------------- 生命周期 ----------------
# 默认同一个动作不允许在激活期间重复启动；子类可覆写 _can_start
func fengliu_can_start() -> bool:
	return _can_start()


func fengliu_start() -> void:
	_fengliu_active = true
	_on_start()


func fengliu_update(delta: float) -> void:
	_on_update(delta)


func fengliu_is_active() -> bool:
	return _fengliu_active


func fengliu_is_finished() -> bool:
	return _is_finished()


func fengliu_finish() -> void:
	if not _fengliu_active:
		return

	_fengliu_active = false
	fengliu_on_finish()


func fengliu_on_finish() -> void:
	_on_finish()


# ---------------- 动态钩子 ----------------
# 以下钩子由武器类在对应时机调用，默认不改变武器行为。
func fengliu_should_block_shoot() -> bool:
	return _should_block_shoot()


func fengliu_should_count_as_attack() -> bool:
	return _should_count_as_attack()


func fengliu_should_take_over_physics() -> bool:
	return _should_take_over_physics()


func fengliu_should_take_over_process() -> bool:
	return _should_take_over_process()


func fengliu_should_force_shoot() -> bool:
	return _should_force_shoot()


func fengliu_should_lock_rotation() -> bool:
	return _should_lock_rotation()


func fengliu_get_locked_rotation() -> float:
	return _get_locked_rotation()


func fengliu_sync_aim_target() -> void:
	_sync_aim_target()


func fengliu_process(delta: float) -> void:
	_on_process(delta)


func fengliu_get_attack_type_override() -> int:
	return _get_attack_type_override()


func fengliu_get_animation_speed_multiplier() -> float:
	return _get_animation_speed_multiplier()


func fengliu_modify_cooldown(base_cooldown: float) -> float:
	return _modify_cooldown(base_cooldown)


func fengliu_on_before_shoot() -> void:
	_on_before_shoot()


func fengliu_on_after_shoot() -> void:
	_on_after_shoot()


func fengliu_on_passive_after_shoot() -> void:
	_on_passive_after_shoot()


func fengliu_on_passive_physics_process(delta: float) -> void:
	_on_passive_physics_process(delta)


func fengliu_on_weapon_stats_initialized() -> void:
	_on_weapon_stats_initialized()


func fengliu_on_hit(thing_hit, damage_dealt: int) -> void:
	_on_hit(thing_hit, damage_dealt)


# ---------------- 迁移入口：动作只写这些 ----------------
func _on_setup(_host) -> void:
	pass


func _can_start() -> bool:
	return not _fengliu_active


func _on_start() -> void:
	pass


func _on_update(_delta: float) -> void:
	pass


func _is_finished() -> bool:
	return false


func _on_finish() -> void:
	pass


func _should_block_shoot() -> bool:
	if not _fengliu_active:
		return false

	return block_normal_shoot


func _should_count_as_attack() -> bool:
	if not _fengliu_active:
		return true

	return count_as_normal_attack


func _should_take_over_physics() -> bool:
	return false


func _should_take_over_process() -> bool:
	return false


func _should_force_shoot() -> bool:
	return false


func _should_lock_rotation() -> bool:
	return false


func _get_locked_rotation() -> float:
	return 0.0


func _sync_aim_target() -> void:
	pass


func _on_process(_delta: float) -> void:
	pass


func _get_attack_type_override() -> int:
	return -1


func _get_animation_speed_multiplier() -> float:
	return 1.0


func _modify_cooldown(base_cooldown: float) -> float:
	return base_cooldown


func _on_before_shoot() -> void:
	pass


func _on_after_shoot() -> void:
	pass


func _on_passive_after_shoot() -> void:
	pass


func _on_passive_physics_process(_delta: float) -> void:
	pass


func _on_weapon_stats_initialized() -> void:
	pass


func _on_hit(_thing_hit, _damage_dealt: int) -> void:
	pass
