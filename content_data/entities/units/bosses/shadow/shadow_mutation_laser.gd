extends Node2D

# 影子异变激光：直接挂在 enemy_laser.tscn 上，复用原版贴图/蓄力动画/碰撞层，
# 但由影子异变控制为持续旋转光束（不继承 EnemyLaser，避免原版投射物生命周期把它回收）。

const CHARGE_TIME := 0.5
const FIRE_TIME := 1.6
const COOLDOWN_TIME := 1.0
const RECHECK_DELAY := 0.05
const LASER_SOUND_PATH := "res://projectiles/laser_enemy/laser.wav"

const STATE_CHARGE := 0
const STATE_FIRE := 1
const STATE_COOLDOWN := 2

var _sprite: Sprite
var _hitbox
var _anim_player: AnimationPlayer
var _aura_0: Sprite
var _aura_1: Sprite
var _aura_2: Sprite
var _laser_sound = null

var _fengliu_state := STATE_CHARGE
var _fengliu_charge_time := CHARGE_TIME
var _fengliu_fire_time := FIRE_TIME
var _fengliu_cooldown_time := COOLDOWN_TIME
var _fengliu_charge_timer := CHARGE_TIME
var _fengliu_fire_timer := 0.0
var _fengliu_cooldown_timer := 0.0
var _fengliu_active := false
var _fengliu_tick_interval := 0.4
var _fengliu_tick_timer := 0.0
var _fengliu_reenable_timer := 0.0


func _ready() -> void :
	z_index = 1
	_sprite = get_node_or_null("Sprite") as Sprite
	_hitbox = get_node_or_null("Hitbox")
	_anim_player = get_node_or_null("AnimationPlayer") as AnimationPlayer
	_aura_0 = get_node_or_null("aura_0") as Sprite
	_aura_1 = get_node_or_null("aura_1") as Sprite
	_aura_2 = get_node_or_null("aura_2") as Sprite
	_laser_sound = load(LASER_SOUND_PATH)
	_fengliu_begin_charge()


func setup(from_node, p_damage: int, p_tick_interval: float, p_charge_time: float = CHARGE_TIME, p_fire_time: float = FIRE_TIME, p_cooldown_time: float = COOLDOWN_TIME) -> void :
	_hitbox.from = from_node
	_hitbox.damage = max(1, int(p_damage))
	_hitbox.effects = []
	_hitbox.burning_data = null
	_hitbox.is_healing = false
	_hitbox.deals_damage = true
	_hitbox.ignored_objects.clear()
	_hitbox.collision_layer = 16
	_hitbox.collision_mask = 2
	_hitbox.monitoring = false
	_hitbox.monitorable = true
	_fengliu_tick_interval = max(0.05, float(p_tick_interval))
	_fengliu_charge_time = max(0.05, float(p_charge_time))
	_fengliu_fire_time = max(0.05, float(p_fire_time))
	_fengliu_cooldown_time = max(0.0, float(p_cooldown_time))
	if _fengliu_state == STATE_CHARGE:
		_fengliu_charge_timer = _fengliu_charge_time


func _fengliu_begin_charge() -> void :
	_fengliu_state = STATE_CHARGE
	_fengliu_active = false
	_fengliu_charge_timer = _fengliu_charge_time
	_fengliu_fire_timer = 0.0
	_fengliu_cooldown_timer = 0.0
	_fengliu_tick_timer = 0.0
	_fengliu_reenable_timer = 0.0
	_hitbox.active = false
	_hitbox.disable()
	if _sprite != null:
		_sprite.hide()
	if _aura_0 != null:
		_aura_0.hide()
	if _aura_1 != null:
		_aura_1.hide()
	if _aura_2 != null:
		_aura_2.hide()
	if _anim_player != null:
		_anim_player.stop()
		if _anim_player.has_animation("Charge"):
			_anim_player.play("Charge")
	var sound_manager = get_node_or_null("/root/SoundManager")
	if sound_manager != null and _laser_sound != null:
		sound_manager.playSingle(_laser_sound, 0, 0.2, true, 0.5)
	if _sprite != null:
		if not _sprite.material:
			_sprite.material = load("res://resources/shaders/projectile_outline_shadermat.tres")
		var progress_data = get_node_or_null("/root/ProgressData")
		var highlighting: bool = progress_data != null and progress_data.settings.projectile_highlighting
		if highlighting and _sprite.material != null and _sprite.texture != null:
			_sprite.material.set_shader_param("texture_size", _sprite.texture.get_size())
			_sprite.material.set_shader_param("outline_color_0", Color.black)
		elif _sprite.material != null:
			_sprite.material.set_shader_param("texture_size", Vector2(0, 0))
			_sprite.material.set_shader_param("outline_color_0", Color(0, 0, 0, 0))


