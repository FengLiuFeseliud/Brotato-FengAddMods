class_name Cursor
extends Structure


# ============================================================
# 构筑物：光标
#   每只光标只保存自身状态、选框与命中判定；共享的环绕相位、目标扫描/分配、
#   目标占用和区域击杀由 CursorManager 统一处理。
#
#   无目标：回到玩家身边，多只光标按序号均匀分布在环绕轨道上，
#           绕玩家缓慢环绕等待，光标图标保持固定朝向（彼此不重叠）。
#   有目标：每轮动态分配“最近 / 最远”角色，至少一只找最近、一只找最远，其余交替；
#           最近角色锁定最近的未锁定目标，最远角色锁定最远的未锁定目标（敌人优先，
#           无空闲敌人再找中立生物）。目标不足时，多个光标可以同时锁定并攻击同一目标。
#   有目标后：以玩家移动速度的 1.5 倍追到目标位置。远处角色以目标位置为正方形上角，
#           按目标水平移动方向选左上/右上角，向下拖到对向下角；近处角色以目标位置为
#           正方形下角，按同一水平规则选左下/右下角，向上拖到对向上角。框出边长
#           stats.max_range 的 Windows 式正方形选框。
#   框选结束后停留片刻（期间切换为等待贴图），普通伤害与工程学倍率直接取
#   stats（cursor_stats.tres），秒杀概率取生成该光标的 effect_cursor 资源的
#   one_shot_chance 参数；对框内所有敌人与中立生物造成原版构筑物普通伤害，
#   并触发原版秒杀判定（秒杀成功时原版流程不会再额外结算一次普通伤害）。
#   框选 + 等待总时长由 stats.cooldown 换算，同时受构筑物攻速和中继器攻速影响。
# ============================================================

enum State { IDLE, APPROACH, SWEEP, WAIT }

# 框选阶段在总时长中的占比，剩余为等待时间
const SWEEP_PORTION: = 2.0 / 3.0
# 无目标时绕玩家旋转的半径
const ORBIT_RADIUS: = 76.0
# 追到目标多近时开始框选（像素）
const APPROACH_STOP_DISTANCE: = 12.0
# 原版“构筑物描边”设置下高亮描边的透明度（与 Turret.update_highlight 一致）
const HIGHLIGHT_OUTLINE_ALPHA: = 0.5
# 每轮动态分配的目标角色
const TARGET_ROLE_NEAR: = 0
const TARGET_ROLE_FAR: = 1
# 集中管理器脚本
const CURSOR_MANAGER_SCRIPT = preload("res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/structures/cursor/cursor_manager.gd")
# 视觉贴图仍从原 tscn 读取，避免在脚本中直接引用 png
const CURSOR_SPRITE_SCENE = preload("res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/structures/cursor/cursor_sprite.tscn")
const WAIT_SPRITE_SCENE = preload("res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/structures/cursor/cursor_wait_sprite.tscn")

# 框选区配色（贴近 Windows 拖拽选框的半透明蓝底 + 亮蓝细边）
const SELECTION_FILL_COLOR: = Color(0.2, 0.45, 0.9, 0.28)
const SELECTION_BORDER_COLOR: = Color(0.55, 0.75, 1.0, 0.95)
const SELECTION_BORDER_WIDTH: = 2.0

# 原版秒杀音效/粒子（沿用原版 Vorpal Sword）
const ONE_SHOT_SOUND: = preload("res://weapons/melee/vorpal_sword/vorpal_one_shot.mp3")
const ONE_SHOT_PARTICLES: = preload("res://weapons/melee/vorpal_sword/OneShotParticles.tscn")

onready var _hitbox: Hitbox = $Hitbox

