extends "res://entities/units/player/player.gd"



# 湿滑地面滑行
const FENGLIU_SLIDE_ACCELERATION: float = 900.0
const FENGLIU_SLIDE_FRICTION: float = 300.0
const FENGLIU_SLIDE_STOP_SPEED: float = 8.0

# 护盾减伤上限
const FENGLIU_MAX_SHIELD_DAMAGE_REDUCTION: int = 99

var _fengliu_slippery_sources: Array = []
var _fengliu_slide_velocity: Vector2 = Vector2.ZERO
var _fengliu_was_on_slippery: bool = false
var _fengliu_temp_gains_suspended: bool = false


var effect_fengliu_consumable_stats = Keys.generate_hash("fengliu_consumable_stats")
var effect_fengliu_effect_box_stats = Keys.generate_hash("fengliu_box_stats")
var effect_fengliu_effect_stat_hit_protection = Keys.generate_hash("fengliu_stat_hit_protection")
var effect_fengliu_regen_hit_protection = Keys.generate_hash("fengliu_regen_hit_protection")
var effect_fengliu_temp_stats_on_hit_protection = Keys.generate_hash("fengliu_temp_stats_on_hit_protection")
var effect_fengliu_not_moving_explosion = Keys.generate_hash("fengliu_not_moving_explosion")
var effect_fengliu_can_one_not_moving_explosion = Keys.generate_hash("fengliu_can_one_not_moving_explosion")
var effect_fengliu_picked_up_consumable_add_size = Keys.generate_hash("fengliu_picked_up_consumable_add_size")
var effect_fengliu_explode_on_shield_broken: int = Keys.generate_hash("fengliu_explode_on_shield_broken")
var effect_fengliu_no_hit_material: int = Keys.generate_hash("fengliu_no_hit_material")
var effect_fengliu_full_shield_stat_link: int = Keys.generate_hash("fengliu_full_shield_stat_link")
var effect_fengliu_shield_to_hit_protection_front = Keys.generate_hash("fengliu_shield_to_hit_protection_front")
var effect_fengliu_shield_set_hit_protection = Keys.generate_hash("fengliu_shield_set_hit_protection")
var effect_fengliu_shield_not_regen = Keys.generate_hash("fengliu_shield_not_regen")
var effect_fengliu_shield_hp_together = Keys.generate_hash("fengliu_shield_hp_together")
var effect_fengliu_random_primary_stats_on_shield_broken = Keys.generate_hash("fengliu_random_primary_stats_on_shield_broken")
var effect_fengliu_hold_attract_nearby_consumables_hash = Keys.generate_hash("fengliu_hold_attract_nearby_consumables")
var effect_fengliu_mutation_fruit_extra_mutation = Keys.generate_hash("fengliu_mutation_fruit_extra_mutation")
var effect_fengliu_acid_puddle_reverse: int = Keys.generate_hash("fengliu_acid_puddle_reverse")
var effect_fengliu_below_hp: int = Keys.generate_hash("fengliu_below_hp")
var effect_fengliu_bomb: int = Keys.generate_hash("fengliu_bomb")
var effect_fengliu_bomb_explosion: int = Keys.generate_hash("fengliu_bomb_explosion")


var fengliu_shield_hash: int = Keys.generate_hash("stat_fengliu_shield")
var fengliu_reduce_shield_damage_hash = Keys.generate_hash("fengliu_reduce_shield_damage")
var fengliu_consumable_shield_regen_hash = Keys.generate_hash("fengliu_consumable_shield_regen")
var fengliu_hit_shield_drop_consumable_hash = Keys.generate_hash("fengliu_hit_shield_drop_consumable")
var fengliu_hit_drop_backpack_item_hash = Keys.generate_hash("fengliu_hit_drop_backpack_item")
var fengliu_overheal_hash: int = Keys.generate_hash("fengliu_overheal")


var fengliu_item_plastic_fruit_basket_hash = Keys.generate_hash("item_plastic_fruit_basket")
var fengliu_item_plastic_candy_jar_hash = Keys.generate_hash("item_plastic_candy_jar")


var _max_hit_protection = 0
var _fengliu_bomb_used: int = 0
var _regen_hit_protection_timer = null
var _player_ui = null
var _regen_hit_protection = []
var _not_moving_explosion_timer
var _can_not_moving_explosio = false
var _clean_up_room_timer
var _exploding_on_clean_up_room
var _scale_value = 1 

var fengliu_shield = 0
var _fengliu_last_shield_cap: float = 0.0
var _fengliu_shield_cap_initialized: bool = false
var fengliu_shield_regen_delay: float = 3.0
var fengliu_shield_regen_tick: float = 1.0
var fengliu_shield_regen_rate: float = 0.1

var _fengliu_shield_regen_timer: = FixedTimer.new(3.0)
var _fengliu_shield_regen_pool: float = 0.0
var _fengliu_shield_reduce_pool: float = 0.0
var _fengliu_in_hp_regen: bool = false

var _fengliu_no_hit_material_effects: Array = []
var _fengliu_no_hit_material_timers: Array = []
var _fengliu_no_hit_material_disabled: Array = []
var _fengliu_full_shield_sync_running: bool = false
var _fengliu_full_shield_sync_pending: bool = false
var _fengliu_full_shield_temp_grants: Dictionary = {}
var _fengliu_shield_hud_refresh_pending: bool = false


var _fengliu_hold_attract_nearby_consumables = false


# 盾恢复信号
signal fengliu_shield_gained(value, player_index)
# 盾扣减信号
signal fengliu_shield_lost(value, player_index)


# 计算动态概率
static func fengliu_get_dynamic_chance(init_chance: int, add_chance: int = 0, stat_count: int = 0) -> float:
	# 基础概率 + 属性数 * 每点加成
	var dynamic_chance = init_chance + (stat_count * (add_chance / 100.0))
	# 上限 100
	if dynamic_chance > 100:
		return 100.0 / 100
		
	return dynamic_chance / 100


