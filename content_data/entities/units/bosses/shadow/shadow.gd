extends "res://entities/units/enemies/bosses/boss.gd"

# ═══════════════════════════════════════════════════════════════════════════
# 影子 Boss（单一 Boss 实体）
# ═══════════════════════════════════════════════════════════════════════════

export (Resource) var fengliu_config = null

onready var _fengliu_cfg = fengliu_config

# ── 影子 ──────────────────────────────────────────────────────────────────

const FENGLIU_SHADOW_SCENE := "res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/units/bosses/shadow/shadow.tscn"
const FENGLIU_SHADOW_WEAPONS_PROXY_SCRIPT := preload("res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/units/bosses/shadow/shadow_weapons_proxy.gd")
const FENGLIU_SHADOW_BODY_SHADER := preload("res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/units/bosses/shadow/shadow_outline.gdshader")
const FENGLIU_SHADOW_ITEM_PATH := "res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/units/bosses/shadow/shadow_item.tres"

const FENGLIU_SHADOW_META := "fengliu_shadow_boss"
const FENGLIU_SHADOW_WEAPON_META := "fengliu_shadow_weapon"
const FENGLIU_SHADOW_OWNER_META := "fengliu_shadow_owner"

# 原版 Boss 判定：Boss 类自带 is_elite 导出属性；这里再补 is_boss 标志，
# 让 mod 里按「is_elite / is_boss / is_boss 组」做的判断都认影子。
var is_boss := true

var _fengliu_source_player: Node = null
var _fengliu_source_player_index := -1
var _fengliu_leader = null
var _fengliu_is_follower := false
var _fengliu_followers: Array = []
var _fengliu_shadow_mode_started := false
var _fengliu_shadow_dying := false
var _fengliu_proxy: Node2D = null
var _fengliu_weapons_container: Node2D = null
var _fengliu_current_weapons: Array = []
var _fengliu_melee_path_positions: Dictionary = {}
var _fengliu_freeze_paused_weapons: Array = []
var _fengliu_look_copies: Array = []
var _fengliu_animation_idle := "idle"
var _fengliu_animation_move := "move"

# ── 异变状态 ──────────────────────────────────────────────────────────────
var _fengliu_mutation_phase := -1
var _fengliu_mutation_dash_behavior = null
var _fengliu_mutation_dash_initialized := false
var _fengliu_mutation_original_mass := 0.0
var _fengliu_mutation_summon_timer := 0.0
var _fengliu_mutation_laser_root: Node2D = null
var _fengliu_mutation_lasers: Array = []
var _fengliu_mutation_laser_angle := 0.0
var _fengliu_mutation_laser_spin_speed := 0.0

# ── 分段血池状态 ──────────────────────────────────────────────────────────

export (int) var fengliu_nb_lives := 1

var fengliu_lives_left := 1
var fengliu_segment_phase := 0

var _fengliu_is_breaking := false
var _fengliu_lives_label: Label = null


func _ready() -> void :
	._ready()
	call_deferred("_fengliu_try_start_shadow_mode")


func init(zone_min_pos: Vector2, zone_max_pos: Vector2, players_ref: Array = [], entity_spawner_ref = null) -> void :
	# 血条名字与图鉴/击杀归属共用 shadow_item.tres 的 name 翻译 key；
	# 与原版 Boss 一样由 Boss.init 里的 tr(fullscreen_boss_name) 翻译，不做兜底猜测。
	var shadow_item = load(FENGLIU_SHADOW_ITEM_PATH)
	if shadow_item != null:
		fullscreen_boss_name = shadow_item.name
	.init(zone_min_pos, zone_max_pos, players_ref, entity_spawner_ref)

	fengliu_lives_left = max(1, fengliu_nb_lives)
	fengliu_segment_phase = 0
	_fengliu_is_breaking = false

	if fengliu_nb_lives > 1:
		_fengliu_setup_lives_label()
		_fengliu_update_lives_label()


# ── 受击：共享血池 + 分段 ─────────────────────────────────────────────────

func take_damage(value: int, args: TakeDamageArgs) -> Array:
	if _fengliu_is_pool_breaking():
		return [0, 0, false]
	var result = .take_damage(value, args)
	# follower 掉血后把 leader 的血条刷新一次（血池是同一个 stats 对象）
	if _fengliu_is_follower:
		var leader = _fengliu_leader
		if leader != null and is_instance_valid(leader):
			leader.emit_signal("health_updated", leader, current_stats.health, max_stats.health)
	return result


func die(args: Entity.DieArgs = Utils.default_die_args) -> void :
	if _fengliu_shadow_dying or _fengliu_shadow_mode_started == false:
		.die(args)
		return

	# follower 打空血池：由 leader 统一结算分段/死亡
	if _fengliu_is_follower:
		var leader = _fengliu_leader
		if leader == null or not is_instance_valid(leader):
			_fengliu_remove_self()
			return
		if leader._fengliu_can_break_life(args):
			_pending_die = false
			leader._fengliu_break_life()
		else:
			_pending_die = false
			leader._fengliu_real_die(args)
		return

	# leader 打空一段：只处理分段血条，所有影子继续存活
	if _fengliu_can_break_life(args):
		_pending_die = false
		_fengliu_break_life()
		return

	# leader 真正死亡：先销毁所有 follower，再走原版 Boss 死亡链
	_fengliu_real_die(args)


func _fengliu_real_die(args: Entity.DieArgs) -> void :
	if _fengliu_shadow_dying:
		return
	_fengliu_shadow_dying = true
	_fengliu_destroy_followers()
	_fengliu_cleanup_shadow_nodes()
	.die(args)


func _fengliu_can_break_life(args: Entity.DieArgs) -> bool:
	if fengliu_nb_lives <= 1:
		return false
	if fengliu_lives_left <= 1:
		return false
	if _fengliu_is_breaking:
		return false
	if args != null and args.cleaning_up:
		return false
	return true


func _fengliu_get_pool_leader():
	if _fengliu_is_follower and _fengliu_leader != null and is_instance_valid(_fengliu_leader):
		return _fengliu_leader
	return self


func _fengliu_is_pool_breaking() -> bool:
	return _fengliu_get_pool_leader()._fengliu_is_breaking


func _fengliu_break_life() -> void :
	_fengliu_is_breaking = true
	_pending_die = false
	_fengliu_set_pool_hurtboxes_enabled(false)

	fengliu_lives_left = max(1, fengliu_lives_left - 1)
	fengliu_segment_phase = fengliu_nb_lives - fengliu_lives_left

	current_stats.health = max_stats.health

	_fengliu_update_lives_label()
	_fengliu_play_break_sound()
	_fengliu_show_empty_bar()
	if fengliu_segment_phase > 0:
		_fengliu_apply_mutation_phase_to_pool(fengliu_segment_phase)
		emit_signal("state_changed", self)

	yield(get_tree().create_timer(_fengliu_cfg.break_delay), "timeout")
	if not is_inside_tree():
		return

	emit_signal("health_updated", self, current_stats.health, max_stats.health)

	var remaining_invincible = _fengliu_cfg.break_invincible_time - _fengliu_cfg.break_delay
	if remaining_invincible > 0.0:
		yield(get_tree().create_timer(remaining_invincible), "timeout")
		if not is_inside_tree():
			return

	_fengliu_set_pool_hurtboxes_enabled(true)
	_fengliu_is_breaking = false


