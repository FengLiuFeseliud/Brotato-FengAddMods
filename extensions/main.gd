extends "res://main.gd"


const FENGLIU_STATUS_COLOR_SHIELD: = Color(0.25, 0.6, 1.0, 1.0)   # 蓝色
# 盾条预留的高度（血条高 48 + 间隔 4 = 52）
const FENGLIU_HUD_TOP_SPACER_HEIGHT: = 52
# 伤害表源同步的检查间隔（秒）
const FENGLIU_DAMAGE_METER_SYNC_INTERVAL: = 1.0
const FENGLIU_FORCED_FOG_META := "fengliu_forced_fog_wave"


# 狂热满值传送门场景
const FENGLIU_FANATIC_PORTAL_SCENE_PATH := "res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/units/portal/fengliu_fanatic_portal.tscn"
# 狂热满值阈值
const FENGLIU_FANATIC_MAX := 100.0
# 额外计时秒数
const FENGLIU_FANATIC_EXTRA_TIME := 15.0
# 额外计时 1 秒折算的目标波次秒数
const FENGLIU_FANATIC_ZONE_TIME_SCALE := 2.0
# 原版区域基准尺寸（格），用于限制传送门刷新范围
const FENGLIU_VANILLA_ZONE_WIDTH := 32
const FENGLIU_VANILLA_ZONE_HEIGHT := 24
# 狂热区域石头地形：场景与单格尺寸
const FENGLIU_FANATIC_ROCK_SCENE_PATH := "res://mods-unpacked/FengLiu-FengAddMods/content_data/entities/obstacles/fengliu_rock.tscn"
const FENGLIU_FANATIC_ROCK_CELL := 72.0
# 直线 / L 形组数与组间最小间距
const FENGLIU_FANATIC_ROCK_LINE_GROUPS := 10
const FENGLIU_FANATIC_ROCK_GROUP_SPACING := 280.0
# 3×3 中空：数量区间、组间距、与传送门的最小距离
const FENGLIU_FANATIC_ROCK_HOLLOW_MIN := 2
const FENGLIU_FANATIC_ROCK_HOLLOW_MAX := 4
const FENGLIU_FANATIC_ROCK_HOLLOW_SPACING := 320.0
const FENGLIU_FANATIC_ROCK_HOLLOW_PORTAL_CLEARANCE := 260.0
# 石头与传送门的最小距离
const FENGLIU_FANATIC_ROCK_PORTAL_CLEARANCE := 150.0
# 中空中心判定半径与推出距离
const FENGLIU_FANATIC_ROCK_HOLLOW_BLOCK_RADIUS := 54.0
const FENGLIU_FANATIC_ROCK_HOLLOW_PUSH := 120.0
# 落点避让的多圈搜索半径
const FENGLIU_FANATIC_ROCK_FREE_RADII := [96.0, 160.0, 224.0, 288.0]
const FENGLIU_FANATIC_ROCK_ROTATION := 12.0
const FENGLIU_FANATIC_HOLE_DEFAULT_RADIUS := 130.0
# 传送门与坑洞中心的最小额外间距
const FENGLIU_FANATIC_PORTAL_HOLE_CLEARANCE := 90.0
# 满值轮询间隔
const FENGLIU_FANATIC_CHECK_INTERVAL := 0.2
# 额外计时中与暂停等待返回时的 HUD 计时颜色（与狂热条一致）
const FENGLIU_FANATIC_TIMER_COLOR := Color( "ffd700" )
# 狂热小条在经验条下方占用的高度
const FENGLIU_FANATIC_HUD_SPACE := 7.0
# 整图背景工具（线条空间）
const FENGLIU_WHOLE_BACKGROUND = preload("res://mods-unpacked/FengLiu-FengAddMods/zones/zone_line_space/background_whole_image.gd")


var _fengliu_damage_meter_sync_timer: float = 0.0
var _fengliu_shield_hud = null
var _fengliu_fanatic_hud = null


var effect_fengliu_can_add_chance_stat_damage_when_pickup_gold = Keys.generate_hash("fengliu_can_add_chance_stat_damage_when_pickup_gold")
var effect_fengliu_can_add_chance_stat_damage_when_death = Keys.generate_hash("fengliu_can_add_chance_stat_damage_when_death")
var effect_fengliu_random_stats_on_level_up = Keys.generate_hash("fengliu_random_stats_on_level_up")
var effect_fengliu_picked_box_cost_gold = Keys.generate_hash("fengliu_picke_box_cost_gold")
var effect_fengliu_picke_consumable_drop_structure = Keys.generate_hash("fengliu_picke_consumable_drop_structure")
var effect_fengliu_boss_died_respawn = Keys.generate_hash("fengliu_boss_died_respawn")
var effect_fengliu_killed_all_boss_wave_end = Keys.generate_hash("fengliu_killed_all_boss_wave_end")
var effect_fengliu_add_xp_gold_from_wave_time = Keys.generate_hash("fengliu_add_xp_gold_from_wave_time")
var effect_fengliu_auto_open_box = Keys.generate_hash("fengliu_auto_open_box")
var effect_fengliu_apply_item_not_add_all_debuff = Keys.generate_hash("fengliu_apply_item_not_add_all_debuff")
var effect_fengliu_add_stat_fron_wave_intensity = Keys.generate_hash("fengliu_add_stat_fron_wave_intensity")
var effect_fengliu_kill_looter_spawn_boss = Keys.generate_hash("fengliu_kill_looter_spawn_boss")
var effect_fengliu_gold_stats = Keys.generate_hash("fengliu_gold_stats")
var effect_fengliu_effect_box_stats = Keys.generate_hash("fengliu_box_stats")
var effect_fengliu_burning_kill_extra_material = Keys.generate_hash("fengliu_burning_kill_extra_material")
var effect_fengliu_add_stat_fron_alive_trees = Keys.generate_hash("fengliu_add_stat_fron_alive_trees")
var effect_fengliu_split_upgrade = Keys.generate_hash("fengliu_split_upgrade")


var fengliu_item_auto_open_box_hash = Keys.generate_hash("item_auto_open_box")
var fengliu_crate_gobbler_hash = Keys.generate_hash("crate_gobbler")
var fengliu_item_kebab_hash = Keys.generate_hash("item_kebab")
var fengliu_item_titration_solution_hash = Keys.generate_hash("item_titration_solution")
var fengliu_item_stairs_hash = Keys.generate_hash("item_stairs")


var fengliu_shield_hash = Keys.generate_hash("stat_fengliu_shield")


var fengliu_tree_drop_double = Keys.generate_hash("fengliu_tree_drop_double")
var fengliu_rekindling_hash = Keys.generate_hash("fengliu_rekindling")


var fengliu_damage_upgrade_icon_data = load("res://mods-unpacked/FengLiu-FengAddMods/content_data/upgrades/damage_upgrade_icon_data.tres")
var fengliu_damage_upgrade_hash = Keys.generate_hash(fengliu_damage_upgrade_icon_data.my_id)

var fengliu_hp_upgrade_icon_data = load("res://mods-unpacked/FengLiu-FengAddMods/content_data/upgrades/hp_upgrade_icon_data.tres")
var fengliu_hp_upgrade_hash = Keys.generate_hash(fengliu_hp_upgrade_icon_data.my_id)


var _is_speedrun_ending: bool = false


var fengliu_fanatic_hash = Keys.generate_hash("stat_fengliu_fanatic")
var fengliu_fanatic_duration_hash = Keys.generate_hash("fengliu_fanatic_duration")
var fengliu_fanatic_chance_hash = Keys.generate_hash("fengliu_fanatic_chance")
var _fengliu_fanatic_portal = null
var _fengliu_fanatic_check_accum: float = 0.0
var _fengliu_fanatic_extra_timer: Timer = null
var _fengliu_fanatic_extra_active: bool = false
var _fengliu_fanatic_owner_index: int = -1
var _fengliu_fanatic_zone_swapped: bool = false
var _fengliu_fanatic_saved_texture: Texture = null
var _fengliu_fanatic_saved_outline := Color.white
var _fengliu_fanatic_saved_gradient := Color.white
var _fengliu_fanatic_extra_manager = null
var _fengliu_fanatic_timer_saved_color := Color.white
var _fengliu_fanatic_timer_tinted: bool = false
var _fengliu_fanatic_whole_applied: bool = false
var _fengliu_fanatic_origin_whole: bool = false
var _fengliu_fanatic_saved_background = null
var _fengliu_fanatic_saved_zone = null
# 狂热区域内的石头地形
var _fengliu_fanatic_rocks: Array = []
# 3×3 中空的中心坐标：内部不刷怪
var _fengliu_fanatic_hollow_centers: Array = []
# 地图上已有的坑洞圆（中心 + 半径），石头不落在圈内
var _fengliu_fanatic_hole_circles: Array = []


func _ready() -> void :
	fengliu_reserve_shield_space()
	_fengliu_init_shield_hud()
	fengliu_reserve_fanatic_space()
	_fengliu_init_fanatic_hud()
	call_deferred("_fengliu_fanatic_init")


# 待处理消耗品列表里多显示一个变异果图标
func fengliu_show_extra_mutation_fruit(player_index: int) -> void :
	if player_index < 0 or player_index >= _things_to_process_player_containers.size():
		return
	if player_index >= _displayed_consumables_picked_up.size():
		return

	var fruit = _fengliu_get_mutation_fruit_data()
	if fruit == null:
		return

	_displayed_consumables_picked_up[player_index].push_back(fruit)
	_things_to_process_player_containers[player_index].consumables.add_element(fruit)


# 取变异果数据
func _fengliu_get_mutation_fruit_data():
	var fruit = ItemService.get_element(ItemService.consumables, Keys.consumable_mutant_fruit_hash)
	if fruit != null:
		return fruit

	var dlc = ItemService.get_dlc_data_by_id("primal_dread")
	if dlc != null:
		return dlc.mutation_fruit

	return null


# 在上排生命容器内部最前面插入空占位节点，为血条上方的同尺寸盾条腾出空间。
func fengliu_reserve_shield_space() -> void :
	for idx in [1, 2]:
		var container = get_node_or_null("UI/HUD/LifeContainerP%d" % idx)
		if container == null:
			continue

		# 幂等：已有占位就跳过
		if container.get_node_or_null("FengliuShieldSpace") != null:
			continue

		var spacer: = Control.new()
		spacer.name = "FengliuShieldSpace"
		spacer.visible = false
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.rect_min_size = Vector2(0.0, FENGLIU_HUD_TOP_SPACER_HEIGHT)
		container.add_child(spacer)
		container.move_child(spacer, 0)