# 扩展防护效果初始化
func _ready() -> void :
    # 配置防护值
    var effects = RunData.get_player_effect(effect_fengliu_effect_stat_hit_protection, player_index)
    if effects.size() > 0:
        var effect = effects[0]
        _hit_protection += int(Utils.get_stat(effect[0], player_index) / effect[1])
        _max_hit_protection = _hit_protection
    
    # 配置防护回复
    effects = RunData.get_player_effect(effect_fengliu_regen_hit_protection, player_index)
    if effects.size() > 0:
        _regen_hit_protection_timer = FixedTimer.new(effects[0][2])
        _regen_hit_protection = effects[0]

    # 配置静止爆炸
    effects = RunData.get_player_effect(effect_fengliu_not_moving_explosion, player_index)
    if effects.size() > 0 and effects[0] is Effect:
        var not_moving_wait_time = effects[0].get("wait_time")
        var not_moving_clean_up_explosion = effects[0].get("exploding_on_clean_up_room")
        _not_moving_explosion_timer = FixedTimer.new(1.0 if not_moving_wait_time == null else not_moving_wait_time)
        _clean_up_room_timer = FixedTimer.new(1)
        _can_not_moving_explosio = false
        _exploding_on_clean_up_room = false if not_moving_clean_up_explosion == null else not_moving_clean_up_explosion

    effects = RunData.get_player_effect(effect_fengliu_hold_attract_nearby_consumables_hash, player_index)
    if effects.size() > 0:
        _fengliu_hold_attract_nearby_consumables = true
    
    # 配置盾值
    fengliu_shield = Utils.get_stat(fengliu_shield_hash, player_index)
    # 记录上限基线，供局内上限变化时按差值补盾
    _fengliu_last_shield_cap = fengliu_shield
    _fengliu_shield_cap_initialized = true

    # 配置未受伤奖励材料（逐实例计时器）
    fengliu_sync_no_hit_material_timers()

    # 配置满盾联动（初始盾值即按满/不满判定）
    fengliu_sync_full_shield_stat_link()

    # 订阅回盾信号（击杀回盾等来源）
    if not RunData.is_connected("fengliu_shield_regen", self, "fengliu_on_shield_regen_signal"):
        var _error_regen = RunData.connect("fengliu_shield_regen", self, "fengliu_on_shield_regen_signal")


# 生成一个消耗品模拟树
func _fengliu_drop_consumable() -> void:
    var main = get_tree().current_scene

    var old_stats = stats
    var tree_stats = stats.duplicate()
    tree_stats.can_drop_consumables = true
    tree_stats.base_drop_chance = 1.0
    tree_stats.item_drop_chance = 0.2
    tree_stats.min_consumable_tier = Tier.COMMON
    tree_stats.max_consumable_tier = Tier.COMMON
    stats = tree_stats

    main.spawn_consumables(self)
    stats = old_stats


# 获取玩家 UI
func fengliu_get_player_ui() -> PlayerUIElements:
    # 缓存玩家UI
    if _player_ui == null:
        var main = get_node("/root/Main")
        _player_ui = main._players_ui[player_index]
    
    return _player_ui


# 扩展每帧防护与爆炸计时
func _physics_process(delta: float) -> void :
    # 防护回复计时
    if _regen_hit_protection_timer != null and _regen_hit_protection_timer.try_loop(delta) > 0:
        fengliu_on_regen_hit_protection()

    # 静止爆炸计时
    if _not_moving_explosion_timer != null and _not_moving_explosion_timer.try_loop(delta) > 0:
        fengliu_on_moving_explosion_timeout()

    # 清理房间计时
    if _clean_up_room_timer != null and _clean_up_room_timer.try_loop(delta) > 0:
        fengliu_on_clean_up_room()

    # 回盾计时：满 3 秒静默后开始，之后固定 1 秒一跳
    var shield_regen_loop: int = _fengliu_shield_regen_timer.try_loop(delta)
    if shield_regen_loop > 0:
        fengliu_on_shield_regen(shield_regen_loop)

    # 生命满但护盾低于「过量恢复」上限：让生命恢复计时继续跑，溢出量转盾
    if _health_regen_timer.is_stopped() and fengliu_can_continue_hp_regen():
        _health_regen_timer.start()

    # 未受伤计时：每个效果实例各自计时，满一轮结算一次材料（先同步槽位变化）
    fengliu_sync_no_hit_material_timers()
    for i in _fengliu_no_hit_material_timers.size():
        # 受伤后本波失效的实例不再计时
        if i < _fengliu_no_hit_material_disabled.size() and _fengliu_no_hit_material_disabled[i]:
            continue
        var no_hit_material_loop: int = _fengliu_no_hit_material_timers[i].try_loop(delta)
        if no_hit_material_loop > 0:
            fengliu_on_no_hit_material(_fengliu_no_hit_material_effects[i], no_hit_material_loop)

    if _fengliu_hold_attract_nearby_consumables:
        _attract_nearby_consumables()

    # 低于生命阈值效果：进入低血量时执行子类操作
    fengliu_update_below_hp_effects()


# 属性池升级效果消耗武器：直接从武器栏移除
func fengliu_remove_consumed_weapon(weapon: Weapon) -> void:
	if weapon == null or not current_weapons.has(weapon):
		return

	var dlc_data = ItemService.get_dlc_data_by_id("primal_dread")
	if dlc_data != null:
		var weapon_ref = RunData.get_player_weapons_ref(player_index)
		if weapon.weapon_pos >= 0 and weapon.weapon_pos < weapon_ref.size():
			dlc_data.refund_weapon_meca_parts(weapon_ref[weapon.weapon_pos], player_index)

	RunData.remove_weapon_by_index(weapon.weapon_pos, player_index)

	current_weapons.erase(weapon)

	for current_weapon in current_weapons:
		if current_weapon.weapon_pos > weapon.weapon_pos:
			current_weapon.weapon_pos -= 1

	weapon.queue_free()


# 低于生命阈值效果分发：每帧检查，只在进入低血量时触发一次
func fengliu_update_below_hp_effects() -> void:
	var effects = RunData.get_player_effects(player_index)
	if not effects.has(effect_fengliu_below_hp) or not (effects[effect_fengliu_below_hp] is Array):
		return

	var below_hp_effects: Array = effects[effect_fengliu_below_hp]
	if below_hp_effects.size() == 0:
		return

	# 死亡 / 清场：强制退出，撤销低血量期间的临时状态
	if dead or cleaning_up:
		for effect in below_hp_effects:
			if effect != null and effect.has_method("fengliu_below_hp_force_reset"):
				effect.fengliu_below_hp_force_reset(player_index)
		return

	if max_stats.health <= 0:
		return

	for effect in below_hp_effects:
		if effect == null or not effect.has_method("fengliu_below_hp_tick_state"):
			continue

		# 每个效果执行前重新算比例：前一个效果回血后，后续效果应看到新血量
		if max_stats.health <= 0:
			return
		var health_ratio: float = float(current_stats.health) / float(max_stats.health) * 100.0
		effect.fengliu_below_hp_tick_state(player_index, health_ratio)


# 波末复位：退出低血量状态（由 main.clean_up_room 调用）
func fengliu_below_hp_reset_all() -> void:
	var effects = RunData.get_player_effects(player_index)
	if not effects.has(effect_fengliu_below_hp) or not (effects[effect_fengliu_below_hp] is Array):
		return

	for effect in effects[effect_fengliu_below_hp]:
		if effect != null and effect.has_method("fengliu_below_hp_force_reset"):
			effect.fengliu_below_hp_force_reset(player_index)