var _state: int = State.IDLE
var _target: Node2D = null
# 生成该光标的 effect_cursor 资源（秒杀概率读取它的 one_shot_chance 导出字段）
var _cursor_effect: Resource = null
# 接近途中记住的最近一次非零移动方向
var _target_last_direction: Vector2 = Vector2.ZERO
# 本轮目标角色（最近 / 最远）与单光标时下一轮交替使用的角色
var _target_role: int = TARGET_ROLE_NEAR
var _solo_next_role: int = TARGET_ROLE_NEAR
# 框选锚点（目标位置，轴对齐正方形的起点角）与进度
var _sweep_anchor: Vector2 = Vector2.ZERO
# 选框从起点角向对向角拖动：x 按目标水平移动方向决定；y +1 = 从上往下（远目标），-1 = 从下往上（近目标）
var _sweep_direction: Vector2 = Vector2.ONE
var _sweep_elapsed: float = 0.0
var _sweep_progress: float = 0.0
var _wait_elapsed: float = 0.0
# 当前区域边长（运行时取 stats.max_range）
var _area_size: float = 0.0
# 框选与等待时长（秒，运行时按 stats.cooldown 与构筑物攻速换算）
var _sweep_duration: float = 0.0
var _wait_duration: float = 0.0
# 集中管理器
var _cursor_manager = null
# 光标是否应在场上显示（玩家死亡/暂时不可用时隐藏）
var _cursor_visible: bool = true
# 正常 / 等待阶段的贴图（从对应视觉 tscn 中读取）
var _cursor_texture: Texture = null
var _wait_texture: Texture = null


func _ready() -> void:
	_load_visual_textures()
	._ready()
	_stop_idle_animation()
	_cursor_manager = _get_or_create_manager()
	if _cursor_manager != null:
		_cursor_manager.register_cursor(self)
	_reset_to_idle()
	_connect_turret_highlighting_signal()
	update_highlight()


func _exit_tree() -> void:
	if is_instance_valid(_cursor_manager):
		_cursor_manager.unregister_cursor(self)


func respawn() -> void:
	.respawn()
	_stop_idle_animation()
	_set_cursor_visible(true)
	_setup_attack_stats()
	_refresh_timings()
	_reset_to_idle()
	update_highlight()


# 新生成时：刷新尺寸/时长，准备好原版伤害与秒杀用命中判定
func set_data(data: Resource) -> void:
	.set_data(data)
	_cursor_effect = data
	_set_cursor_visible(true)
	_setup_attack_stats()
	_refresh_timings()
	_reset_to_idle()
	update_highlight()


func die(args: Entity.DieArgs = Utils.default_die_args) -> void:
	_set_cursor_visible(false)
	_reset_to_idle()
	.die(args)


func _refresh_timings() -> void:
	_area_size = 0.0
	_sweep_duration = 0.0
	_wait_duration = 0.0
	if stats == null:
		return

	_area_size = max(1.0, float(stats.max_range))
	var total_ticks: int = WeaponService.apply_structure_attack_speed_effects(int(stats.cooldown), player_index)
	total_ticks = fengliu_apply_relay_attack_speed_to_cooldown(total_ticks)

	var total_duration: float = max(2.0, float(total_ticks)) / 60.0
	_sweep_duration = total_duration * SWEEP_PORTION
	_wait_duration = total_duration - _sweep_duration


# 普通伤害沿用原版构筑物数值初始化与炮台/投射物 Hitbox 接口；
# 秒杀概率由运行时 OneShotOnHitEffect 交给原版 take_damage 判定。
func _setup_attack_stats() -> void:
	if stats == null or not is_instance_valid(_hitbox):
		return

	var hitbox_args: = Hitbox.HitboxArgs.new()
	hitbox_args.set_from_weapon_stats(stats)
	_hitbox.set_damage(max(1, int(stats.damage)), hitbox_args)
	_hitbox.from = self
	_hitbox.effect_scale = stats.effect_scale
	_hitbox.damage_tracking_key_hash = Keys.empty_hash

	if _cursor_effect == null:
		_hitbox.effects = []
		return

	var one_shot_effect: = OneShotOnHitEffect.new()
	one_shot_effect.value = int(clamp(float(_cursor_effect.one_shot_chance), 0.0, 100.0))
	one_shot_effect.sound_one_shot = ONE_SHOT_SOUND
	one_shot_effect.particles_one_shot = ONE_SHOT_PARTICLES
	_hitbox.effects = [one_shot_effect]