func _fengliu_set_pool_hurtboxes_enabled(enabled: bool) -> void :
	for shadow in _fengliu_get_pool_shadows():
		if shadow == null or not is_instance_valid(shadow):
			continue
		if shadow._hurtbox == null:
			continue
		if enabled:
			shadow._hurtbox.enable()
		else:
			shadow._hurtbox.disable()


func _fengliu_play_break_sound() -> void :
	if _is_meca and meca_state_sound != null:
		SoundManager.play(meca_state_sound, 0, 0, true)
	elif _is_mutant and mutant_state_sound != null:
		SoundManager.play(mutant_state_sound, 0, 0, true)
	elif change_state_sound != null:
		SoundManager.play(change_state_sound, 0, 0, true)


func _fengliu_show_empty_bar() -> void :
	if is_instance_valid(_fullscreen_lifebar):
		_fullscreen_lifebar.tint_progress = Color.white
		_fullscreen_lifebar.set_value(0.0)
	elif is_instance_valid(life_bar):
		life_bar.set_value(0.0)


func _fengliu_setup_lives_label() -> void :
	if not use_fullscreen_lifebar:
		return
	if not is_instance_valid(_fullscreen_lifebar_canvas):
		return
	var label = _fullscreen_lifebar_canvas.get_node_or_null("LivesLabel")
	if label == null:
		label = Label.new()
		label.name = "LivesLabel"
		label.align = Label.ALIGN_LEFT
		var label_theme = load(_fengliu_cfg.lives_label_theme)
		if label_theme != null:
			label.theme = label_theme
		_fullscreen_lifebar_canvas.add_child(label)
	_fengliu_lives_label = label
	# 只给剩余段数 xN 描边，保证叠在任意场景背景上都清晰
	_fengliu_lives_label.add_color_override("font_outline_color", _fengliu_cfg.lives_label_outline_color)
	_fengliu_lives_label.add_constant_override("outline_size", int(_fengliu_cfg.lives_label_outline_size))


func _fengliu_update_lives_label() -> void :
	if _fengliu_lives_label == null or not is_instance_valid(_fengliu_lives_label):
		return

	_fengliu_lives_label.text = "x%d" % fengliu_lives_left
	_fengliu_lives_label.raise()
	var min_size: Vector2 = _fengliu_lives_label.get_minimum_size()
	_fengliu_lives_label.rect_size = min_size

	if not is_instance_valid(_fullscreen_lifebar):
		return

	var bar_position: Vector2 = _fullscreen_lifebar.rect_position
	var bar_size: Vector2 = _fullscreen_lifebar.rect_size
	# TextureProgress 按原始纹理尺寸绘制（如 1000x48），控件 rect_size 可能更宽；
	# 用实际绘制宽度找血条尾部，否则 xN 会跑到血条中间或很远处。
	var bar_drawn_width: float = bar_size.x
	if _fullscreen_lifebar.texture_under != null:
		bar_drawn_width = min(bar_drawn_width, float(_fullscreen_lifebar.texture_under.get_width()))
	var visible_size: Vector2 = _fullscreen_lifebar_canvas.get_viewport().get_visible_rect().size

	var label_x: float = bar_position.x + bar_drawn_width + _fengliu_cfg.lives_label_gap
	label_x = min(label_x, visible_size.x - min_size.x - _fengliu_cfg.lives_label_screen_margin)
	var label_y: float = bar_position.y + (bar_size.y - min_size.y) * 0.5

	_fengliu_lives_label.rect_position = Vector2(label_x, label_y)


func on_health_updated(_unit: Unit, current_val: int, max_val: int) -> void :
	if _fengliu_is_follower:
		return
	.on_health_updated(_unit, current_val, max_val)


# ── 影子化 ────────────────────────────────────────────────────────────────

func _fengliu_try_start_shadow_mode() -> void :
	if _fengliu_shadow_mode_started:
		return
	if not is_inside_tree():
		return
	# 只有被刷怪链路刷出来的实体才是 leader；follower 由 leader 手动配置
	if get_meta("fengliu_shadow_follower", false):
		return
	if not _fengliu_is_shadow_boss_wave():
		return

	_fengliu_shadow_mode_started = true

	# 血量保底：影子共享血池，段数至少 3 段，避免被一波爆发秒掉
	if fengliu_nb_lives < int(_fengliu_cfg.min_lives):
		fengliu_nb_lives = int(_fengliu_cfg.min_lives)
		fengliu_lives_left = fengliu_nb_lives
		_fengliu_setup_lives_label()
		_fengliu_update_lives_label()

	var players := _fengliu_get_alive_players()
	if players.size() == 0:
		# 没有存活玩家：保持原版 Boss 行为，不做影子镜像
		return

	_fengliu_apply_as_shadow(players[0], null)
	for i in range(1, players.size()):
		_fengliu_spawn_follower(players[i])


func _fengliu_is_shadow_boss_wave() -> bool:
	if RunData.current_wave != RunData.nb_of_waves:
		return false
	if ZoneService.has_method("fengliu_get_line_space_zone_id"):
		var zone_id = ZoneService.call("fengliu_get_line_space_zone_id")
		if zone_id != null and int(zone_id) >= 0:
			return RunData.current_zone == int(zone_id)
	return true


func _fengliu_get_player_candidates() -> Array:
	if players_ref != null and players_ref.size() > 0:
		return players_ref.duplicate()
	if is_inside_tree():
		return get_tree().get_nodes_in_group("players")
	return []


func _fengliu_is_player_alive(player) -> bool:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return false
	if player.get("dead") == true:
		return false
	var stats = player.get("current_stats")
	return stats == null or int(stats.health) > 0


func _fengliu_get_alive_players() -> Array:
	var result: Array = []
	for player in _fengliu_get_player_candidates():
		if _fengliu_is_player_alive(player):
			result.push_back(player)
	return result


func _fengliu_get_shadow_scale() -> float:
	if _fengliu_cfg == null:
		return 1.0
	return max(0.01, float(_fengliu_cfg.shadow_scale))


func _fengliu_apply_shadow_scale() -> void :
	var shadow_scale: float = _fengliu_get_shadow_scale()
	scale = Vector2(shadow_scale, shadow_scale)