# 扩展属性刷新 护盾上限提高时按差值补充可用护盾
func update_player_stats(reset_current_health: = false) -> void :
    .update_player_stats(reset_current_health)

    var shield_cap: float = Utils.get_stat(fengliu_shield_hash, player_index)
    # 首次调用（_ready 尚未播种）只记基线，不补盾
    if not _fengliu_shield_cap_initialized:
        _fengliu_shield_cap_initialized = true
        _fengliu_last_shield_cap = shield_cap
        return

    var shield_cap_increase: float = shield_cap - _fengliu_last_shield_cap
    _fengliu_last_shield_cap = shield_cap

    # 只处理上限提高
    if shield_cap_increase <= 0.0:
        # 上限下降：数值保留，只让条与文本按新上限刷新
        if abs(shield_cap_increase) > 0.0001:
            fengliu_request_shield_hud_refresh()
        return

    var shield_before: float = fengliu_shield
    # 已超上限的部分保持不动
    fengliu_shield = max(shield_before, min(shield_before + shield_cap_increase, shield_cap))

    if fengliu_shield != shield_before:
        # 上限提高会让盾重新变满
        fengliu_sync_full_shield_stat_link()

    var gained: int = int(round(fengliu_shield)) - int(round(shield_before))
    if gained > 0:
        emit_signal("fengliu_shield_gained", gained, player_index)
    elif fengliu_shield != shield_before:
        # 小数位补盾（取整后 0）：不发 +x，但盾条要按小数变化刷新
        fengliu_request_shield_hud_refresh()


func enable_hurtbox() -> void:
    if RunData.invulnerable or DebugService.invulnerable:
        return

    .enable_hurtbox()


func fengliu_get_bomb_count() -> int:
    var effects = RunData.get_player_effects(player_index)
    if not effects.has(effect_fengliu_bomb):
        return 0

    var stored = effects[effect_fengliu_bomb]
    var total: int = 0
    if stored is Array:
        for entry in stored:
            if entry is Object:
                total += int(entry.get("value"))
            else:
                total += int(entry)
    else:
        total = int(stored)
    return int(max(0, total - _fengliu_bomb_used))


func fengliu_can_trigger_bomb() -> bool:
    if dead:
        return false

    if not RunData.is_coop_run and player_index != 0:
        return false

    if not RunData.wave_in_progress:
        return false

    if get_tree().paused:
        return false

    return fengliu_get_bomb_count() > 0


# 当前玩家对应的输入设备（非合作模式返回 -1，用未加后缀的动作）
func fengliu_get_bomb_device() -> int:
    if not RunData.is_coop_run:
        return -1

    if player_index < 0 or player_index >= CoopService.connected_players.size():
        return -1

    return int(CoopService.connected_players[player_index][0])


# 多名键盘玩家共用空格时，同一帧只让一位玩家消耗炸弹
func fengliu_claim_shared_bomb_key() -> bool:
    if not RunData.is_coop_run:
        return false

    if fengliu_get_bomb_device() < CoopService.KEYBOARD_REMAPPED_DEVICE_ID:
        return false

    var scene = Utils.get_scene_node()
    if scene == null:
        return false

    var frame := Engine.get_physics_frames()
    if scene.has_meta("fengliu_bomb_claim_frame") and int(scene.get_meta("fengliu_bomb_claim_frame")) == frame:
        return true

    scene.set_meta("fengliu_bomb_claim_frame", frame)
    return false


# 炸弹键位
func _input(event: InputEvent) -> void :
    if not (event is InputEventKey or event is InputEventJoypadButton):
        return

    if not event.is_pressed():
        return

    if event is InputEventKey and event.echo:
        return

    if not fengliu_can_trigger_bomb():
        return

    var action := "fengliu_bomb"
    var device := fengliu_get_bomb_device()
    if device >= 0:
        action = "fengliu_bomb_%d" % device

    if not event.is_action_pressed(action):
        return

    if fengliu_claim_shared_bomb_key():
        return

    fengliu_use_bomb()


func fengliu_use_bomb() -> void:
    _fengliu_bomb_used += 1
    
    if not RunData.get_player_effects(player_index).has(effect_fengliu_bomb_explosion):
        return

    fengliu_spawn_bomb_entity()


func fengliu_spawn_bomb_entity() -> void:
    var scene = Utils.get_scene_node()
    if scene == null:
        RunData.handle_explode_effect(effect_fengliu_bomb_explosion, global_position, player_index)
        return

    var bomb_scene = scene.get_meta("fengliu_bomb_entity_scene") if scene.has_meta("fengliu_bomb_entity_scene") else null
    if bomb_scene == null:
        bomb_scene = load("res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/bomb/bomb_entity.tscn")
        scene.set_meta("fengliu_bomb_entity_scene", bomb_scene)

    if bomb_scene == null:
        RunData.handle_explode_effect(effect_fengliu_bomb_explosion, global_position, player_index)
        return

    var bomb_entity = bomb_scene.instance()
    bomb_entity.set("player_index", player_index)
    bomb_entity.set("explosion_key", effect_fengliu_bomb_explosion)
    scene.add_child(bomb_entity)
    var bomb_node = bomb_entity as Node2D
    if bomb_node != null:
        bomb_node.global_position = global_position + Vector2(0, 10)



