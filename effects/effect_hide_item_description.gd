class_name HideItemDescription
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：隐藏道具与武器描述
#   任一玩家持有该效果时，所有玩家的商店商品以及背包/物品栏中的
#   道具、武器只保留图标、名称、品质等基础信息，隐藏效果/属性等
#   描述文字。
#   运行时 custom_key：fengliu_hide_item_description
# ------------------------------------------------------------
# 效果值：仅作为存在标记，key/value 不参与逻辑。
# ============================================================


static func get_id() -> String:
	return "fengliu_hide_item_description"


func apply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).push_back([key_hash, value])


func unapply(player_index: int) -> void:
	RunData.get_player_effects(player_index)[custom_key_hash].erase([key_hash, value])
