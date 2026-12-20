class_name RealmBreakthroughStatGainEffect
extends "res://mods-unpacked/FengLiu-FengAddMods/effects/global/mod_effect.gd"


# ============================================================
# 效果：最高境界提升时增加属性
#   持有本效果时，每次突破新境界按 key/value 增加对应属性。
#   运行时 custom_key：fengliu_realm_breakthrough_stat_gain
# ------------------------------------------------------------
# 效果值：
#   key    每次突破增加的属性（如 weapon_slot）
#   value  每次突破增加的数值
# ============================================================


static func get_id() -> String:
	return "fengliu_realm_breakthrough_stat_gain"


func apply(player_index: int) -> void:
	RunData.get_player_effect(custom_key_hash, player_index).push_back([key_hash, value])


func unapply(player_index: int) -> void:
	RunData.get_player_effects(player_index)[custom_key_hash].erase([key_hash, value])