# 由 CursorManager 每物理帧调用一次
func _manager_tick(delta: float, player, move_speed: float, orbit_angle: float) -> void:
	if dead or stats == null:
		return
	if player == null:
		_set_cursor_visible(false)
		if _state != State.IDLE or _target != null:
			_reset_to_idle()
		return
	if not _cursor_visible:
		_set_cursor_visible(true)

	match _state:
		State.IDLE:
			_process_idle(delta, player, move_speed, orbit_angle)
		State.APPROACH:
			_process_approach(delta, player, move_speed)
		State.SWEEP:
			_process_sweep(delta)
		State.WAIT:
			_process_wait(delta)


func _process_idle(delta: float, player, move_speed: float, orbit_angle: float) -> void:
	var orbit_position: Vector2 = player.global_position + Vector2(cos(orbit_angle), sin(orbit_angle)) * ORBIT_RADIUS
	global_position = global_position.move_toward(orbit_position, move_speed * delta)


func _process_approach(delta: float, player, move_speed: float) -> void:
	if not _cursor_manager.is_valid_target(_target):
		_reset_to_idle()
		return

	var target_position: Vector2 = _target.global_position
	var distance: float = global_position.distance_to(target_position)
	var current_direction: Vector2 = _get_current_movement_direction(_target)
	if current_direction != Vector2.ZERO:
		_target_last_direction = current_direction

	var step: float = move_speed * delta
	if distance <= max(APPROACH_STOP_DISTANCE, step):
		global_position = target_position
		_begin_sweep(player)
		return

	global_position = global_position.move_toward(target_position, step)


func _begin_sweep(player) -> void:
	if not _cursor_manager.is_valid_target(_target):
		_reset_to_idle()
		return

	var direction: Vector2 = _get_current_movement_direction(_target)
	if direction == Vector2.ZERO:
		direction = _target_last_direction
	if direction == Vector2.ZERO:
		direction = _get_fallback_direction(_target, player)

	# 目标位置是正方形起点角；目标水平移动方向决定左上/右上（近目标为左下/右下）。
	# 远目标从上往下拉，近目标从下往上拉。
	var horizontal: float = direction.x
	if abs(horizontal) <= 0.0001:
		horizontal = _get_fallback_direction(_target, player).x
	_sweep_direction = Vector2(
		-1.0 if horizontal < 0.0 else 1.0,
		-1.0 if _target_role == TARGET_ROLE_NEAR else 1.0
	)
	_sweep_anchor = _target.global_position
	_sweep_elapsed = 0.0
	_sweep_progress = 0.0

	global_position = _sweep_anchor
	_state = State.SWEEP
	update()


func _process_sweep(delta: float) -> void:
	_sweep_elapsed += delta
	_sweep_progress = clamp(_sweep_elapsed / max(_sweep_duration, 0.0001), 0.0, 1.0)
	global_position = _get_sweep_corner(_sweep_progress)
	update()

	if _sweep_progress >= 1.0:
		_sweep_progress = 1.0
		global_position = _get_sweep_corner(1.0)
		_wait_elapsed = 0.0
		_state = State.WAIT
		_update_cursor_visual()


func _process_wait(delta: float) -> void:
	_wait_elapsed += delta
	if _wait_elapsed < _wait_duration:
		return

	var area_rect: Rect2 = _get_selection_rect()
	_reset_to_idle()
	if is_instance_valid(_cursor_manager):
		_cursor_manager.queue_area_kill(self, area_rect)


func _reset_to_idle() -> void:
	_state = State.IDLE
	_target = null
	_target_last_direction = Vector2.ZERO
	_sweep_elapsed = 0.0
	_sweep_progress = 0.0
	_sweep_direction = Vector2.ONE
	_wait_elapsed = 0.0
	_update_cursor_visual()
	update()


