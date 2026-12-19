class_name DisguisedFruit
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：拦截水果消耗品生成
#   水果生成时，按持有者的 value% 概率拦截：
#   用 ItemService._get_rand_item_for_wave 抽一个道具，
#   把水果 icon 改成该道具 icon，拾取时改为发放该道具。
#   运行时 custom_key：fengliu_disguised_fruit
# ------------------------------------------------------------
# value = 拦截概率（%），多件叠加，上限 100%
# ============================================================


static func get_id() -> String:
	return "fengliu_disguised_fruit"


# 数值累加型效果，异变复制有效
func fengliu_can_be_copied_by_mutation() -> bool:
	return true


func apply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).push_back([key_hash, value])


func unapply(player_index: int) -> void:
	RunData.get_player_effects(player_index)[custom_key_hash].erase([key_hash, value])


func get_args(player_index: int) -> Array:
	return [str(value)]
