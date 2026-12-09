extends Turret


const MECA_PARTS_DATA_PATH = "res://items/consumables/meca_parts/meca_parts_data.tres"
const MUTATION_FRUIT_DATA_PATH = "res://items/consumables/mutation_fruit/mutation_fruit_data.tres"

# 未选择路线时每次产出的材料数量
const MATERIAL_AMOUNT = 20
# 材料散落范围
const MATERIAL_SPREAD = 40

var _meca_parts_data
var _mutation_fruit_data

# 生产时叠在花朵上的淡黄色加色发光层
onready var _glow: Sprite = get_node_or_null("Animation/Glow") as Sprite
var _glow_tween: SceneTreeTween


func should_shoot() -> bool:
	# 金盏花不索敌，冷却结束就产出一次
	return not dead and not _pending_die and _cooldown <= 0 and not _is_shooting


func shoot() -> void:
	SoundManager2D.play(Utils.get_rand_element(stats.shooting_sounds), global_position, stats.sound_db_mod, 0.2)
	_produce()


func _produce() -> void:
	var main = Utils.get_scene_node()
	if main == null:
		return

	var evolution_value: float = _get_evolution_value()
	if evolution_value > 0:
		_drop_on_producer(main, _get_meca_parts_data())

	elif evolution_value < 0:
		_drop_on_producer(main, _get_mutation_fruit_data())

	elif main.has_method("spawn_gold"):
		var gold_pos = global_position + Vector2(rand_range( - 28.0, 28.0), rand_range(4.0, 26.0))
		main.spawn_gold(MATERIAL_AMOUNT, gold_pos, MATERIAL_SPREAD)

	_play_glow()


# 生产瞬间淡黄色渐入再淡出，作为正在制造的反馈
func _play_glow() -> void:
	if _glow == null:
		return

	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()

	_glow.modulate.a = 0.0
	_glow_tween = create_tween()
	_glow_tween.tween_property(_glow, "modulate:a", 0.85, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_interval(0.1)
	_glow_tween.tween_property(_glow, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _drop_on_producer(main, consumable_data) -> void:	
	if consumable_data == null:
		return

	var consumable = main.get_node_from_pool(main._consumable_pool_id, main._consumables_container)
	if consumable == null:
		consumable = main.consumable_scene.instance()
		main._consumables_container.call_deferred("add_child", consumable)
		var _error = consumable.connect("picked_up", main, "on_consumable_picked_up")
		yield(consumable, "ready")

	consumable.already_picked_up = false
	consumable.consumable_data = consumable_data
	consumable.set_texture(consumable_data.icon)
	var dist: float = rand_range(100, 150)
	var destination: Vector2 = ZoneService.get_rand_pos_in_area(global_position, dist * 2.0, 0)
	consumable.drop(global_position, 0, destination)
	main._consumables.push_back(consumable)


func _get_evolution_value() -> float:
	var index = player_index if player_index >= 0 else 0
	return Utils.get_stat(Keys.stat_evolution_hash, index)


func _get_meca_parts_data():
	if _meca_parts_data == null:
		_meca_parts_data = load(MECA_PARTS_DATA_PATH)

	return _meca_parts_data


func _get_mutation_fruit_data():
	if _mutation_fruit_data == null:
		_mutation_fruit_data = load(MUTATION_FRUIT_DATA_PATH)

	return _mutation_fruit_data