func _fengliu_init_shield_hud() -> void:
	if _fengliu_shield_hud != null and is_instance_valid(_fengliu_shield_hud):
		return

	var hud = get_node_or_null("UI/HUD")
	if hud == null:
		ModLoaderLog.error("FengliuShieldHUD: UI/HUD not found", "FengAddMods")
		return

	var shield_hud_script = load(
		"res://mods-unpacked/FengLiu-FengAddMods/ui/fengliu_shield_hud.gd"
	)
	if shield_hud_script == null:
		ModLoaderLog.error("FengliuShieldHUD: script not found", "FengAddMods")
		return

	_fengliu_shield_hud = shield_hud_script.new()
	_fengliu_shield_hud.name = "FengliuShieldHUD"
	hud.add_child(_fengliu_shield_hud)
	_fengliu_shield_hud.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	_fengliu_shield_hud.raise()

	var world_ui = get_node_or_null("WorldUI")
	if world_ui != null:
		_fengliu_shield_hud.set_overhead_parent(world_ui)

	ModLoaderLog.info("FengliuShieldHUD created under UI/HUD", "FengAddMods")

# 在每条玩家 HUD 的经验条下方插入占位，给狂热小条腾出空间
func fengliu_reserve_fanatic_space() -> void :
	for idx in [1, 2, 3, 4]:
		var container = get_node_or_null("UI/HUD/LifeContainerP%d" % idx)
		if container == null:
			continue

		if container.get_node_or_null("FengliuFanaticSpace") != null:
			continue

		var xp_bar = container.get_node_or_null("UIXPBarP%d" % idx)
		if xp_bar == null:
			continue

		var spacer: = Control.new()
		spacer.name = "FengliuFanaticSpace"
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.rect_min_size = Vector2(0.0, FENGLIU_FANATIC_HUD_SPACE)
		container.add_child(spacer)
		container.move_child(spacer, xp_bar.get_index() + 1)


# 创建狂热值小条层
func _fengliu_init_fanatic_hud() -> void:
	if _fengliu_fanatic_hud != null and is_instance_valid(_fengliu_fanatic_hud):
		return

	var hud = get_node_or_null("UI/HUD")
	if hud == null:
		ModLoaderLog.error("FengliuFanaticHUD: UI/HUD not found", "FengAddMods")
		return

	var hud_script = load(
		"res://mods-unpacked/FengLiu-FengAddMods/ui/fengliu_fanatic_hud.gd"
	)
	if hud_script == null:
		ModLoaderLog.error("FengliuFanaticHUD: script not found", "FengAddMods")
		return

	_fengliu_fanatic_hud = hud_script.new()
	_fengliu_fanatic_hud.name = "FengliuFanaticHUD"
	hud.add_child(_fengliu_fanatic_hud)
	_fengliu_fanatic_hud.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	_fengliu_fanatic_hud.setup(fengliu_fanatic_hash)
	_fengliu_fanatic_hud.raise()

	ModLoaderLog.info("FengliuFanaticHUD created under UI/HUD", "FengAddMods")


# 刷新狂热小条（挂在经验条下方）
func _fengliu_fanatic_update_hud() -> void :
	if _fengliu_fanatic_hud == null or not is_instance_valid(_fengliu_fanatic_hud):
		return
	_fengliu_fanatic_hud.refresh(_players_ui)


func _process(delta: float) -> void :
	# 伤害表源同步：单独按较慢的节流计时（中途装上会生成构筑物的武器/道具也能补挂道具行）
	_fengliu_damage_meter_sync_timer += delta
	if _fengliu_damage_meter_sync_timer >= FENGLIU_DAMAGE_METER_SYNC_INTERVAL:
		_fengliu_damage_meter_sync_timer = 0.0
		fengliu_sync_damage_meter_source()

	_fengliu_fanatic_tick(delta)
	_fengliu_fanatic_update_timer_label()
	_fengliu_fanatic_update_hud()


# 覆盖: 玩家生成时把盾的 +x / -x 信号接到飘字管理器（同原版 healed 的接法）
func _on_EntitySpawner_players_spawned(players: Array) -> void :
	._on_EntitySpawner_players_spawned(players)

	if _fengliu_shield_hud == null or not is_instance_valid(_fengliu_shield_hud):
		_fengliu_init_shield_hud()

	var text_manager = _floating_text_manager
	for player in _players:
		if player == null:
			continue

		# 盾条由信号即时刷新，不依赖飘字管理器
		if player.has_signal("fengliu_shield_gained") and not player.is_connected("fengliu_shield_gained", self, "fengliu_on_player_shield_changed"):
			var _error_gained = player.connect("fengliu_shield_gained", self, "fengliu_on_player_shield_changed")

		if player.has_signal("fengliu_shield_lost") and not player.is_connected("fengliu_shield_lost", self, "fengliu_on_player_shield_changed"):
			var _error_lost = player.connect("fengliu_shield_lost", self, "fengliu_on_player_shield_changed")

		# 生成时立即推一次
		if player.player_index >= 0 and player.player_index < _players_ui.size():
			fengliu_set_player_status_bars(
				player.player_index,
				fengliu_get_player_status_items(player, player.player_index)
			)

		if text_manager == null:
			continue

		if text_manager.has_method("fengliu_on_player_shield_gained") and not player.is_connected("fengliu_shield_gained", text_manager, "fengliu_on_player_shield_gained"):
			var _error_text_gained = player.connect("fengliu_shield_gained", text_manager, "fengliu_on_player_shield_gained")

		if text_manager.has_method("fengliu_on_player_shield_lost") and not player.is_connected("fengliu_shield_lost", text_manager, "fengliu_on_player_shield_lost"):
			var _error_text_lost = player.connect("fengliu_shield_lost", text_manager, "fengliu_on_player_shield_lost")

	# 等 UI 节点完全就绪后再补一次，避免生成信号时 _players_ui 尚未填充
	call_deferred("fengliu_update_player_status_bars")

	# 区域事件：按本波 events_spawn 生成地面事件
	call_deferred("_fengliu_try_spawn_wave_events")


# 扩展切换场景（进入商店后清理波次结束失效的道具）
func _change_scene(path: String) -> void :
	._change_scene(path)
	# 进入商店后：清理波次结束失效的道具
	RunData.fengliu_remove_shop_items()


# 计算动态概率
static func fengliu_get_dynamic_chance(stat_count: int, init_chance: int, add_chance: int) -> int:
	# 基础概率 + 属性数 * 每点加成
	var dynamic_chance = int(init_chance + (stat_count * (add_chance / 100.0)))
	# 上限 100
	if dynamic_chance > 100:
		return 100
		
	return dynamic_chance


# 刷新效果动态概率
static func fengliu_get_dynamic_chance_to_effect(effect: Array, player_index: int) -> Array:
	# 根据属性刷新概率
	var stat = Utils.get_stat(effect[4], player_index)
	effect[2] = fengliu_get_dynamic_chance(stat, effect[-1], effect[-2])
	return effect
	

# 随机生成动态值
static func fengliu_get_dynamic_value(stat_min_value: int, stat_max_value: int, stat_no_zero: bool) -> int:
	# 范围内随机取值
	var dynamic_value = int(floor(rand_range(stat_min_value, stat_max_value + 1)))
	# 为 0 时重新取值
	if dynamic_value == 0 and stat_no_zero:
		return fengliu_get_dynamic_value(stat_min_value, stat_max_value, stat_no_zero)
	return dynamic_value


# 计算动态值倍率
static func fengliu_get_dynamic_value_from_gain(dynamic_value: int, stat_gain: int, stat_gain_value: int) -> int:
	# 按属性增益放大
	return dynamic_value * (1 + (int(stat_gain / stat_gain_value)))
	

# 计算效果动态值
static func fengliu_get_dynamic_value_to_effect(effect: Array, player_index: int) -> int:
	# 无增益直接随机
	if effect[5] == 0:
		return fengliu_get_dynamic_value(effect[1], effect[2], effect[3])
	
	# 按属性增益放大随机值
	return int(fengliu_get_dynamic_value_from_gain(fengliu_get_dynamic_value(effect[1], effect[2], effect[3]), RunData.get_stat(effect[4], player_index), effect[5]))


# 添加武器
func fengliu_add_weapon(player_index: int) -> WeaponData:
	var effects = RunData.get_player_effects(player_index)
	var weapons = RunData.get_player_weapons(player_index)

	# 武器槽未满直接添加
	if weapons.size() < effects[Keys.weapon_slot_hash]:
		return RunData.add_weapon(weapons[randi() % weapons.size()], player_index)

	# 槽满则升级一把已有武器
	var upgrades = null
	for weapon in weapons:
		upgrades = weapon.upgrades_into
		if upgrades == null:
			continue
		
		RunData.remove_weapon(weapon, player_index)
		break

	if upgrades == null:
		return null

	return RunData.add_weapon(upgrades, player_index)


# 拾取消耗品生成构造物
func fengliu_picke_consumable_drop_structure(effect: Array, consumable: Node, player_index: int) -> void:
	# 计算生成数量
	var stat = Utils.get_stat(effect[0], player_index)
	var structure_count = effect[1] + int(stat / effect[2])
	# 逐个生成构造物
	for _index in range(structure_count):
		var pos = _entity_spawner.get_spawn_pos_in_area(consumable.global_position, 200)
		var queue = _entity_spawner.queues_to_spawn_structures[player_index]
		
		var request: = SpawnRequest.new(EntityType.STRUCTURE, effect[3].scene, pos)
		request.data = effect[3]
		queue.push_back(request)


# 计算开箱花费
func fengliu_get_box_cost(effect: Array) -> int:
    # 基础花费随波次递增
    return int(effect[1] * (1.0 + (max(1, RunData.current_wave) - 1) * effect[2]))


# 移除道具全部负面效果
func fengliu_apply_item_not_add_all_debuff(item_data: ItemParentData, player_index: int, from_box: bool) -> void:
	# 备份原效果
	var old_effects = item_data.effects.duplicate()
	var new_effects = item_data.effects.duplicate()
	RunData.fengliu_remove_all_item_debuff_effects(new_effects)

	# 移除负面后添加道具
	item_data.effects = new_effects
	if from_box:
		RunData.fengliu_add_item_from_box(item_data, player_index)
	else:
		RunData.add_item(item_data, player_index)

	# 还原效果
	item_data.effects = old_effects


# 按波次剩余时间结算材料与经验
func fengliu_add_xp_gold_from_wave_time(effect: Array, player_index: int):
	var add_value = effect[1]
	if effect[0] != Keys.stat_levels_hash:
		# 按主要属性加算
		add_value += RunData.get_stat(effect[0], player_index) * effect[2]
	else:
		# 按等级加算
		add_value += RunData.get_player_level(player_index) * effect[2]

	# 按剩余时间结算材料与经验
	var gold = int(_wave_timer.time_left * add_value)
	RunData.add_gold(gold, player_index)
	RunData.add_xp(gold, player_index)