# 扩展受伤防护
func take_damage(value: int, args: TakeDamageArgs) -> Array:
    if (RunData.invulnerable or DebugService.invulnerable) and not (args.hitbox and args.hitbox.is_healing):
        return [0, 0, false]

    # 受伤启动防护回复并加临时属性
    if _regen_hit_protection_timer != null and (_invincibility_timer.is_stopped() or args.bypass_invincibility):
        if _regen_hit_protection_timer.is_stopped():
            _regen_hit_protection_timer.start()

        for effect in RunData.get_player_effect(effect_fengliu_temp_stats_on_hit_protection, player_index):
            TempStats.add_stat(effect[0], effect[1], player_index)

    # 盾优先吃这次伤害
    if fengliu_can_shield_take_damage(value, args):
        var previous_armor_applied: bool = args.armor_applied
        var incoming_damage: int = value
        var shield_broken: bool = false
        # 护盾减伤
        var reduce_shield_damage = RunData.get_player_effect(fengliu_reduce_shield_damage_hash, player_index)

        if reduce_shield_damage < 0:
            reduce_shield_damage = 0
        elif reduce_shield_damage > FENGLIU_MAX_SHIELD_DAMAGE_REDUCTION:
            reduce_shield_damage = FENGLIU_MAX_SHIELD_DAMAGE_REDUCTION

        # 抵消型护盾 每次受击固定消耗的护盾点数
        var shield_hit_protection_damage: int = RunData.get_player_effect(effect_fengliu_shield_set_hit_protection, player_index)
        var shield_hp_together: bool = RunData.get_player_effect(effect_fengliu_shield_hp_together, player_index) > 0

        if shield_hp_together:
            incoming_damage = incoming_damage / 2

        var reduce: float = (100.0 - reduce_shield_damage) / 100.0
        var shield_before: float = fengliu_shield
        var pool_before: float = _fengliu_shield_reduce_pool
        
        var shield_spent: float = incoming_damage * reduce + _fengliu_shield_reduce_pool
        if shield_hit_protection_damage > 0 and shield_before >= shield_hit_protection_damage:
            shield_spent = shield_hit_protection_damage

        var shield_spent_int: int = int(floor(shield_spent))
        _fengliu_shield_reduce_pool = shield_spent - shield_spent_int

        var shield_lost: int = _fengliu_take_shield(shield_spent_int)
        if fengliu_shield > 0:
            # 全吸收
            value = 0
            args.armor_applied = false
        else:
            # 打穿
            var absorbed_damage: int = int(round(max(0.0, shield_before - pool_before) / reduce))
            if shield_before >= shield_hit_protection_damage and shield_hit_protection_damage > 0:
                value = 0
            else:
                value = incoming_damage - absorbed_damage
                shield_broken = true

        if shield_hp_together:
            value += incoming_damage
            args.armor_applied = true

        # 非正伤害不结算
        if value <= 0:
            value = 0
            args.armor_applied = false

        # 盾全吸收时临时清空抵消次数
        var shield_full_absorb: bool = value <= 0
        var hit_protection_before: int = _hit_protection
        if shield_full_absorb:
            _hit_protection = 0

        var damage_taken = .take_damage(value, args)
        if shield_full_absorb:
            _hit_protection = hit_protection_before
            if fengliu_get_player_ui() != null:
                fengliu_get_player_ui().update_hit_protection_count(self, _hit_protection)


        args.armor_applied = previous_armor_applied
        # 被闪避的伤害不吃盾：退还（静默，不飘 -x）
        if damage_taken.size() > 2 and damage_taken[2]:
            fengliu_shield = min(fengliu_shield + shield_lost, Utils.get_stat(fengliu_shield_hash, player_index))
            _fengliu_shield_reduce_pool = pool_before
            # 静默退还也要让盾条恢复
            fengliu_request_shield_hud_refresh()
        else:
            if shield_lost > 0:
                emit_signal("fengliu_shield_lost", shield_lost, player_index)
                
            # 受击后重新开始回盾静默计时
            fengliu_restart_shield_regen_delay()
            # 破盾触发：材料计时失效（+ 破盾爆炸，不含自伤）
            if shield_broken:
                fengliu_on_shield_broken(args.from != self)

        fengliu_sync_full_shield_stat_link()

        # 掉血
        if damage_taken.size() > 1 and damage_taken[1] > 0:
            fengliu_on_hit_dmg()

        return damage_taken

    var damage_taken_without_shield = .take_damage(value, args)
    fengliu_restart_shield_regen_delay()
    # 掉血
    if damage_taken_without_shield.size() > 1 and damage_taken_without_shield[1] > 0:
        fengliu_on_hit_dmg()
    return damage_taken_without_shield


# 酸液 tick 拦截
func on_damage_effect(value: int, armor_applied: bool, dodgeable: bool, from = null) -> void:
    if from == null and armor_applied and not dodgeable and fengliu_has_acid_puddle_reverse():
        if value > 0:
            on_healing_effect(value)
        return
    .on_damage_effect(value, armor_applied, dodgeable, from)


func fengliu_has_acid_puddle_reverse() -> bool:
    return not RunData.get_player_effect(effect_fengliu_acid_puddle_reverse, player_index).empty()


# 扣盾
func fengliu_deduct_shield(amount: int) -> int:
    var lost: int = _fengliu_take_shield(amount)
    if lost > 0:
        emit_signal("fengliu_shield_lost", lost, player_index)
        fengliu_sync_full_shield_stat_link()

    return lost


func fengliu_hit_shield_drop_consumable() -> void:
    var hit_shield_drop_consumable = RunData.get_player_effect(fengliu_hit_shield_drop_consumable_hash, player_index) / 100.0
    if hit_shield_drop_consumable <= 0:
        return

    var hit_shield_drop_consumable_count = int(hit_shield_drop_consumable)
    var hit_shield_drop_consumable_chance = hit_shield_drop_consumable - hit_shield_drop_consumable_count

    # 必掉份数 + 小数概率补一份
    for _i in hit_shield_drop_consumable_count:
        _fengliu_drop_consumable()
        RunData.add_tracked_value(player_index, fengliu_item_plastic_fruit_basket_hash, 1)
        
    if Utils.get_chance_success(hit_shield_drop_consumable_chance):
        _fengliu_drop_consumable()
        RunData.add_tracked_value(player_index, fengliu_item_plastic_fruit_basket_hash, 1)


# 盾值扣减
func _fengliu_take_shield(amount: int) -> int:
    if amount <= 0 or dead or fengliu_shield <= 0:
        return 0

    var shield_before: float = fengliu_shield
    fengliu_shield = max(0.0, shield_before - amount)
    var lost: int = int(round(shield_before)) - int(round(fengliu_shield))

    if lost <= 0:
        # 只扣了零头（取整后 0）：不发 -x，但盾条要按小数变化刷新
        if fengliu_shield != shield_before:
            fengliu_request_shield_hud_refresh()
        return 0

    # 打穿时零头池一并结算
    if fengliu_shield <= 0.0:
        _fengliu_shield_reduce_pool = 0.0

    fengliu_hit_shield_drop_consumable()
    return lost


func fengliu_hit_lost_item() -> void:
    for player_item in RunData.get_player_items(player_index):
        if player_item.get("is_hit_lost_item") != true:
            continue

        RunData.remove_item(player_item, player_index)


func fengliu_on_hit_dmg() -> void:
    RunData.fengliu_rotate_shop_character(player_index)
    fengliu_hit_lost_item()
    fengliu_hit_drop_backpack_item()
    fengliu_no_hit_material()


