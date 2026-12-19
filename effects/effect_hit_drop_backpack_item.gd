class_name HitDropBackpackItem
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：受击时随机掉落背包道具为消耗品
#   随机选择背包中的一件非角色道具，将其从背包移除并生成
#   对应的道具消耗品（拾取后重新获得该道具）。
#   运行时 custom_key：fengliu_hit_drop_backpack_item
# ------------------------------------------------------------
# 效果值：仅作为存在标记，key/value 不参与逻辑。
# ============================================================


static func get_id() -> String:
	return "fengliu_hit_drop_backpack_item"


func apply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).push_back([key_hash, value])


func unapply(player_index: int) -> void:
	RunData.get_player_effects(player_index)[custom_key_hash].erase([key_hash, value])