# 升级随机增加属性
func fengliu_random_stats_on_level_up(effect: Array, player_index: int) -> void:
	var stat_hash = effect[0]
	# 随机计算属性值
	var random_add_value = fengliu_get_dynamic_value_to_effect(effect, player_index) 
	# 主属性
	if Utils.is_stat_key(stat_hash):
		RunData.add_stat(stat_hash, random_add_value, player_index)
		return

	# 非主属性
	RunData.get_player_effects(player_index)[stat_hash] += random_add_value
	Utils.reset_stat_cache(player_index)


# 复活 boss
func fengliu_respawn_boss(enemy: Enemy, effect: Array) -> void:
	var gain_value = effect[1] / 100.0
	# 记录旧 boss 属性
	var old_health = enemy.max_stats.health
	var old_damage = enemy.max_stats.damage
	var old_speed = enemy.max_stats.speed
	var global_position = enemy.global_position
	var filename = enemy.filename

	# 等待后生成
	yield(get_tree().create_timer(1.0), "timeout")

	if _cleaning_up:
		return

	# 生成新 Boss
	var args = _entity_spawner.SpawnEntityArgs.new(global_position, EntityType.BOSS)
	var new_boss = _entity_spawner.spawn_entity(load(filename), args)

	# 重设新 Boss 属性
	var new_health = old_health + int(old_health * gain_value)
	if new_health < 30:
		new_health = 30

	new_boss.max_stats.health = new_health
	new_boss.current_stats.health = new_health
		
	var new_damage = old_damage + int(old_damage * gain_value)
	new_boss.max_stats.damage = new_damage
	new_boss.current_stats.damage = new_damage

	var new_speed = old_speed + int(old_speed * gain_value)
	new_boss.max_stats.speed = new_speed
	new_boss.current_stats.speed = new_speed


# 击杀战利品外星人生成 Boss
func fengliu_kill_looter_spawn_boss(enemy: Enemy, chance: int) -> void:
	# 概率未命中则跳过
	if not Utils.get_chance_success(chance / 100.0):
		return

	# 随机选一个当前区域的精英
	var elite = Utils.get_rand_element(ItemService.get_elites_from_zone(RunData.current_zone))
	if elite == null or elite.scene == null:
		return
		
	# 在死亡位置生成精英 Boss
	var args = _entity_spawner.SpawnEntityArgs.new(enemy.global_position, EntityType.BOSS)
	_entity_spawner.spawn_entity(elite.scene, args)


# 捡起材料触发属性加成
func fengliu_gold_stats(effect: Array, player_index: int) -> void:
	# 概率未命中则跳过
	if not Utils.get_chance_success(effect[1] / 100.0):
		return

	# 主属性直接添加
	if Utils.is_stat_key(effect[0]):
		RunData.add_stat(effect[0], effect[2], player_index)
		return

	# 非主属性累加到增益池
	RunData.get_player_effects(player_index)[effect[0]] += effect[2]


# 扩展材料捡起后
func on_gold_picked_up(gold: Node, player_index: int) -> void :
	if gold.already_picked_up:
		.on_gold_picked_up(gold, player_index)
		return
	
	if not player_index >= 0:
		.on_gold_picked_up(gold, player_index)
		return
	
	
	var effects = RunData.get_player_effect(effect_fengliu_can_add_chance_stat_damage_when_pickup_gold, player_index)
	if effects.size() > 0:
		# 随机造成伤害
		effects[0] = fengliu_get_dynamic_chance_to_effect(effects[0], player_index)
		handle_stat_damages(effects, player_index)

	for effect in RunData.get_player_effect(effect_fengliu_gold_stats, player_index):
		fengliu_gold_stats(effect, player_index)

	.on_gold_picked_up(gold, player_index)


# 扩展敌人死亡后
func _on_enemy_died(enemy, args: Entity.DieArgs) -> void:
	# 狂热：玩家击杀任意敌人 +1
	if args.enemy_killed_by_player and not args.cleaning_up and not _cleaning_up:
		_fengliu_fanatic_on_enemy_killed(args.killed_by_player_index)

	# 燃烧击杀额外掉落材料
	fengliu_burning_kill_extra_material(enemy, args)

	for player in _get_shuffled_live_players(): 
		# 击杀战利品外星人有概率生成 Boss
		var effects = RunData.get_player_effect(effect_fengliu_kill_looter_spawn_boss, player.player_index)
		if not _cleaning_up and effects.size() > 0 and enemy is Looter and not args.cleaning_up:
			fengliu_kill_looter_spawn_boss(enemy, effects[0])
			continue

		effects = RunData.get_player_effect(effect_fengliu_killed_all_boss_wave_end, player.player_index)
		if effects.size() > 0 and _entity_spawner.get_nb_bosses_and_elites_alive() == 1 and enemy is Boss:
			# 若有可以杀死所有 boss 跳过波次的玩家存活时跳过波次
			._on_enemy_died(enemy, args)
			yield(get_tree().create_timer(1.0), "timeout")
			if _cleaning_up:
				return
				
			_on_WaveTimer_timeout()
			return

		# 所有 boss 跳过波次优先级大于重新生成死亡的 boss
		effects = RunData.get_player_effect(effect_fengliu_boss_died_respawn, player.player_index)
		if enemy is Boss and effects.size() > 0:
			# 重新生成死亡的 boss
			fengliu_respawn_boss(enemy, effects[0])
	
	if _cleaning_up and args.enemy_killed_by_player or enemy is Boss:
		._on_enemy_died(enemy, args)
		return
	
	for player in _get_shuffled_live_players():
		var player_index = player.player_index
		var effects = RunData.get_player_effect(effect_fengliu_can_add_chance_stat_damage_when_death, player_index)
		if effects.size() > 0:
			# 随机造成伤害
			effects[0] = fengliu_get_dynamic_chance_to_effect(effects[0], player_index)
			handle_stat_damages(effects, player_index)
				
	._on_enemy_died(enemy, args)


# 燃烧击杀额外掉落材料：每 100% 多重燃烧追加 1 个，余数按概率追加
func fengliu_burning_kill_extra_material(enemy: Enemy, args: Entity.DieArgs) -> void:
	# 清理阶段、非玩家击杀一律不掉落
	if _cleaning_up or args.cleaning_up or not args.enemy_killed_by_player:
		return

	# 只有燃烧击杀才算
	if not args.is_burning:
		return

	var player_index: int = args.killed_by_player_index
	if player_index < 0:
		return

	var effects = RunData.get_player_effect(effect_fengliu_burning_kill_extra_material, player_index)
	if effects.size() == 0:
		return

	# 多重燃烧：每 100% 追加 1 个，余数按概率追加
	var rekindling = RunData.get_player_effect(fengliu_rekindling_hash, player_index) / 100.0
	var count = int(rekindling)
	var extra_count = 0

	for effect in effects:
		extra_count += count * effect[0]

		if Utils.get_chance_success(rekindling - int(rekindling)):
			extra_count += effect[0]

	# 数量不足时不生成
	if extra_count <= 0:
		return

	spawn_gold(extra_count, enemy.global_position, 0)
	RunData.add_tracked_value(player_index, fengliu_item_kebab_hash, extra_count)


# 拆分升级键 = 池 hash + 该次升级等级，交给 ItemService.get_upgrades 反解
func fengliu_add_damage_upgrade(player_index: int, level: int) -> void:
	var upgrade_key = fengliu_damage_upgrade_hash + level
	_things_to_process_player_containers[player_index].upgrades.add_element(
		fengliu_damage_upgrade_icon_data.icon, upgrade_key)

	var upgrade_to_process = UpgradesUI.UpgradeToProcess.new()
	upgrade_to_process.level = upgrade_key
	upgrade_to_process.player_index = player_index
	_upgrades_to_process[player_index].push_back(upgrade_to_process)


func fengliu_add_hp_upgrade(player_index: int, level: int) -> void:
	var upgrade_key = fengliu_hp_upgrade_hash + level
	_things_to_process_player_containers[player_index].upgrades.add_element(
		fengliu_hp_upgrade_icon_data.icon, upgrade_key)

	var upgrade_to_process = UpgradesUI.UpgradeToProcess.new()
	upgrade_to_process.level = upgrade_key
	upgrade_to_process.player_index = player_index
	_upgrades_to_process[player_index].push_back(upgrade_to_process)


# 扩展升级提升
func on_levelled_up(player_index: int) -> void :
	.on_levelled_up(player_index)

	# 升级获得的计入已获得属性
	for stat_level_up in RunData.get_player_effect(Keys.stats_on_level_up_hash, player_index):
		# 滴定液
		if stat_level_up[0] == fengliu_shield_hash:
			RunData.add_tracked_value(player_index, fengliu_item_titration_solution_hash, stat_level_up[1])
		# 台阶
		elif stat_level_up[0] == fengliu_fanatic_hash:
			RunData.add_tracked_value(player_index, fengliu_item_stairs_hash, stat_level_up[1])
	
	var effects = RunData.get_player_effect(effect_fengliu_random_stats_on_level_up, player_index)
	for effect in effects:
		# 随机升级获取属性
		fengliu_random_stats_on_level_up(effect, player_index)

	effects = RunData.get_player_effect(effect_fengliu_split_upgrade, player_index)
	if effects.size() > 0:
		var level = RunData.get_player_level(player_index)
		_things_to_process_player_containers[player_index].upgrades.remove_element(level)
		_upgrades_to_process[player_index].remove(_upgrades_to_process[player_index].size() - 1)

		_players_ui[player_index].update_level_label()

		fengliu_add_damage_upgrade(player_index, level)
		fengliu_add_hp_upgrade(player_index, level)


# 自动开箱
func fengliu_auto_open_box(consumable: Node, player_index: int) -> void:
	# 跳过 UI 显示
	consumable.consumable_data.to_be_processed_at_end_of_wave = false
	# 开箱
	var box_item_data = ItemService.process_item_box(consumable.consumable_data, RunData.current_wave, player_index)
		
	# 概率删除箱子道具全部负面效果
	for effect in RunData.get_player_effect(effect_fengliu_apply_item_not_add_all_debuff, player_index):
		if effect[1] and Utils.get_chance_success(effect[0] / 100.0):
			fengliu_apply_item_not_add_all_debuff(box_item_data, player_index, true)
		else:
			RunData.fengliu_add_item_from_box(box_item_data, player_index)

	# 箱子已捡起
	consumable.already_picked_up = true

	# 处理箱子的额外道具
	var extra_item_effects: Array = RunData.get_player_effect(Keys.extra_item_in_crate_hash, player_index)
	for effect in extra_item_effects:
	# 概率未命中则跳过
		if not Utils.get_chance_success(effect[1] / 100.0):
			continue

		var extra_item_data
		if effect[0] == Keys.random_hash:
			extra_item_data = ItemService.get_rand_item_for_wave(RunData.current_wave, player_index)
			RunData.add_tracked_value(player_index, Keys.item_treasure_map_hash, 1)
		else:
			extra_item_data = ItemService.get_item_from_id(effect[0]).duplicate()
			extra_item_data.value = 1

		RunData.fengliu_add_item_from_box(extra_item_data, player_index)


	# 结算箱子材料
	var item_box_gold_effect = RunData.get_player_effect(Keys.item_box_gold_hash, player_index)
	RunData.add_gold(item_box_gold_effect, player_index)
	RunData.add_tracked_value(player_index, Keys.item_bag_hash, item_box_gold_effect)

	# 追踪自动开箱次数
	RunData.add_tracked_value(player_index, fengliu_item_auto_open_box_hash, 1)
	RunData.add_tracked_value(player_index, fengliu_crate_gobbler_hash, 1)
		

