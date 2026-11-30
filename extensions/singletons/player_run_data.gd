extends "res://singletons/player_run_data.gd"



# 基础盾值初始就有
const FENGLIU_SHIELD_BASE: = 5
# 狂热时长与击杀获取概率的基础值
const FENGLIU_FANATIC_DURATION_BASE := 15
const FENGLIU_FANATIC_CHANCE_BASE := 10.0

var fengliu_shield_hash: int = Keys.generate_hash("stat_fengliu_shield")
var fengliu_fanatic_duration_hash: int = Keys.generate_hash("fengliu_fanatic_duration")
var fengliu_fanatic_chance_hash: int = Keys.generate_hash("fengliu_fanatic_chance")


func _init() -> void:
	._init()
	fengliu_apply_base_shield()
	fengliu_apply_fanatic_base_stats()
	fengliu_apply_effect_init_values()


# 与 init_effects() 同一时机：按各效果声明的初始值补齐效果槽
func fengliu_apply_effect_init_values() -> void:
	if ItemService == null:
		return

	ItemService.fengliu_apply_effect_init_values(effects)


func fengliu_apply_base_shield() -> void:
	if effects.get(fengliu_shield_hash, 0) < FENGLIU_SHIELD_BASE:
		effects[fengliu_shield_hash] = FENGLIU_SHIELD_BASE


# 狂热时长与击杀获取概率缺键时补基础值
func fengliu_apply_fanatic_base_stats() -> void:
	if not effects.has(fengliu_fanatic_duration_hash):
		effects[fengliu_fanatic_duration_hash] = FENGLIU_FANATIC_DURATION_BASE

	if not effects.has(fengliu_fanatic_chance_hash):
		effects[fengliu_fanatic_chance_hash] = FENGLIU_FANATIC_CHANCE_BASE