# 受击时随机将背包里的一件道具掉落为道具消耗品（跳过角色）
func fengliu_hit_drop_backpack_item() -> void:
    var effects = RunData.get_player_effect(fengliu_hit_drop_backpack_item_hash, player_index)
    if effects.size() == 0:
        return

    var candidates: Array = []
    for player_item in RunData.get_player_items(player_index):
        if player_item == null:
            continue
        if player_item is CharacterData or player_item.get_category() == Category.CHARACTER:
            continue
        candidates.push_back(player_item)

    if candidates.empty():
        return

    var item_data = Utils.get_rand_element(candidates)
    var main = get_tree().current_scene
    if main == null or not main.has_method("on_consumable_picked_up"):
        return

    RunData.remove_item(item_data, player_index, false, false)

    var consumable_data = ItemService.get_element(ItemService.consumables, Keys.consumable_fruit_hash).duplicate()
    var item_icon = item_data.get_icon()
    if item_icon != null:
        consumable_data.icon = item_icon
    consumable_data.set_meta(ItemService.FENGLIU_INTERCEPT_ITEM_META, item_data)

    var consumable = main.get_node_from_pool(main._consumable_pool_id, main._consumables_container)
    if consumable == null:
        consumable = main.consumable_scene.instance()
        main._consumables_container.call_deferred("add_child", consumable)
        var _error = consumable.connect("picked_up", main, "on_consumable_picked_up")
        yield(consumable, "ready")

    consumable.already_picked_up = false
    consumable.consumable_data = consumable_data
    consumable.set_texture(consumable_data.icon)
    # 散落到玩家基础拾取半径(150)之外，避免落点太近被角色挡住或立刻吸回
    var drop_angle = rand_range(0, TAU)
    var drop_distance = rand_range(180, 320)
    var drop_pos = global_position + Vector2.RIGHT.rotated(drop_angle) * drop_distance
    var push_back_destination = ZoneService.get_rand_pos_in_area(drop_pos, 0, 0)
    consumable.drop(global_position, 0, push_back_destination)
    main._consumables.push_back(consumable)


# 破盾触发
func fengliu_on_shield_broken(can_explode: bool = true) -> void:
    var random_stat_count = RunData.get_player_effect(effect_fengliu_random_primary_stats_on_shield_broken, player_index)

    for _i in random_stat_count:
        RunData.add_stat(RunData.get_random_primary_stats(), 1, player_index)
        RunData.add_tracked_value(player_index, fengliu_item_plastic_candy_jar_hash, 1)
            
    if not can_explode or RunData.get_player_effect(effect_fengliu_explode_on_shield_broken, player_index).size() == 0:
        return

    RunData.handle_explode_effect(effect_fengliu_explode_on_shield_broken, global_position, player_index)


# 盾能否吃下这次伤害
func fengliu_can_shield_take_damage(value: int, args: TakeDamageArgs) -> bool:
    if value <= 0 or dead or fengliu_shield <= 0:
        return false

    if _hit_protection != 0:
        return RunData.get_player_effect(effect_fengliu_shield_to_hit_protection_front, player_index) > 0

    if args.hitbox != null and args.hitbox.is_healing:
        return false

    if not _invincibility_timer.is_stopped() and not args.bypass_invincibility:
        return false

    return true


# 受击后重新开始回盾静默计时
func fengliu_restart_shield_regen_delay() -> void:
    _fengliu_shield_regen_pool = 0.0
    _fengliu_shield_regen_timer.wait_time = fengliu_shield_regen_delay
    _fengliu_shield_regen_timer.start()


# 盾 HUD 刷新：合并到帧末执行，避免同帧多次重建状态项
# 约定：任何修改 fengliu_shield 且不发 gained / lost / cap_changed 的新路径，都必须调用本函数
func fengliu_request_shield_hud_refresh() -> void:
    if _fengliu_shield_hud_refresh_pending:
        return

    _fengliu_shield_hud_refresh_pending = true
    call_deferred("_fengliu_flush_shield_hud_refresh")


func _fengliu_flush_shield_hud_refresh() -> void:
    _fengliu_shield_hud_refresh_pending = false
    var main = Utils.get_scene_node()
    if main != null and main.has_method("fengliu_on_player_shield_changed"):
        # 只刷当前玩家；该函数自带 _players / _players_ui 边界与 dead 判断
        main.fengliu_on_player_shield_changed(0, player_index)


# 材料计时开了 disable_on_hit 的实例本波失效，其余重新计时
func fengliu_no_hit_material() -> void:
    for i in _fengliu_no_hit_material_timers.size():
        if i < _fengliu_no_hit_material_effects.size() and _fengliu_no_hit_material_effects[i].disable_on_hit:
            if i < _fengliu_no_hit_material_disabled.size():
                _fengliu_no_hit_material_disabled[i] = true
            _fengliu_no_hit_material_timers[i].stop()
            continue
        _fengliu_no_hit_material_timers[i].start()


# 满盾联动
func fengliu_sync_full_shield_stat_link() -> void:
    if _fengliu_full_shield_sync_running:
        _fengliu_full_shield_sync_pending = true
        return

    if LinkedStats.has_method("fengliu_is_resetting") and LinkedStats.fengliu_is_resetting(player_index):
        _fengliu_full_shield_sync_pending = true
        return

    var shield_cap: float = Utils.get_stat(fengliu_shield_hash, player_index)
    var is_full: bool = shield_cap > 0.0 and fengliu_shield >= shield_cap
    var effects: Array = RunData.get_player_effect(effect_fengliu_full_shield_stat_link, player_index)

    # 期望发放量：满盾时 = 每个效果实例按当前护盾折算；不满盾 = 全 0
    var desired := {}
    if is_full:
        for effect in effects:
            # value 为 0 会除零，不参与联动
            if int(effect.value) <= 0:
                continue
            var amount: int = int(int(effect.nb_stat_scaled) * (shield_cap / float(effect.value)))
            if amount <= 0:
                continue
            desired[int(effect.key_hash)] = desired.get(int(effect.key_hash), 0) + amount

    _fengliu_full_shield_sync_running = true

    fengliu_apply_full_shield_temp_grants(desired)

    _fengliu_full_shield_sync_running = false

    # 同步期间被延后的请求合并成一次
    if _fengliu_full_shield_sync_pending:
        _fengliu_full_shield_sync_pending = false
        call_deferred("fengliu_sync_full_shield_stat_link")