# 扩展拾取消耗品
func on_consumable_picked_up(consumable: Node, player_index: int) -> void :
	if consumable.already_picked_up:
		.on_consumable_picked_up(consumable, player_index)
		return

	var effects = RunData.get_player_effect(effect_fengliu_picke_consumable_drop_structure, player_index)
	if effects.size() > 0:
		# 拾取消耗品生成构造物
		fengliu_picke_consumable_drop_structure(effects[0], consumable, player_index)

	if consumable.consumable_data.my_id_hash != Keys.consumable_item_box_hash and consumable.consumable_data.my_id_hash != Keys.consumable_legendary_item_box_hash:
		# 判断为不是箱子
		.on_consumable_picked_up(consumable, player_index)
		return

	 # 开箱加属性
	# 拾取箱子积累狂热
	RunData.emit_signal("fengliu_fanatic_add", 10.0, player_index)
	effects = RunData.get_player_effect(effect_fengliu_effect_box_stats, player_index)
	if effects.size() > 0:
		for effect in effects:
			RunData.add_stat(effect[0], effect[1], player_index)
	
	var picked_box_need_cost = false
	var picked_box_cost_gold_effect = []
	var cost_gold = 0
	effects = RunData.get_player_effect(effect_fengliu_picked_box_cost_gold, player_index)
	if effects.size() > 0:
		# 花费开箱
		picked_box_need_cost = true
		picked_box_cost_gold_effect = effects[0]
		cost_gold = fengliu_get_box_cost(picked_box_cost_gold_effect)

	if picked_box_need_cost and cost_gold > RunData.get_player_gold(player_index):
		consumable.consumable_data = ItemService.get_consumable_for_tier(Tier.COMMON)
		.on_consumable_picked_up(consumable, player_index)
		return

	# 自动开箱
	effects = RunData.get_player_effect(effect_fengliu_auto_open_box, player_index)
	if effects.size() > 0:
		fengliu_auto_open_box(consumable, player_index)

	if not picked_box_need_cost:
		.on_consumable_picked_up(consumable, player_index)
		return

	RunData.remove_gold(cost_gold, player_index)
	# 花费开箱升级武器
	if fengliu_add_weapon(player_index) == null and picked_box_cost_gold_effect[3] > 0:
		for _i in range(picked_box_cost_gold_effect[3]):
			RunData.add_stat(RunData.get_random_primary_stats(), 1, player_index)

	.on_consumable_picked_up(consumable, player_index)


# 扩展波次强度增加属性
func fengliu_add_stat_fron_wave_intensity(effect: Array, player_index: int) -> void:
	# 非高质量/敌众/精英波次则跳过
	if not RunData.fengliu_is_high_wave_intensity() and not _is_horde_wave and not _is_elite_wave:
		return

	var add_value = 0

	# 敌众或精英波次取额外值
	if _is_horde_wave or _is_elite_wave:
		add_value = effect[2]
	else:
		add_value = effect[1]

	# 主属性直接添加
	if effect[4]:
		RunData.add_stat(effect[0], add_value, player_index)
		return

	# 非主属性按增益累加
	RunData.get_player_effects(player_index)[effect[0]] += add_value


# 通过敌众/精英波次时积累狂热
func _on_WaveTimer_timeout() -> void:
	if _is_horde_wave or _is_elite_wave:
		for player_index in RunData.get_player_count():
			RunData.emit_signal("fengliu_fanatic_add", 20.0, player_index)

	._on_WaveTimer_timeout()



# 波末/存档前把运行时的区域还原为进入传送门前的区域
func _fengliu_fanatic_restore_run_zone_state() -> void:
	if RunData.fengliu_fanatic_run_zone < 0:
		return

	RunData.current_zone = RunData.fengliu_fanatic_run_zone
	RunData.current_background = RunData.fengliu_fanatic_run_background
	RunData.fengliu_fanatic_run_zone = -1
	RunData.fengliu_fanatic_run_background = null


# 扩展清理房间
func clean_up_room():
	# 传送到其他区域期间波次结束先还原区域，再还原计时与画面
	_fengliu_fanatic_restore_run_zone_state()

	if _fengliu_fanatic_extra_active or _fengliu_fanatic_zone_swapped:
		call_deferred("_fengliu_fanatic_abort_extra")
	else:
		_fengliu_fanatic_abort_extra()

	# 低血量效果：波末强制退出，撤销本波临时状态
	_fengliu_reset_below_hp_effects()

	for player_index in RunData.get_player_count():
		var effects = RunData.get_player_effect(effect_fengliu_add_xp_gold_from_wave_time, player_index)
		if effects.size() > 0:
			# 波次结束后按剩余时间加材料与经验
			fengliu_add_xp_gold_from_wave_time(effects[0], player_index)

		effects = RunData.get_player_effect(effect_fengliu_add_stat_fron_wave_intensity, player_index)
		if effects.size() > 0:
			for effect in effects:
				fengliu_add_stat_fron_wave_intensity(effect, player_index)
	
	if not _end_wave_timer_timedout:
		.clean_up_room()

	# 区域事件：清理本波地面事件，允许下一波重新生成
	if is_instance_valid(_fengliu_ground_events):
		_fengliu_ground_events.queue_free()
		_fengliu_ground_events = null
	_fengliu_wave_event_spawned = false


# 波末退出所有低于生命阈值效果
func _fengliu_reset_below_hp_effects() -> void:
	for player in _players:
		if player != null and is_instance_valid(player) and player.has_method("fengliu_below_hp_reset_all"):
			player.call("fengliu_below_hp_reset_all")


# 扩展领取箱子道具：标记来源，防止波次结束清理时将箱子道具一并失效
func on_item_box_take_button_pressed(item_data: ItemParentData, consumable: UpgradesUI.ConsumableToProcess) -> void:
	# 仅支持来源标记（ModItemData）的道具区分来源
	if item_data.get("is_box_get") != null:
		item_data = item_data.duplicate()
		item_data.is_box_get = true

	.on_item_box_take_button_pressed(item_data, consumable)


# 扩展掉落
# 参数不写 Unit / Entity.DieArgs：ModLoader 合并脚本时类类型解析不一致会误判签名不匹配
func spawn_loot(unit, entity_type: int, args) -> void:
	# 其它单位走原版
	if not unit is Neutral:
		.spawn_loot(unit, entity_type, args)
		return

	# 不掉落消耗品的单位直接走原版
	if not unit.stats.can_drop_consumables:
		.spawn_loot(unit, entity_type, args)
		return

	var player_index = unit.get("fengliu_killed_by_player_index")
	if player_index == null or player_index < 0:
		player_index = unit._die_args_unit.killed_by_player_index

	if player_index < 0:
		.spawn_loot(unit, entity_type, args)
		return

	var tree_drop_double: float = RunData.get_player_effect(fengliu_tree_drop_double, player_index) / 100.0
	var can_tree_drop_count = int(tree_drop_double)
	var tree_drop_double_chance = tree_drop_double - can_tree_drop_count

	# 负值：按概率关掉本次消耗品掉落（材料照常掉落）
	if tree_drop_double < 0 and Utils.get_chance_success(abs(tree_drop_double)):
		var new_unit_stats = unit.stats.duplicate()
		var old_unit_stats = unit.stats

		new_unit_stats.can_drop_consumables = false
		unit.stats = new_unit_stats
		.spawn_loot(unit, entity_type, args)
		unit.stats = old_unit_stats
		return

	# 正值：必掉份数 + 小数概率补一份
	for _i in can_tree_drop_count:
		spawn_consumables(unit)

	if Utils.get_chance_success(tree_drop_double_chance):
		spawn_consumables(unit)

	.spawn_loot(unit, entity_type, args)
	

# 把盾值推给 HUD 血条与头顶血条
func fengliu_update_player_status_bars() -> void :
	for player_index in _players.size():
		fengliu_on_player_shield_changed(0, player_index)


# 组装状态项[[ratio, Color, 文本], ...]
# 上限 <= 0 且当前盾也为 0 时返回空，不显示盾条；
# 上限 > 0 时当前盾为 0 也显示空条；
# 上限 <= 0 但仍有保留盾（上限下降不裁剪盾值）时按满条显示 N / 0。
func fengliu_get_player_status_items(player: Player, player_index: int) -> Array:
	var items: = []

	# 死亡（或节点已失效）时不显示盾条：死亡那一击的 health_updated 也会走到这里
	if player == null or player.dead:
		return []

	var basis: float = Utils.get_stat(fengliu_shield_hash, player_index)
	var shield: float = player.fengliu_shield

	# 没有上限也没有盾：不占位
	if basis <= 0.0 and shield <= 0.0:
		return []

	# 上限为 0 但盾还在：按满条显示，文本如实写当前值 / 0
	if basis <= 0.0:
		items.push_back([1.0, FENGLIU_STATUS_COLOR_SHIELD, fengliu_get_shield_text(shield, basis)])
		return items

	var ratio: float = 0.0
	if shield > 0.0:
		ratio = clamp(shield / basis, 0.0, 1.0)

	items.push_back([ratio, FENGLIU_STATUS_COLOR_SHIELD, fengliu_get_shield_text(shield, basis)])

	return items


# 盾值数值文本
func fengliu_get_shield_text(shield: float, basis: float) -> String:
	return str(int(round(shield))) + " / " + str(int(round(basis)))


# 扣盾/回盾信号：立即刷新头顶盾条与独立 HUD 盾条
func fengliu_on_player_shield_changed(_value, player_index: int) -> void :
	if player_index < 0 or player_index >= _players.size() or player_index >= _players_ui.size():
		return

	var player = _players[player_index]
	if not is_instance_valid(player) or player.dead:
		fengliu_set_player_status_bars(player_index, [])
		return

	fengliu_set_player_status_bars(player_index, fengliu_get_player_status_items(player, player_index))