func _fengliu_apply_as_shadow(source_player: Node, leader) -> void :
	_fengliu_apply_shadow_scale()
	_fengliu_shadow_mode_started = true
	_fengliu_is_follower = leader != null
	_fengliu_leader = leader
	_fengliu_source_player = source_player
	_fengliu_source_player_index = int(source_player.get("player_index")) if source_player != null else -1

	add_to_group(FENGLIU_SHADOW_META + "es")
	add_to_group("is_boss")
	add_to_group("is_elite")
	set_meta(FENGLIU_SHADOW_META, true)
	set_meta("fengliu_is_boss", true)
	set_meta("fengliu_shadow_source_player_index", _fengliu_source_player_index)

	# follower 与 leader 共享同一个 stats 对象 = 同一个血池
	if _fengliu_is_follower and is_instance_valid(leader):
		current_stats = leader.current_stats
		max_stats = leader.max_stats
		fengliu_lives_left = leader.fengliu_lives_left
		fengliu_segment_phase = int(leader.fengliu_segment_phase)
		use_fullscreen_lifebar = false
		if is_instance_valid(life_bar):
			life_bar.hide()
		if is_instance_valid(_fullscreen_lifebar_canvas):
			_fullscreen_lifebar_canvas.queue_free()
			_fullscreen_lifebar_canvas = null
			_fullscreen_lifebar = null

	_fengliu_apply_look()
	_fengliu_swap_movement_behavior()
	_fengliu_build_weapons()
	_fengliu_configure_collision()
	_fengliu_connect_source_player()
	_can_move = true
	_fengliu_set_mutation_phase(fengliu_segment_phase)


func _fengliu_spawn_follower(player: Node) -> void :
	var scene = load(FENGLIU_SHADOW_SCENE)
	if scene == null:
		return
	var follower = scene.instance()
	follower.name = "FengLiuShadowBoss_%d" % int(player.get("player_index"))
	follower.use_fullscreen_lifebar = false
	follower.set_meta("fengliu_shadow_follower", true)
	follower.set_meta("fengliu_shadow_leader", self)

	var main = null
	if _entity_spawner_ref != null:
		main = _entity_spawner_ref.get("_main")
	if main == null:
		main = Utils.get_scene_node()
	if main == null:
		follower.queue_free()
		return
	main.add_entity(follower)

	var spawner = _entity_spawner_ref
	var zone_min: Vector2 = Vector2.ZERO
	var zone_max: Vector2 = Vector2.ZERO
	if spawner != null:
		zone_min = spawner.get("_zone_min_pos")
		zone_max = spawner.get("_zone_max_pos")
	follower.init(zone_min, zone_max, players_ref, spawner)
	follower.global_position = global_position + Vector2.RIGHT.rotated(randf() * TAU) * _fengliu_cfg.spawn_offset
	follower.call("_fengliu_apply_as_shadow", player, self)
	_fengliu_followers.push_back(follower)


func _fengliu_connect_source_player() -> void :
	if _fengliu_source_player != null and is_instance_valid(_fengliu_source_player):
		var _error = _fengliu_source_player.connect("died", self, "_on_source_player_died")


func _on_source_player_died(_entity = null, _die_args = null) -> void :
	# 源玩家死亡的 follower 只清掉自己；leader 是第 20 波 Boss，必须保留
	if _fengliu_is_follower:
		_fengliu_remove_self()


func _fengliu_remove_self() -> void :
	if _fengliu_shadow_dying:
		return
	_fengliu_shadow_dying = true
	_fengliu_cleanup_shadow_nodes()
	queue_free()


