class_name BarterSameTier
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：以物换物同品阶
#   以物换物时，商店物品的品阶会变为用于交换的道具的品阶。
#   运行时 custom_key：fengliu_barter_same_tier
# ------------------------------------------------------------
# 效果值：仅作为存在标记，key/value 不参与逻辑。
# ============================================================


static func get_id() -> String:
	return "fengliu_barter_same_tier"


func fengliu_get_effect_init_value():
	return []


func apply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).push_back([value])


func unapply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).erase([value])