func fengliu_set_player_status_bars(player_index: int, items: Array) -> void :
	if player_index >= _players_ui.size():
		return
	var player_ui = _players_ui[player_index]
	if player_ui == null:
		return

	# 有盾时保留血条上方占位；没盾时收起占位，让 HUD 血条上移
	var hud_container = player_ui.hud_container
	if hud_container != null:
		var shield_space = hud_container.get_node_or_null("FengliuShieldSpace")
		if shield_space != null:
			var show_shield_space: bool = items.size() > 0
			if shield_space.visible != show_shield_space:
				shield_space.visible = show_shield_space
				hud_container.queue_sort()

	var player = null
	if player_index >= 0 and player_index < _players.size():
		player = _players[player_index]

	var materials_as_health: bool = (
		player != null
		and is_instance_valid(player)
		and player.has_method("uses_materials_as_health")
		and player.uses_materials_as_health()
	)

	var player_life_bar = player_ui.player_life_bar
	fengliu_refresh_player_life_bar_visibility(player_index)
	var overhead_visible: bool = player_life_bar != null and player_life_bar.visible
	if materials_as_health:
		# 血条保持隐藏，头顶只显示盾条
		overhead_visible = (
			ProgressData.settings.hp_bar_on_character
			and items.size() > 0
			and not player.dead
		)

	var life_bar = player_ui.life_bar
	var screen_anchor_node = null
	var screen_size_bar = null
	if materials_as_health and life_bar != null and not life_bar.visible and hud_container != null:
		screen_anchor_node = hud_container
		screen_size_bar = player_ui.xp_bar

	if _fengliu_shield_hud != null and is_instance_valid(_fengliu_shield_hud):
		_fengliu_shield_hud.set_player_status(
			player_index,
			items,
			life_bar,
			player_life_bar,
			overhead_visible,
			screen_anchor_node,
			screen_size_bar
		)


# 头顶血条显隐
func fengliu_refresh_player_life_bar_visibility(player_index: int) -> void :
	if player_index < 0 or player_index >= _players.size() or player_index >= _players_ui.size():
		return

	var player = _players[player_index]
	var player_ui = _players_ui[player_index]
	if player == null or player_ui == null:
		return

	var player_life_bar = player_ui.player_life_bar
	if player_life_bar == null:
		return

	# 机械土豆（Droid）等「材料即生命」角色：原版就隐藏 HUD 血条，
	# 头顶也只显示独立的盾条，不再显示 1/1 的满血条。
	if player.has_method("uses_materials_as_health") and player.uses_materials_as_health():
		player_life_bar.visible = false
		return

	var hp_not_full: bool = player.current_stats.health != player.max_stats.health

	var shield_cap: float = Utils.get_stat(fengliu_shield_hash, player_index)
	# 上限下降后保留的盾也要看得见：上限 <= 0 且盾 > 0 时同样按「有盾」处理
	var shield_not_full: bool = player.fengliu_shield < shield_cap or (shield_cap <= 0.0 and player.fengliu_shield > 0.0)
	var status_visible: bool = ProgressData.settings.hp_bar_on_character and (hp_not_full or shield_not_full) and not player.dead
	player_life_bar.visible = status_visible


# 覆盖: 头顶血条 → 盾不满时也照常显示（原版只在血量不满时显示）
func _on_player_health_updated(player, current_val: int, max_val: int) -> void :
	._on_player_health_updated(player, current_val, max_val)

	var player_index = player.player_index
	if player_index >= _players_ui.size():
		return

	var player_ui = _players_ui[player_index]
	if player_ui == null:
		return

	var player_life_bar = player_ui.player_life_bar
	if player_life_bar == null:
		return

	# 血量变化时只更新显隐/头顶 HUD
	fengliu_set_player_status_bars(
		player_index,
		fengliu_get_player_status_items(player, player_index)
	)

	# 被这里重新点亮时原版跳过了数值刷新，补一次，避免血满时填充还是旧的
	if player_life_bar.visible:
		player_life_bar.update_value(current_val, max_val)


# 让万能工具箱伤害表显示出本局构筑物效果所归属的道具行
func fengliu_sync_damage_meter_source() -> void:
	for player_index in RunData.get_player_count():
		var tracking_keys: Array = fengliu_get_structure_tracking_keys(player_index)
		if tracking_keys.size() == 0:
			continue

		var container = get_node_or_null("UI/HUD/LifeContainerP" + str(player_index + 1) + "/CaveGlobalDamageMeterContainer")
		if container == null or not container.has_method("add_element"):
			continue

		var meter_items = container.get("items")
		if not (meter_items is Array):
			continue

		# 已经在表里的行不重复挂
		for tracking_key in tracking_keys:
			if meter_items.has(tracking_key):
				continue

			var item = ItemService.get_item_from_id(Keys.generate_hash(tracking_key))
			if item != null:
				container.add_element(item)


func fengliu_get_structure_tracking_keys(player_index: int) -> Array:
	var tracking_keys: = []

	for effect in RunData.get_player_effect(Keys.structures_hash, player_index):
		if effect == null or not effect.has_method("fengliu_get_damage_tracking_key"):
			continue

		var tracking_key: String = effect.fengliu_get_damage_tracking_key()
		if tracking_key == "" or tracking_keys.has(tracking_key):
			continue

		tracking_keys.append(tracking_key)

	return tracking_keys


# ============================================================
# 区域事件：地面事件容器与按波生成
# ============================================================

var _fengliu_ground_events: Node2D
var _fengliu_wave_event_spawned: bool = false


func _fengliu_try_spawn_wave_events() -> void:
	if _fengliu_wave_event_spawned or _cleaning_up:
		return
	_fengliu_wave_event_spawned = true

	var service = RunData.fengliu_get_zone_event_service()
	if service == null:
		return

	var seen = {}
	for entry in RunData.events_spawn:
		if int(entry[0]) != RunData.current_wave:
			continue

		var event_id = String(entry[1])
		if seen.has(event_id):
			continue
		seen[event_id] = true

		var data = service.get_event(event_id)
		if data == null:
			continue

		var scene = data.get("scene")
		if scene == null:
			continue

		var event = scene.instance()
		_fengliu_get_ground_events().add_child(event)


func _fengliu_get_ground_events() -> Node2D:
	if is_instance_valid(_fengliu_ground_events):
		return _fengliu_ground_events

	_fengliu_ground_events = Node2D.new()
	_fengliu_ground_events.name = "FengliuGroundEvents"
	add_child(_fengliu_ground_events)

	# 渲染顺序：
	# TileMap 之后 -> 盖住地板
	# Materials/Entities 之前 -> 在金币、消耗品、玩家/敌人下方
	var anchor = get_node_or_null("Materials")
	if anchor == null:
		anchor = get_node_or_null("Entities")
	if anchor != null:
		move_child(_fengliu_ground_events, anchor.get_index())

	return _fengliu_ground_events


func _init_half_second_timers() -> void:
	._init_half_second_timers()
	fengliu_spawn_bullet_hell_on_forced_fog()
	fengliu_grant_free_item_every_x_waves()


#扩展强制迷雾波补生成弹幕 (迷雾 + 弹幕)
func fengliu_spawn_bullet_hell_on_forced_fog() -> void:
	# 只处理本 mod 强制迷雾的波
	if not has_meta(FENGLIU_FORCED_FOG_META) or not bool(get_meta(FENGLIU_FORCED_FOG_META)):
		return

	# 与 main.gd 的弹幕条件一致，仅去掉 _is_fog_wave == false 限制
	var could_be_bullet_hell = RunData.get_player_effect(Keys.bullet_hell_event_hash, 0) and RunData.constant_projectile != 0
	var wave = RunData.current_wave
	if not (RunData.constant_projectile == 2 or (wave in RunData.events_bullet_hell)) or not could_be_bullet_hell:
		return

	if wave > 20:
		wave = 20

	var rand_bullet_hell: BulletHell = ZoneService.bullets_hell.pick_random().instance()
	rand_bullet_hell._update_bullet_hell_parameters(wave, _is_elite_wave, _is_horde_wave)
	_enemy_projectiles.add_child(rand_bullet_hell)


# ============================================================
# 扩展：每 x 波免费获得一个指定道具
# ============================================================

var effect_free_item_every_x_waves_hash = Keys.generate_hash("fengliu_free_item_every_x_waves")


func fengliu_grant_free_item_every_x_waves() -> void:
	for player_index in range(RunData.get_player_count()):
		var entries = RunData.get_player_effect(effect_free_item_every_x_waves_hash, player_index)
		if not (entries is Array):
			continue

		for entry in entries:
			if not (entry is Array) or entry.size() < 2:
				continue

			var interval = int(entry[0])
			var item_id_hash = int(entry[1])
			if interval <= 0 or item_id_hash == Keys.empty_hash:
				continue
			if RunData.current_wave % interval != 0:
				continue

			var item = ItemService.get_element(ItemService.items, item_id_hash)
			if item != null and item is ItemData:
				RunData.add_item(item, player_index)


# ============================================================
# 扩展：狂热满值传送门与额外计时
# ============================================================


# 初始化额外计时器并接管 HUD 计时文本
func _fengliu_fanatic_init() -> void:
	if _fengliu_fanatic_extra_timer != null and is_instance_valid(_fengliu_fanatic_extra_timer):
		return

	var timer := Timer.new()
	timer.name = "FengliuFanaticExtraTimer"
	timer.one_shot = true
	timer.wait_time = FENGLIU_FANATIC_EXTRA_TIME
	add_child(timer)
	var _error = timer.connect("timeout", self, "_fengliu_fanatic_on_extra_timeout")
	_fengliu_fanatic_extra_timer = timer

	# 中空内部不刷怪：敌人/中立物生成后若落在中心附近就推出去
	if _entity_spawner != null:
		if not _entity_spawner.is_connected("enemy_spawned", self, "_fengliu_fanatic_on_monster_spawned"):
			_entity_spawner.connect("enemy_spawned", self, "_fengliu_fanatic_on_monster_spawned")
		if not _entity_spawner.is_connected("neutral_spawned", self, "_fengliu_fanatic_on_monster_spawned"):
			_entity_spawner.connect("neutral_spawned", self, "_fengliu_fanatic_on_monster_spawned")

	# 计时文本改由本脚本统一刷新，避免原版每帧覆盖
	if _wave_timer_label != null and is_instance_valid(_wave_timer_label):
		_wave_timer_label.set_process(false)
		_fengliu_fanatic_timer_saved_color = _wave_timer_label.modulate

	# 统一入口：其它脚本通过 RunData.fengliu_fanatic_add 信号请求增加狂热
	if not RunData.is_connected("fengliu_fanatic_add", self, "_fengliu_on_fanatic_add_requested"):
		RunData.connect("fengliu_fanatic_add", self, "_fengliu_on_fanatic_add_requested")


# 接收增加狂热信号并交给统一结算函数
func _fengliu_on_fanatic_add_requested(value, player_index) -> void:
	_fengliu_fanatic_add(int(player_index), float(value))