func _fengliu_activate() -> void :
	_fengliu_state = STATE_FIRE
	_fengliu_active = true
	_fengliu_fire_timer = _fengliu_fire_time
	_fengliu_reenable_timer = 0.0
	_hitbox.active = true
	_hitbox.enable()
	if _sprite != null:
		_sprite.show()
	if _aura_0 != null:
		_aura_0.show()
	if _aura_1 != null:
		_aura_1.show()
	if _aura_2 != null:
		_aura_2.show()
	_fengliu_tick_timer = _fengliu_tick_interval


func _fengliu_begin_cooldown() -> void :
	_fengliu_state = STATE_COOLDOWN
	_fengliu_active = false
	_fengliu_fire_timer = 0.0
	_fengliu_tick_timer = 0.0
	_fengliu_reenable_timer = 0.0
	_hitbox.active = false
	_hitbox.disable()
	if _sprite != null:
		_sprite.hide()
	if _aura_0 != null:
		_aura_0.hide()
	if _aura_1 != null:
		_aura_1.hide()
	if _aura_2 != null:
		_aura_2.hide()
	if _fengliu_cooldown_time <= 0.0:
		_fengliu_begin_charge()
	else:
		_fengliu_cooldown_timer = _fengliu_cooldown_time


func _get_time_factor() -> float:
	var from = _hitbox.from if _hitbox != null else null
	if is_instance_valid(from) and "_is_charmed" in from and from._is_charmed:
		return 1.0
	return EntityService.enemy_time_factor


func _physics_process(delta: float) -> void :
	delta *= _get_time_factor()
	match _fengliu_state:
		STATE_CHARGE:
			_fengliu_charge_timer -= delta
			if _fengliu_charge_timer <= 0.0:
				_fengliu_activate()
		STATE_FIRE:
			_fengliu_fire_timer -= delta
			if _fengliu_fire_timer <= 0.0:
				_fengliu_begin_cooldown()
				return
			# 开火期间与玩家 Hurtbox 重叠时周期性短暂关闭再启用碰撞体，让 area_entered
			# 重新触发，走原版 Hitbox -> Unit.hurt_area_entered_deferred 的物理命中链路。
			if _fengliu_reenable_timer > 0.0:
				_fengliu_reenable_timer -= delta
				if _fengliu_reenable_timer <= 0.0:
					_hitbox.enable()
					_fengliu_tick_timer = _fengliu_tick_interval
				return
			_fengliu_tick_timer -= delta
			if _fengliu_tick_timer <= 0.0:
				_hitbox.disable()
				_fengliu_reenable_timer = RECHECK_DELAY
		STATE_COOLDOWN:
			_fengliu_cooldown_timer -= delta
			if _fengliu_cooldown_timer <= 0.0:
				_fengliu_begin_charge()


func _on_Hitbox_hit_something(thing_hit: Node, damage_dealt: int) -> void :
	# 持续光束不因命中而消失；每次造成伤害时按原版小水坑规格在命中点生成进化水坑
	if damage_dealt <= 0 or _hitbox == null or thing_hit == null or not is_instance_valid(thing_hit):
		return

	var from = _hitbox.from
	if is_instance_valid(from) and "_is_charmed" in from and from._is_charmed:
		return
		
	if is_instance_valid(from) and from.has_method("spawn_evolution_puddle_at"):
		from.spawn_evolution_puddle_at(thing_hit.global_position, true)
