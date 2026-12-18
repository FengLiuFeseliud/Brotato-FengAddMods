class_name RandomExtraWantedItemTag
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"

# ============================================================
# 效果：每波随机所需标签
#   每波敌袭结束时把 value 组随机标签写进玩家的「所需标签」槽，
#   下一波敌袭开始时再把这些随机标签移除。
#   运行时 custom_key：fengliu_random_extra_wanted_item_tag
# ------------------------------------------------------------
# 效果值：
#   value    每波追加的随机标签数量
# ============================================================

const EFFECT_ID := "fengliu_random_extra_wanted_item_tag"
# 所需标签汇总与槽位定义统一由吊牌效果提供
const EXTRA_WANTED_ITEM_TAG_SCRIPT = preload("res://mods-unpacked/FengLiu-FengAddMods/effects/effect_extra_wanted_item_tag.gd")


static func get_id() -> String:
	return EFFECT_ID


# 波次结束：按效果值重抽每波随机所需标签，写入独立槽位并排除已有标签
static func fengliu_roll_random_wanted_item_tags(player_index: int) -> void:
	var effects = RunData.get_player_effects(player_index)
	var random_tags_slot_hash := EXTRA_WANTED_ITEM_TAG_SCRIPT.get_random_tags_slot_hash()
	var extra_tag_count := int(effects.get(Keys.generate_hash(EFFECT_ID), 0))
	if extra_tag_count <= 0:
		# 没有该效果时只清掉可能残留的随机标签
		if effects.has(random_tags_slot_hash):
			effects[random_tags_slot_hash] = []
		return

	# 先清空上一波随机标签，再重抽
	effects[random_tags_slot_hash] = []

	# 排除吊牌 roll 出的标签、角色自带标签，避免重复叠加
	var taken := {}
	for tag in EXTRA_WANTED_ITEM_TAG_SCRIPT.fengliu_get_wanted_item_tags(player_index):
		taken[tag] = true

	var candidates := []
	for tag in ItemService.fengliu_all_item_tags:
		if not taken.has(tag):
			candidates.push_back(tag)

	var random_tags := []
	while random_tags.size() < extra_tag_count and candidates.size() > 0:
		var picked = Utils.get_rand_element(candidates)
		random_tags.push_back(picked)
		candidates.erase(picked)

	effects[random_tags_slot_hash] = random_tags


# 波次开始：清空上一波结束追加的随机所需标签
static func fengliu_clear_random_wanted_item_tags(player_index: int) -> void:
	var effects = RunData.get_player_effects(player_index)
	var random_tags_slot_hash := EXTRA_WANTED_ITEM_TAG_SCRIPT.get_random_tags_slot_hash()
	# 保留槽位键本身，只清空其中的随机标签
	if effects.has(random_tags_slot_hash):
		effects[random_tags_slot_hash] = []


# 数值累加 / 消费端遍历，异变复制有效
func fengliu_can_be_copied_by_mutation() -> bool:
	return true


# 登记本效果：槽位里每个条目代表每波追加的 1 组随机标签
func apply(player_index: int) -> void :
	var effects = RunData.get_player_effects(player_index)
	effects[custom_key_hash] = effects.get(custom_key_hash, 0) + value


# 移除登记：只抹掉一个同值条目
func unapply(player_index: int) -> void :
	var effects = RunData.get_player_effects(player_index)
	effects[custom_key_hash] = max(0, effects.get(custom_key_hash, 0) - value)


# 槽位存的是单个数值（不是列表）
func fengliu_get_effect_init_value():
	return 0


func get_args(player_index: int) -> Array:
	var args = .get_args(player_index)
	# 合并展示当前生效的全部所需标签
	return [args[0], "[color=lime]%s[/color]" % EXTRA_WANTED_ITEM_TAG_SCRIPT.fengliu_get_wanted_item_tags_text(player_index)]
