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
var fengliu_fanatic_hash: int = Keys.generate_hash("stat_fengliu_fanatic")
var fengliu_fanatic_duration_hash: int = Keys.generate_hash("fengliu_fanatic_duration")
var fengliu_fanatic_chance_hash: int = Keys.generate_hash("fengliu_fanatic_chance")

var fengliu_shield_base_on: bool = false
var fengliu_fanatic_base_on: bool = false


func _init() -> void:
	._init()
	# 初始化时按开关写基础值；关闭时只留 0 槽位
	fengliu_apply_dlc_stat_base()
	fengliu_apply_effect_init_values()


# 开关开启 = fengliu 更新本身没被关掉，且该属性子开关没被关掉
func fengliu_is_dlc_stat_enabled(dlc_stat: String) -> bool:
	if ProgressData == null:
		return false

	var update_id: String = FENGLIU_DLC_STAT_ITEM_SETS.get(dlc_stat, "")
	if update_id == "":
		return false

	return ProgressData.has_item_set(update_id) and ProgressData.is_dlc_stat_selected(dlc_stat)


# 按开关写初始值：开启才写基础值，关闭时槽位保留为 0
func fengliu_apply_dlc_stat_base() -> void:
	if not effects.has(fengliu_shield_hash):
		effects[fengliu_shield_hash] = 0

	# 狂热主属性槽位始终存在：开局/读档拿到狂热前也不会缺 hash
	if not effects.has(fengliu_fanatic_hash):
		effects[fengliu_fanatic_hash] = 0

	if not effects.has(fengliu_fanatic_duration_hash):
		effects[fengliu_fanatic_duration_hash] = 0

	if not effects.has(fengliu_fanatic_chance_hash):
		effects[fengliu_fanatic_chance_hash] = 0

	fengliu_shield_base_on = fengliu_is_dlc_stat_enabled("fengliu_shield")
	if fengliu_shield_base_on:
		effects[fengliu_shield_hash] = FENGLIU_SHIELD_BASE

	fengliu_fanatic_base_on = fengliu_is_dlc_stat_enabled("fengliu_fanatic")
	if fengliu_fanatic_base_on:
		effects[fengliu_fanatic_duration_hash] = FENGLIU_FANATIC_DURATION_BASE
		effects[fengliu_fanatic_chance_hash] = FENGLIU_FANATIC_CHANCE_BASE


# UI 切开关后处理已有值：开启补一份基础值，关闭撤回一份基础值
func fengliu_apply_dlc_stat_toggle_change() -> void:
	var shield_enabled: bool = fengliu_is_dlc_stat_enabled("fengliu_shield")
	if shield_enabled != fengliu_shield_base_on:
		if shield_enabled:
			effects[fengliu_shield_hash] = int(effects.get(fengliu_shield_hash, 0)) + FENGLIU_SHIELD_BASE
		else:
			effects[fengliu_shield_hash] = max(0, int(effects.get(fengliu_shield_hash, 0)) - FENGLIU_SHIELD_BASE)

		fengliu_shield_base_on = shield_enabled

	var fanatic_enabled: bool = fengliu_is_dlc_stat_enabled("fengliu_fanatic")
	if fanatic_enabled != fengliu_fanatic_base_on:
		if fanatic_enabled:
			effects[fengliu_fanatic_duration_hash] = int(effects.get(fengliu_fanatic_duration_hash, 0)) + FENGLIU_FANATIC_DURATION_BASE
			effects[fengliu_fanatic_chance_hash] = float(effects.get(fengliu_fanatic_chance_hash, 0.0)) + FENGLIU_FANATIC_CHANCE_BASE
		else:
			effects[fengliu_fanatic_duration_hash] = max(0, int(effects.get(fengliu_fanatic_duration_hash, 0)) - FENGLIU_FANATIC_DURATION_BASE)
			effects[fengliu_fanatic_chance_hash] = max(0.0, float(effects.get(fengliu_fanatic_chance_hash, 0.0)) - FENGLIU_FANATIC_CHANCE_BASE)

		fengliu_fanatic_base_on = fanatic_enabled


# 读档后把所需标签槽里被原版转成哈希的标签还原成字符串
func fengliu_restore_wanted_tag_slots() -> void:
	# 遍历吊牌标签槽与每波随机标签槽（槽位定义见所需标签效果）
	var extra_tag_effect = load("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_extra_wanted_item_tag.gd")
	for slot_hash in extra_tag_effect.get_tag_slot_hashes():
		if not effects.has(slot_hash) or not (effects[slot_hash] is Array):
			continue

		var restored := []
		for tag in effects[slot_hash]:
			if tag is String:
				restored.push_back(tag)
			elif Keys.hash_to_string.has(int(tag)):
				restored.push_back(Keys.hash_to_string[int(tag)])

		effects[slot_hash] = restored


# 读档：存档里的 effects 已经包含当时的基础值，按读档时的开关状态对齐标记
# 返回值不写 PlayerRunData：ModLoader 合并脚本时类类型解析不一致会误判签名不匹配
func deserialize(data: Dictionary):
	.deserialize(data)
	# 还原所需标签槽位，避免读档后显示 hash
	fengliu_restore_wanted_tag_slots()

	fengliu_shield_base_on = fengliu_is_dlc_stat_enabled("fengliu_shield")
	fengliu_fanatic_base_on = fengliu_is_dlc_stat_enabled("fengliu_fanatic")
	return self


# 与 init_effects() 同一时机：按各效果声明的初始值补齐效果槽
func fengliu_apply_effect_init_values() -> void:
	if ItemService == null:
		return

	ItemService.fengliu_apply_effect_init_values(effects)