func _fengliu_free_node(node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()


# 彻底移除影子自己的所有附加节点：异变表现、武器/代理/容器、复制的外观节点。
# 只清理当前实例自己的节点；follower 移除时不会动 leader 或其它的节点。
func _fengliu_cleanup_shadow_nodes() -> void :
	_fengliu_remove_mutation_dash()
	_fengliu_stop_mutation_lasers()
	if _fengliu_is_frozen:
		_fengliu_resume_weapons()
	for weapon in _fengliu_current_weapons:
		_fengliu_free_node(weapon)
	_fengliu_current_weapons.clear()
	_fengliu_melee_path_positions.clear()
	_fengliu_freeze_paused_weapons.clear()
	_fengliu_free_node(_fengliu_weapons_container)
	_fengliu_weapons_container = null
	_fengliu_free_node(_fengliu_proxy)
	_fengliu_proxy = null
	_fengliu_clear_look_copies()


# leader 死亡时销毁所有 follower
func _fengliu_destroy_followers() -> void :
	for follower in _fengliu_followers:
		if follower != null and is_instance_valid(follower):
			follower.call("_fengliu_remove_self")
	_fengliu_followers.clear()


func _fengliu_get_pool_shadows() -> Array:
	var leader = _fengliu_get_pool_leader()
	var result: Array = [leader]
	if leader == self:
		for follower in _fengliu_followers:
			if follower != null and is_instance_valid(follower):
				result.push_back(follower)
	elif leader != self:
		result.push_back(self)
	return result


# ── 外观 ──────────────────────────────────────────────────────────────────

# 影子专用描边：本体压暗/半透明放在 body_tint，进化外描边沿用原版 outline 算法与颜色，
# 不会被 Sprite.modulate 一起压暗；即使没有描边也始终安装该材质以保持影子外观。
func _set_outlines(alpha: float = 1.0, desaturation: float = 0.0) -> void :
	if sprite == null:
		return
	var material = ShaderMaterial.new()
	material.shader = FENGLIU_SHADOW_BODY_SHADER
	if sprite.texture != null:
		material.set_shader_param("texture_size", sprite.texture.get_size())
	var body_tint = _fengliu_cfg.shadow_darken if _fengliu_cfg != null else Color(1.0, 1.0, 1.0, 1.0)
	material.set_shader_param("body_tint", body_tint)
	if alpha < 1.0:
		_current_material_alpha = alpha
		material.set_shader_param("alpha", alpha)
	else:
		material.set_shader_param("alpha", _current_material_alpha)
	if desaturation > 0.0:
		_current_material_desaturation = desaturation
		material.set_shader_param("desaturation", desaturation)
	else:
		material.set_shader_param("desaturation", _current_material_desaturation)
	for i in range(_outline_colors.size()):
		material.set_shader_param("outline_color_%s" % i, _outline_colors[i])
	sprite.material = material


func _fengliu_apply_look() -> void :
	if _fengliu_source_player == null or not is_instance_valid(_fengliu_source_player):
		return
	if not _fengliu_source_player.has_node("Animation") or not has_node("Animation"):
		return

	_fengliu_clear_look_copies()
	var src_animation = _fengliu_source_player.get_node("Animation")
	var dst_animation = get_node("Animation")

	# 身体 Sprite：保留影子自己的 Sprite 节点（_animation / entity.sprite 引用它），只复制表现
	if src_animation.has_node("Sprite"):
		var src_sprite = src_animation.get_node("Sprite")
		if src_sprite is Sprite:
			var dst_sprite = dst_animation.get_node_or_null("Sprite")
			if dst_sprite == null:
				dst_sprite = Sprite.new()
				dst_sprite.name = "Sprite"
				dst_animation.add_child(dst_sprite)
			_fengliu_copy_sprite(src_sprite, dst_sprite)
			# 压暗由专用 shader 的 body_tint 负责，Sprite.modulate 必须保持白色，
			# 否则进化后由原版 shader 输出的外描边会被 modulate 一起压暗/半透明
			dst_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
			# 玩家运行时挂在身体 Sprite 下的道具外观（player.gd apply_items_effects）
			_fengliu_copy_look_children(src_sprite, dst_sprite)
			# 复制新贴图后刷新描边材质（同时保留挂载前可能已有的进化描边）
			_set_outlines()

	# 腿部：Legs 整棵子树（含腿上挂的道具外观），压暗设在 Legs 这一层
	_fengliu_copy_legs(src_animation, dst_animation)

	# 复制角色帧动画（idle/move/landing/hurt 等），保证动作与镜像玩家一致
	var src_animation_player = _fengliu_find_animation_player(_fengliu_source_player)
	_fengliu_copy_animations(src_animation_player, _animation_player)
	_fengliu_setup_move_animation()
	if _animation_player != null and _animation_player.has_animation(_fengliu_animation_idle):
		_animation_player.play(_fengliu_animation_idle)


func _fengliu_clear_look_copies() -> void :
	for copy in _fengliu_look_copies:
		_fengliu_free_node(copy)
	_fengliu_look_copies.clear()


# 复制挂在身体 Sprite 下的道具外观节点；影子自身节点不动，只同步子节点快照
func _fengliu_copy_look_children(src_parent: Node, dst_parent: Node) -> void :
	if src_parent == null or dst_parent == null:
		return
	for src_child in src_parent.get_children():
		var copy = src_child.duplicate()
		_fengliu_prepare_look_copy(copy)
		dst_parent.add_child(copy)
		if copy is CanvasItem:
			var tint = _fengliu_cfg.shadow_darken if _fengliu_cfg != null else Color(1.0, 1.0, 1.0, 1.0)
			copy.modulate = Color(copy.modulate.r * tint.r, copy.modulate.g * tint.g, copy.modulate.b * tint.b, copy.modulate.a * tint.a)
		_fengliu_look_copies.push_back(copy)


# 复制腿部整棵子树
func _fengliu_copy_legs(src_animation: Node, dst_animation: Node) -> void :
	var src_legs = src_animation.get_node_or_null("Legs")
	if src_legs == null:
		return
	_fengliu_free_node(dst_animation.get_node_or_null("Legs"))
	var legs_copy = src_legs.duplicate()
	legs_copy.name = "Legs"
	_fengliu_prepare_look_copy(legs_copy)
	dst_animation.add_child(legs_copy)
	legs_copy.modulate = _fengliu_cfg.shadow_darken
	_fengliu_look_copies.push_back(legs_copy)


func _fengliu_prepare_look_copy(node: Node) -> void :
	if node == null:
		return
	# 复制品不继承唯一名/owner，避免与源场景节点冲突
	node.owner = null
	node.set("unique_name_in_owner", false)
	for child in node.get_children():
		_fengliu_prepare_look_copy(child)


func _fengliu_setup_move_animation() -> void :
	_fengliu_animation_idle = "idle"
	_fengliu_animation_move = "move"
	var src_idle = _fengliu_source_player.get("animation_idle")
	var src_move = _fengliu_source_player.get("animation_move")
	if typeof(src_idle) == TYPE_STRING and src_idle != "":
		_fengliu_animation_idle = src_idle
	if typeof(src_move) == TYPE_STRING and src_move != "":
		_fengliu_animation_move = src_move
	if _animation_player == null:
		return
	if not _animation_player.has_animation(_fengliu_animation_idle):
		_fengliu_animation_idle = "idle"
	if not _animation_player.has_animation(_fengliu_animation_move):
		_fengliu_animation_move = "move"


func _fengliu_update_move_animation() -> void :
	if _animation_player == null:
		return
	if not _animation_player.has_animation(_fengliu_animation_idle) or not _animation_player.has_animation(_fengliu_animation_move):
		return
	var current = _animation_player.current_animation
	if current != _fengliu_animation_idle and current != _fengliu_animation_move:
		return
	if _current_movement != Vector2.ZERO:
		if current != _fengliu_animation_move:
			_animation_player.play(_fengliu_animation_move)
	else:
		if current != _fengliu_animation_idle:
			_animation_player.play(_fengliu_animation_idle)


# 玩家的 move 动画方法轨会在根节点调用 play_step_sound；影子没有脚步声，提供空实现避免动画方法轨报错
func play_step_sound() -> void :
	pass


func _fengliu_copy_animations(src_animation_player: AnimationPlayer, dst_animation_player: AnimationPlayer) -> void :
	if src_animation_player == null or dst_animation_player == null:
		return
	for anim_name in src_animation_player.get_animation_list():
		var src_anim = src_animation_player.get_animation(anim_name)
		if src_anim == null:
			continue
		# Godot 3.6 的 Animation 没有 copy_from，同名动画先移除再整体替换
		if dst_animation_player.has_animation(anim_name):
			dst_animation_player.remove_animation(anim_name)
		dst_animation_player.add_animation(anim_name, src_anim.duplicate(true))


func _fengliu_find_animation_player(node: Node) -> AnimationPlayer:
	for child in node.get_children():
		if child is AnimationPlayer:
			return child
		if child is Animation and child.get_child_count() > 0:
			var nested = _fengliu_find_animation_player(child)
			if nested != null:
				return nested
	return null


func _fengliu_copy_sprite(src_sprite, dst_sprite) -> void :
	if src_sprite == null or dst_sprite == null:
		return
	if src_sprite is Sprite:
		dst_sprite.texture = src_sprite.texture
		dst_sprite.hframes = src_sprite.hframes
		dst_sprite.vframes = src_sprite.vframes
		dst_sprite.frame = src_sprite.frame
		dst_sprite.offset = src_sprite.offset
		dst_sprite.position = src_sprite.position
		dst_sprite.scale = src_sprite.scale
		dst_sprite.visible = src_sprite.visible


# ── 移动 ──────────────────────────────────────────────────────────────────

func _fengliu_swap_movement_behavior() -> void :
	# 移动行为节点在 shadow.tscn 中静态替换为影子追击行为，这里只复用并初始化
	var chase_behavior = get_node_or_null("MovementBehavior")
	if chase_behavior == null:
		return
	chase_behavior.call("init", self)
	_movement_behavior = chase_behavior
	_current_movement_behavior = chase_behavior


func fengliu_get_chase_direction() -> Vector2:
	var target = _fengliu_get_nearest_player()
	if target == null:
		return Vector2.ZERO

	var to_target: Vector2 = target.global_position - global_position
	if to_target.length() <= _fengliu_cfg.keep_distance:
		return Vector2.ZERO
	return to_target.normalized()


func _fengliu_get_nearest_player() -> Node:
	var nearest: Node = null
	var nearest_distance: float = INF
	for player in _fengliu_get_alive_players():
		if player == self or player.get_meta(FENGLIU_SHADOW_META, false):
			continue
		var distance: float = global_position.distance_to(player.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = player
	return nearest


func _physics_process(delta: float) -> void :
	._physics_process(delta)
	if _fengliu_mutation_phase == 1 and not _fengliu_is_follower:
		_fengliu_mutation_summon_timer -= delta
		if _fengliu_mutation_summon_timer <= 0.0:
			_fengliu_mutation_summon_timer += _fengliu_cfg.jet_interval
			_fengliu_summon_fighter_jets()
	if _fengliu_mutation_phase >= 1:
		# 异变 1 的激光跟随影子中心移动，但激光根节点在父节点下，避免继承影子的 3 倍缩放
		if _fengliu_mutation_phase < 2 and is_instance_valid(_fengliu_mutation_laser_root):
			_fengliu_mutation_laser_root.global_position = global_position
		_fengliu_update_mutation_lasers(delta)
	if is_instance_valid(_fengliu_proxy):
		_fengliu_proxy.set("_current_movement", _current_movement)
	_fengliu_update_melee_evolution_puddles()
	_fengliu_update_move_animation()


# ── 碰撞 ──────────────────────────────────────────────────────────────────

func _fengliu_configure_collision() -> void :
	# 走敌人同款移动管线：Unit._physics_process 只在 MODE_KINEMATIC 下用 test_motion 推位置
	mode = RigidBody2D.MODE_KINEMATIC
	# 本体按「敌人」层登记：玩家武器 Range（mask 5）才会把影子当成目标
	collision_layer = Utils.ENEMIES_BIT
	collision_mask = Utils.ENEMIES_BIT + Utils.OBSTACLES_BIT
	# 只吃「玩家武器/玩家投射物」层（8），不吃敌方攻击（4/16）
	if _hurtbox != null:
		_hurtbox.collision_mask = Utils.PLAYER_PROJECTILES_BIT
	# 接触伤害关闭：影子只靠武器打玩家
	if _hitbox != null:
		_hitbox.collision_layer = 0
		_hitbox.disable()
	_prevent_contact_damage = true
	# 不捡取地上的道具/金币
	var item_attract_area = get_node_or_null("ItemAttractArea")
	if item_attract_area != null:
		item_attract_area.monitoring = false


# ── 武器快照 ──────────────────────────────────────────────────────────────

func _fengliu_build_weapons() -> void :
	if _fengliu_source_player == null or not is_instance_valid(_fengliu_source_player):
		return
	var source_index: int = _fengliu_source_player_index
	if source_index < 0 or source_index >= RunData.players_data.size():
		return

	var proxy = FENGLIU_SHADOW_WEAPONS_PROXY_SCRIPT.new()
	proxy.name = "ShadowWeaponsProxy"
	proxy.set("_entity_spawner_ref", _entity_spawner_ref)
	proxy.set("player_index", source_index)
	proxy.set("current_stats", current_stats)
	add_child(proxy)
	_fengliu_proxy = proxy

	var container = _fengliu_cfg.weapons_container_scene.instance()
	container.name = "Weapons"
	proxy.add_child(container)
	_fengliu_weapons_container = container

	var source_weapons: Array = RunData.players_data[source_index].weapons
	var count: int = min(source_weapons.size(), int(_fengliu_cfg.max_weapons))
	for i in range(count):
		var source_weapon = source_weapons[i]
		if source_weapon == null:
			continue

		# 快照：之后玩家换武器/升级武器都不再影响影子
		# 数值用武器基础档（tier 0），不继承玩家手上的升级档数据
		var base_weapon = _fengliu_get_base_weapon_data(source_weapon)
		if base_weapon == null:
			base_weapon = source_weapon
		var snapshot = _fengliu_clone_weapon_data(base_weapon)
		var weapon_instance = _fengliu_instantiate_weapon(snapshot)
		if weapon_instance != null:
			_fengliu_current_weapons.push_back(weapon_instance)

	proxy.set("weapons", _fengliu_current_weapons)
	container.update_weapons_positions(_fengliu_current_weapons)


func _fengliu_get_base_weapon_data(source_weapon):
	if source_weapon == null:
		return null
	var weapon_id_hash: int = int(source_weapon.get_weapon_id_hash())
	# 1. 沿升级链回溯到基础档（tier 0）
	var current = source_weapon
	var guard: int = 0
	while current != null and guard < 32:
		guard += 1
		var previous = current.get("previous_upgrade")
		if previous == null or not is_instance_valid(previous):
			break
		current = previous
	if current != null and is_instance_valid(current) and int(current.get("tier")) == 0:
		return current
	# 2. 回退：在全部武器数据里找同一 weapon_id 的最低 tier
	var service = ItemService
	if service != null:
		var best = null
		var best_tier: int = 9999
		for candidate in service.get_weapons():
			if candidate == null or not is_instance_valid(candidate):
				continue
			if int(candidate.get_weapon_id_hash()) != weapon_id_hash:
				continue
			var candidate_tier: int = int(candidate.get("tier"))
			if candidate_tier < best_tier:
				best_tier = candidate_tier
				best = candidate
		if best != null:
			return best
	if current != null and is_instance_valid(current):
		return current
	return source_weapon


func _fengliu_get_source_projectiles_effect() -> int :
	var player_index: int = int(_fengliu_source_player_index)
	if player_index < 0:
		return 0
	if RunData == null or player_index >= RunData.players_data.size():
		return 0
	return int(RunData.get_player_effect(Keys.projectiles_hash, player_index))


func _fengliu_build_base_weapon_stats(from_stats):
	if from_stats == null:
		return null
	# 用浅拷贝保留脚本类型：duplicate(true) 会把 script 资源也深拷贝成无名副本，
	# 导致 clean 丢失 RangedWeaponStats/MeleeWeaponStats 类型，传参给 spawn_projectile 时变 null
	var clean = from_stats.duplicate()
	if clean == null:
		return null
	clean.scaling_stats = Utils.convert_to_hash_array(clean.scaling_stats.duplicate())
	# 只保留武器自身 attack_speed_mod，不套玩家攻速
	var atk_spd: float = float(clean.attack_speed_mod) / 100.0
	var big_reload: float = - 1.0
	if int(clean.additional_cooldown_every_x_shots) != - 1:
		big_reload = clean.cooldown * clean.additional_cooldown_multiplier
	if int(clean.cooldown) < 2:
		clean.cooldown = 2
	clean.cooldown = WeaponService.apply_attack_speed_mod_to_cooldown(int(clean.cooldown), atk_spd)
	if atk_spd > 0.0:
		clean.recoil /= 1.0 + atk_spd
		clean.recoil_duration /= 1.0 + atk_spd
	if big_reload > 0.0:
		var final_big_reload: float = WeaponService.apply_attack_speed_mod_to_cooldown(int(round(big_reload)), atk_spd)
		clean.additional_cooldown_multiplier = max(1.0, final_big_reload / float(clean.cooldown))
	# 射程只取武器自身
	var min_range: int = 25
	if int(clean.min_range) != 0:
		min_range = int(clean.min_range) + 25
	clean.max_range = max(min_range, int(clean.max_range))
	# 武器射程统一随实体缩放放大；武器节点在配置时反向缩放，避免近战挥击二次放大
	clean.max_range = max(clean.min_range, int(round(float(clean.max_range) * _fengliu_get_shadow_scale())))
	# 击退夹取，不套玩家击退
	var min_knockback = - Utils.LARGE_NUMBER if clean.can_have_negative_knockback else 0
	var max_knockback = Utils.LARGE_NUMBER if clean.can_have_positive_knockback else 0
	clean.knockback = int(clamp(int(clean.knockback), min_knockback, max_knockback))
	if clean is RangedWeaponStats:
		if not clean.can_bounce:
			clean.bounce = 0
		if int(from_stats.nb_projectiles) > 0:
			# 按影子各自镜像的玩家继承投掷物数量（原版 _set_common_ranged_stats 口径：只加数量）
			clean.nb_projectiles = int(from_stats.nb_projectiles) + _fengliu_get_source_projectiles_effect()
		else:
			clean.nb_projectiles = 1
	# 影子武器不带燃烧：清空武器自身 burning_data，命中角色时不会挂燃烧
	clean.burning_data = null
	return clean


func _fengliu_rebuild_weapon_derived_data(weapon, clean_stats) -> void :
	if weapon == null or clean_stats == null:
		return
	# 每 X 发特殊弹：只用武器自身效果重建，不混入玩家效果
	weapon._stats_every_x_shots = {}
	if clean_stats is RangedWeaponStats:
		for effect in weapon.effects:
			if effect is WeaponEffectWithSubEffects:
				var nb_projectile_effect: int = 0
				for sub_effect in effect.sub_effects:
					if sub_effect.key_hash == Keys.projectiles_hash:
						nb_projectile_effect += sub_effect.value
				var modified_stats = clean_stats.duplicate()
				modified_stats.projectile_spread += nb_projectile_effect * 0.15
				weapon._stats_every_x_shots[effect.value] = modified_stats
				
	# 命中触发投射物：用武器基础数值重建
	weapon._hitbox.projectiles_on_hit = []
	for effect in weapon.effects:
		if effect is ProjectilesOnHitEffect:
			var on_hit_stats = _fengliu_build_base_weapon_stats(effect.weapon_stats)
			if on_hit_stats != null:
				weapon._hitbox.projectiles_on_hit = [effect.value, on_hit_stats, effect.auto_target_enemy]


func _fengliu_instantiate_weapon(snapshot):
	var instance = snapshot.scene.instance()
	# 对齐 Player.add_weapon 的初始化顺序（weapon._ready 会读这些字段）
	instance.weapon_pos = -1
	instance.stats = snapshot.stats.duplicate()
	instance.weapon_id = snapshot.weapon_id
	instance.weapon_id_hash = snapshot.get_weapon_id_hash()
	instance.tier = snapshot.tier
	instance.weapon_sets = snapshot.sets
	instance.is_cursed = snapshot.is_cursed
	for effect in snapshot.effects:
		if effect != null:
			instance.effects.push_back(effect.duplicate())
	instance.set_meta(FENGLIU_SHADOW_WEAPON_META, true)
	instance.set_meta(FENGLIU_SHADOW_OWNER_META, self)

	_fengliu_weapons_container.add_child(instance)
	instance.global_position = global_position
	_fengliu_configure_weapon(instance)
	return instance


func _fengliu_clone_weapon_data(source_weapon):
	var cloned = source_weapon.get_script().new()
	for property in source_weapon.get_property_list():
		var property_name: String = property.get("name", "")
		if property_name == "" or property_name == "script":
			continue
		cloned.set(property_name, source_weapon.get(property_name))
	cloned.stats = _fengliu_clone_stats(source_weapon.stats)
	return cloned


func _fengliu_clone_stats(stats):
	if stats == null:
		return null
	var cloned = stats.get_script().new()
	for property in stats.get_property_list():
		var property_name: String = property.get("name", "")
		if property_name == "" or property_name == "script" or property_name.begins_with("_"):
			continue
		var value = stats.get(property_name)
		if value is Array:
			value = value.duplicate(true)
		elif value is Resource:
			value = value.duplicate()
		cloned.set(property_name, value)
	if "scaling_stats" in cloned:
		cloned.scaling_stats = Utils.convert_to_hash_array(cloned.scaling_stats.duplicate())
	return cloned


func _fengliu_configure_weapon(weapon) -> void :
	if weapon == null or not is_instance_valid(weapon):
		return

	# -1：不写入 RunData 的武器伤害统计，避免影子污染玩家的武器数据面板
	weapon.weapon_pos = -1
	var shadow_scale: float = _fengliu_get_shadow_scale()

	# 武器数值全部按基础档数据重建：不继承玩家武器升级档，也不叠加玩家属性加成
	var base_stats = _fengliu_build_base_weapon_stats(weapon.stats)
	if base_stats != null:
		weapon.current_stats = base_stats
		_fengliu_rebuild_weapon_derived_data(weapon, base_stats)

	# 影子根节点的整体缩放也会作用于武器；武器节点反向缩放抵消它，
	# 再把 Sprite 的缩放/位置补回来，保证外观大小不变，同时射程数值与索敌都只按世界距离计算一次
	weapon.scale = Vector2(1.0 / shadow_scale, 1.0 / shadow_scale)

	# 伤害只取 Boss 自身：血池 leader 当前伤害（随波成长）
	var pool_stats = _fengliu_get_pool_stats()
	var boss_damage: int = int(pool_stats.damage) if pool_stats != null else 1
	weapon.current_stats.damage = max(1, boss_damage)
	# 影子不回血
	weapon.current_stats.lifesteal = 0
	weapon.reset_cooldown()

	# 武器外观与影子身体同样压暗（只压暗武器本体 Sprite）
	var weapon_sprite = weapon.get_node_or_null("Sprite")
	if weapon_sprite == null:
		weapon_sprite = weapon.get("sprite")
	if weapon_sprite is Sprite:
		weapon_sprite.modulate = _fengliu_cfg.shadow_darken
		weapon_sprite.scale *= shadow_scale
		weapon_sprite.position *= shadow_scale

	var hitbox = weapon.get_node("Sprite/Hitbox")
	if hitbox != null:
		var hitbox_args: = Hitbox.HitboxArgs.new().set_from_weapon_stats(weapon.current_stats)
		hitbox.set_damage(int(weapon.current_stats.damage), hitbox_args)
		hitbox.effect_scale = weapon.current_stats.effect_scale
		hitbox.speed_percent_modifier = weapon.current_stats.speed_percent_modifier
		# 反转为敌方投射物层：玩家 Hurtbox（mask 20）能吃，敌人 Hurtbox（mask 1032）吃不到
		hitbox.collision_layer = Utils.ENEMY_PROJECTILES_BIT
		hitbox.set_meta(FENGLIU_SHADOW_WEAPON_META, true)
		hitbox.set_meta(FENGLIU_SHADOW_OWNER_META, self)
		# 原版命中效果（燃烧/减速/吸血等）走 Hitbox.effects，必须与武器自身 effects 一致
		hitbox.effects = weapon.effects

	var range_node = weapon.get_node_or_null("Range")
	if range_node != null:
		# 只锁玩家（mask 2）：既不扫自己/其它影子（它们也是 4），也不扫敌人
		range_node.collision_mask = Utils.PLAYER_BIT
		range_node.monitorable = true
		var shape_node = range_node.get_node_or_null("CollisionShape2D")
		if shape_node != null and shape_node.shape is CircleShape2D:
			# 武器节点已抵消影子根缩放，Range 的本地半径就是世界探测半径
			shape_node.shape.radius = max(1.0, float(weapon.current_stats.max_range) + 200.0)

	# 远程武器由影子自己接管投射物命中信号，按原版敌方子弹口径生成小水坑
	_fengliu_connect_ranged_evolution(weapon)


# 连接远程武器的投射物发射信号；不依赖 weapon.gd 扩展
func _fengliu_connect_ranged_evolution(weapon) -> void :
	if weapon == null or not is_instance_valid(weapon):
		return
	if not (weapon.current_stats is RangedWeaponStats):
		return
	var shooting_behavior = weapon.get_node_or_null("ShootingBehavior")
	if shooting_behavior == null or not shooting_behavior.has_signal("projectile_shot"):
		return
	if not shooting_behavior.is_connected("projectile_shot", self, "_fengliu_on_shadow_projectile_shot"):
		shooting_behavior.connect("projectile_shot", self, "_fengliu_on_shadow_projectile_shot")


func _fengliu_on_shadow_projectile_shot(projectile) -> void :
	if projectile == null or not is_instance_valid(projectile):
		return
	if not projectile.has_signal("hit_something"):
		return
	if projectile.is_connected("hit_something", self, "_fengliu_on_shadow_projectile_hit"):
		return
	projectile.connect("hit_something", self, "_fengliu_on_shadow_projectile_hit", [projectile])


func _fengliu_on_shadow_projectile_hit(thing_hit, _damage_dealt, _projectile) -> void :
	if _fengliu_shadow_dying:
		return
	if thing_hit == null or not is_instance_valid(thing_hit):
		return
	fengliu_spawn_ranged_evolution_puddle(thing_hit.global_position)


func _fengliu_get_pool_stats():
	var leader = _fengliu_get_pool_leader()
	if leader != null and is_instance_valid(leader):
		return leader.get("current_stats")
	return current_stats


# 影子远程武器命中时由武器扩展回调：按原版敌方子弹口径在命中点生成小水坑
func fengliu_spawn_ranged_evolution_puddle(hit_position: Vector2) -> void :
	spawn_evolution_puddle_at(hit_position, true)


# 影子近战挥击：跟踪攻击判定点（Sprite/Hitbox）的实际移动轨迹，
# 每次攻击动作结束时只在轨迹中点生成一个原版大尺寸水坑（横扫为弧线中点、突刺为直线中点）。
func _fengliu_update_melee_evolution_puddles() -> void :
	if _fengliu_shadow_dying:
		_fengliu_melee_path_positions.clear()
		return
	var is_evolved: bool = _is_meca or _is_mutant
	for weapon in _fengliu_current_weapons:
		if weapon == null or not is_instance_valid(weapon):
			continue
		if not (weapon.get("current_stats") is MeleeWeaponStats):
			continue
		var hitbox = weapon.get_node_or_null("Sprite/Hitbox")
		var is_active: bool = (
			hitbox != null
			and bool(weapon.get("_is_shooting"))
			and not bool(hitbox.call("is_disabled"))
		)
		if is_active:
			if not is_evolved:
				continue
			var pos: Vector2 = hitbox.global_position
			if not _fengliu_melee_path_positions.has(weapon):
				_fengliu_melee_path_positions[weapon] = [pos]
				continue
			var path: Array = _fengliu_melee_path_positions[weapon]
			if pos.distance_squared_to(path[path.size() - 1]) > 0.0001:
				path.append(pos)
			continue
		if not _fengliu_melee_path_positions.has(weapon):
			continue
		var played_path: Array = _fengliu_melee_path_positions[weapon]
		_fengliu_melee_path_positions.erase(weapon)
		if not is_evolved:
			continue
		spawn_evolution_puddle_at(_fengliu_get_path_midpoint(played_path), false)


# 按实际移动路径长度取中点：横扫取弧线中点、突刺取直线中点
func _fengliu_get_path_midpoint(path: Array) -> Vector2:
	if path.size() == 0:
		return global_position
	if path.size() == 1:
		return path[0]
	var total_distance: float = 0.0
	for i in range(1, path.size()):
		total_distance += path[i - 1].distance_to(path[i])
	if total_distance <= 0.0001:
		return path[0]
	var half_distance: float = total_distance * 0.5
	var walked: float = 0.0
	for i in range(1, path.size()):
		var from_pos: Vector2 = path[i - 1]
		var to_pos: Vector2 = path[i]
		var segment_length: float = from_pos.distance_to(to_pos)
		if segment_length <= 0.0001:
			continue
		if walked + segment_length >= half_distance:
			return from_pos.linear_interpolate(to_pos, (half_distance - walked) / segment_length)
		walked += segment_length
	return path[path.size() - 1]


# ── 异变 0 / 1 / 2 ─────────────────────────────────────────────────────────

func _fengliu_get_mutation_corner() -> Vector2:
	var margin: float = float(_fengliu_cfg.laser_corner_margin)
	var corners: Array = [
		Vector2(_min_pos.x + margin, _min_pos.y + margin),
		Vector2(_max_pos.x - margin, _min_pos.y + margin),
		Vector2(_min_pos.x + margin, _max_pos.y - margin),
		Vector2(_max_pos.x - margin, _max_pos.y - margin),
	]
	return corners[_fengliu_get_pool_index() % corners.size()]


# 血池内顺序：leader = 0，后续 follower 按存活顺序依次 +1
func _fengliu_get_pool_index() -> int:
	if not _fengliu_is_follower:
		return 0
	var leader = _fengliu_get_pool_leader()
	if leader == null or not is_instance_valid(leader):
		return 0
	var followers = leader.get("_fengliu_followers")
	if followers == null:
		return 0
	var index: int = 1
	for i in range(followers.size()):
		var other = followers[i]
		if other == null or not is_instance_valid(other):
			continue
		if other == self:
			return index
		index += 1
	return 0


func _fengliu_apply_mutation_phase_to_pool(phase: int) -> void :
	for shadow in _fengliu_get_pool_shadows():
		if shadow == null or not is_instance_valid(shadow):
			continue
		shadow.fengliu_lives_left = fengliu_lives_left
		shadow._fengliu_set_mutation_phase(phase)


func _fengliu_set_mutation_phase(phase: int) -> void :
	var next_phase: int = max(0, int(phase))
	_fengliu_mutation_phase = next_phase
	_fengliu_remove_mutation_dash()
	_fengliu_stop_mutation_lasers()

	if next_phase <= 0:
		_fengliu_start_mutation_dash()
	elif next_phase == 1:
		# 异变 1：继续冲刺 + 召唤战斗机 + 跟随影子移动的旋转激光
		_fengliu_start_mutation_dash()
		_fengliu_mutation_summon_timer = _fengliu_cfg.jet_interval
		if not _fengliu_is_follower:
			_fengliu_summon_fighter_jets()
		_fengliu_create_mutation_lasers(next_phase)
	else:
		# 异变 2：影子继续冲刺移动、不再召唤；每个影子的激光中心固定在其对应角落
		_fengliu_start_mutation_dash()
		_fengliu_create_mutation_lasers(next_phase)


func _fengliu_start_mutation_dash() -> void :
	# 冲刺行为节点在 shadow.tscn 中静态配置参数；这里只挂接并初始化
	var dash = get_node_or_null("MutationDashBehavior")
	if dash == null:
		return
	if _fengliu_mutation_dash_behavior == dash:
		return
	if not _fengliu_mutation_dash_initialized:
		_fengliu_mutation_original_mass = mass
		dash.call("init", self)
		_fengliu_mutation_dash_initialized = true
	_fengliu_mutation_dash_behavior = dash
	_current_attack_behavior = dash


func _fengliu_remove_mutation_dash() -> void :
	if _fengliu_mutation_dash_behavior != null and is_instance_valid(_fengliu_mutation_dash_behavior):
		# 停掉 ChargingAttackBehavior 的独立计时器，避免进入异变2后回调又把 _can_move 打开
		var unlock_timer = _fengliu_mutation_dash_behavior.get("_unlock_move_timer")
		if unlock_timer is Timer:
			unlock_timer.stop()
		var recovery_timer = _fengliu_mutation_dash_behavior.get("_recovery_timer")
		if recovery_timer is Timer:
			recovery_timer.stop()
		if _current_attack_behavior == _fengliu_mutation_dash_behavior:
			_current_attack_behavior = _attack_behavior
		if _fengliu_mutation_original_mass > 0.0:
			mass = _fengliu_mutation_original_mass
		bonus_speed = 0.0
		_move_locked = false
		_current_movement = Vector2.ZERO
		if _animation_player != null and _animation_player.current_animation == shoot_animation_name:
			_animation_player.playback_speed = _idle_playback_speed
			if _animation_player.has_animation(_fengliu_animation_idle):
				_animation_player.play(_fengliu_animation_idle)
	_fengliu_mutation_dash_behavior = null
	if _current_attack_behavior == null:
		_current_attack_behavior = _attack_behavior


func _fengliu_summon_fighter_jets() -> void :
	var jet_scene = _fengliu_cfg.jet_scene
	if jet_scene == null:
		return
	var charmed_by: int = get_charmed_by_player_index()
	var base_angle: float = randf() * TAU
	var jet_count: int = max(1, int(_fengliu_cfg.jet_count))
	var spawn_radius: float = float(_fengliu_cfg.jet_spawn_radius)
	var spawn_margin: float = float(_fengliu_cfg.jet_spawn_margin)
	for i in range(jet_count):
		var angle: float = base_angle + float(i) * TAU / float(jet_count)
		var spawn_pos: Vector2 = global_position + Vector2.RIGHT.rotated(angle) * spawn_radius
		spawn_pos.x = clamp(spawn_pos.x, _min_pos.x + spawn_margin, _max_pos.x - spawn_margin)
		spawn_pos.y = clamp(spawn_pos.y, _min_pos.y + spawn_margin, _max_pos.y - spawn_margin)
		emit_signal("wanted_to_spawn_an_enemy", jet_scene, spawn_pos, self, charmed_by)


func _fengliu_create_mutation_lasers(phase: int) -> void :
	_fengliu_stop_mutation_lasers()
	var laser_scene = _fengliu_cfg.laser_scene
	if laser_scene == null:
		return
	var laser_count: int = max(1, int(_fengliu_cfg.laser_count_phase_two if phase >= 2 else _fengliu_cfg.laser_count_phase_one))
	_fengliu_mutation_laser_spin_speed = float(_fengliu_cfg.laser_spin_speed_phase_two if phase >= 2 else _fengliu_cfg.laser_spin_speed_phase_one)
	_fengliu_mutation_laser_root = Node2D.new()
	_fengliu_mutation_laser_root.name = "FengLiuShadowMutationLasers"
	_fengliu_mutation_laser_root.z_index = 1
	if get_parent() != null:
		# 激光挂在影子的父节点下：既不会被影子死亡/移动直接带走，也不会继承影子的放大缩放；
		# 异变 1 由 _physics_process 跟随影子，异变 2 固定在对应角落
		get_parent().add_child(_fengliu_mutation_laser_root)
		if phase >= 2:
			_fengliu_mutation_laser_root.global_position = _fengliu_get_mutation_corner()
		else:
			_fengliu_mutation_laser_root.global_position = global_position
	else:
		add_child(_fengliu_mutation_laser_root)
	_fengliu_mutation_laser_angle = 0.0
	for i in range(laser_count):
		var beam = laser_scene.instance()
		beam.name = "Laser%d" % i
		beam.rotation = float(i) * TAU / float(laser_count)
		_fengliu_mutation_laser_root.add_child(beam)
		if beam.has_method("setup"):
			beam.setup(self, int(_fengliu_get_pool_stats().damage), float(_fengliu_cfg.laser_tick_interval), float(_fengliu_cfg.laser_charge_time), float(_fengliu_cfg.laser_fire_time), float(_fengliu_cfg.laser_cooldown_time))
		_fengliu_mutation_lasers.push_back(beam)


func _fengliu_stop_mutation_lasers() -> void :
	_fengliu_mutation_lasers.clear()
	if _fengliu_mutation_laser_root != null and is_instance_valid(_fengliu_mutation_laser_root):
		_fengliu_mutation_laser_root.queue_free()
	_fengliu_mutation_laser_root = null
	_fengliu_mutation_laser_angle = 0.0
	_fengliu_mutation_laser_spin_speed = 0.0


func _fengliu_update_mutation_lasers(delta: float) -> void :
	if _fengliu_mutation_lasers.size() == 0:
		return
	_fengliu_mutation_laser_angle = fmod(_fengliu_mutation_laser_angle + _fengliu_mutation_laser_spin_speed * delta, TAU)
	for i in range(_fengliu_mutation_lasers.size()):
		var beam = _fengliu_mutation_lasers[i]
		if beam == null or not is_instance_valid(beam):
			continue
		beam.rotation = _fengliu_mutation_laser_angle + float(i) * TAU / float(_fengliu_mutation_lasers.size())


# ── 冰冻：暂停/恢复影子武器（冻结本体由 Enemy 扩展原生处理） ──────────────

func fengliu_apply_freeze(duration: float, source_player_index: int = -1) -> void :
	var was_frozen: bool = _fengliu_is_frozen
	.fengliu_apply_freeze(duration, source_player_index)
	if _fengliu_is_frozen and not was_frozen:
		_fengliu_pause_weapons()


func fengliu_clear_freeze() -> void :
	.fengliu_clear_freeze()
	_fengliu_resume_weapons()


func _fengliu_pause_weapons() -> void :
	for weapon in _fengliu_current_weapons:
		if weapon == null or not is_instance_valid(weapon):
			continue
		if _fengliu_freeze_paused_weapons.has(weapon):
			continue
		if weapon.is_physics_processing():
			weapon.set_physics_process(false)
			_fengliu_freeze_paused_weapons.push_back(weapon)


func _fengliu_resume_weapons() -> void :
	for weapon in _fengliu_freeze_paused_weapons:
		if weapon != null and is_instance_valid(weapon) and not weapon.is_physics_processing():
			weapon.set_physics_process(true)
	_fengliu_freeze_paused_weapons.clear()