# 图标始终使用固定朝向；框选完成后的等待阶段切换为等待贴图
func _set_cursor_visible(visible_flag: bool) -> void:
	_cursor_visible = visible_flag
	_update_cursor_visual()


func _update_cursor_visual() -> void:
	if not is_instance_valid(sprite):
		return
	var next_texture: Texture = _wait_texture if _state == State.WAIT else _cursor_texture
	if next_texture != null:
		sprite.texture = next_texture
	sprite.rotation = 0.0
	sprite.visible = _cursor_visible


# 贴图仍从原视觉场景读取，不直接 preload png
func _load_visual_textures() -> void:
	var cursor_visual: Sprite = CURSOR_SPRITE_SCENE.instance()
	_cursor_texture = cursor_visual.texture
	cursor_visual.free()
	var wait_visual: Sprite = WAIT_SPRITE_SCENE.instance()
	_wait_texture = wait_visual.texture
	wait_visual.free()


# 基类 idle 动画会让 Animation 节点上下浮动并缩放；光标图标需要保持固定位置和朝向
func _stop_idle_animation() -> void:
	if is_instance_valid(_animation_player):
		_animation_player.stop()
	if is_instance_valid(_animation):
		_animation.position = Vector2.ZERO
		_animation.rotation = 0.0
		_animation.scale = Vector2.ONE


# 连接原版暂停菜单的“构筑物描边”开关；与原版 Turret 相同，信号在菜单选项节点上
func _connect_turret_highlighting_signal() -> void:
	var tree = get_tree()
	if tree == null:
		return
	var scene = tree.current_scene
	if scene == null:
		return

	var pause_menu = scene.get("_pause_menu")
	if pause_menu == null:
		pause_menu = scene.get_node_or_null("UI/PauseMenu")
	if pause_menu == null:
		return

	var menu_options = pause_menu.get("_menu_options")
	if menu_options == null:
		menu_options = pause_menu.get_node_or_null("Menus/MenuOptions")
	if menu_options == null or not menu_options.has_signal("turret_highlighting_changed"):
		return

	if not menu_options.is_connected("turret_highlighting_changed", self, "update_highlight"):
		menu_options.connect("turret_highlighting_changed", self, "update_highlight")


# 原版“构筑物描边”设置：先清掉旧色再按“高亮在内、诅咒在外”重建，避免切换后顺序反转
func update_highlight(_value: bool = true) -> void:
	if dead:
		return

	var enabled: bool = ProgressData.settings.turret_highlighting
	var highlight_color: Color = CoopService.get_player_color(player_index) if RunData.is_coop_run else Utils.HIGHLIGHT_COLOR
	highlight_color.a = HIGHLIGHT_OUTLINE_ALPHA

	# 原版多层描边：outline_color_0 是内圈，后加入的颜色依次在外圈
	if has_outline(highlight_color):
		remove_outline(highlight_color)
	if has_outline(Utils.CURSE_COLOR):
		remove_outline(Utils.CURSE_COLOR)
	if enabled:
		add_outline(highlight_color)
	if is_cursed:
		add_outline(Utils.CURSE_COLOR)


# 按框选进度绘制 Windows 风格轴对齐拖拽选框：起点角由目标角色决定（远目标下拉、近目标上拉）
func _draw() -> void:
	if _state != State.SWEEP and _state != State.WAIT:
		return

	var current: Vector2 = _get_sweep_corner(_sweep_progress)
	var top_left: Vector2 = Vector2(min(_sweep_anchor.x, current.x), min(_sweep_anchor.y, current.y))
	var width: float = abs(current.x - _sweep_anchor.x)
	var height: float = abs(current.y - _sweep_anchor.y)
	if width <= 0.01 or height <= 0.01:
		return

	var local_rect := Rect2(to_local(top_left), Vector2(width, height))
	draw_rect(local_rect, SELECTION_FILL_COLOR, true)
	draw_rect(local_rect, SELECTION_BORDER_COLOR, false, SELECTION_BORDER_WIDTH, true)