# 临时属性差额结算：多退少补（水晶同理，只是撤销时机换成「护盾不满」）
func fengliu_apply_full_shield_temp_grants(desired: Dictionary) -> void:
    var reconcile := {}
    for key_hash in _fengliu_full_shield_temp_grants:
        var tracked_nb: int = int(_fengliu_full_shield_temp_grants[key_hash])
        var raw_nb: int = fengliu_get_temp_stat_raw(int(key_hash))
        reconcile[int(key_hash)] = max(min(tracked_nb, raw_nb), 0)

    var keys := {}
    for key_hash in desired:
        keys[int(key_hash)] = true
    for key_hash in reconcile:
        keys[key_hash] = true

    for key_hash in keys:
        var old_nb: int = int(reconcile.get(key_hash, 0))
        var new_nb: int = int(desired.get(key_hash, 0))
        if new_nb > old_nb:
            TempStats.add_stat(key_hash, new_nb - old_nb, player_index)
        elif new_nb < old_nb:
            TempStats.remove_stat(key_hash, old_nb - new_nb, player_index)

    _fengliu_full_shield_temp_grants = desired.duplicate()


# 读取 TempStats 里该属性的原始累计值（不做增益换算）
func fengliu_get_temp_stat_raw(key_hash: int) -> int:
    if player_index < 0 or player_index >= TempStats.player_stats.size():
        return 0
    var stats = TempStats.player_stats[player_index]
    if not stats is Dictionary:
        return 0
    return int(stats.get(key_hash, 0))


# 回盾信号
func fengliu_on_shield_regen_signal(value: int, target_player_index: int) -> void:
    # 目标玩家不是本实例则跳过
    if target_player_index != player_index:
        return

    fengliu_shield_regen(value)


# 盾恢复
func fengliu_shield_regen(regen: int) -> int:
    if RunData.get_player_effect(effect_fengliu_shield_not_regen, player_index) > 0:
        return 0

    if regen <= 0:
        return 0
    
    var max_shield: float = Utils.get_stat(fengliu_shield_hash, player_index)
    if max_shield <= 0.0 or fengliu_shield >= max_shield:
        return 0

    var shield_before: float = fengliu_shield
    fengliu_shield = min(shield_before + regen, max_shield)
    var gained: int = int(round(fengliu_shield - shield_before))

    # +x 恢复显示
    if gained > 0:
        emit_signal("fengliu_shield_gained", gained, player_index)
    elif fengliu_shield != shield_before:
        # 小数位恢复（取整后 0）：不发 +x，但盾条要按小数变化刷新
        fengliu_request_shield_hud_refresh()
    if fengliu_shield >= max_shield:
        if not _fengliu_shield_regen_timer.is_stopped():
            _fengliu_shield_regen_timer.stop()
            _fengliu_shield_regen_pool = 0.0
        
        fengliu_sync_full_shield_stat_link()

    return gained


# 纯计算：本次溢出治疗按过量恢复能补多少盾（0 表示不生效）
#   属性按百分比解释；超过 100% 视为 100%（上限就是护盾满）
static func fengliu_get_overheal_gain(shield: float, shield_cap: float, stat_value: float, overflow: int) -> int:
	if overflow <= 0 or shield_cap <= 0.0 or stat_value <= 0.0:
		return 0

	var limit: float = shield_cap * min(stat_value, 100.0) / 100.0
	if shield >= limit:
		return 0

	return int(min(float(overflow), limit - shield))


# 过量恢复的护盾上限：护盾上限 × 属性百分比
func fengliu_get_overheal_limit() -> float:
	var stat_value: float = Utils.get_stat(fengliu_overheal_hash, player_index)
	if stat_value <= 0.0:
		return 0.0

	var shield_cap: float = Utils.get_stat(fengliu_shield_hash, player_index)
	if shield_cap <= 0.0:
		return 0.0

	return shield_cap * min(stat_value, 100.0) / 100.0


# 生命已满且护盾低于过量恢复上限：还有可转盾空间
func fengliu_can_overheal() -> bool:
	if dead or cleaning_up or current_stats.health < max_stats.health:
		return false

	var stat_value: float = Utils.get_stat(fengliu_overheal_hash, player_index)
	var shield_cap: float = Utils.get_stat(fengliu_shield_hash, player_index)
	return fengliu_get_overheal_gain(fengliu_shield, shield_cap, stat_value, 1) > 0


# 生命已满时仍需要跑生命恢复计时：靠溢出治疗补盾
func fengliu_can_continue_hp_regen() -> bool:
	# 护盾无法恢复时不再空转
	if RunData.get_player_effect(effect_fengliu_shield_not_regen, player_index) > 0:
		return false

	if not fengliu_can_overheal():
		return false

	# 没有生命恢复来源时不会产生治疗，不必启动计时
	return RunData.get_player_effect(Keys.torture_hash, player_index) > 0 or Utils.get_stat(Keys.stat_hp_regeneration_hash, player_index) > 0.0


# 溢出治疗转盾：只补到过量恢复
func fengliu_apply_overheal(overflow: int) -> int:
	if overflow <= 0 or dead:
		return 0

	var stat_value: float = Utils.get_stat(fengliu_overheal_hash, player_index)
	var shield_cap: float = Utils.get_stat(fengliu_shield_hash, player_index)
	var gain: int = fengliu_get_overheal_gain(fengliu_shield, shield_cap, stat_value, overflow)
	if gain <= 0:
		return 0

	# 走现有回盾入口：+盾飘字、盾条刷新、护盾无法恢复的判定都复用
	return fengliu_shield_regen(gain)


# 扩展治疗结算：生命满后的溢出治疗按过量恢复转为护盾
func on_healing_effect(value: int, tracking_key: int = Keys.empty_hash, from_torture: bool = false) -> int:
	var health_before: int = current_stats.health
	var healed: int = .on_healing_effect(value, tracking_key, from_torture)

	# 无法治疗 
	if dead or RunData.get_player_effect_bool(Keys.no_heal_hash, player_index):
		return healed

	if not cleaning_up and RunData.get_player_effect(Keys.torture_hash, player_index) > 0 and not from_torture:
		return healed

	# 溢出量 = 本次治疗量 - 实际补到生命的量
	var overflow: int = value - (current_stats.health - health_before)
	# 生命恢复的溢出由 on_health_regen 统一结算，避免父类回调时重复加盾
	if not _fengliu_in_hp_regen and overflow > 0:
		fengliu_apply_overheal(overflow)

	return healed


# 本次生命恢复的理论总量：仅用于推断溢出量，实际治疗由父类 on_health_regen 执行
func _fengliu_get_hp_regen_amount(loop_count: int) -> int:
	var bonus_hp_regen_effects = RunData.get_player_effect(Keys.hp_regen_bonus_hash, player_index)

	var hp_regen_val = _hp_regen_val
	if bonus_hp_regen_effects.size() > 0:
		var multiplier = 0
		for effect in bonus_hp_regen_effects:
			if current_stats.health < max_stats.health * (effect[1] / 100.0):
				multiplier += effect[0]
		hp_regen_val = _hp_regen_val * (1.0 + multiplier)

	var torture_effect = RunData.get_player_effect(Keys.torture_hash, player_index)
	var base_val = torture_effect if torture_effect > 0 else hp_regen_val
	return int(base_val * loop_count)


