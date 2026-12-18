class_name ExtraWantedItemTag
extends  "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"

# ============================================================
# 效果：额外「所需标签」
#   本吊牌 roll 出的标签写入玩家效果槽，商店刷新命中「所需标签」
#   概率时只保留带这些标签的道具。
#   运行时 custom_key：fengliu_extra_wanted_item_tag
#   另统一提供「所需标签」汇总/展示/存在判断（含每波随机标签）
# ============================================================

const EFFECT_ID := "fengliu_extra_wanted_item_tag"
const RANDOM_WANTED_ITEM_TAGS_SLOT_NAME := "fengliu_random_wanted_item_tags"

var roll_tags: String = ""


static func get_id() -> String:
	return EFFECT_ID


# 吊牌标签槽 / 每波随机标签槽的 hash（槽位定义集中在本效果）
static func get_tag_slot_hash() -> int:
	return Keys.generate_hash(EFFECT_ID)


static func get_random_tags_slot_hash() -> int:
	return Keys.generate_hash(RANDOM_WANTED_ITEM_TAGS_SLOT_NAME)


static func get_tag_slot_hashes() -> Array:
	return [get_tag_slot_hash(), get_random_tags_slot_hash()]


# 汇总当前生效的「所需标签」原文（去重）：吊牌 roll 出的 + 每波随机 + 角色自带
static func fengliu_get_wanted_item_tags(player_index: int) -> Array:
	var effects = RunData.get_player_effects(player_index)
	var tags := []
	var seen := {}
	var tag_text := ""

	for slot_hash in get_tag_slot_hashes():
		if not effects.has(slot_hash) or not (effects[slot_hash] is Array):
			continue

		for tag in effects[slot_hash]:
			tag_text = str(tag)
			if not seen.has(tag_text):
				seen[tag_text] = true
				tags.push_back(tag_text)

	# 角色自带标签
	var player_character = RunData.get_player_character(player_index)
	if player_character != null:
		for tag in player_character.wanted_tags:
			tag_text = str(tag)
			if not seen.has(tag_text):
				seen[tag_text] = true
				tags.push_back(tag_text)

	return tags


# 生成「所需标签」展示文本（翻译后去重，用 / 连接）
static func fengliu_get_wanted_item_tags_text(player_index: int) -> String:
	var tags_name := []
	var seen := {}
	var tag_text := ""
	for wanted_tag in fengliu_get_wanted_item_tags(player_index):
		# 静态函数没有实例，用 TranslationServer.translate 保持与原 tr() 相同的翻译行为
		tag_text = TranslationServer.translate(str(wanted_tag).to_upper())
		if seen.has(tag_text):
			continue

		seen[tag_text] = true
		tags_name.push_back(tag_text)

	return "/".join(tags_name)


# 是否存在吊牌/每波随机额外追加的所需标签
static func fengliu_has_extra_wanted_item_tags(player_index: int) -> bool:
	var effects = RunData.get_player_effects(player_index)
	for slot_hash in get_tag_slot_hashes():
		if effects.has(slot_hash) and effects[slot_hash] is Array and effects[slot_hash].size() > 0:
			return true

	return false


func fengliu_persist_var_names() -> Array:
	return ["roll_tags"]



func fengliu_roll_effect(player_index: int):
	# 全部标签来自道具数据（含其他 mod 的道具），_ready 时已收集成列表
	var all_tags: Array = ItemService.fengliu_all_item_tags
	if all_tags.size() == 0:
		roll_tags = ""
		return

	# 先汇总已有标签，再从剩余标签里直接抽一个，避免反复重抽
	var taken := {}
	for tag in fengliu_get_wanted_item_tags(player_index):
		taken[tag] = true

	var candidates := []
	for tag in all_tags:
		if not taken.has(tag):
			candidates.push_back(tag)

	# 所有标签都已被占用时退回全量随机
	if candidates.size() == 0:
		roll_tags = str(Utils.get_rand_element(all_tags))
		return

	roll_tags = str(Utils.get_rand_element(candidates))


func apply(player_index: int) -> void:
	if roll_tags == "":
		fengliu_roll_effect(player_index)
		if roll_tags == "":
			return

	RunData.get_player_effect(custom_key_hash ,player_index).push_front(roll_tags)


func unapply(player_index: int) -> void:
	var effects = RunData.get_player_effects(player_index)
	# 槽位可能已被清理，移除前先判空
	if effects.has(custom_key_hash):
		effects[custom_key_hash].erase(roll_tags)


func get_args(player_index: int) -> Array:
	# 合并展示当前生效的全部所需标签
	var wanted_tags_text := "[color=lime]%s[/color]" % fengliu_get_wanted_item_tags_text(player_index)
	if roll_tags == "":
		return ["[color=lime]?[/color]", wanted_tags_text]

	return ["[color=lime]%s[/color]" % tr(roll_tags.to_upper()), wanted_tags_text]