# 狂热开关开启 = fengliu 更新没被关掉，且狂热子开关没被关掉
func _fengliu_is_fanatic_enabled() -> bool:
	return ProgressData != null \
		and ProgressData.has_item_set("fengliu") \
		and ProgressData.is_dlc_stat_selected("fengliu_fanatic")


# 固定来源积累狂热（击杀树木、拾取箱子、通过敌众/精英波次等）
func _fengliu_fanatic_add(player_index: int, amount: float) -> void:
	# 狂热子开关关闭时不再积累
	if not _fengliu_is_fanatic_enabled():
		return

	if amount <= 0.0 or _cleaning_up:
		return

	if player_index < 0 or player_index >= RunData.get_player_count():
		return
		
	if Utils.get_stat(fengliu_fanatic_hash, player_index) >= FENGLIU_FANATIC_MAX:
		return

	RunData.add_stat(fengliu_fanatic_hash, amount, player_index)


# 击杀敌人时按概率积累狂热
func _fengliu_fanatic_on_enemy_killed(player_index: int) -> void:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return
	if Utils.get_stat(fengliu_fanatic_hash, player_index) >= FENGLIU_FANATIC_MAX:
		return

	# 击杀获取概率（百分比），未命中直接返回
	var chance: float = clamp(Utils.get_stat(fengliu_fanatic_chance_hash, player_index), 0.0, 100.0)
	if chance <= 0.0 or not Utils.get_chance_success(chance / 100.0):
		return

	# 命中后走统一信号入口
	RunData.emit_signal("fengliu_fanatic_add", 1.0, player_index)


# 节流轮询所有玩家的狂热是否满值
func _fengliu_fanatic_tick(delta: float) -> void:
	_fengliu_fanatic_check_accum += delta
	if _fengliu_fanatic_check_accum < FENGLIU_FANATIC_CHECK_INTERVAL:
		return

	_fengliu_fanatic_check_accum = 0.0

	if _cleaning_up or _fengliu_fanatic_extra_active:
		return

	# 波次已结束（计时归零）时不再生成传送门，等下一波再出现，避免与结算流程冲突
	if _fengliu_fanatic_wave_ending():
		return

	if _fengliu_fanatic_portal != null and is_instance_valid(_fengliu_fanatic_portal):
		return

	for player_index in RunData.get_player_count():
		if Utils.get_stat(fengliu_fanatic_hash, player_index) >= FENGLIU_FANATIC_MAX:
			_fengliu_fanatic_spawn_portal(player_index)
			return


# 在随机位置生成传送门，狂热保留到玩家返回后再清零
func _fengliu_fanatic_spawn_portal(player_index: int) -> void:
	var scene: PackedScene = load(FENGLIU_FANATIC_PORTAL_SCENE_PATH)
	if scene == null:
		return

	var portal = scene.instance()
	portal.owner_player_index = player_index
	_gpe_container.add_child(portal)
	portal.global_position = _fengliu_fanatic_pick_portal_position(player_index)
	var _error = portal.connect("fengliu_portal_entered", self, "_fengliu_on_fanatic_portal_entered")
	_fengliu_fanatic_portal = portal


# 在原版地图尺寸内随机刷新，且不落在坑洞上
func _fengliu_fanatic_pick_portal_position(_player_index: int) -> Vector2:
	var zone = ZoneService.current_zone
	var map_size_coef: float = 1.0 + RunData.sum_all_player_effects(Keys.map_size_hash) / 100.0
	var max_cells := Vector2(FENGLIU_VANILLA_ZONE_WIDTH, FENGLIU_VANILLA_ZONE_HEIGHT) * map_size_coef
	max_cells.x = min(float(zone.width), max(MIN_MAP_SIZE, max_cells.x))
	max_cells.y = min(float(zone.height), max(MIN_MAP_SIZE, max_cells.y))

	var pixels: Vector2 = max_cells * Utils.TILE_SIZE
	var edge: float = Utils.EDGE_MAP_DIST
	var origin: Vector2 = ZoneService.current_zone_min_position
	_fengliu_fanatic_collect_hole_circles()

	var candidate := Vector2.ZERO
	for i in 40:
		candidate = origin + Vector2(
			rand_range(edge, max(edge, pixels.x - edge)),
			rand_range(edge, max(edge, pixels.y - edge)))
		if not _fengliu_fanatic_hits_hole_for_portal(candidate):
			return candidate
	return candidate


# 在狂热区域里铺石头：10 处直线 / L 形打底，另加 2~4 个 3×3 中空，中空内部不刷怪
func _fengliu_fanatic_spawn_rocks() -> void:
	_fengliu_fanatic_clear_rocks()

	var scene: PackedScene = load(FENGLIU_FANATIC_ROCK_SCENE_PATH)
	if scene == null or _gpe_container == null:
		return

	var zone = _fengliu_fanatic_saved_zone
	if zone == null:
		zone = ZoneService.current_zone
	if zone == null:
		return

	var map_px := Vector2(zone.width * Utils.TILE_SIZE, zone.height * Utils.TILE_SIZE)
	var portal_pos := _fengliu_fanatic_get_portal_position()
	_fengliu_fanatic_collect_hole_circles()

	var anchors: Array = []
	var placed: Array = []
	_fengliu_fanatic_spawn_line_groups(scene, map_px, portal_pos, anchors, placed)
	_fengliu_fanatic_spawn_hollow_groups(scene, map_px, portal_pos, anchors, placed)


# 传送门位置；没有传送门时用一个远点，等价于不避让
func _fengliu_fanatic_get_portal_position() -> Vector2:
	if _fengliu_fanatic_portal != null and is_instance_valid(_fengliu_fanatic_portal):
		return _fengliu_fanatic_portal.global_position
	return Vector2(-99999.0, -99999.0)


# 图内随机锚点（四边留出 margin）
func _fengliu_fanatic_random_anchor(margin: float, map_px: Vector2) -> Vector2:
	return Vector2(
		rand_range(margin, map_px.x - margin),
		rand_range(margin, map_px.y - margin))


# 直线 / L 形组：互不重叠，避开传送门与坑洞
func _fengliu_fanatic_spawn_line_groups(scene: PackedScene, map_px: Vector2, portal_pos: Vector2, anchors: Array, placed: Array) -> void:
	var margin: float = FENGLIU_FANATIC_ROCK_CELL * 1.5
	var attempts: int = 0
	while anchors.size() < FENGLIU_FANATIC_ROCK_LINE_GROUPS and attempts < 600:
		attempts += 1
		var anchor := _fengliu_fanatic_random_anchor(margin, map_px)
		if not _fengliu_fanatic_anchor_free(anchor, anchors, FENGLIU_FANATIC_ROCK_GROUP_SPACING):
			continue
		var pattern: Array = _fengliu_fanatic_pick_line_or_l_pattern()
		if _fengliu_fanatic_place_pattern(scene, anchor, pattern, map_px, portal_pos, placed):
			anchors.append(anchor)


# 3×3 中空组：数量 2~4，中心记下来用于拦截刷怪
func _fengliu_fanatic_spawn_hollow_groups(scene: PackedScene, map_px: Vector2, portal_pos: Vector2, anchors: Array, placed: Array) -> void:
	var margin: float = FENGLIU_FANATIC_ROCK_CELL * 1.5
	var target: int = randi() % (FENGLIU_FANATIC_ROCK_HOLLOW_MAX - FENGLIU_FANATIC_ROCK_HOLLOW_MIN + 1) + FENGLIU_FANATIC_ROCK_HOLLOW_MIN
	var attempts: int = 0
	while _fengliu_fanatic_hollow_centers.size() < target and attempts < 300:
		attempts += 1
		var anchor := _fengliu_fanatic_random_anchor(margin, map_px)
		if not _fengliu_fanatic_anchor_free(anchor, anchors, FENGLIU_FANATIC_ROCK_HOLLOW_SPACING):
			continue
		if anchor.distance_to(portal_pos) < FENGLIU_FANATIC_ROCK_HOLLOW_PORTAL_CLEARANCE:
			continue
		var hollow: Array = _fengliu_fanatic_pick_hollow_pattern()
		if _fengliu_fanatic_place_pattern(scene, anchor, hollow, map_px, portal_pos, placed):
			anchors.append(anchor)
			_fengliu_fanatic_hollow_centers.append(anchor)


# 两个组锚点之间是否拉开足够距离
func _fengliu_fanatic_anchor_free(anchor: Vector2, anchors: Array, min_dist: float) -> bool:
	for existing in anchors:
		if anchor.distance_to(existing) < min_dist:
			return false
	return true


# 摆放一组石头：全部在图内、避开传送门与坑洞、且不与已放石头重叠
func _fengliu_fanatic_place_pattern(scene: PackedScene, anchor: Vector2, pattern: Array, map_px: Vector2, portal_pos: Vector2, placed: Array) -> bool:
	var cell: float = FENGLIU_FANATIC_ROCK_CELL
	var positions: Array = []
	for offset in pattern:
		var pos: Vector2 = anchor + offset * cell
		if pos.x < cell * 0.5 or pos.y < cell * 0.5:
			return false
		if pos.x > map_px.x - cell * 0.5 or pos.y > map_px.y - cell * 0.5:
			return false
		if pos.distance_to(portal_pos) < FENGLIU_FANATIC_ROCK_PORTAL_CLEARANCE:
			return false
		if _fengliu_fanatic_hits_hole(pos):
			return false
		for existing in placed:
			if pos.distance_to(existing) < cell * 1.05:
				return false
		positions.append(pos)

	for pos in positions:
		var rock = scene.instance()
		_gpe_container.add_child(rock)
		rock.global_position = pos
		var sprite = rock.get_node_or_null("Sprite")
		if sprite != null:
			sprite.rotation_degrees = rand_range(-FENGLIU_FANATIC_ROCK_ROTATION, FENGLIU_FANATIC_ROCK_ROTATION)
		_fengliu_fanatic_rocks.append(rock)
		placed.append(pos)
	return true


# 收集地图上已有的坑洞圆（中心 + 半径）
func _fengliu_fanatic_collect_hole_circles() -> void:
	_fengliu_fanatic_hole_circles.clear()
	if _gpe_container == null:
		return
	for child in _gpe_container.get_children():
		if child == null or not is_instance_valid(child):
			continue
		if not _fengliu_fanatic_is_hole_node(child):
			continue
		var radius: float = FENGLIU_FANATIC_HOLE_DEFAULT_RADIUS
		var shape_node = child.get_node_or_null("CollisionShape2D")
		if shape_node != null and shape_node.shape is CircleShape2D:
			radius = shape_node.shape.radius
		_fengliu_fanatic_hole_circles.append({"pos": child.global_position, "radius": radius})


# 名字或脚本能对上坑洞就认为是洞
func _fengliu_fanatic_is_hole_node(node) -> bool:
	if node.name.to_lower().begins_with("hole"):
		return true
	var script_ref = node.get_script()
	return script_ref != null and script_ref.resource_path.ends_with("entities/gpe/hole/hole.gd")