# 扩展生命恢复
func on_health_regen(loop_count: int) -> void:
	var health_before: int = current_stats.health
	var missing_before: int = max(0, max_stats.health - health_before)
	var full_amount: int = _fengliu_get_hp_regen_amount(loop_count)

	# 父类负责实际治疗、音效、挑战统计与满血停表
	var previous_in_regen: bool = _fengliu_in_hp_regen
	_fengliu_in_hp_regen = true
	.on_health_regen(loop_count)
	_fengliu_in_hp_regen = previous_in_regen

	# 只在实际治满生命时结算溢出；无法治疗 / 死亡不产盾
	if not dead and not RunData.get_player_effect_bool(Keys.no_heal_hash, player_index):
		if current_stats.health >= max_stats.health:
			var overflow: int = full_amount - missing_before
			if overflow > 0:
				fengliu_apply_overheal(overflow)

	# 父类满血会停表，继续跑生命恢复
	if _health_regen_timer.is_stopped() and fengliu_can_continue_hp_regen():
		_health_regen_timer.start()


# 回盾：每跳回盾上限的 10%（严格 10%/秒、零头累积），回满即停
func fengliu_on_shield_regen(loop_count: int) -> void:
    var max_shield: float = Utils.get_stat(fengliu_shield_hash, player_index)
    if dead or cleaning_up or max_shield <= 0.0 or fengliu_shield >= max_shield:
        _fengliu_shield_regen_timer.stop()
        _fengliu_shield_regen_pool = 0.0
        return

    _fengliu_shield_regen_pool += max_shield * fengliu_shield_regen_rate * loop_count
    if _fengliu_shield_regen_pool >= 1.0:
        var pool_gain: int = int(_fengliu_shield_regen_pool)
        _fengliu_shield_regen_pool -= pool_gain
        fengliu_shield_regen(pool_gain)

    # 首跳（3 秒静默）之后固定 1 秒一跳
    _fengliu_shield_regen_timer.wait_time = fengliu_shield_regen_tick
    _fengliu_shield_regen_timer.start()


# 同步「未受伤奖励材料」的逐实例计时器：新增补一个、移除的丢弃、已存在的保留进度
func fengliu_sync_no_hit_material_timers() -> void:
    var effects = RunData.get_player_effect(effect_fengliu_no_hit_material, player_index)

    # 槽内容与缓存一致时直接返回，避免每帧重建
    if effects.size() == _fengliu_no_hit_material_effects.size():
        var unchanged := true
        for i in effects.size():
            if effects[i] != _fengliu_no_hit_material_effects[i]:
                unchanged = false
                break
        if unchanged:
            return

    var new_effects := []
    var new_timers := []
    var new_disabled := []
    # 记录已占用的旧索引：同一实例被压下两次时也能各自配对到一个计时器
    var used_indexs := {}
    for effect in effects:
        var matched_index := -1
        for i in _fengliu_no_hit_material_effects.size():
            if used_indexs.has(i) or _fengliu_no_hit_material_effects[i] != effect:
                continue
            matched_index = i
            break

        var wait_time: float = max(0.1, float(effect.wait_time))
        # 已存在的实例沿用原计时器（保留进度），只有间隔变了才重设
        if matched_index >= 0:
            used_indexs[matched_index] = true
            var kept_timer = _fengliu_no_hit_material_timers[matched_index]
            if kept_timer.wait_time != wait_time:
                kept_timer.wait_time = wait_time
                kept_timer.start()
            new_effects.push_back(effect)
            new_timers.push_back(kept_timer)
            new_disabled.push_back(_fengliu_no_hit_material_disabled[matched_index])
            continue

        # 新实例补一个计时器
        var new_timer := FixedTimer.new(wait_time)
        new_timer.start()
        new_effects.push_back(effect)
        new_timers.push_back(new_timer)
        new_disabled.push_back(false)

    _fengliu_no_hit_material_effects = new_effects
    _fengliu_no_hit_material_timers = new_timers
    _fengliu_no_hit_material_disabled = new_disabled


# 未受伤满一轮：按该效果实例的值加材料，并按追踪键累计
func fengliu_on_no_hit_material(effect, loop_count: int) -> void:
    # 死亡或清理房间时不结算
    if dead or cleaning_up:
        return

    var gained: int = int(effect.value) * loop_count
    if gained <= 0:
        return

    RunData.add_gold(gained, player_index)

    # 有追踪键时累计到道具追踪（填道具 id，同 key 的多个实例汇总到同一条）
    var tracking_key: String = effect.tracking_key
    if tracking_key != "":
        RunData.add_tracked_value(player_index, Keys.generate_hash(tracking_key), gained)


# 回复防护值
func fengliu_on_regen_hit_protection() -> void:
    # 已达上限则停止
    if _hit_protection >= _max_hit_protection:
        _regen_hit_protection_timer.stop()
        return
    
    var stat_count = Utils.get_stat(_regen_hit_protection[0], player_index)
    # 按概率回复
    if not Utils.get_chance_success(fengliu_get_dynamic_chance(_regen_hit_protection[1], _regen_hit_protection[3], stat_count)):
        return

    # 回复并刷新UI
    _hit_protection += 1
    if fengliu_get_player_ui() != null:
        fengliu_get_player_ui().update_hit_protection_count(self, _hit_protection)


# 放大玩家体型
func fengliu_set_scale_size(gain: float) -> void:
    # 按比例放大
    _scale_value += _scale_value * (gain / 100.0)
    # 上限 5
    if _scale_value > 5:
        _scale_value = 5

    scale = Vector2(_scale_value, _scale_value)


# 扩展拾取消耗品结算
func on_consumable_picked_up(consumable_data: ConsumableData) -> void :
    fengliu_shield_regen(RunData.get_player_effect(fengliu_consumable_shield_regen_hash, player_index))

    # 拾取消耗品加属性
    for effect in RunData.get_player_effect(effect_fengliu_consumable_stats, player_index):
        if not Utils.get_chance_success(effect[1] / 100.0):
            continue
        
        if Utils.is_stat_key(effect[0]):
            RunData.add_stat(effect[0], effect[2], player_index)
        else:
            RunData.get_player_effects(player_index)[effect[0]] += effect[2]

    # 拾取加体型
    for effect in RunData.get_player_effect(effect_fengliu_picked_up_consumable_add_size, player_index):
        fengliu_set_scale_size(effect[0])

    # 拾取变异果追加变异次数
    if consumable_data.my_id_hash == Keys.consumable_mutant_fruit_hash and not RunData.is_meca_only(player_index):
        var extra_chance = RunData.get_player_effect(effect_fengliu_mutation_fruit_extra_mutation, player_index)

        if Utils.get_chance_success(extra_chance / 100.0):
            RunData.players_data[player_index].pending_mutations += 1
            
            var main = Utils.get_scene_node()
            if main != null and main.has_method("fengliu_show_extra_mutation_fruit"):
                main.fengliu_show_extra_mutation_fruit(player_index)

    .on_consumable_picked_up(consumable_data)


