extends "res://singletons/player_run_data.gd"



# 基础盾值初始就有
const FENGLIU_SHIELD_BASE: = 5
# 狂热时长与击杀获取概率的基础值
const FENGLIU_FANATIC_DURATION_BASE := 15
const FENGLIU_FANATIC_CHANCE_BASE := 10.0
# 玩法开关：属性名 → 所属更新 id（与 progress_data 扩展的 FENGLIU_DLC_STAT_ITEM_SETS 保持一致）
const FENGLIU_DLC_STAT_ITEM_SETS: = {
	"fengliu_shield": "fengliu",
	"fengliu_fanatic": "fengliu",
}

var fengliu_shield_hash: int = Keys.generate_hash("stat_fengliu_shield")
var fengliu_fanatic_duration_hash: int = Keys.generate_hash("fengliu_fanatic_duration")
var fengliu_fanatic_chance_hash: int = Keys.generate_hash("fengliu_fanatic_chance")


func _init() -> void:
	._init()
	# 基础值只在开关开启时注入，关闭时清掉旧槽位
	fengliu_apply_dlc_stat_toggles()
	fengliu_apply_effect_init_values()


# 开关开启 = fengliu 更新本身没被关掉，且该属性子开关没被关掉
func fengliu_is_dlc_stat_enabled(dlc_stat: String) -> bool:
	if ProgressData == null:
		return false

	var update_id: String = FENGLIU_DLC_STAT_ITEM_SETS.get(dlc_stat, "")
	if update_id == "":
		return false

	return ProgressData.has_item_set(update_id) and ProgressData.is_dlc_stat_selected(dlc_stat)


# 按开关状态注入或移除基础值：新开档、读档、重置玩家数据后都走这里
func fengliu_apply_dlc_stat_toggles() -> void:
	if fengliu_is_dlc_stat_enabled("fengliu_shield"):
		fengliu_apply_base_shield()
	else:
		effects.erase(fengliu_shield_hash)

	if fengliu_is_dlc_stat_enabled("fengliu_fanatic"):
		fengliu_apply_fanatic_base_stats()
	else:
		effects.erase(fengliu_fanatic_duration_hash)
		effects.erase(fengliu_fanatic_chance_hash)


# 与 init_effects() 同一时机：按各效果声明的初始值补齐效果槽
func fengliu_apply_effect_init_values() -> void:
	if ItemService == null:
		return

	ItemService.fengliu_apply_effect_init_values(effects)


func fengliu_apply_base_shield() -> void:
	# 开关关闭时不注入基础盾值
	if not fengliu_is_dlc_stat_enabled("fengliu_shield"):
		return

	if effects.get(fengliu_shield_hash, 0) < FENGLIU_SHIELD_BASE:
		effects[fengliu_shield_hash] = FENGLIU_SHIELD_BASE


# 狂热时长与击杀获取概率缺键时补基础值
func fengliu_apply_fanatic_base_stats() -> void:
	if not fengliu_is_dlc_stat_enabled("fengliu_fanatic"):
		return

	if not effects.has(fengliu_fanatic_duration_hash):
		effects[fengliu_fanatic_duration_hash] = FENGLIU_FANATIC_DURATION_BASE

	if not effects.has(fengliu_fanatic_chance_hash):
		effects[fengliu_fanatic_chance_hash] = FENGLIU_FANATIC_CHANCE_BASE