# 传送门是否压到坑洞（洞半径 + 传送门自身半径）
func _fengliu_fanatic_hits_hole_for_portal(pos: Vector2) -> bool:
	for hole in _fengliu_fanatic_hole_circles:
		if pos.distance_to(hole["pos"]) < hole["radius"] + FENGLIU_FANATIC_PORTAL_HOLE_CLEARANCE:
			return true
	return false

# 石头格是否压到坑洞圈
func _fengliu_fanatic_hits_hole(pos: Vector2) -> bool:
	var half_cell: float = FENGLIU_FANATIC_ROCK_CELL * 0.5
	for hole in _fengliu_fanatic_hole_circles:
		if pos.distance_to(hole["pos"]) < hole["radius"] + half_cell:
			return true
	return false


# 直线（2~4 格）或 L 形
func _fengliu_fanatic_pick_line_or_l_pattern() -> Array:
	if randi() % 2 == 0:
		var line: Array = []
		var length: int = randi() % 3 + 2
		var horizontal: bool = randi() % 2 == 0
		for i in length:
			if horizontal:
				line.append(Vector2(i, 0))
			else:
				line.append(Vector2(0, i))
		return line
	match randi() % 4:
		0:
			return [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
		1:
			return [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]
		2:
			return [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
		_:
			return [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]


# 3×3 中空（中心留空）
func _fengliu_fanatic_pick_hollow_pattern() -> Array:
	return [
		Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1),
		Vector2(-1, 0), Vector2(1, 0),
		Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)]


# 清掉本区域石头、中空中心与坑洞缓存
func _fengliu_fanatic_clear_rocks() -> void:
	for rock in _fengliu_fanatic_rocks:
		if rock != null and is_instance_valid(rock):
			if rock.get_parent() != null:
				rock.get_parent().remove_child(rock)
			rock.queue_free()
	_fengliu_fanatic_rocks.clear()
	_fengliu_fanatic_hollow_centers.clear()
	_fengliu_fanatic_hole_circles.clear()


# 中空内部不刷怪：落在中心附近或石头里的怪，就近挪到空位
func _fengliu_fanatic_on_monster_spawned(monster) -> void:
	if monster == null or not is_instance_valid(monster):
		return
	for center in _fengliu_fanatic_hollow_centers:
		if monster.global_position.distance_to(center) < FENGLIU_FANATIC_ROCK_HOLLOW_BLOCK_RADIUS:
			var offset: Vector2 = monster.global_position - center
			if offset.length() < 1.0:
				offset = Vector2(0.0, -1.0)
			monster.global_position = center + offset.normalized() * FENGLIU_FANATIC_ROCK_HOLLOW_PUSH
			break
	if _fengliu_fanatic_is_spawn_position_free(monster.global_position):
		return
	var origin: Vector2 = monster.global_position
	for radius in FENGLIU_FANATIC_ROCK_FREE_RADII:
		for step in 16:
			var angle: float = TAU * step / 16.0
			var candidate: Vector2 = origin + Vector2(cos(angle), sin(angle)) * radius
			if _fengliu_fanatic_is_spawn_position_free(candidate):
				monster.global_position = candidate
				return


# 落点是否避开石头与中空中心
func _fengliu_fanatic_is_spawn_position_free(pos: Vector2) -> bool:
	var half: float = FENGLIU_FANATIC_ROCK_CELL * 0.5
	for rock in _fengliu_fanatic_rocks:
		if rock == null or not is_instance_valid(rock):
			continue
		if abs(pos.x - rock.global_position.x) < half and abs(pos.y - rock.global_position.y) < half:
			return false
	for center in _fengliu_fanatic_hollow_centers:
		if pos.distance_to(center) < FENGLIU_FANATIC_ROCK_HOLLOW_BLOCK_RADIUS:
			return false
	return true


# 清零狂热（本体层 + 临时层 + 缓存）
func _fengliu_fanatic_reset_stat(player_index: int) -> void:
	var effects = RunData.get_player_effects(player_index)
	effects[fengliu_fanatic_hash] = 0
	RunData._are_player_stats_dirty[player_index] = true
	TempStats.set_stat(fengliu_fanatic_hash, 0, player_index)
	if LinkedStats.has_method("set_stat"):
		LinkedStats.set_stat(fengliu_fanatic_hash, 0, player_index)
	Utils.reset_stat_cache(player_index)


# 玩家进入传送门
func _fengliu_on_fanatic_portal_entered(player) -> void:
	if player == null or not is_instance_valid(player):
		return

	call_deferred("_fengliu_fanatic_handle_portal_entry", player)


# 第一次开始额外计时，再次进入则返回并关闭传送门
func _fengliu_fanatic_handle_portal_entry(player) -> void:
	if player == null or not is_instance_valid(player):
		return

	# 波次结算期间禁止进入：此时暂停/换区会与结算、切场景互相打断
	if _fengliu_fanatic_wave_ending():
		return

	if _fengliu_fanatic_extra_active:
		_fengliu_fanatic_finish_return()
		return

	if _fengliu_fanatic_zone_swapped:
		_fengliu_fanatic_finish_return()
		return

	_fengliu_fanatic_start_extra_time(player)


# 波次是否已结束（计时归零或正在清理）
func _fengliu_fanatic_wave_ending() -> bool:
	if _cleaning_up:
		return true
	if _wave_timer == null:
		return true
	return _wave_timer.time_left <= 0.0


# 进入额外计时：暂停波次计时并换区域，玩家保持在传送门位置
func _fengliu_fanatic_start_extra_time(player) -> void:
	_fengliu_fanatic_extra_active = true
	_fengliu_fanatic_owner_index = player.player_index

	_fengliu_fanatic_saved_texture = _tile_map.tile_set.tile_get_texture(0)
	_fengliu_fanatic_saved_outline = _tile_map.outline.modulate
	_fengliu_fanatic_saved_gradient = _background.texture.gradient.colors[1]
	_fengliu_fanatic_saved_background = RunData.get_background()
	_fengliu_fanatic_saved_zone = ZoneService.current_zone.duplicate()
	_fengliu_fanatic_origin_whole = FENGLIU_WHOLE_BACKGROUND.get_zone_whole_background(ZoneService.current_zone) != null
	_fengliu_fanatic_whole_applied = false

	RunData.fengliu_fanatic_run_zone = RunData.current_zone
	RunData.fengliu_fanatic_run_background = RunData.current_background

	# 暂停波次计时与刷怪判定
	_wave_timer.paused = true
	_wave_timer.set_physics_process(false)
	if _wave_manager != null:
		_wave_manager.set_physics_process(false)

	# 换到另一个区域，并用原版 WaveManager 驱动该区域当前波次的刷怪
	var extra_duration: float = max(1.0, Utils.get_stat(fengliu_fanatic_duration_hash, player.player_index))
	var target_zone = _fengliu_fanatic_pick_zone()
	if target_zone != null:
		_fengliu_fanatic_apply_zone_visuals(target_zone)
		_fengliu_fanatic_extra_timer.start(extra_duration)
		_fengliu_fanatic_setup_extra_spawner(target_zone, extra_duration)
		_fengliu_fanatic_zone_swapped = true
		_fengliu_fanatic_spawn_rocks()
	else:
		_fengliu_fanatic_extra_timer.start(extra_duration)


# 随机挑一个其它区域：全部可选，包括线条空间与其它 mod 追加的区域
func _fengliu_fanatic_pick_zone():
	var candidates: Array = []
	for zone in ZoneService.zones:
		if zone == null or zone.my_id == RunData.current_zone:
			continue

		candidates.append(zone)

	if candidates.size() == 0:
		return null
	return Utils.get_rand_element(candidates)


# 取该区域可用的背景：拼贴背景或整图背景都可以
func _fengliu_fanatic_get_zone_background(zone):
	if zone == null or zone.default_backgrounds == null:
		return null

	for bg in zone.default_backgrounds:
		if bg == null:
			continue

		if bg.get("fengliu_whole_image") == true:
			return bg

		if bg.get("tiles_sprite") != null:
			return bg

	return null


# 按原版换区切换 RunData.current_zone + reset_background，再按尺寸重建地面、墙壁与相机
func _fengliu_fanatic_apply_zone_visuals(zone) -> void:
	if zone == null:
		return

	var sized_zone = _fengliu_fanatic_get_sized_zone(zone)
	RunData.current_zone = sized_zone.my_id
	RunData.reset_background()
	var bg = RunData.get_background()
	ZoneService.set_current_zone(sized_zone)
	if bg == null:
		return

	var tiles: Texture = bg.get("tiles_sprite")
	if tiles != null:
		_tile_map.tile_set.tile_set_texture(0, tiles)

	_tile_map.init(sized_zone)
	_fengliu_fanatic_clear_tile_map_limits()
	_tile_map_limits.init(sized_zone)
	_tile_map.outline.modulate = bg.outline_color
	_background.texture.gradient.colors[1] = ItemService.get_background_gradient_color()
	_fengliu_fanatic_refresh_camera_bounds()
	_fengliu_fanatic_whole_applied = bg.get("fengliu_whole_image") == true


func _fengliu_fanatic_get_sized_zone(zone):
	var zone_copy = zone.duplicate()
	# 狂热期间沿用狂热前的地图尺寸，避免换成更大/更小的区域时场地突变
	if _fengliu_fanatic_saved_zone != null:
		zone_copy.width = _fengliu_fanatic_saved_zone.width
		zone_copy.height = _fengliu_fanatic_saved_zone.height
		return zone_copy

	var map_size_coef: float = 1.0 + (RunData.sum_all_player_effects(Keys.map_size_hash) / 100.0)
	zone_copy.width = max(MIN_MAP_SIZE, int(zone_copy.width * map_size_coef))
	zone_copy.height = max(MIN_MAP_SIZE, int(zone_copy.height * map_size_coef))
	return zone_copy


# 原版 limits.init 只追加墙壁，重复切区前先清掉旧碰撞体
func _fengliu_fanatic_clear_tile_map_limits() -> void:
	if _tile_map_limits == null or not is_instance_valid(_tile_map_limits):
		return

	for child in _tile_map_limits.get_children():
		if child is CollisionShape2D:
			_tile_map_limits.remove_child(child)
			child.queue_free()


# 区域尺寸变化后同步相机可移动边界
func _fengliu_fanatic_refresh_camera_bounds() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return

	var max_bounds = ZoneService.get_current_zone_rect().grow_individual(EDGE_SIZE, EDGE_SIZE * 2, EDGE_SIZE, EDGE_SIZE)
	_camera.init(max_bounds, float(EDGE_SIZE))
	ZoneService.current_zone_max_camera_rect = _camera.get_max_camera_bounds()