# 清理房间时处理爆炸
func fengliu_on_clean_up_room():
    # 停止爆炸计时
    if not _not_moving_explosion_timer.is_stopped():
        _not_moving_explosion_timer.stop()
    
    if not _clean_up_room_timer.is_stopped():
        _clean_up_room_timer.stop()
    
    var main = Utils.get_scene_node()
    # 无精英则正常清理
    if main._entity_spawner.get_nb_bosses_and_elites_alive() == 0:
        main.clean_up_room()
    # 有精英则扣血取消清理
    elif RunData.get_player_effect(effect_fengliu_can_one_not_moving_explosion, player_index).size() > 0:
        if not main._end_wave_timer.is_stopped():
            main._end_wave_timer.stop()
        main._cleaning_up = false
        _take_damage_args.dodgeable = false
        _take_damage_args.armor_applied = false
        _take_damage_args.bypass_invincibility = true
        _take_damage_args.from = self
        var _dmg_taken = take_damage(int(Utils.get_stat(Keys.stat_max_hp_hash, player_index)), _take_damage_args)


# 静止爆炸计时触发爆炸
func fengliu_on_moving_explosion_timeout():
    var effects = RunData.get_player_effect(effect_fengliu_not_moving_explosion, player_index)
    # 触发爆炸
    if effects.size() > 0 and not effects[0] is int:
        RunData.handle_explode_effect(effects[0].key_hash, global_position, player_index)

    # 清理时爆炸则启动清理计时
    if _exploding_on_clean_up_room:
        _clean_up_room_timer.start()


# 扩展静止检测
func check_not_moving_stats(movement: Vector2) -> void :
    if dead:
        return

    # 狂热额外计时期间暂停「静止时」临时属性
    if _fengliu_temp_gains_suspended:
        return

    .check_not_moving_stats(movement) 
    # 静止且满足条件则启动爆炸计时
    if not (movement.x == 0 and movement.y == 0) or _not_moving_explosion_timer == null or not _can_not_moving_explosio:
        return
    
    if _not_moving_explosion_timer.is_stopped():
        _not_moving_explosion_timer.start()


# 狂热额外计时开始后暂停停掉每秒结算，并移除移动/静止临时属性
func fengliu_suspend_temp_gains() -> void:
    _fengliu_temp_gains_suspended = true

    if _one_second_timer != null:
        _one_second_timer.paused = true

    _fengliu_remove_movement_temp_stats()


# 狂热结束返回后恢复每秒结算移动/静止属性由下一帧检测自动重新施加
func fengliu_resume_temp_gains() -> void:
    _fengliu_temp_gains_suspended = false

    if _one_second_timer != null:
        _one_second_timer.paused = false


# 移除当前生效的移动/静止临时属性，并复位标记
func _fengliu_remove_movement_temp_stats() -> void:
    if moving_bonuses_applied:
        moving_bonuses_applied = false
        _moving_timer.stop()

        for temp_stat in RunData.get_player_effect(Keys.temp_stats_while_moving_hash, player_index):
            if temp_stat[0] != Keys.percent_materials_hash:
                TempStats.remove_stat(temp_stat[0], temp_stat[1], player_index)

    if not_moving_bonuses_applied:
        not_moving_bonuses_applied = false
        _not_moving_timer.stop()

        for temp_stat in RunData.get_player_effect(Keys.temp_stats_while_not_moving_hash, player_index):
            if temp_stat[0] != Keys.percent_materials_hash:
                TempStats.remove_stat(temp_stat[0], temp_stat[1], player_index)

    LinkedStats.reset_player(player_index)


# 扩展移动检测
func check_moving_stats(movement: Vector2) -> void :
    if dead:
        return

    # 狂热额外计时期间暂停移动时属性
    if _fengliu_temp_gains_suspended:
        return

    .check_moving_stats(movement)
    # 移动时记录静止标志
    if not (movement.x != 0 or movement.y != 0) or _not_moving_explosion_timer == null:
        return

    _can_not_moving_explosio = true
    if not _not_moving_explosion_timer.is_stopped():
        _not_moving_explosion_timer.stop()


func fengliu_add_slippery_source(source_id: int) -> void:
	if not _fengliu_slippery_sources.has(source_id):
		_fengliu_slippery_sources.push_back(source_id)


func fengliu_remove_slippery_source(source_id: int) -> void:
	_fengliu_slippery_sources.erase(source_id)


func fengliu_is_on_slippery_ground() -> bool:
	return _fengliu_slippery_sources.size() > 0


func get_next_velocity() -> Vector2:
	var knockback = get_next_knockback_value()

	# 移动被锁定时不保留滑行惯性（受击硬直、落地等）
	if not _can_move:
		_fengliu_slide_velocity = Vector2.ZERO
		_fengliu_was_on_slippery = false
		return get_move_input() + knockback

	var on_slippery = fengliu_is_on_slippery_ground()

	if not on_slippery:
		_fengliu_slide_velocity = Vector2.ZERO
		_fengliu_was_on_slippery = false
		return get_move_input() + knockback

	var input_velocity = get_move_input()

	# 进入水面第一帧保留当前速度，避免瞬间急停
	if not _fengliu_was_on_slippery:
		_fengliu_slide_velocity = input_velocity

	var delta = get_physics_process_delta_time()

	if input_velocity.length_squared() > 0:
		_fengliu_slide_velocity = _fengliu_slide_velocity.move_toward(
			input_velocity,
			FENGLIU_SLIDE_ACCELERATION * delta
		)
	else:
		_fengliu_slide_velocity = _fengliu_slide_velocity.move_toward(
			Vector2.ZERO,
			FENGLIU_SLIDE_FRICTION * delta
		)

	if _fengliu_slide_velocity.length() < FENGLIU_SLIDE_STOP_SPEED:
		_fengliu_slide_velocity = Vector2.ZERO

	_fengliu_was_on_slippery = true
	return _fengliu_slide_velocity + knockback


func update_animation(movement: Vector2) -> void:
	if not _can_move:
		.update_animation(movement)
		return

	if fengliu_is_on_slippery_ground() and _fengliu_slide_velocity.length_squared() > 0.01:
		.update_animation(_fengliu_slide_velocity)
	else:
		.update_animation(movement)