# 当前光束框选的范围，供管理器做区域击杀结算
func _get_selection_rect() -> Rect2:
	var end_point: Vector2 = _sweep_anchor + _sweep_direction * _area_size
	var top_left: Vector2 = Vector2(min(_sweep_anchor.x, end_point.x), min(_sweep_anchor.y, end_point.y))
	return Rect2(top_left, Vector2(abs(end_point.x - _sweep_anchor.x), abs(end_point.y - _sweep_anchor.y)))


func _get_sweep_corner(progress: float) -> Vector2:
	return _sweep_anchor + _sweep_direction * _area_size * progress


# 由管理器在框选结束后统一调用，使用本光标自己的命中判定与统计归属
func _hit_target(target) -> void:
	if not is_instance_valid(_hitbox):
		return
	var args: = TakeDamageArgs.new(player_index, _hitbox)
	args.from = self
	var dmg_taken: Array = target.take_damage(_hitbox.damage, args)
	_hitbox.hit_something(target, dmg_taken[1])


# 目标由 CursorManager 分配
func _start_approach(next_target, role: int) -> void:
	_target = next_target
	_target_role = role
	_target_last_direction = Vector2.ZERO
	_solo_next_role = TARGET_ROLE_FAR if role == TARGET_ROLE_NEAR else TARGET_ROLE_NEAR
	_state = State.APPROACH


func _is_idle() -> bool:
	return _state == State.IDLE


func _get_solo_next_role() -> int:
	return _solo_next_role


func _get_target() -> Node2D:
	return _target


# 正在锁定目标时返回本轮角色，否则返回 -1；供管理器统计角色占用
func _get_active_target_role() -> int:
	if _state == State.APPROACH or _state == State.SWEEP or _state == State.WAIT:
		return _target_role
	return -1


func _get_current_movement_direction(target) -> Vector2:
	if target == null:
		return Vector2.ZERO
	var movement = target.get("_current_movement")
	if movement is Vector2 and movement.length_squared() > 0.0001:
		return movement.normalized()
	return Vector2.ZERO


func _get_fallback_direction(target, player) -> Vector2:
	if player != null and target != null:
		var direction: Vector2 = target.global_position - player.global_position
		if direction.length_squared() > 0.0001:
			return direction.normalized()
	return Vector2.RIGHT


# 取当前场景里的管理器；没有则创建并挂到当前场景
func _get_or_create_manager():
	var tree = get_tree()
	if tree == null:
		return null
	for existing in tree.get_nodes_in_group(CURSOR_MANAGER_SCRIPT.MANAGER_GROUP):
		if is_instance_valid(existing) and not existing.is_queued_for_deletion():
			return existing
	var manager = CURSOR_MANAGER_SCRIPT.new()
	manager.name = "CursorManager"
	var parent = Utils.get_scene_node()
	if parent == null:
		parent = tree.current_scene
	if parent == null:
		parent = tree.get_root()
	parent.add_child(manager)
	return manager


# 中继器接口：直接实现在本脚本，避免依赖 late extension 的 Structure 扩展继承链
func fengliu_set_relay_attack_speed(source: Object, percent: int) -> void:
	WeaponService.fengliu_set_relay_attack_speed(self, source, percent)


func fengliu_clear_relay_attack_speed(source: Object) -> void:
	WeaponService.fengliu_clear_relay_attack_speed(self, source)


func fengliu_get_relay_attack_speed_percent() -> int:
	return WeaponService.fengliu_get_relay_attack_speed_percent(self)


func fengliu_apply_relay_attack_speed_to_cooldown(base_cooldown: int) -> int:
	return WeaponService.fengliu_apply_relay_attack_speed_to_cooldown(self, base_cooldown)