func _fengliu_fanatic_setup_extra_spawner(zone, extra_duration: float) -> void:
	_fengliu_fanatic_clear_extra_spawner()
	if zone == null:
		return

	# 其它 mod 的区域可能没有当前波次数据：此时仍用它的通用刷怪组，避免空场
	var wave_data = _fengliu_fanatic_get_zone_wave_data(zone)
	var duration: float = extra_duration * FENGLIU_FANATIC_ZONE_TIME_SCALE
	var wave_groups: Array = []
	var max_enemies: int = 0
	var spawn_holes: bool = false
	if wave_data != null:
		duration = max(1.0, wave_data.wave_duration)
		wave_groups = wave_data.groups_data
		max_enemies = int(wave_data.max_enemies)
		spawn_holes = wave_data.spawn_holes

	var sample_end: float = min(duration, extra_duration * FENGLIU_FANATIC_ZONE_TIME_SCALE)
	var time_scale: float = extra_duration / sample_end

	# 复制一份刷怪表并压缩时间轴，避免改动原版区域资源
	var wave_copy := WaveData.new()
	wave_copy.wave_duration = int(extra_duration)
	wave_copy.max_enemies = max_enemies
	wave_copy.spawn_holes = spawn_holes
	wave_copy.groups_data = _fengliu_fanatic_scale_groups(wave_groups, time_scale, sample_end)
	wave_copy.conditional_groups_data = []

	var zone_copy = zone.duplicate()
	zone_copy.groups_data_in_all_waves = _fengliu_fanatic_scale_groups(zone.groups_data_in_all_waves, time_scale, sample_end)

	var manager = load("res://zones/wave_manager.gd").new()
	manager.name = "FengliuFanaticExtraWaveManager"
	add_child(manager)
	var _error = manager.connect("group_spawn_timing_reached", _entity_spawner, "on_group_spawn_timing_reached")
	
	var saved_elites_spawn = RunData.elites_spawn
	var saved_debug_elite := ""
	if DebugService != null:
		saved_debug_elite = DebugService.spawn_specific_elite
		DebugService.spawn_specific_elite = ""

	# 暂存并清空「额外敌人/额外精英」队列：原版 init 会消费并清空它们，二次 init 会造成重复注入与状态错乱
	var saved_extra_next: Array = []
	var saved_extra_at: Array = []
	for player_index in RunData.get_player_count():
		var effects: Dictionary = RunData.players_data[player_index].effects
		saved_extra_next.push_back(effects.get(Keys.extra_enemies_next_wave_hash))
		saved_extra_at.push_back(effects.get(Keys.extra_enemies_at_wave_hash))
		effects[Keys.extra_enemies_next_wave_hash] = []
		effects.erase(Keys.extra_enemies_at_wave_hash)

	RunData.elites_spawn = []
	manager.init(_fengliu_fanatic_extra_timer, zone_copy, wave_copy)
	RunData.elites_spawn = saved_elites_spawn
	if DebugService != null:
		DebugService.spawn_specific_elite = saved_debug_elite

	for player_index in RunData.get_player_count():
		var effects: Dictionary = RunData.players_data[player_index].effects
		effects[Keys.extra_enemies_next_wave_hash] = saved_extra_next[player_index]
		if saved_extra_at[player_index] == null:
			effects.erase(Keys.extra_enemies_at_wave_hash)
		else:
			effects[Keys.extra_enemies_at_wave_hash] = saved_extra_at[player_index]

	# 额外计时内不重复注入 boss/精英
	var kept_groups: Array = []
	for group in manager.current_wave_data.groups_data:
		if group != null and not group.is_boss:
			kept_groups.append(group)

	manager.current_wave_data.groups_data = kept_groups
	manager.set_physics_process(true)
	_fengliu_fanatic_extra_manager = manager


# 取该区域当前波次数据；区域没有这一波（其它 mod 的短表）时返回 null
func _fengliu_fanatic_get_zone_wave_data(zone):
	if zone == null or zone.waves_data == null or RunData.current_wave < 1:
		return null

	if zone.waves_data.size() >= RunData.current_wave:
		return ZoneService.get_wave_data(zone.my_id, RunData.current_wave)

	return null


# 复制刷怪组并把 spawn_timing 压缩进额外计时，超出取样窗口的组丢弃
func _fengliu_fanatic_scale_groups(groups: Array, time_scale: float, sample_end: float) -> Array:
	var result: Array = []
	if groups == null:
		return result

	for group in groups:
		if group == null or group.is_boss or group.get("is_elite") == true:
			continue

		var timing: float = float(group.spawn_timing)
		if timing > sample_end:
			continue

		var group_copy = group.duplicate()
		group_copy.spawn_timing = timing * time_scale
		result.append(group_copy)

	return result


# 释放额外计时的原版刷怪管理器
func _fengliu_fanatic_clear_extra_spawner() -> void:
	if _fengliu_fanatic_extra_manager != null and is_instance_valid(_fengliu_fanatic_extra_manager):
		_fengliu_fanatic_extra_manager.set_physics_process(false)
		_fengliu_fanatic_extra_manager.queue_free()
		
	_fengliu_fanatic_extra_manager = null


# 额外计时结束：停止刷怪，但波次计时保持暂停、区域与传送门保留，直到再次进门返回
func _fengliu_fanatic_on_extra_timeout() -> void:
	_fengliu_fanatic_extra_active = false
	if _fengliu_fanatic_extra_manager != null and is_instance_valid(_fengliu_fanatic_extra_manager):
		_fengliu_fanatic_extra_manager.set_physics_process(false)

	_fengliu_fanatic_extra_timer.stop()

	# 额外计时归零、波次仍暂停时，停掉「每 X 秒」「移动/静止时」两类临时属性
	for live_player in _get_shuffled_live_players():
		if live_player.has_method("fengliu_suspend_temp_gains"):
			live_player.fengliu_suspend_temp_gains()


# 再次进入传送门：提前结束额外计时、还原区域并关闭传送门
func _fengliu_fanatic_finish_return() -> void:
	_fengliu_fanatic_clear_rocks()
	_fengliu_fanatic_extra_active = false
	_fengliu_fanatic_clear_extra_spawner()
	if _fengliu_fanatic_extra_timer != null:
		_fengliu_fanatic_extra_timer.stop()

	_wave_timer.paused = false
	_wave_timer.set_physics_process(true)
	if _wave_manager != null:
		_wave_manager.set_physics_process(true)

	# 恢复「每 X 秒」「移动/静止时」两类临时属性
	for live_player in _get_shuffled_live_players():
		if live_player.has_method("fengliu_resume_temp_gains"):
			live_player.fengliu_resume_temp_gains()

	_fengliu_fanatic_restore_zone_visuals()
	RunData.fengliu_fanatic_run_zone = -1
	RunData.fengliu_fanatic_run_background = null

	# 返回后狂热清零，传送门关闭
	if _fengliu_fanatic_owner_index >= 0:
		_fengliu_fanatic_reset_stat(_fengliu_fanatic_owner_index)
	_fengliu_fanatic_owner_index = -1

	if _fengliu_fanatic_portal != null and is_instance_valid(_fengliu_fanatic_portal):
		_fengliu_fanatic_portal.queue_free()

	_fengliu_fanatic_portal = null


# 波次结束/玩家死亡时中止额外计时（波次本身已结束，不再恢复计时）
func _fengliu_fanatic_abort_extra() -> void:
	_fengliu_fanatic_clear_rocks()
	if _fengliu_fanatic_portal != null and is_instance_valid(_fengliu_fanatic_portal):
		_fengliu_fanatic_portal.queue_free()
	_fengliu_fanatic_portal = null

	if not _fengliu_fanatic_extra_active and not _fengliu_fanatic_zone_swapped:
		return

	_fengliu_fanatic_extra_active = false
	_fengliu_fanatic_clear_extra_spawner()
	if _fengliu_fanatic_extra_timer != null:
		_fengliu_fanatic_extra_timer.stop()

	_fengliu_fanatic_restore_zone_visuals()
	RunData.fengliu_fanatic_run_zone = -1
	RunData.fengliu_fanatic_run_background = null


# 按原版换区恢复回写 RunData.current_zone 与保存的背景，再重建地面、墙壁与相机
func _fengliu_fanatic_restore_zone_visuals() -> void:
	var zone = _fengliu_fanatic_saved_zone
	if zone == null:
		zone = ZoneService.get_zone_data(RunData.current_zone).duplicate()

	RunData.current_zone = zone.my_id
	if _fengliu_fanatic_saved_background != null:
		RunData.current_background = _fengliu_fanatic_saved_background
	ZoneService.set_current_zone(zone)
	if _fengliu_fanatic_saved_texture != null:
		_tile_map.tile_set.tile_set_texture(0, _fengliu_fanatic_saved_texture)

	_tile_map.init(zone)
	_fengliu_fanatic_clear_tile_map_limits()
	_tile_map_limits.init(zone)
	_tile_map.outline.modulate = _fengliu_fanatic_saved_outline
	_background.texture.gradient.colors[1] = _fengliu_fanatic_saved_gradient
	_fengliu_fanatic_refresh_camera_bounds()
	_fengliu_fanatic_whole_applied = false
	_fengliu_fanatic_origin_whole = false
	_fengliu_fanatic_zone_swapped = false

# 刷新 HUD 计时文本：额外计时用 “|” 分隔并与狂热条同色，暂停等待返回时保持同色
func _fengliu_fanatic_update_timer_label() -> void:
	if _wave_timer_label == null or not is_instance_valid(_wave_timer_label):
		return

	if _wave_timer == null:
		return

	var timer_text: String = str(int(ceil(_wave_timer.time_left)))
	if _fengliu_fanatic_extra_active and _fengliu_fanatic_extra_timer != null:
		var extra_text: String = str(int(ceil(_fengliu_fanatic_extra_timer.time_left)))
		timer_text = "%s | %s" % [timer_text, extra_text]

	if _wave_timer_label.text != timer_text:
		_wave_timer_label.text = timer_text

	if _fengliu_fanatic_extra_active or _fengliu_fanatic_zone_swapped:
		_wave_timer_label.modulate = _fengliu_fanatic_get_timer_color()
		_fengliu_fanatic_timer_tinted = true

	elif _fengliu_fanatic_timer_tinted:
		_wave_timer_label.modulate = _fengliu_fanatic_timer_saved_color
		_fengliu_fanatic_timer_tinted = false


# 额外计时颜色的取色与狂热条一致：优先用属性自带的 color_override，否则金色
func _fengliu_fanatic_get_timer_color() -> Color:
	var stat = ItemService.get_stat(fengliu_fanatic_hash)
	if stat != null and stat.color_override != Color.black:
		return stat.color_override
		
	return FENGLIU_FANATIC_TIMER_COLOR


# 按玩家序号取玩家节点
func _fengliu_fanatic_get_player(player_index: int):
	if player_index < 0 or player_index >= _players.size():
		return null

	return _players[player_index]
